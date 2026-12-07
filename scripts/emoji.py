#!/usr/bin/env python3
"""Prints KDE's emoji list as JSON: [emoji, name, group, search words, skin tones]."""
import json, struct, zlib

raw = zlib.decompress(open("/usr/share/plasma/emoji/en.dict", "rb").read()[4:])
at = 0

def number():
    global at
    at += 4
    return struct.unpack_from("<I", raw, at - 4)[0]

def text():
    global at
    size = number()
    at += size
    return raw[at - size:at].decode()

TONES = [chr(c) for c in range(0x1F3FB, 0x1F400)]
plain = lambda e: "".join(c for c in e if c not in TONES and c != "️")
emoji, variants = [], []
for _ in range(number()):
    content, name, group = text(), text(), number()
    words = " ".join(text() for _ in range(number()))
    used = {c for c in content if c in TONES}
    if used and content not in TONES:
        variants.append((content, used))
    else:
        emoji.append([content, name, group, words, []])
by_base = {plain(e[0]): e for e in emoji}
for content, used in variants:                    # one tone per emoji, lightest first
    base = by_base.get(plain(content))
    if base and len(used) == 1:
        base[4].append(content)
for entry in emoji:
    entry[4].sort(key=lambda e: min(TONES.index(c) for c in e if c in TONES))
print(json.dumps(emoji, ensure_ascii=False))
