#!/usr/bin/env python3
"""Eidos's own music player: the playlist, and mpv to play it.

Runs as the user service eidos-player (services/Player.qml starts it), so the
music goes on while Eidos reloads. It talks to the panel over a socket, a line
of JSON at a time, and to everything else as a normal media player (MPRIS), so
the bar, the media keys and the lock screen control it like any other.

It never changes or deletes a music file: taking a song off the list is just that.
"""
import json, os, random, re, shutil, signal, socket, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import quote, unquote, urlparse

import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir())
SOCKET = RUNTIME / "eidos-player.sock"
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "eidos/player.json"
AUDIO = {".mp3", ".flac", ".ogg", ".oga", ".opus", ".m4a", ".m4b", ".aac", ".wav", ".wma", ".aiff", ".aif", ".ape",
         ".wv", ".mpc", ".alac", ".mka", ".ac3", ".dts", ".dsf", ".dff", ".tta", ".mod", ".xm", ".it", ".s3m"}
LISTS = {".m3u", ".m3u8", ".pls"}
BANDS = (31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000)      # as in services/Equalizer.qml
MOST = 20000                      # songs added in one go, in case someone adds the whole disk
KEEP = ("path", "title", "artist", "album", "number", "length", "kbps", "rate", "channels", "format", "date", "year", "genre", "missing")


def music_folder():
    try:
        found = subprocess.run(["xdg-user-dir", "MUSIC"], capture_output=True, text=True, timeout=2).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        found = ""
    return Path(found) if found and found != str(Path.home()) else Path.home() / "Music"


def is_url(path):
    return path.startswith(("http://", "https://"))


def natural(text):
    """Sorts "2" before "10"."""
    return [(0, int(p), "") if p.isdigit() else (1, 0, p) for p in re.split(r"(\d+)", str(text).casefold()) if p]


def name_of(path):
    return path if is_url(path) else Path(path).stem


# ---- looking at files (in worker threads) ----

def read_list(path):
    """The songs named in an m3u or pls file."""
    out = []
    try:
        text = Path(path).read_bytes().decode("utf-8-sig", "replace")
    except OSError:
        return out
    for line in text.splitlines():
        line = line.strip()
        if Path(path).suffix.lower() == ".pls":
            m = re.match(r"file\d+\s*=\s*(.+)", line, re.I)
            line = m.group(1).strip() if m else ""
        if not line or line.startswith("#"):
            continue
        if line.startswith("file://"):
            line = unquote(urlparse(line).path)
        if not is_url(line):
            if "://" in line:
                continue
            line = os.path.normpath(os.path.join(os.path.dirname(path), line))
        out.append(line)
    return out[:MOST]


def expand(paths):
    """Files, folders and playlists as a flat list of songs."""
    out = []
    for path in paths:
        path = str(path)
        if path.startswith("file://"):
            path = unquote(urlparse(path).path)
        if is_url(path):
            out.append(path)
        elif os.path.isdir(path):
            for folder, folders, files in os.walk(path):
                folders[:] = sorted((f for f in folders if not f.startswith(".")), key=natural)
                out += [os.path.join(folder, f) for f in sorted(files, key=natural)
                        if not f.startswith(".") and Path(f).suffix.lower() in AUDIO]
                if len(out) > MOST:
                    break
        elif Path(path).suffix.lower() in LISTS:
            out += read_list(path)
        elif os.path.isfile(path):
            out.append(os.path.abspath(path))
    return out[:MOST]


def number(text, kind=float):
    try:
        return kind(float(text))
    except (TypeError, ValueError):
        return 0


def probe(path):
    """What a file says about itself."""
    if is_url(path):
        return {}
    if not os.path.isfile(path):
        return {"missing": True}
    try:
        reply = subprocess.run(["ffprobe", "-v", "error", "-of", "json", "-show_format", "-show_streams", "-select_streams", "a:0", "file:" + path],
                               capture_output=True, timeout=20, stdin=subprocess.DEVNULL)
        data = json.loads(reply.stdout or b"{}")
    except (OSError, subprocess.SubprocessError, ValueError):
        return {}
    form, streams = data.get("format", {}), data.get("streams", [])
    if not streams:
        return {"missing": True}
    tags = {}
    # Ogg and Opus keep their tags with the stream.
    for source in (streams[0].get("tags", {}), form.get("tags", {})):
        tags.update({k.lower(): str(v) for k, v in source.items()})
    stream = streams[0]
    return {
        "missing": False,
        "title": tags.get("title", "").strip() or name_of(path),
        "artist": (tags.get("artist") or tags.get("album_artist") or "").strip(),
        "album": tags.get("album", "").strip(),
        "genre": tags.get("genre", "").strip(),
        "year": (tags.get("date") or tags.get("year") or "")[:4],
        "number": number(re.split(r"[/ ]", tags.get("track", "0") or "0")[0], int),
        "length": round(number(form.get("duration") or stream.get("duration")), 2),
        "kbps": round(number(stream.get("bit_rate") or form.get("bit_rate")) / 1000),
        "rate": number(stream.get("sample_rate"), int),
        "channels": number(stream.get("channels"), int),
        "format": stream.get("codec_name", ""),
        "date": int(os.path.getmtime(path)),
    }


