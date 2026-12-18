#!/usr/bin/env python3
"""Prints the meetings of the next day from an iCalendar link or file, as JSON.

The link is read from standard input, not the command line: a private calendar
link is a secret, and other users can see command lines.
"""
import calendar
import json
import os
import re
import sys
import time
import urllib.request
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

DAYS = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
# Only these are offered as "Join": anything else in an invite is left alone.
JOIN = re.compile(
    r"https://(?:meet\.google\.com|[\w.-]*zoom\.us|teams\.microsoft\.com|teams\.live\.com"
    r"|[\w.-]*webex\.com|meet\.jit\.si|whereby\.com|[\w.-]*slack\.com/huddle)[^\s<>\"'\\]*")


def read(link):
    link = link.strip()
    if link.startswith("webcal://"):
        link = "https://" + link[len("webcal://"):]
    if link.startswith(("https://", "http://")):
        request = urllib.request.Request(link, headers={"User-Agent": "Eidos"})
        with urllib.request.urlopen(request, timeout=15) as reply:
            data = reply.read(8_000_000)
    else:
        with open(os.path.expanduser(link.removeprefix("file://")), "rb") as file:
            data = file.read(8_000_000)
    text = data.decode("utf-8", "replace")
    if "BEGIN:VCALENDAR" not in text:
        raise ValueError("That is not a calendar")
    return text


def events(text):
    """Each VEVENT as {name: [(parameters, value), …]}."""
    event, inside = None, 0
    for line in re.sub(r"\r?\n[ \t]", "", text).splitlines():
        if line == "BEGIN:VEVENT":
            event = {}
        elif event is None:
            continue
        elif line.startswith("BEGIN:"):  # an alarm inside the event
            inside += 1
        elif inside:
            inside -= line.startswith("END:")
        elif line == "END:VEVENT":
            yield event
            event = None
        elif ":" in line:
            head, value = re.match(r'((?:[^:"]|"[^"]*")*):(.*)', line).groups()
            name, *rest = head.split(";")
            params = dict(p.split("=", 1) for p in rest if "=" in p)
            event.setdefault(name.upper(), []).append((params, value))


def when(params, value):
    """A time with its zone, or None for a whole day."""
    if "T" not in value:
        return None
    moment = datetime.strptime(value.rstrip("Z"), "%Y%m%dT%H%M%S")
    if value.endswith("Z"):
        return moment.replace(tzinfo=timezone.utc)
    try:
        return moment.replace(tzinfo=ZoneInfo(params["TZID"].strip('"')))
    except Exception:  # no zone, or one Python does not know: local time
        return moment.astimezone()


def length(event, start):
    if "DTEND" in event:
        end = when(*event["DTEND"][0])
        if end:
            return end - start
    found = re.match(r"P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?)?", event.get("DURATION", [({}, "")])[0][1])
    if found and any(found.groups()):
        days, hours, minutes = (int(g or 0) for g in found.groups())
        return timedelta(days=days, hours=hours, minutes=minutes)
    return timedelta(minutes=30)


def repeats(start, rule, until_time):
    """Start times of a repeating event, in order, up to until_time."""
    parts = dict(p.split("=", 1) for p in rule.split(";") if "=" in p)
    freq, every = parts.get("FREQ"), max(1, int(parts.get("INTERVAL", 1)))
    count = int(parts.get("COUNT", 0))
    if "UNTIL" in parts:
        value = parts["UNTIL"]
        last = when({}, value if "T" in value else value + "T235959")
        until_time = min(until_time, last)
    days = [(int(d[:-2] or 0), DAYS.index(d[-2:])) for d in parts.get("BYDAY", "").split(",") if d]
    made = 0
    # Stepping keeps the clock time across summer time, as calendars do.
    for step in range(0, 40000):
        if freq == "DAILY":
            found = [start + timedelta(days=step * every)]
            if days:
                found = [t for t in found if t.weekday() in [d for _, d in days]]
            period = start + timedelta(days=step * every)
        elif freq == "WEEKLY":
            monday = start + timedelta(weeks=step * every, days=-start.weekday())
            found = [monday + timedelta(days=d) for d in sorted(d for _, d in days) or [start.weekday()]]
            period = monday
        elif freq in ("MONTHLY", "YEARLY"):
            months = start.month - 1 + step * every * (12 if freq == "YEARLY" else 1)
            year, month = start.year + months // 12, months % 12 + 1
            if year > 9998:
                return
            size = calendar.monthrange(year, month)[1]
            period = start.replace(year=year, month=month, day=1)
            if days and freq == "MONTHLY":
                dates = []
                for nth, weekday in days:
                    same = [d for d in range(1, size + 1) if calendar.weekday(year, month, d) == weekday]
                    if not nth:
                        dates += same
                    elif -len(same) <= nth <= len(same):
                        dates.append(same[nth - 1 if nth > 0 else nth])
            else:
                dates = [int(d) for d in parts.get("BYMONTHDAY", str(start.day)).split(",")]
                dates = [d if d > 0 else size + 1 + d for d in dates]
            found = [period.replace(day=d) for d in sorted(set(dates)) if 1 <= d <= size]
        else:
            yield start
            return
        if period > until_time:
            return
        for moment in found:
            if moment < start:
                continue
            made += 1
            if moment > until_time or (count and made > count):
                return
            yield moment


def upcoming(text, now):
    soon, earlier = now + timedelta(days=1), now - timedelta(hours=12)
    all_events = list(events(text))
    # A moved or cancelled occurrence replaces the one the rule would make.
    replaced = {(e.get("UID", [({}, "")])[0][1], when(*e["RECURRENCE-ID"][0]))
                for e in all_events if "RECURRENCE-ID" in e}
    result = []
    for event in all_events:
        try:
            if "DTSTART" not in event or event.get("STATUS", [({}, "")])[0][1] == "CANCELLED":
                continue
            start = when(*event["DTSTART"][0])
            if not start:
                continue
            lasts = length(event, start)
            uid = event.get("UID", [({}, "")])[0][1]
            if "RRULE" in event and "RECURRENCE-ID" not in event:
                skipped = {when(p, v) for p, value in event.get("EXDATE", []) for v in value.split(",")}
                starts = [t for t in repeats(start, event["RRULE"][0][1], soon)
                          if t not in skipped and (uid, t) not in replaced]
            else:
                starts = [start]
            words = " ".join(v for name in ("X-GOOGLE-CONFERENCE", "URL", "LOCATION", "DESCRIPTION")
                             for _, v in event.get(name, []))
            found = JOIN.search(words.replace("\\n", " ").replace("\\,", " ").replace("\\;", " "))
            title = re.sub(r"\\([,;\\])", r"\1", event.get("SUMMARY", [({}, "Meeting")])[0][1])
            result += [{"title": title[:80], "start": int(t.timestamp()), "end": int((t + lasts).timestamp()),
                        "link": found.group(0).rstrip(".)") if found else ""}
                       for t in starts if earlier <= t <= soon and t + lasts > now]
        except (ValueError, KeyError, OverflowError):
            continue  # one broken event must not hide the others
    return sorted(result, key=lambda e: e["start"])[:20]


if __name__ == "__main__":
    try:
        found = upcoming(read(sys.stdin.readline()), datetime.fromtimestamp(time.time()).astimezone())
        print(json.dumps({"events": found}))
    except Exception as error:
        # Never the link itself: it is private.
        reason = "Could not reach the calendar" if isinstance(error, OSError) else "That link is not a calendar"
        print(json.dumps({"problem": reason}))
        sys.exit(1)
