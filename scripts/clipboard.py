#!/usr/bin/env python3
"""Eidos's clipboard history. Entries vanish after 24 hours unless pinned.

store                 save what is on the clipboard now (run by wl-paste --watch)
copy|pin|delete <id>  put an entry back on the clipboard, (un)pin it, remove it
clear                 remove everything that isn't pinned

Limits: 200 unpinned entries, 50 pinned, 300 MB in all. Oversized copies are refused
before they are read into memory in full.
prune                 drop expired entries
adopt                 move the history kept in the other place (disk or memory) into this one

With --memory first, unpinned history is kept in the runtime folder, which is in
memory and emptied at logout. Pinned entries are always kept on disk.
"""
import contextlib, fcntl, hashlib, json, os, pathlib, shutil, subprocess, sys, threading, time

LIFETIME = 24 * 60 * 60
LIMIT = 200                      # unpinned entries
MAX_TEXT, MAX_IMAGE = 1_000_000, 20_000_000
MAX_URIS = 1_000_000             # a list of copied files
MAX_PINNED = 50                  # pinned entries
MAX_TOTAL = 300_000_000          # bytes kept in all, pinned included
os.umask(0o077)                  # the history is private
DISK = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share") / "eidos/clipboard"
MEMORY = pathlib.Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "eidos/clipboard"
IN_MEMORY = sys.argv[1:2] == ["--memory"]
if IN_MEMORY:
    del sys.argv[1]
HOME, OTHER = (MEMORY, DISK) if IN_MEMORY else (DISK, MEMORY)
PINNED = DISK / "pinned"              # pinned entries, on disk in either mode

class TooBig(Exception):
    """The clipboard holds more than a limit allows."""

def paste(kind, limit):
    """The clipboard's data of this type. Reads at most limit + 1 bytes, then stops the reader."""
    process = subprocess.Popen(["wl-paste", "--no-newline", "--type", kind], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, start_new_session=True)
    def stop():
        try:
            os.killpg(process.pid, 9)    # the whole group: wl-paste starts a helper that keeps the pipe open
        except OSError:
            pass
    timer = threading.Timer(10, stop)    # a stuck wl-paste is stopped after 10 seconds
    timer.start()
    try:
        data = process.stdout.read(limit + 1)
        if len(data) > limit:
            raise TooBig(kind)
        return data if process.wait() == 0 else b""
    finally:
        timer.cancel()
        if process.poll() is None:
            stop()
            process.wait()
        process.stdout.close()

def current():
    """(kind, mime type, data) of the clipboard, or None if it shouldn't be kept."""
    if os.environ.get("CLIPBOARD_STATE") in ("sensitive", "clear", "nil"):
        return None
    types = subprocess.run(["wl-paste", "--list-types"], capture_output=True, text=True, timeout=10).stdout.split()
    if "x-kde-passwordManagerHint" in types:
        return None
    if "text/uri-list" in types:
        data = paste("text/uri-list", MAX_URIS)
        if data.startswith(b"file:"):
            return "files", "text/uri-list", data
    text_type = next((t for t in ("text/plain;charset=utf-8", "UTF8_STRING", "text/plain") if t in types), None)
    text = paste(text_type, MAX_TEXT) if text_type else b""
    image_type = next((t for t in ("image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp") if t in types), None)
    # A copied picture often carries its address as text; keep the picture.
    only_address = text.startswith((b"http://", b"https://")) and len(text.split()) == 1
    if image_type and (not text.strip() or only_address):
        data = paste(image_type, MAX_IMAGE)
        return ("image", image_type, data) if 0 < len(data) <= MAX_IMAGE else None
    if text.strip() and len(text) <= MAX_TEXT:
        return "text", "text/plain;charset=utf-8", text
    return None

def read_index(folder):
    try:
        return json.loads((folder / "index.json").read_text())
    except (OSError, ValueError):
        return []

def write_index(folder, entries):
    temporary = folder / "index.tmp"
    temporary.write_text(json.dumps(entries))
    temporary.replace(folder / "index.json")

def place(group, folder):
    """Moves each entry's data into folder and points the entry there. Entries without data are dropped."""
    kept = []
    for entry in group:
        target = folder / f"{entry['id']}.data"
        source = pathlib.Path(entry["file"])
        if source != target and source.exists():
            shutil.move(str(source), target)
        if target.exists():
            entry["file"] = str(target)
            kept.append(entry)
    return kept

