#!/usr/bin/env python3
"""Pairs one Bluetooth device and passes its questions to Eidos.

Usage: bt-pair.py /org/bluez/hci0/dev_XX_XX_XX_XX_XX_XX
Prints one JSON object per line; reads the answer to a question from stdin.
BlueZ uses the agent of whoever asked it to pair, so KDE's own agent is left alone.
"""
import json, sys
from gi.repository import Gio, GLib

AGENT = "/eidos/agent"
XML = """<node><interface name="org.bluez.Agent1">
 <method name="Release"/><method name="Cancel"/>
 <method name="RequestPinCode"><arg type="o" direction="in"/><arg type="s" direction="out"/></method>
 <method name="DisplayPinCode"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
 <method name="RequestPasskey"><arg type="o" direction="in"/><arg type="u" direction="out"/></method>
 <method name="DisplayPasskey"><arg type="o" direction="in"/><arg type="u" direction="in"/><arg type="q" direction="in"/></method>
 <method name="RequestConfirmation"><arg type="o" direction="in"/><arg type="u" direction="in"/></method>
 <method name="RequestAuthorization"><arg type="o" direction="in"/></method>
 <method name="AuthorizeService"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
</interface></node>"""

device = sys.argv[1]
loop = GLib.MainLoop()
bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
waiting = None   # (method name, call) that needs an answer


def say(kind, **rest):
    print(json.dumps({"type": kind, **rest}), flush=True)


def reject(call):
    call.return_dbus_error("org.bluez.Error.Rejected", "Rejected")


def called(_bus, sender, _path, _interface, method, args, call):
    global waiting
    values = args.unpack()
    # Only BlueZ, and only about the device we were asked to pair.
    if sender != owner or (values and values[0] != device):
        return reject(call)
    if method == "RequestConfirmation":
        waiting = (method, call)
        say("confirm", code="%06d" % values[1])
    elif method == "RequestPinCode":
        waiting = (method, call)
        say("pin")
    elif method == "RequestPasskey":
        waiting = (method, call)
        say("passkey")
    else:
        if method == "DisplayPasskey":
            say("show", code="%06d" % values[1])
        elif method == "DisplayPinCode":
            say("show", code=values[1])
        call.return_value(None)


def answered(stream, _condition):
    global waiting
    line = stream.readline()
    if not line:   # Eidos closed the panel
        loop.quit()
        return False
    answer = line.rstrip("\n")
    if waiting:
        method, call = waiting
        waiting = None
        if method == "RequestConfirmation" and answer == "yes":
            call.return_value(None)
        elif method == "RequestPinCode" and 0 < len(answer) <= 16:
            call.return_value(GLib.Variant("(s)", (answer,)))
        elif method == "RequestPasskey" and answer.isdigit() and int(answer) <= 999999:
            call.return_value(GLib.Variant("(u)", (int(answer),)))
        else:
            reject(call)
    return True


def paired(_bus, result):
    try:
        bus.call_finish(result)
        say("done")
    except GLib.Error as error:
        name = Gio.dbus_error_get_remote_error(error) or ""
        say("done" if name.endswith("AlreadyExists") else "failed")
    loop.quit()


def bluez(path, interface, method, args=None, reply=None):
    return bus.call_sync("org.bluez", path, interface, method, args, reply, Gio.DBusCallFlags.NONE, -1, None)


try:
    owner = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetNameOwner",
                          GLib.Variant("(s)", ("org.bluez",)), None, Gio.DBusCallFlags.NONE, -1, None).unpack()[0]
    bus.register_object(AGENT, Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], called, None, None)
    bluez("/org/bluez", "org.bluez.AgentManager1", "RegisterAgent", GLib.Variant("(os)", (AGENT, "KeyboardDisplay")))
except GLib.Error:
    say("failed")
    sys.exit(1)

GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP, answered)
bus.call("org.bluez", device, "org.bluez.Device1", "Pair", None, None, Gio.DBusCallFlags.NONE, 90000, None, paired)
loop.run()
