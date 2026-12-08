#!/usr/bin/env python3
"""Writes ui/Icons.js and lockscreen/icons/: the drawing of every icon Eidos uses.

The icons are "Solar" (Bold) by 480 Design, licensed CC BY 4.0
(https://creativecommons.org/licenses/by/4.0/), fetched through Iconify.
Add a line here and run this again when a new icon is needed.
"""
import json, pathlib, urllib.request

# The name Eidos asks for: the Solar drawing it gets (Bold unless it says otherwise).
ICONS = dict(pair.split("=") for pair in """
apps=widget arrow_back=arrow-left arrow_forward=arrow-right arrow_upward=arrow-up bedtime=moon
bluetooth=bluetooth bluetooth_disabled=bluetooth-off brightness_6=sun-2 check=check chevron_left=alt-arrow-left:linear
chevron_right=alt-arrow-right:linear close=close content_paste_search=clipboard-list delete=trash-bin-minimalistic
delete_sweep=trash-bin-2 directions_car=bus do_not_disturb_on=minus-circle download=download-minimalistic
draft=file emoji_symbols=hashtag flag=flag headphones=headphones-round keep=pin keyboard=keyboard
lightbulb=lightbulb link=link lock=lock logout=logout-2 lunch_dining=burger mic=microphone-3
mic_off=microphone-3-off monitoring=chart-2 mood=smile-circle mouse=mouse music_note=music-note
network_wifi_1_bar=wi-fi-low network_wifi_2_bar=wi-fi-low network_wifi_3_bar=wi-fi-high notes=document-text
notifications=bell notifications_off=bell-off pause=pause pets=paw play_arrow=play power_settings_new=power
restart_alt=restart schedule=clock-circle search=magnifier settings=settings signal_wifi_0_bar=wi-fi-none
signal_wifi_4_bar=wi-fi skip_next=skip-next skip_previous=skip-previous smartphone=smartphone speaker=speaker
sports_esports=gamepad sports_soccer=football volume_off=volume-off volume_up=volume-loud waving_hand=hand
wifi=wi-fi wifi_off=wi-fi-off
battery_full=battery-full battery_charging=battery-charge person=user lock_open=lock-unlocked
crop=crop window=window-frame monitor=monitor record=videocamera-record copy=copy save=diskette edit=pen timer=stopwatch
fingerprint=fingerprint switch_user=users-group-rounded snowflake=snowflake visibility=eye
eco=leaf balanced=tuning-2 turbo=rocket
""".split())

def full(name):
    name, _, style = name.partition(":")
    return f"{name}-{style or 'bold'}"


LOCK = """person lock_open lock battery_charging battery_full keyboard fingerprint switch_user bedtime
snowflake restart_alt power_settings_new music_note skip_previous skip_next pause play_arrow visibility
arrow_forward""".split()

url = "https://api.iconify.design/solar.json?icons=" + ",".join(sorted({full(n) for n in ICONS.values()}))
with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "icon-fetch"}), timeout=30) as reply:
    data = json.load(reply)


def body(name):
    name = full(name)
    name = data.get("aliases", {}).get(name, {}).get("parent", name)
    return data["icons"][name]["body"]


bodies = {name: body(solar) for name, solar in ICONS.items()}
# A weak signal keeps the whole fan faintly behind it, so it is not just a dot.
for name in ("signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar"):
    bodies[name] = '<g opacity="0.3">' + bodies["wifi"] + "</g>" + bodies[name]
text = ('// Made by scripts/make-icons.py. "Solar" icons by 480 Design, CC BY 4.0.\n.pragma library\n'
        f'var size = {data.get("width", 24)}\n'
        "var bodies = " + json.dumps(bodies, indent=1) + "\n")
root = pathlib.Path(__file__).resolve().parent.parent
(root / "ui/Icons.js").write_text(text)

# KDE's lock screen refuses data: addresses, so it gets one small file per icon.
folder = root / "lockscreen/icons"
folder.mkdir(exist_ok=True)
for name in LOCK:
    (folder / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{data.get("width", 24)}" height="{data.get("width", 24)}">'
        + bodies[name].replace("currentColor", "#ffffff") + "</svg>\n")
print(len(bodies), "icons,", len(LOCK), "for the lock screen")