@contextlib.contextmanager
def history():
    """The list of entries, locked; saved and cleaned up on the way out.
    Pinned entries always live in PINNED, on disk, so they survive logout."""
    HOME.mkdir(parents=True, exist_ok=True)
    PINNED.mkdir(parents=True, exist_ok=True)
    with open(HOME / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        merged = {e["id"]: e for e in read_index(HOME)}
        merged.update({e["id"]: e for e in read_index(PINNED)})
        entries = list(merged.values())
        yield entries
        now, kept, unpinned = time.time(), [], 0
        for entry in sorted(entries, key=lambda e: -e["time"]):
            if not entry["pinned"]:
                unpinned += 1
                if now - entry["time"] > LIFETIME or unpinned > LIMIT:
                    continue
            kept.append(entry)
        # Over the byte limit, the oldest unpinned entries go first; pinned ones stay.
        total = sum(e.get("size", 0) for e in kept)
        for entry in sorted((e for e in kept if not e["pinned"]), key=lambda e: e["time"]):
            if total <= MAX_TOTAL:
                break
            kept.remove(entry)
            total -= entry.get("size", 0)
        pinned = place([e for e in kept if e["pinned"]], PINNED)
        loose = place([e for e in kept if not e["pinned"]], HOME)
        for folder, group in ((HOME, loose), (PINNED, pinned)):
            names = {e["id"] for e in group}
            for file in folder.glob("*.data"):
                if file.stem not in names:
                    file.unlink()
        write_index(HOME, loose)
        write_index(PINNED, pinned)

def adopt(entries):
    """Moves the unpinned history kept in the other place into this one, then empties that place.
    Pinned entries are already on disk and stay where they are."""
    if not OTHER.is_dir():
        return
    with open(OTHER / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        theirs = read_index(OTHER)
        ours = {e["id"]: e for e in entries}
        for entry in theirs:
            source = OTHER / f"{entry['id']}.data"
            if not source.exists():
                continue
            if entry["id"] in ours:
                mine = ours[entry["id"]]
                mine["pinned"] = mine["pinned"] or entry["pinned"]
                mine["time"] = max(mine["time"], entry["time"])
                continue
            shutil.copyfile(source, HOME / source.name)
            entry["file"] = str(HOME / source.name)
            entries.append(entry)
    for file in OTHER.glob("*.data"):
        file.unlink()
    (OTHER / "index.json").unlink(missing_ok=True)

def main(command, key=None):
    if command == "adopt":
        with history() as entries:
            adopt(entries)
        return
    if command == "store":
        try:
            found = current()
        except TooBig:
            return          # too big to keep: nothing is stored
        if not found:
            return
        kind, mime, data = found
        key = hashlib.sha256(mime.encode() + data).hexdigest()[:24]
        with history() as entries:
            old = next((e for e in entries if e["id"] == key), None)
            if old:
                old["time"] = time.time()
                return
            (HOME / f"{key}.data").write_bytes(data)
            preview = "" if kind == "image" else data.decode("utf-8", "replace").strip()[:300]
            entries.append({"id": key, "kind": kind, "mime": mime, "time": time.time(), "pinned": False,
                            "text": preview, "size": len(data), "file": str(HOME / f"{key}.data")})
        return
    with history() as entries:
        entry = next((e for e in entries if e["id"] == key), None)
        if command == "copy" and entry:
            with open(entry["file"], "rb") as data:
                # wl-copy stays behind to serve the clipboard; don't hand it the lock.
                subprocess.Popen(["wl-copy", "--type", entry["mime"]], stdin=data, close_fds=True,
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        elif command == "pin" and entry:
            if not entry["pinned"]:
                pinned = [e for e in entries if e["pinned"]]
                if len(pinned) >= MAX_PINNED or sum(e.get("size", 0) for e in pinned) + entry.get("size", 0) > MAX_TOTAL:
                    print("Pinned history is full.", file=sys.stderr)
                    return
            entry["pinned"] = not entry["pinned"]
            entry["time"] = time.time()      # an unpinned entry gets a fresh day
        elif command == "delete" and entry:
            entries.remove(entry)
        elif command == "clear":
            entries[:] = [e for e in entries if e["pinned"]]

if __name__ == "__main__":
    main(*sys.argv[1:3])
    if sys.argv[1:2] == ["store"]:
        print("stored", flush=True)   # tells Eidos to read the history again
