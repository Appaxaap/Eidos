#!/usr/bin/env python3
"""The running apps, for the Running apps panel. Runs only while it is open.

Prints one line of JSON every two seconds:
  {"apps": [{key, ids, windows, cpu, memory, count}], "services": {count, cpu, memory}}
cpu is a share of the whole processor (0..1), memory is bytes no other program
shares. Reads one JSON command a line:
  {"windows": [{id, appId, pid}]}   what KWin has open
  {"close": key}                    close an app for good: its windows have been
                                    asked to close; what is left is told to stop,
                                    and what then still runs is forced to
  {"kill": key}                     force an app to stop at once
  {"look": true}                    look again now
Closing goes on in a process of its own, so it is finished even when the panel
has gone away meanwhile.
The desktop itself, Eidos and system services are never listed as apps, and
only listed apps can be stopped, whatever is asked for.
"""
import json, os, re, select, signal, sys, time

UID, TICK, PAGE, CPUS = os.getuid(), os.sysconf("SC_CLK_TCK"), os.sysconf("SC_PAGE_SIZE"), os.cpu_count() or 1
EVERY = 2.0
ASKED, TOLD = 1.5, 1.5   # seconds for closing windows, then for stopping by itself
# Never an app, wherever they were started from.
DESKTOP = {"plasmashell", "kwin_wayland", "kwin_wayland_wr", "kwin_x11", "Xwayland", "systemd", "(sd-pam)", "qs", "quickshell",
           "ksmserver", "kded6", "kglobalacceld", "dbus-broker", "dbus-broker-lau", "dbus-daemon", "pipewire", "pipewire-pulse",
           "wireplumber", "startplasma-way", "polkit-kde-auth", "krunner", "ksecretd", "kwalletd6", "sddm-helper", "login"}
SYSTEM_PLACES = ("/session.slice/", "/background.slice/", "/init.scope", "/eidos.service", "/session-")
SHELLS = {"bash", "sh", "zsh", "fish", "python3", "python", "cat", "env"}


def processes():
    found = {}
    for name in os.listdir("/proc"):
        if not name.isdigit():
            continue
        try:
            base = "/proc/" + name
            if os.stat(base).st_uid != UID:
                continue
            with open(base + "/stat") as f:
                text = f.read()
            comm = text[text.index("(") + 1:text.rindex(")")]
            rest = text[text.rindex(")") + 2:].split()
            if rest[0] == "Z":
                continue
            with open(base + "/statm") as f:
                sizes = f.read().split()
            with open(base + "/cgroup") as f:
                place = f.read().strip().split("::")[-1]
        except (OSError, ValueError, IndexError):
            continue   # it ended while being read
        found[int(name)] = {"comm": comm, "parent": int(rest[1]), "time": int(rest[11]) + int(rest[12]),
                            "start": int(rest[19]), "terminal": rest[4] != "0", "memory": max(0, int(sizes[1]) - int(sizes[2])) * PAGE, "place": place}
    return found


def unit_of(place):
    """The systemd unit a process runs in: the last part that is one app's own."""
    parts = [p for p in place.split("/") if p]
    for part in parts:
        if re.match(r"(app|run|dbus)-.*\.(scope|service)$", part):
            return part
    return parts[-1] if parts else ""


def unit_id(unit):
    """app-org.kde.gwenview@1f.service and app-Handy@autostart.service: the app's id."""
    if not unit.startswith("app-"):
        return ""
    name = re.sub(r"\.(scope|service)$", "", unit[4:]).split("@")[0]
    name = re.sub(r"-[0-9]+$", "", name)
    return re.sub(r"\\x([0-9a-f]{2})", lambda m: chr(int(m.group(1), 16)), name)


def program(pid):
    """What was started: steam for `bash /…/steam.sh`."""
    try:
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            words = [w for w in f.read().decode(errors="replace").split("\0") if w]
    except OSError:
        return ""
    names = [re.sub(r"\.(sh|py)$", "", os.path.basename(w)) for w in words[:2] if not w.startswith("-")]
    return next((n for n in names if n not in SHELLS), "")


