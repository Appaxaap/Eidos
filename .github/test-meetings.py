"""Checks scripts/meetings.py against a small calendar, in two time zones."""
import base64
import os
import pathlib
import sys
import time
from datetime import datetime

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "scripts"))
import meetings

EVENTS = r"""
UID:trip|DTSTART;VALUE=DATE:20260309|DTEND;VALUE=DATE:20260311|SUMMARY:Trip
UID:rent|DTSTART;VALUE=DATE:20260301|RRULE:FREQ=DAILY;UNTIL=20260304|EXDATE;VALUE=DATE:20260302|SUMMARY:Rent
UID:sync|DTSTART:20260105T090000Z|DTEND:20260105T093000Z|RRULE:FREQ=WEEKLY;COUNT=3|SUMMARY:Sync
UID:sync|RECURRENCE-ID:20260112T090000Z|DTSTART:20260113T100000Z|DTEND:20260113T103000Z|SUMMARY:Moved
UID:gone|DTSTART:20260106T090000Z|STATUS:CANCELLED|SUMMARY:Gone
UID:call|DTSTART:20260107T090000Z|DURATION:PT1H|SUMMARY:Call\, late|LOCATION:Room 1\, Floor 2|ATTENDEE;CN="Ada":mailto:a@x.org|ATTENDEE:mailto:b@x.org|DESCRIPTION:<b>Bring</b> notes<br>https://meet.google.com/abc
UID:abc_R20260202T090000@google.com|DTSTART:20260202T090000Z|RRULE:FREQ=DAILY;COUNT=2|SUMMARY:Google
UID:web|DTSTART:20260108T090000Z|URL:https://example.org/e|SUMMARY:Web
UID:old|DTSTART:20200101T090000Z|SUMMARY:Old
"""
text = "BEGIN:VCALENDAR\n" + "\n".join(
    "BEGIN:VEVENT\n" + line.replace("|", "\n") + "\nEND:VEVENT" for line in EVENTS.strip().splitlines())

owner = meetings.google_calendar("https://calendar.google.com/calendar/ical/me%40x.org/private-1/basic.ics")
assert owner == "me@x.org"

for zone in ("America/New_York", "Pacific/Auckland"):
    os.environ["TZ"] = zone
    time.tzset()
    found = meetings.agenda(text, datetime(2026, 1, 10).astimezone(), owner)
    by = {}
    for event in found:
        by.setdefault(event["title"], []).append(event)
    local = lambda seconds: datetime.fromtimestamp(seconds).strftime("%m-%d %H:%M")
    assert set(by) == {"Trip", "Rent", "Sync", "Moved", "Call, late", "Google", "Web"}, set(by)
    # Whole days run from midnight to midnight here, over the summer time change too.
    assert [(local(e["start"]), local(e["end"])) for e in by["Trip"]] == [("03-09 00:00", "03-11 00:00")]
    assert [local(e["start"]) for e in by["Rent"]] == ["03-01 00:00", "03-03 00:00", "03-04 00:00"]
    assert len(by["Sync"]) == 2 and not by["Sync"][0]["allDay"]
    call = by["Call, late"][0]
    assert call["end"] - call["start"] == 3600
    assert (call["place"], call["people"]) == ("Room 1, Floor 2", "Ada, b@x.org")
    assert call["notes"] == "Bring notes\nhttps://meet.google.com/abc"
    assert call["link"] == "https://meet.google.com/abc", call["link"]
    codes = [e["page"].split("eid=")[1] for e in by["Google"]]
    assert [base64.urlsafe_b64decode(c + "=" * (-len(c) % 4)).decode() for c in codes] == [
        "abc_20260202T090000Z me@x.org", "abc_20260203T090000Z me@x.org"]
    assert by["Web"][0]["page"] == "https://example.org/e" and call["page"] == ""
print("meetings.py reads the test calendar")