def find_art(path, target):
    """The cover beside the song, or the one inside it copied to target."""
    if is_url(path):
        return ""
    folder = os.path.dirname(path)
    try:
        names = {n.lower(): n for n in os.listdir(folder)}
    except OSError:
        return ""
    try:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "file:" + path, "-map", "0:v:0", "-frames:v", "1", "-vf", "scale='min(600,iw)':-2", target],
                       capture_output=True, timeout=15, stdin=subprocess.DEVNULL)
        if os.path.getsize(target) > 0:
            return target
    except (OSError, subprocess.SubprocessError):
        pass
    for stem in ("cover", "folder", "front", "album", "albumart"):
        for ending in (".jpg", ".jpeg", ".png", ".webp"):
            if stem + ending in names:
                return os.path.join(folder, names[stem + ending])
    return ""


# ---- mpv ----

class Mpv:
    """An mpv of our own, spoken to over a private pair of sockets."""

    def __init__(self, on_event, on_gone):
        self.on_event, self.on_gone = on_event, on_gone
        self.waiting, self.count, self.buffer = {}, 0, b""
        ours, theirs = socket.socketpair()
        self.sock = ours
        self.process = subprocess.Popen([
            "mpv", "--no-config", "--idle=yes", "--no-video", "--audio-display=no", "--no-terminal", "--load-scripts=no",
            "--ytdl=no", "--input-default-bindings=no", "--gapless-audio=weak", "--prefetch-playlist=yes",
            *([f"--audio-device={os.environ['EIDOS_PLAYER_DEVICE']}"] if os.environ.get("EIDOS_PLAYER_DEVICE") else []),   # for tests
            "--audio-client-name=Eidos player", "--volume-max=100", f"--input-ipc-client=fd://{theirs.fileno()}"],
            pass_fds=[theirs.fileno()], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        theirs.close()
        self.watch = GLib.io_add_watch(ours.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.read)

    def read(self, _fd, condition):
        data = b""
        if condition & GLib.IO_IN:
            try:
                data = self.sock.recv(65536)
            except OSError:
                pass
        if not data:
            self.watch = 0
            self.close()
            self.on_gone()
            return False
        *lines, self.buffer = (self.buffer + data).split(b"\n")
        for line in lines:
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if "event" in message:
                self.on_event(message)
            else:
                done = self.waiting.pop(message.get("request_id"), None)
                if done:
                    done(message.get("data") if message.get("error") == "success" else None)
        return True

    def send(self, *command, done=None):
        self.count += 1
        if done:
            self.waiting[self.count] = done
        try:
            self.sock.sendall(json.dumps({"command": list(command), "request_id": self.count}).encode() + b"\n")
        except OSError:
            pass

    def close(self):
        if self.watch:
            GLib.source_remove(self.watch)
            self.watch = 0
        self.sock.close()
        self.process.terminate()
        try:
            self.process.wait(2)
        except subprocess.TimeoutExpired:
            self.process.kill()


# ---- the player ----

class Player:
    def __init__(self):
        self.tracks, self.next_id = [], 1
        self.current, self.status = 0, "stopped"        # current: a track's id
        self.position, self.length, self.resume = 0.0, 0.0, 0.0
        self.volume, self.balance, self.shuffle, self.repeat = 80, 0.0, False, "off"
        # Its own equalizer. level: what everything is turned down by, in dB.
        self.eq = {"on": False, "auto": True, "preamp": 0.0, "level": 0.0, "gains": [0.0] * len(BANDS)}
        self.fx, self.fx_late = "", False
        self.live = {}                                  # what mpv says about what is playing
        self.art, self.art_count, self.error = "", 0, ""
        self.upcoming, self.bag, self.history = 0, [], []
        self.entries, self.unknown, self.failures = {}, None, 0
        self.past = []                                  # earlier lists, for undo
        self.mpv = None
        self.clients = []
        self.patches, self.patch_timer, self.save_timer, self.tick_count = {}, 0, 0, 0
        self.pool = ThreadPoolExecutor(4)
        self.finder = ThreadPoolExecutor(1)
        self.quiet_since = time.monotonic()
        self.mpris = None
        self.load()
        GLib.timeout_add(250, self.tick)

    def find(self, wanted):
        return next((t for t in self.tracks if t["id"] == wanted), None)

    def index(self, wanted):
        return next((i for i, t in enumerate(self.tracks) if t["id"] == wanted), -1)

    # ---- kept between runs ----
    def load(self):
        try:
            kept = json.loads(STATE.read_text())
            self.tracks = [self.fresh(t["path"], t) for t in kept.get("tracks", []) if isinstance(t.get("path"), str)]
            self.volume = max(0, min(100, int(kept.get("volume", 80))))
            self.balance = max(-1.0, min(1.0, float(kept.get("balance", 0))))
            self.shuffle = bool(kept.get("shuffle"))
            self.repeat = kept.get("repeat") if kept.get("repeat") in ("off", "all", "one") else "off"
            self.eq = self.tidy_eq(kept.get("eq") or {})
            at = int(kept.get("current", -1))
            if 0 <= at < len(self.tracks):
                self.current = self.tracks[at]["id"]
                self.length = self.tracks[at]["length"]
                self.position = self.resume = max(0.0, float(kept.get("position", 0)))
                self.look_for_art()
        except (OSError, ValueError, TypeError, AttributeError):
            pass

    def save_soon(self):
        if not self.save_timer:
            self.save_timer = GLib.timeout_add(1500, self.save)

    def save(self):
        if self.save_timer:
            GLib.source_remove(self.save_timer)
        self.save_timer = 0
        data = {"tracks": [{k: t[k] for k in KEEP} for t in self.tracks], "current": self.index(self.current), "position": round(self.position, 1),
                "volume": self.volume, "balance": self.balance, "shuffle": self.shuffle, "repeat": self.repeat, "eq": self.eq}
        try:
            STATE.parent.mkdir(parents=True, exist_ok=True)
            spare = STATE.with_suffix(".new")
            spare.write_text(json.dumps(data, ensure_ascii=False))
            spare.replace(STATE)
        except OSError as problem:
            print("could not save the playlist:", problem, file=sys.stderr)
        return False

    def fresh(self, path, known=None):
        track = {"path": path, "title": name_of(path), "artist": "", "album": "", "number": 0, "length": 0, "kbps": 0,
                 "rate": 0, "channels": 0, "format": "", "date": 0, "year": "", "genre": "", "missing": False}
        for key, usual in track.items():
            if known and isinstance(known.get(key), (int, float) if isinstance(usual, (int, float)) and not isinstance(usual, bool) else type(usual)):
                track[key] = known[key]
        track["id"] = self.next_id
        self.next_id += 1
        return track

    # ---- telling the panel ----
    def tell(self, message, client=None, looking=False):
        line = json.dumps(message, ensure_ascii=False).encode("utf-8", "replace") + b"\n"
        for c in [client] if client else list(self.clients):
            if c.looking or not looking:
                c.send(line)

    def state(self):
        track = self.find(self.current)
        shown = {"title": "", "artist": "", "album": "", "kbps": 0, "rate": 0, "channels": 0}
        if track:
            shown = {k: track[k] for k in shown}
        shown.update({k: v for k, v in self.live.items() if v})
        return {"type": "state", "status": self.status, "current": self.current, "position": self.position, "length": self.length,
                "volume": self.volume, "balance": self.balance, "shuffle": self.shuffle, "repeat": self.repeat, "art": self.art,
                "error": self.error, "undo": bool(self.past), "eq": self.eq, **shown}

    def changed(self):
        self.tell(self.state())
        if self.mpris:
            self.mpris.changed()
        self.save_soon()

    def list_message(self):
        return {"type": "list", "tracks": self.tracks}

    def list_changed(self):
        self.tell(self.list_message())
        self.bag = []
        self.queue_next()
        self.changed()

    def learnt(self, track, facts):
        """Facts about a song came in: told to the panel in batches."""
        if not facts:
            return False
        track.update(facts)
        if track["id"] == self.current:
            self.length = self.length or track["length"]
            self.patches["now"] = True
        self.patches[track["id"]] = track
        if not self.patch_timer:
            self.patch_timer = GLib.timeout_add(300, self.send_patches)
        return False

    def send_patches(self):
        self.patch_timer = 0
        now = self.patches.pop("now", False)
        self.tell({"type": "facts", "tracks": list(self.patches.values())})
        self.patches = {}
        if now:
            self.changed()
        self.save_soon()
        return False

    def learn(self, tracks):
        for track in tracks:
            def work(t=track):
                facts = probe(t["path"])
                GLib.idle_add(self.learnt, t, facts)
            self.pool.submit(work)

    # ---- playing ----
    def ensure(self):
        if self.mpv:
            return True
        if not shutil.which("mpv"):
            self.error = "Install mpv to play music"
            return False
        self.entries, self.unknown = {}, None
        self.mpv = Mpv(self.event, self.gone)
        self.mpv.send("set_property", "volume", self.volume)
        self.fx = ""
        self.apply_fx()
        for i, name in enumerate(("idle-active", "audio-params", "metadata", "duration")):
            self.mpv.send("observe_property", i + 1, name)
        return True

    def gone(self):
        self.mpv = None
        self.status = "stopped"
        self.upcoming = 0
        self.changed()

    def file(self, track, how, *more):
        def loaded(data, wanted=track["id"]):
            entry = (data or {}).get("playlist_entry_id")
            if entry is None:
                return
            self.entries[entry] = wanted
            if self.unknown == entry:
                self.started(entry)
        self.mpv.send("loadfile", track["path"], how, *more, done=loaded)

    def play(self, wanted=0, keep_history=True):
        track = self.find(wanted) or self.find(self.current) or (self.tracks[0] if self.tracks else None)
        if not track:
            return
        self.error = ""
        self.failures = 0
        if not self.ensure():
            self.changed()
            return
        start = self.resume if track["id"] == self.current else 0
        self.resume = 0.0
        if keep_history and self.current and self.current != track["id"]:
            self.history.append(self.current)
        self.upcoming = 0
        self.entries = {}
        self.settle_fx()
        if self.mpris:
            self.mpris.appear()
        self.become(track, start)
        self.status = "playing"
        self.mpv.send("set_property", "pause", False)
        if start > 1 and not is_url(track["path"]):
            self.file(track, "replace", -1, {"start": str(start)})
        else:
            self.file(track, "replace")
        self.queue_next()
        self.changed()

    def become(self, track, position=0.0):
        self.current, self.position, self.length = track["id"], position, track["length"]
        self.live, self.art = {}, ""
        if track["id"] in self.bag:
            self.bag.remove(track["id"])
        self.look_for_art()

    def look_for_art(self):
        track = self.find(self.current)
        if not track or is_url(track["path"]):
            return
        self.art_count += 1
        # A new name each time, so nobody shows the last one from memory.
        count, target = self.art_count, str(RUNTIME / f"eidos-player-cover-{self.art_count % 3}-{os.getpid()}-{self.art_count}.jpg")
        old = RUNTIME / f"eidos-player-cover-{(self.art_count - 2) % 3}-{os.getpid()}-{self.art_count - 2}.jpg"

        def found(art):
            if count == self.art_count:
                self.art = art
                self.changed()
            return False

        def work(path=track["path"]):
            old.unlink(missing_ok=True)
            GLib.idle_add(found, find_art(path, target))
        self.finder.submit(work)

    def choose_next(self, by_itself):
        """The song after this one, or 0."""
        if not self.tracks:
            return 0
        if by_itself and self.repeat == "one" and self.find(self.current):
            return self.current
        playable = [t["id"] for t in self.tracks if not t["missing"]]
        if self.shuffle:
            here = set(playable)
            self.bag = [i for i in self.bag if i in here]
            if not self.bag:
                heard = {self.current, *self.history}
                self.bag = [i for i in playable if i not in heard]
                if not self.bag:
                    if self.repeat == "off" and by_itself:
                        return 0
                    self.history = []
                    self.bag = [i for i in playable if i != self.current] or playable[:]
                random.shuffle(self.bag)
            return self.bag[-1] if self.bag else 0
        at = self.index(self.current)
        for track in self.tracks[at + 1:]:
            if not track["missing"]:
                return track["id"]
        return playable[0] if playable and (self.repeat != "off" or not by_itself) else 0

    def queue_next(self):
        """Gives mpv the next song ahead of time, so there is no gap."""
        if not self.mpv or self.status == "stopped":
            self.upcoming = 0
            return
        self.upcoming = self.choose_next(True)
        self.mpv.send("playlist-clear")
        track = self.find(self.upcoming)
        if track:
            self.file(track, "append")

    def step(self, forward):
        if not self.tracks:
            return
        if forward:
            wanted = self.choose_next(False)
            keep = True
        else:
            if self.position > 3 and self.status != "stopped":
                self.seek(0)
                return
            keep = False
            self.history = [i for i in self.history if self.find(i)]
            if self.shuffle and self.history:
                wanted = self.history.pop()
            else:
                at = self.index(self.current)
                wanted = self.tracks[at - 1]["id"] if at > 0 or self.repeat != "off" else self.tracks[0]["id"]
        track = self.find(wanted)
        if not track:
            return
        if self.status == "playing":
            self.play(wanted, keep)
            return
        # Paused or stopped: move there quietly, as every player does.
        self.stop()
        if keep and self.current:
            self.history.append(self.current)
        self.resume = 0.0
        self.become(track)
        self.changed()

    def toggle(self):
        if self.status == "playing":
            self.pause()
        elif self.status == "paused" and self.mpv:
            self.status = "playing"
            self.mpv.send("set_property", "pause", False)
            self.changed()
        else:
            self.play()

    def pause(self):
        if self.status == "playing":
            self.status = "paused"
            self.mpv.send("set_property", "pause", True)
            self.changed()

    def stop(self):
        self.status, self.position, self.resume, self.upcoming = "stopped", 0.0, 0.0, 0
        self.entries = {}
        if self.mpv:
            self.mpv.send("stop")
        self.changed()

    def seek(self, to):
        if self.length:
            to = max(0.0, min(self.length - 0.2, float(to)))
        self.position = max(0.0, float(to))
        if self.status == "stopped":
            self.resume = self.position
        elif self.mpv:
            self.settle_fx()
            self.mpv.send("seek", self.position, "absolute+exact")
        if self.mpris:
            self.mpris.seeked()
        self.changed()

    # ---- equalizer and balance ----
    def tidy_eq(self, asked):
        def within(value, most):
            value = float(value)
            return max(-most, min(most, value)) if value == value else 0.0
        gains = [within(g, 12.0) for g in list(asked.get("gains") or [])[:len(BANDS)]]
        return {"on": bool(asked.get("on")), "auto": bool(asked.get("auto", True)), "preamp": within(asked.get("preamp", 0), 12.0),
                "level": within(asked.get("level", 0), 40.0), "gains": gains + [0.0] * (len(BANDS) - len(gains))}

    def filters(self):
        """The filters as mpv wants them; nothing at all when nothing is set."""
        parts = []
        if self.eq["on"]:
            parts.append(f"volume@level=volume={self.eq['level']:.2f}dB:precision=float")
            parts += [f"equalizer@b{i}=f={hertz}:t=q:w=1.4:g={gain:.1f}" for i, (hertz, gain) in enumerate(zip(BANDS, self.eq["gains"]))]
        if abs(self.balance) >= 0.03:
            parts.append(f"stereotools@side=balance_out={self.balance:.2f}")
        return "@fx:lavfi=[" + ",".join(parts) + "]" if parts else ""

    def apply_fx(self):
        if not self.mpv:
            return
        old, new = self.fx, self.filters()
        if old == new:
            return
        self.fx = new
        shape = r"=.*?(?=[,\]])"
        if old and new and re.sub(shape, "", old) == re.sub(shape, "", new) and self.status != "stopped":
            # The same filters with other numbers: turned while they run, which
            # does not interrupt the sound. mpv forgets that when it seeks or
            # changes songs, so settle_fx() writes them down before then.
            before = dict(re.findall(r"@(\w+)=(.*?)(?=[,\]])", old))
            for name, value in re.findall(r"@(\w+)=(.*?)(?=[,\]])", new):
                if before.get(name) != value:
                    if name == "level": self.mpv.send("af-command", "fx", "volume", f"{self.eq['level']:.2f}dB", "volume@level")
                    elif name == "side": self.mpv.send("af-command", "fx", "balance_out", f"{self.balance:.2f}", "stereotools@side")
                    else: self.mpv.send("af-command", "fx", "gain", f"{self.eq['gains'][int(name[1:])]:.1f}", "equalizer@" + name)
            self.fx_late = True
        else:
            self.fx_late = False
            self.mpv.send("set_property", "af", new)

    def settle_fx(self):
        if self.fx_late and self.mpv:
            self.fx_late = False
            self.mpv.send("set_property", "af", self.fx)

    # ---- what mpv says ----
    def event(self, message):
        kind = message["event"]
        if kind == "start-file":
            entry = message.get("playlist_entry_id")
            if entry in self.entries:
                self.started(entry)
            else:
                self.unknown = entry
        elif kind == "file-loaded":
            self.failures = 0
        elif kind == "end-file":
            entry, reason = message.get("playlist_entry_id"), message.get("reason")
            if reason == "redirect" and entry in self.entries:
                # A web playlist turned into the streams it names.
                first = message.get("playlist_insert_id", 0)
                for i in range(message.get("playlist_insert_num_entries", 0)):
                    self.entries[first + i] = self.entries[entry]
            elif reason == "error" and entry in self.entries:
                track = self.find(self.entries[entry])
                self.failures += 1
                if track:
                    self.error = "Could not play " + track["title"]
                    if not is_url(track["path"]):
                        self.learnt(track, {"missing": True})
                # Every song failing, round and round: enough.
                if self.failures >= 10:
                    self.stop()
                else:
                    self.changed()
        elif kind == "property-change":
            name, data = message.get("name"), message.get("data")
            if name == "idle-active":
                if data and self.status != "stopped":
                    self.mpv.send("get_property", "idle-active", done=self.idle)
            elif name == "audio-params" and data:
                self.live.update({"rate": data.get("samplerate", 0), "channels": data.get("channel-count", 0)})
                self.changed()
            elif name == "metadata" and isinstance(data, dict):
                radio = next((str(v) for k, v in data.items() if k.lower() == "icy-title"), "")
                if radio:
                    station = next((str(v) for k, v in data.items() if k.lower() == "icy-name"), "")
                    self.live.update({"title": radio, "artist": station})
                    self.changed()
            elif name == "duration" and data and self.status != "stopped":
                self.length = float(data)
                self.changed()

    def idle(self, really):
        # Nothing left to play (and not just between two songs).
        if really and self.status != "stopped":
            self.status, self.position, self.upcoming = "stopped", 0.0, 0
            self.changed()

    def started(self, entry):
        self.unknown = None
        self.settle_fx()
        wanted = self.entries.get(entry)
        track = self.find(wanted)
        if wanted != self.current or (wanted == self.upcoming and self.repeat == "one"):
            if not track:
                return
            if wanted != self.current:
                self.history = (self.history + [self.current])[-500:]
            self.become(track)
            self.queue_next()
            self.changed()

    def tick(self):
        self.tick_count += 1
        looking = any(c.looking for c in self.clients)
        if self.status == "playing" and self.mpv and (looking or self.tick_count % 4 == 0):
            self.mpv.send("get_property", "time-pos", done=self.at)
            if looking and self.tick_count % 8 == 0:
                track = self.find(self.current)
                if track and not track["kbps"]:
                    self.mpv.send("get_property", "audio-bitrate", done=lambda rate: self.live.update(kbps=round((rate or 0) / 1000)))
        if self.status == "playing" and self.tick_count % 40 == 0:
            self.save_soon()
        if self.status == "playing" or self.clients:
            self.quiet_since = time.monotonic()
        elif time.monotonic() - self.quiet_since > 300:
            quit_now()           # Eidos itself is gone and nothing plays: free the memory
        return True

    def at(self, position):
        if position is not None and self.status != "stopped":
            self.position = max(0.0, position)
            self.tell({"type": "at", "position": self.position, "kbps": self.live.get("kbps", 0)}, looking=True)

    # ---- the playlist ----
    def remember(self):
        self.past = (self.past + [self.tracks[:]])[-20:]

    def undo(self):
        if self.past:
            self.tracks = self.past.pop()
            self.list_changed()

    def after_removal(self):
        if self.current and not self.find(self.current):
            playing = self.status == "playing"
            self.stop()
            self.current, self.length, self.art, self.live = 0, 0, "", {}
            if playing:
                self.error = ""
        self.list_changed()

    def drop(self, gone):
        if any(t["id"] in gone for t in self.tracks):
            self.remember()
            self.tracks = [t for t in self.tracks if t["id"] not in gone]
            self.after_removal()

    def add(self, paths, play=False, at=None, replace=False):
        def done(found):
            if not found:
                self.tell({"type": "note", "text": "No music found there"})
                return False
            self.remember()
            new = [self.fresh(p) for p in found]
            if replace:
                self.tracks = new
                self.after_removal()
            else:
                where = len(self.tracks) if at is None else max(0, min(len(self.tracks), int(at)))
                self.tracks[where:where] = new
                self.list_changed()
            self.learn(new)
            self.tell({"type": "note", "text": f"{len(new)} song{'' if len(new) == 1 else 's'} " + ("opened" if replace else "added"), "undo": True})
            if play:
                self.play(new[0]["id"])
            return False
        self.finder.submit(lambda: GLib.idle_add(done, expand(paths)))

    def sort(self, by, only=None, down=False):
        keys = {"title": lambda t: natural(t["title"]), "artist": lambda t: (natural(t["artist"]), natural(t["album"]), t["number"], natural(t["title"])),
                "album": lambda t: (natural(t["album"]), t["number"], natural(t["title"])), "file": lambda t: natural(os.path.basename(t["path"])),
                "path": lambda t: natural(t["path"]), "length": lambda t: t["length"], "date": lambda t: t["date"], "number": lambda t: t["number"],
                "year": lambda t: natural(t["year"]), "genre": lambda t: natural(t["genre"]), "format": lambda t: t["format"], "kbps": lambda t: t["kbps"]}
        if by == "random":
            def order(some): return random.sample(some, len(some))
        elif by == "reverse":
            def order(some): return some[::-1]
        elif by in keys:
            def order(some): return sorted(some, key=keys[by], reverse=down)
        else:
            return
        self.remember()
        if only:
            # The chosen ones change places among themselves.
            places = [i for i, t in enumerate(self.tracks) if t["id"] in only]
            tracks = self.tracks[:]
            for place, track in zip(places, order([self.tracks[i] for i in places])):
                tracks[place] = track
            self.tracks = tracks
        else:
            self.tracks = order(self.tracks)
        self.list_changed()

    def move(self, ids, to):
        """Puts these songs, in their order, before the one now at `to`."""
        moving = [t for t in self.tracks if t["id"] in ids]
        if not moving:
            return
        self.remember()
        before = [t for t in self.tracks[:to] if t["id"] not in ids]
        after = [t for t in self.tracks[to:] if t["id"] not in ids]
        self.tracks = before + moving + after
        self.list_changed()

    # ---- saved lists ----
    def saved(self):
        try:
            return sorted((p.stem for p in (music_folder() / "Playlists").glob("*.m3u8")), key=natural)
        except OSError:
            return []

    def save_list(self, name, replace):
        clean = re.sub(r"[/\x00-\x1f]", " ", name).strip().lstrip(".")[:80]
        if not clean:
            self.tell({"type": "saved", "ok": False, "name": name})
            return
        target = music_folder() / "Playlists" / (clean + ".m3u8")
        if target.exists() and not replace:
            self.tell({"type": "saved", "ok": False, "exists": True, "name": clean})
            return
        lines = ["#EXTM3U"]
        for t in self.tracks:
            title = f"{t['artist']} - {t['title']}" if t["artist"] else t["title"]
            lines += [f"#EXTINF:{round(t['length']) or -1},{title}".replace("\n", " "), t["path"]]
        try:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text("\n".join(lines) + "\n", "utf-8")
        except (OSError, UnicodeError):
            self.tell({"type": "note", "text": "Could not save the playlist"})
            return
        self.tell({"type": "saved", "ok": True, "name": clean})
        self.tell({"type": "note", "text": f"Saved as {clean}"})
        self.tell({"type": "lists", "names": self.saved(), "folder": str(music_folder())})

    # ---- what the panel asks ----
    def obey(self, message, client):
        do, ids = message.get("do"), set(message.get("ids") or [])
        if do == "play": self.play(message.get("id", 0))
        elif do == "toggle": self.toggle()
        elif do == "pause": self.pause()
        elif do == "stop": self.stop()
        elif do == "next": self.step(True)
        elif do == "previous": self.step(False)
        elif do == "seek": self.seek(message["to"])
        elif do == "volume": self.set_volume(message["to"])
        elif do == "balance":
            self.balance = max(-1.0, min(1.0, float(message["to"])))
            self.apply_fx()
            self.changed()
        elif do == "eq":
            self.eq = self.tidy_eq({**self.eq, **{k: v for k, v in message.items() if k in self.eq}})
            self.apply_fx()
            self.changed()
        elif do == "looking": client.looking = bool(message["on"])
        elif do == "shuffle": self.set_shuffle(message["on"])
        elif do == "repeat": self.set_repeat(message["to"])
        elif do == "add": self.add(message["paths"], message.get("play", False), message.get("at"))
        elif do == "url":
            url = str(message["url"]).strip()
            if is_url(url): self.add([url])
            else: self.tell({"type": "note", "text": "An address starts with http:// or https://"})
        elif do == "remove": self.drop(ids)
        elif do == "keep": self.drop({t["id"] for t in self.tracks} - ids)
        elif do == "clear": self.drop({t["id"] for t in self.tracks})
        elif do == "missing":
            gone = {t["id"] for t in self.tracks if t["missing"] or not (is_url(t["path"]) or os.path.isfile(t["path"]))}
            self.drop(gone)
            self.tell({"type": "note", "text": f"{len(gone)} removed" if gone else "Every file is there", "undo": bool(gone)})
        elif do == "duplicates":
            seen, twice = set(), set()
            for t in self.tracks:
                (twice.add(t["id"]) if t["path"] in seen else seen.add(t["path"]))
            # The one that is playing stays, and its twin goes.
            if self.current in twice:
                here = self.find(self.current)["path"]
                twin = next(t["id"] for t in self.tracks if t["path"] == here)
                twice = twice - {self.current} | {twin}
            self.drop(twice)
            self.tell({"type": "note", "text": f"{len(twice)} removed" if twice else "No duplicates", "undo": bool(twice)})
        elif do == "refresh": self.learn(self.tracks)
        elif do == "sort": self.sort(message["by"], ids, bool(message.get("down")))
        elif do == "move": self.move(ids, int(message["to"]))
        elif do == "undo": self.undo()
        elif do == "save": self.save_list(str(message["name"]), message.get("replace", False))
        elif do == "open": self.add([str(music_folder() / "Playlists" / (os.path.basename(str(message["name"])) + ".m3u8"))], replace=True)
        elif do == "lists": self.tell({"type": "lists", "names": self.saved(), "folder": str(music_folder())}, client)
        elif do == "quit": quit_now()

    def set_volume(self, to):
        self.volume = max(0, min(100, round(float(to))))
        if self.mpv:
            self.mpv.send("set_property", "volume", self.volume)
        self.changed()

    def set_shuffle(self, on):
        self.shuffle, self.bag, self.history = bool(on), [], []
        self.queue_next()
        self.changed()

    def set_repeat(self, to):
        if to in ("off", "all", "one"):
            self.repeat = to
            self.queue_next()
            self.changed()


# ---- the panel's socket ----

class Client:
    def __init__(self, player, sock):
        self.player, self.sock, self.incoming, self.outgoing, self.writer = player, sock, b"", b"", 0
        self.looking = False           # the panel is open
        sock.setblocking(False)
        self.reader = GLib.io_add_watch(sock.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.read)

    def read(self, _fd, _condition):
        try:
            data = self.sock.recv(65536)
        except BlockingIOError:
            return True
        except OSError:
            data = b""
        if not data:
            self.reader = 0
            self.close()
            return False
        *lines, self.incoming = (self.incoming + data).split(b"\n")
        for line in lines:
            if line.strip():
                try:
                    self.player.obey(json.loads(line), self)
                except (ValueError, KeyError, TypeError, AttributeError) as problem:
                    print("not understood:", line[:200], repr(problem), file=sys.stderr)
        return True

    def send(self, data):
        self.outgoing += data
        if not self.writer:
            self.writer = GLib.io_add_watch(self.sock.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_OUT, self.write)

    def write(self, _fd, _condition):
        try:
            self.outgoing = self.outgoing[self.sock.send(self.outgoing):]
        except BlockingIOError:
            return True
        except OSError:
            self.outgoing = b""
        if self.outgoing:
            return True
        self.writer = 0
        return False

    def close(self):
        for source in (self.reader, self.writer):
            if source:
                GLib.source_remove(source)
        self.reader = self.writer = 0
        if self in self.player.clients:
            self.player.clients.remove(self)
        self.sock.close()


# ---- MPRIS: a media player like any other ----

XML = """<node>
<interface name="org.mpris.MediaPlayer2">
 <method name="Raise"/><method name="Quit"/>
 <property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
 <property name="HasTrackList" type="b" access="read"/><property name="Identity" type="s" access="read"/>
 <property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/>
</interface>
<interface name="org.mpris.MediaPlayer2.Player">
 <method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
 <method name="Seek"><arg name="Offset" type="x" direction="in"/></method>
 <method name="SetPosition"><arg name="TrackId" type="o" direction="in"/><arg name="Position" type="x" direction="in"/></method>
 <method name="OpenUri"><arg name="Uri" type="s" direction="in"/></method>
 <signal name="Seeked"><arg name="Position" type="x"/></signal>
 <property name="PlaybackStatus" type="s" access="read"/><property name="LoopStatus" type="s" access="readwrite"/>
 <property name="Rate" type="d" access="readwrite"/><property name="Shuffle" type="b" access="readwrite"/>
 <property name="Metadata" type="a{sv}" access="read"/><property name="Volume" type="d" access="readwrite"/>
 <property name="Position" type="x" access="read"/><property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/>
 <property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
 <property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
 <property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/>
</interface></node>"""
PATH = "/org/mpris/MediaPlayer2"
LOOPS = {"off": "None", "all": "Playlist", "one": "Track"}


class Mpris:
    def __init__(self, player):
        self.player, self.last = player, {}
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION)
        for interface in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
            self.bus.register_object(PATH, interface, self.call, self.get, self.set)
        self.shown = False

    def appear(self):
        """Shown among the media players from the first song on, not before."""
        if not self.shown:
            self.shown = True
            Gio.bus_own_name_on_connection(self.bus, "org.mpris.MediaPlayer2.eidos_player", Gio.BusNameOwnerFlags.NONE, None, None)

    def values(self):
        p, V = self.player, GLib.Variant
        now, some = p.state(), bool(p.tracks)
        track = p.find(p.current)
        data = {"mpris:trackid": V("o", f"/org/eidos/track/{p.current}" if track else "/org/mpris/MediaPlayer2/TrackList/NoTrack")}
        if track:
            data["xesam:title"] = V("s", now["title"])
            data["xesam:url"] = V("s", track["path"] if is_url(track["path"]) else "file://" + quote(os.fsencode(track["path"])))
            if p.length: data["mpris:length"] = V("x", int(p.length * 1e6))
            if now["artist"]: data["xesam:artist"] = V("as", [now["artist"]])
            if now["album"]: data["xesam:album"] = V("s", now["album"])
            if p.art: data["mpris:artUrl"] = V("s", "file://" + quote(os.fsencode(p.art)))
        return {"PlaybackStatus": V("s", p.status.capitalize()), "LoopStatus": V("s", LOOPS[p.repeat]), "Shuffle": V("b", p.shuffle),
                "Metadata": V("a{sv}", data), "Volume": V("d", p.volume / 100), "Rate": V("d", 1.0), "MinimumRate": V("d", 1.0), "MaximumRate": V("d", 1.0),
                "CanGoNext": V("b", some), "CanGoPrevious": V("b", some), "CanPlay": V("b", some), "CanPause": V("b", some),
                "CanSeek": V("b", p.length > 0), "CanControl": V("b", True)}

    def get(self, _bus, _sender, _path, _interface, name):
        V = GLib.Variant
        fixed = {"CanQuit": V("b", True), "CanRaise": V("b", True), "HasTrackList": V("b", False), "Identity": V("s", "Eidos player"),
                 "SupportedUriSchemes": V("as", ["file", "http", "https"]), "SupportedMimeTypes": V("as", ["audio/mpeg", "audio/flac", "audio/ogg", "audio/mp4", "audio/x-wav"]),
                 "Position": V("x", int(self.player.position * 1e6))}
        return fixed[name] if name in fixed else self.values().get(name)      # a 0 or False counts as nothing to "or"

    def set(self, _bus, _sender, _path, _interface, name, value):
        if name == "Volume": self.player.set_volume(value.unpack() * 100)
        elif name == "Shuffle": self.player.set_shuffle(value.unpack())
        elif name == "LoopStatus": self.player.set_repeat({v: k for k, v in LOOPS.items()}.get(value.unpack(), ""))
        return True

    def call(self, _bus, _sender, _path, _interface, method, arguments, reply):
        p, args = self.player, arguments.unpack()
        if method == "Next": p.step(True)
        elif method == "Previous": p.step(False)
        elif method == "Pause": p.pause()
        elif method == "PlayPause": p.toggle()
        elif method == "Stop": p.stop()
        elif method == "Play":
            if p.status != "playing": p.toggle()
        elif method == "Seek": p.seek(p.position + args[0] / 1e6)
        elif method == "SetPosition":
            if args[0] == f"/org/eidos/track/{p.current}": p.seek(args[1] / 1e6)
        elif method == "OpenUri": p.add([args[0]], play=True)
        elif method == "Raise": p.tell({"type": "raise"})
        elif method == "Quit": GLib.idle_add(quit_now)
        reply.return_value(None)

    def signal(self, interface, name, value):
        try:
            self.bus.emit_signal(None, PATH, interface, name, value)
        except GLib.Error:
            pass

    def changed(self):
        now = self.values()
        news = {k: v for k, v in now.items() if k not in self.last or not v.equal(self.last[k])}
        self.last = now
        if news:
            self.signal("org.freedesktop.DBus.Properties", "PropertiesChanged", GLib.Variant("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", news, [])))

    def seeked(self):
        self.signal("org.mpris.MediaPlayer2.Player", "Seeked", GLib.Variant("(x)", (int(self.player.position * 1e6),)))


