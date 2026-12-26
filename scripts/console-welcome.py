#!/usr/bin/env python3
"""The console's welcome screen: EIDOS, the distribution's own logo and what
this computer is. fastfetch knows both; without it the most important lines
come from /proc and there is no logo. Laid out for the size of the terminal."""
import json, os, platform, re, shutil, subprocess, time

# The heading's letters.
LETTERS = [
    "#######   ##   ######     ######    #######",
    "##        ##   ##   ##   ##    ##   ##     ",
    "#####     ##   ##   ##   ##    ##   #######",
    "##        ##   ##   ##   ##    ##        ##",
    "#######   ##   ######     ######    #######",
]
# The sixteen colours by value, so that a logo has its distribution's colours
# whatever colours the terminal uses. White and black stay the terminal's.
PLAIN = ["35;38;41", "237;21;21", "17;209;22", "246;116;0", "29;153;243", "155;89;182", "26;188;156", "252;252;252"]
BRIGHT = ["127;140;141", "192;57;43", "28;220;154", "253;188;75", "61;174;233", "142;68;173", "22;160;133", "255;255;255"]
MOTTO = "Your desktop given form"
CODES = re.compile(r"\x1b\[[0-9;?]*[a-zA-Z]")
CODE = re.compile(r"\x1b\[([0-9;]*)m")
OFF, WHITE = "\033[0m", "\033[1;97m"
WANTED = "Title:OS:Host:Kernel:Uptime:Packages:Shell:DE:WM:Display:CPU:GPU:Memory:Swap:Disk:Battery"


def width(text):
    return len(CODES.sub("", text))


def fastfetch(*words):
    # Not with the user's own settings: those can leave the logo out.
    done = subprocess.run(["fastfetch", "-c", "none", *words], capture_output=True, text=True, timeout=4,
                          stdin=subprocess.DEVNULL)
    return done.stdout if done.returncode == 0 else ""


def logo(small):
    try:
        lines = fastfetch("-s", "Break", "--pipe", "false", *(["--logo-type", "small"] if small else [])).splitlines()
    except (OSError, subprocess.SubprocessError):
        return []
    lines = [real(line.rstrip()) for line in lines]
    while lines and not CODES.sub("", lines[0]).strip():
        lines.pop(0)
    while lines and not CODES.sub("", lines[-1]).strip():
        lines.pop()
    return lines


def real(line):
    """The line with its colours by value."""
    bold = False

    def one(found):
        nonlocal bold
        words, out = (found[1] or "0").split(";"), []
        while words:
            word = words.pop(0)
            if word in ("38", "48"):                  # a colour of its own already
                n = 4 if words[:1] == ["2"] else 2
                out += [word, *words[:n]]
                del words[:n]
                continue
            n = int(word or 0)
            if n in (0, 1, 22):
                bold = n == 1
            if n in range(31, 37) or n in range(91, 97) or n == 90 or (n == 30 and bold):
                out += ["38", "2", (BRIGHT if bold or n >= 90 else PLAIN)[n % 10]]
            else:
                out.append(word)
        return f"\033[{';'.join(out)}m"
    return re.sub(r"\x1b\[([0-9;]*)m", one, line)


def tints(lines):
    """The logo's two main colours, the most used first."""
    count, now = {}, ""
    for line in lines:
        for part in re.split(r"(\x1b\[[0-9;]*m)", line):
            found = re.fullmatch(r"\x1b\[([0-9;]*)m", part)
            if not found:
                count[now] = count.get(now, 0) + len(part.replace(" ", ""))
            elif "8;2;" in found[1] or "8;5;" in found[1]:
                now = found[1][found[1].index("38;"):] if "38;" in found[1] else now
            elif found[1] != "1":
                now = ""
    grey = "38;2;" + BRIGHT[0]
    found = [code for code in sorted(count, key=count.get, reverse=True) if code not in ("", grey)]
    return (found + found)[:2]


def own():
    """The colour the distribution gives itself, "" when it names none."""
    code = re.sub(r"^(0?[01];)+", "", system().get("ANSI_COLOR", ""))
    code = CODES.sub("", code)
    if not re.fullmatch(r"[0-9;]+", code) or code in ("0", "1", "30", "37", "97"):
        return ""
    return CODE.match(real(f"\033[1m\033[{code}m")[4:])[1]


def system():
    found = {}
    for path in ("/etc/os-release", "/usr/lib/os-release"):
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                for line in f:
                    key, _, value = line.strip().partition("=")
                    found[key] = value.strip("\"'")
            break
        except OSError:
            pass
    return found


def size(number):
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if number < 1024 or unit == "TiB":
            return f"{number:.0f} {unit}" if number >= 100 or unit == "B" else f"{number:.1f} {unit}"
        number /= 1024