class Tasks:
    def __init__(self):
        self.windows, self.groups, self.known, self.before, self.at = [], {}, {}, {}, 0.0

    def is_desktop(self, process):
        return process["comm"] in DESKTOP or any(p in process["place"] + "/" for p in SYSTEM_PLACES)

    def look(self):
        now, all_ = time.monotonic(), processes()
        free = {pid: p for pid, p in all_.items() if not self.is_desktop(p)}
        # An app is a process with a window; two apps sharing one process are one.
        owner, windows = {}, {}
        for w in self.windows:
            if w["pid"] in free:
                owner.setdefault(w["pid"], w["appId"] or free[w["pid"]]["comm"])
                windows.setdefault(owner[w["pid"]], []).append(w["id"])
        # A unit belongs to the first of its programs that opened a window.
        units = {}
        for pid in sorted(owner, key=lambda p: free[p]["start"]):
            units.setdefault(unit_of(free[pid]["place"]), owner[pid])
        known, groups = {}, {}
        for pid, p in free.items():
            key, step = None, pid
            while step in free:                       # its nearest parent with a window
                if step in owner:
                    key = owner[step]
                    break
                step = free[step]["parent"]
            unit = unit_of(p["place"])
            own = unit.startswith(("app-", "run-")) or "/app-" in p["place"]
            # What runs in a terminal is never part of an app started from there.
            if key is None and own and not p["terminal"]:
                key = units.get(unit) or self.known.get((pid, p["start"])) or "unit:" + unit
            if key is None:
                key = ""
            else:
                known[(pid, p["start"])] = key
            groups.setdefault(key, []).append(pid)
        self.known = known
        spent = max(0.001, now - self.at) * TICK * CPUS

        def total(pids):
            used = 0
            for pid in pids:
                last = self.before.get((pid, all_[pid]["start"]))
                if last is not None:
                    used += all_[pid]["time"] - last
            return {"cpu": round(min(1, used / spent), 4), "memory": sum(all_[p]["memory"] for p in pids), "count": len(pids)}
        apps = []
        self.groups = {}
        for key, pids in groups.items():
            if not key:
                continue
            self.groups[key] = [(pid, free[pid]["start"]) for pid in pids]
            first = min(pids, key=lambda p: free[p]["start"])
            ids = [key] if not key.startswith("unit:") else [unit_id(key[5:]), program(first)]
            apps.append({"key": key, "ids": [i for i in ids if i], "windows": windows.get(key, []), **total(pids)})
        services = total([pid for pid in all_ if pid not in free] + groups.get("", []))
        self.before = {(pid, p["start"]): p["time"] for pid, p in all_.items()}
        self.at = now
        print(json.dumps({"apps": apps, "services": services}), flush=True)

    def finish(self, key, patient):
        """Ends every process of an app, from a process of its own."""
        members = self.groups.get(key, [])
        if not members or os.fork():
            return
        try:
            os.setsid()
            quiet = os.open(os.devnull, os.O_RDWR)
            for at in (0, 1, 2):
                os.dup2(quiet, at)
            windowed = any(w["pid"] in {pid for pid, _ in members} for w in self.windows)
            if patient:
                if windowed:
                    rest(members, ASKED)
                send(members, signal.SIGTERM)
                rest(members, TOLD)
            for _ in range(10):   # until none is left, also none it started meanwhile
                members = offspring(members)
                if not members:
                    break
                send(members, signal.SIGKILL)
                time.sleep(0.2)
        finally:
            os._exit(0)

    def obey(self, line):
        try:
            ask = json.loads(line)
        except ValueError:
            return
        if "windows" in ask:
            self.windows = [{"id": str(w["id"]), "appId": str(w.get("appId", "")), "pid": int(w.get("pid", 0))} for w in ask["windows"]]
        elif "close" in ask:
            self.finish(ask["close"], True)
        elif "kill" in ask:
            self.finish(ask["kill"], False)


def alive(members):
    """Those of (pid, start) that still run: a number used again does not count."""
    now = processes()
    return [(pid, start) for pid, start in members if pid in now and now[pid]["start"] == start]


def offspring(members):
    """Those that still run, and everything they started."""
    now = processes()
    found = {pid for pid, start in members if pid in now and now[pid]["start"] == start}
    more = True
    while more:
        new = {pid for pid, p in now.items() if p["parent"] in found and pid not in found and p["comm"] not in DESKTOP}
        found |= new
        more = bool(new)
    return [(pid, now[pid]["start"]) for pid in found]


def rest(members, seconds):
    """Waits until they are gone, at most this long."""
    until = time.monotonic() + seconds
    while time.monotonic() < until and alive(members):
        time.sleep(0.1)


def send(members, sign):
    for pid, start in members:
        try:
            handle = os.pidfd_open(pid)   # holds this very process, should its number be used again
        except OSError:
            continue
        try:
            if processes_start(pid) == start:
                signal.pidfd_send_signal(handle, sign)
        except OSError:
            pass
        finally:
            os.close(handle)


def processes_start(pid):
    with open(f"/proc/{pid}/stat") as f:
        text = f.read()
    return int(text[text.rindex(")") + 2:].split()[19])


def main():
    signal.signal(signal.SIGCHLD, signal.SIG_IGN)   # closers that are done leave nothing behind
    tasks, rest, due = Tasks(), b"", 0.0
    quick = 2   # the processor figures need two looks, so the second comes soon
    while True:
        wait = max(0, due - time.monotonic())
        if select.select([0], [], [], wait)[0]:
            data = os.read(0, 65536)
            if not data:
                return   # the panel closed
            rest += data
            *lines, rest = rest.split(b"\n")
            for line in lines:
                tasks.obey(line)
            due = min(due, time.monotonic() + 0.25)
            continue
        if time.monotonic() >= due:
            tasks.look()
            quick = max(0, quick - 1)
            due = time.monotonic() + (0.7 if quick else EVERY)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        sys.exit(0)