loop = GLib.MainLoop()


def quit_now(*_):
    loop.quit()
    return False


def main():
    # One at a time: a second one would fight over the list.
    probe_socket = socket.socket(socket.AF_UNIX)
    try:
        probe_socket.connect(str(SOCKET))
        return 0
    except OSError:
        SOCKET.unlink(missing_ok=True)
    finally:
        probe_socket.close()
    server = socket.socket(socket.AF_UNIX)
    server.bind(str(SOCKET))
    os.chmod(SOCKET, 0o600)
    server.listen(4)
    player = Player()
    try:
        player.mpris = Mpris(player)
    except GLib.Error as problem:
        print("no media controls:", problem.message, file=sys.stderr)

    def visitor(_fd, _condition):
        sock, _ = server.accept()
        client = Client(player, sock)
        player.clients.append(client)
        player.tell(player.list_message(), client)
        player.tell(player.state(), client)
        player.tell({"type": "lists", "names": player.saved(), "folder": str(music_folder())}, client)
        return True
    GLib.io_add_watch(server.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_IN, visitor)
    for sign in (signal.SIGTERM, signal.SIGINT):
        signal.signal(sign, quit_now)
    # Songs whose facts never came in, from a run that was cut short.
    player.learn([t for t in player.tracks if not t["length"] and not t["missing"]])
    loop.run()
    player.save()
    SOCKET.unlink(missing_ok=True)
    if player.mpv:
        player.mpv.close()
    for cover in RUNTIME.glob(f"eidos-player-cover-*-{os.getpid()}-*.jpg"):
        cover.unlink(missing_ok=True)
    player.pool.shutdown(wait=False, cancel_futures=True)
    player.finder.shutdown(wait=False, cancel_futures=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