def share(used, total):
    of, unit = size(total).split()
    now, small = size(used).split()
    part = used * 100 / total if total else 0
    colour = "\033[38;2;" + (PLAIN[2] if part < 60 else PLAIN[3] if part < 85 else PLAIN[1]) + "m"
    if small != unit:
        now += " " + small
    return f"{now} / {of} {unit} ({colour}{part:.0f}%{OFF})"


def span(seconds):
    minutes = int(seconds) // 60
    parts = [(minutes // 1440, "day"), (minutes // 60 % 24, "hour"), (minutes % 60, "min")]
    return ", ".join(f"{n} {word}{'s' if n != 1 and word != 'min' else ''}" for n, word in parts if n) or "just started"


def tidy(name):
    name = re.sub(r"\((R|TM|tm|C)\)|\bCorporation\b|\bProcessor\b|\b\d+(th|nd|rd|st) Gen\b|\b\d+-Core\b|\bCPU\b|@.*", "", name)
    return " ".join(name.split())


def described(kind, r):
    """What one of fastfetch's findings says: [(name, words)]."""
    if kind == "OS":
        return [("OS", f"{r.get('prettyName') or r['name']} {platform.machine()}")]
    if kind == "Host":
        return [("Host", r["name"])]
    if kind == "Kernel":
        return [("Kernel", f"{r['name']} {r['release']}")]
    if kind == "Uptime":
        return [("Uptime", span(r["uptime"] / 1000))]
    if kind == "Packages":
        found = {}
        for key, n in r.items():
            if key != "all" and isinstance(n, int) and n:
                name = re.sub(r"(System|User|Default)$", "", key)
                found[name] = found.get(name, 0) + n
        return [("Packages", ", ".join(f"{n} {name}" for name, n in sorted(found.items(), key=lambda x: -x[1])))]
    if kind == "DE":
        return [("Desktop", f"{r['prettyName']} {r.get('version') or ''}")]
    if kind == "WM":
        return [("Windows", f"{r['prettyName']} ({r['protocolName']})")]
    if kind == "Display":
        out = []
        for d in r:
            o = d["output"]
            wide = d.get("physical") or {}
            inches = round((wide.get("width", 0) ** 2 + wide.get("height", 0) ** 2) ** 0.5 / 25.4)
            inches = inches if 5 < inches < 150 else 0      # some screens make it up
            out.append(("Display", f"{o['width']}x{o['height']}" + (f' {inches}"' if inches else "")
                        + (f" {o['refreshRate']:.0f} Hz" if o.get("refreshRate") else "")))
        return out
    if kind == "CPU":
        cores = r.get("cores") or {}
        return [("CPU", tidy(r["cpu"]) + (f" ({cores['logical']})" if cores.get("logical") else ""))]
    if kind == "GPU":
        return [("GPU", tidy(g["name"] if g["name"].startswith(g.get("vendor") or "?") else f"{g.get('vendor') or ''} {g['name']}")) for g in r]
    if kind == "Memory":
        return [("Memory", share(r["used"], r["total"]))]
    if kind == "Swap":
        total = sum(s["total"] for s in r)
        return [("Swap", share(sum(s["used"] for s in r), total))] if total else []
    if kind == "Disk":
        out = []
        for d in r:
            b = d["bytes"]
            if b.get("total") and set(d.get("volumeType") or ["Regular"]) & {"Regular", "External"}:
                out.append(("Disk" if d["mountpoint"] == "/" else os.path.basename(d["mountpoint"]), share(b["total"] - b["free"], b["total"])))
        return out[:4]
    if kind == "Battery":
        return [("Battery", f"{b['capacity']:.0f}%") for b in r if b.get("capacity") is not None]
    return []


def facts():
    """(user@host, [(name, words)])"""
    who = f"{os.environ.get('USER') or os.environ.get('LOGNAME') or 'you'}@{platform.node()}"
    shell = ("Shell", os.path.basename(os.environ.get("SHELL") or "sh"))
    try:
        known = json.loads(fastfetch("--format", "json", "-s", WANTED))
    except (OSError, ValueError, subprocess.SubprocessError):
        known = []
    lines = []
    for one in known:
        if one.get("type") == "Shell":      # fastfetch sees this script, not the shell that comes after it
            lines.append(shell)
        elif one.get("result"):
            try:
                lines += [(name, " ".join(words.split())) for name, words in described(one["type"], one["result"]) if words.strip()]
            except (KeyError, TypeError, ValueError, AttributeError):
                pass
    return who, lines if len(lines) > 3 else plain(shell)


def plain(shell):
    """The same without fastfetch, as far as that goes."""
    lines = [("OS", f"{system().get('PRETTY_NAME', 'Linux')} {platform.machine()}"), ("Kernel", f"{platform.system()} {platform.release()}")]
    try:
        with open("/proc/uptime") as f:
            lines.append(("Uptime", span(float(f.read().split()[0]))))
        lines.append(shell)
        with open("/proc/cpuinfo") as f:
            names = re.findall(r"model name\s*: (.*)", f.read())
        if names:
            lines.append(("CPU", f"{tidy(names[0])} ({len(names)})"))
        with open("/proc/meminfo") as f:
            m = {k: int(v) * 1024 for k, v in re.findall(r"(\w+):\s+(\d+) kB", f.read())}
        lines.append(("Memory", share(m["MemTotal"] - m["MemAvailable"], m["MemTotal"])))
        disk = shutil.disk_usage("/")
        lines.append(("Disk", share(disk.used, disk.total)))
    except (OSError, KeyError, ValueError):
        pass
    return lines


def cut(text, room):
    """No wider than this, colours left whole."""
    if width(text) <= room:
        return text
    out, left = "", room - 1
    for part in re.split(r"(\x1b\[[0-9;]*m)", text):
        if part.startswith("\x1b"):
            out += part
        else:
            out += part[:left]
            left -= min(left, len(part))
    return out + "…" + OFF


def heading(colour):
    """EIDOS with a thin shadow line."""
    ink = [[dot == "#" for dot in row] for row in LETTERS]
    tall, wide = len(ink), len(ink[0])

    def on(y, x):
        return 0 <= y < tall and 0 <= x < wide and ink[y][x]

    fill, line, out = colour.replace("38;", "48;", 1), colour, []
    for y in range(tall + 1):
        row = ""
        for x in range(wide + 1):
            left, up, corner = on(y, x - 1), on(y - 1, x), on(y - 1, x - 1)
            if on(y, x):
                # A coloured space: letters made of block signs show seams.
                row += f"\033[{fill}m {OFF}"
            elif left:
                row += f"\033[{line}m{'╔' if up else '║' if corner else '╗'}{OFF}"
            elif up:
                row += f"\033[{line}m{'═' if corner else '╚'}{OFF}"
            else:
                row += f"\033[{line}m╝{OFF}" if corner else " "
        out.append(row)
    return out


def main():
    columns, rows = shutil.get_terminal_size((90, 30))
    line = columns - (columns % 2 == 0)       # odd: the divider ends as it begins
    big = logo(False)
    colours = tints(big)
    top = own() or (colours or ["38;2;" + BRIGHT[6]])[0]
    main_, second = colours or [top, top]
    who, lines = facts()
    you, _, computer = who.partition("@")
    beside = [f"\033[1;{main_}m{you}{OFF}@\033[1;{main_}m{computer}{OFF}", "-" * len(who)]
    beside += [f"\033[1;{second}m{name}{OFF}: {words}" for name, words in lines]
    beside += [""] + ["".join(f"\033[48;2;{c}m   " for c in row) + OFF for row in (["35;38;41"] + PLAIN[1:], BRIGHT)]
    words = max(map(width, beside))

    # Four lines are left for the prompt. The big logo when there is room for
    # it, else the distribution's small one.
    room = rows - 4
    picture, gap = [], 4
    for one in (big, None):
        one = logo(True) if one is None else one
        across = max(map(width, one), default=0)
        gap = max(2, min(6, line - across - words))
        if one and across + gap + words <= line and max(len(one), len(beside)) + 8 <= room:
            picture = one
            break
    else:
        # Neither goes in whole: the smaller one, if what is beside it stays readable.
        if one and across + gap + 30 <= line:
            picture = one
    across = max(map(width, picture), default=0)
    beside = [cut(text, line - (across + gap if picture else 0)) for text in beside]
    tall = max(len(picture), len(beside))

    def ruler(text=""):
        if not text:
            return f"\033[{top}m{('-=' * line)[:line]}{OFF}"
        side = max(0, (line - len(text) - 2) // 2)
        left = ("-=" * line)[:side]
        return f"\033[{top}m{left}{OFF} {WHITE}{text}{OFF} \033[{top}m{left[::-1]}{OFF}"

    def middle(texts):
        """Moved to the middle together."""
        pad = " " * max(0, (line - max(map(width, texts), default=0)) // 2)
        return [pad + text for text in texts]

    if len(LETTERS[0]) < line:
        out = [ruler()] + middle(heading(top))
    else:
        out = [ruler("EIDOS")]
    out += [ruler(MOTTO) if line > len(MOTTO) + 4 else MOTTO]
    airy = len(out) + tall + 3 <= room
    above = (tall - len(beside)) // 2         # what is beside the logo stands at its middle
    sits = (tall - len(picture)) // 2
    body = []
    for i in range(tall):
        left = picture[i - sits] if 0 <= i - sits < len(picture) else ""
        right = beside[i - above] if 0 <= i - above < len(beside) else ""
        body.append((left + OFF + " " * (across + gap - width(left)) if picture else "") + right)
    # Padded by the widest line, so the logo and the words stay beside each other.
    out += ([""] if airy else []) + middle(body) + (["", ruler()] if airy else [])
    print("\n".join(out), flush=True)


if __name__ == "__main__":
    main()
