#!/usr/bin/env python3
"""Eidos's clipboard history. Entries vanish after 24 hours unless pinned.

store                 save what is on the clipboard now (run by wl-paste --watch)
copy|pin|delete <id>  put an entry back on the clipboard, (un)pin it, remove it
clear                 remove everything that isn't pinned
prune                 drop expired entries
"""
import contextlib, fcntl, hashlib, json, os, pathlib, subprocess, sys, time

LIFETIME = 24 * 60 * 60
LIMIT = 200                      # unpinned entries
MAX_TEXT, MAX_IMAGE = 1_000_000, 20_000_000
os.umask(0o077)                  # the history is private
HOME = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share") / "eidos/clipboard"
INDEX = HOME / "index.json"

def paste(kind):
    result = subprocess.run(["wl-paste", "--no-newline", "--type", kind], capture_output=True, timeout=10)
    return result.stdout if result.returncode == 0 else b""

def current():
    """(kind, mime type, data) of the clipboard, or None if it shouldn't be kept."""
    if os.environ.get("CLIPBOARD_STATE") in ("sensitive", "clear", "nil"):
        return None
    types = subprocess.run(["wl-paste", "--list-types"], capture_output=True, text=True, timeout=10).stdout.split()
    if "x-kde-passwordManagerHint" in types:
        return None
    if "text/uri-list" in types:
        data = paste("text/uri-list")
        if data.startswith(b"file:"):
            return "files", "text/uri-list", data
    text_type = next((t for t in ("text/plain;charset=utf-8", "UTF8_STRING", "text/plain") if t in types), None)
    text = paste(text_type) if text_type else b""
    image_type = next((t for t in ("image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp") if t in types), None)
    # A copied picture often carries its address as text; keep the picture.
    only_address = text.startswith((b"http://", b"https://")) and len(text.split()) == 1
    if image_type and (not text.strip() or only_address):
        data = paste(image_type)
        return ("image", image_type, data) if 0 < len(data) <= MAX_IMAGE else None
    if text.strip() and len(text) <= MAX_TEXT:
        return "text", "text/plain;charset=utf-8", text
    return None

@contextlib.contextmanager
def history():
    """The list of entries, locked; saved and cleaned up on the way out."""
    HOME.mkdir(parents=True, exist_ok=True)
    with open(HOME / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            entries = json.loads(INDEX.read_text())
        except (OSError, ValueError):
            entries = []
        before = json.dumps(entries)
        yield entries
        now, kept, unpinned = time.time(), [], 0
        for entry in sorted(entries, key=lambda e: -e["time"]):
            if not entry["pinned"]:
                unpinned += 1
                if now - entry["time"] > LIFETIME or unpinned > LIMIT:
                    continue
            kept.append(entry)
        names = {e["id"] for e in kept}
        for file in HOME.glob("*.data"):
            if file.stem not in names:
                file.unlink()
        if json.dumps(kept) != before or not INDEX.exists():
            temporary = HOME / "index.tmp"
            temporary.write_text(json.dumps(kept))
            temporary.replace(INDEX)

def main(command, key=None):
    if command == "store":
        found = current()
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
