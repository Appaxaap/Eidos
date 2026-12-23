#!/usr/bin/env python3
"""Prints the events of a year back and a year ahead from an iCalendar link or file, as JSON.

The link is read from standard input, not the command line: a private calendar
link is a secret, and other users can see command lines.
"""
import base64
import calendar
import html
import json
import os
import re
import sys
import time
import urllib.parse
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
    """A time with its zone. A whole day is midnight in UTC, which has no summer time."""
    if "T" not in value:
        return datetime.strptime(value, "%Y%m%d").replace(tzinfo=timezone.utc)
    moment = datetime.strptime(value.rstrip("Z"), "%Y%m%dT%H%M%S")
    if value.endswith("Z"):
        return moment.replace(tzinfo=timezone.utc)
    try:
        return moment.replace(tzinfo=ZoneInfo(params["TZID"].strip('"')))
    except Exception:  # no zone, or one Python does not know: local time
        return moment.astimezone()


def length(event, start, whole_day):
    if "DTEND" in event:
        return when(*event["DTEND"][0]) - start
    found = re.match(r"P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?)?", event.get("DURATION", [({}, "")])[0][1])
    if found and any(found.groups()):
        days, hours, minutes = (int(g or 0) for g in found.groups())
        return timedelta(days=days, hours=hours, minutes=minutes)
    return timedelta(days=1) if whole_day else timedelta(minutes=30)


def first(event, name, other=""):
    return event.get(name, [({}, other)])[0][1]


def plain(value):
    """Text as people read it: some calendars put HTML in their notes."""
    value = re.sub(r"\\(.)", lambda m: "\n" if m[1] in "nN" else m[1], value)
    value = re.sub(r"(?i)<br\s*/?>|</(?:p|div|li)>", "\n", value)
    value = html.unescape(re.sub(r"</?[a-zA-Z][^>]*>", "", value))
    return re.sub(r"\s*\n\s*", "\n", value).strip()


def people(event):
    names = [params.get("CN", "").strip('"') or re.sub(r"(?i)^mailto:", "", value)
             for params, value in event.get("ATTENDEE", []) if params.get("CUTYPE") not in ("RESOURCE", "ROOM")]
    return ", ".join(names[:4]) + (f" and {len(names) - 4} more" if len(names) > 4 else "")


def stamp(moment, whole_day):
    # A whole day starts at midnight here, wherever the calendar is from.
    return int((moment.replace(tzinfo=None) if whole_day else moment).timestamp())


def repeats(start, rule, until_time):
    """Start times of a repeating event, in order, up to until_time."""
    parts = dict(p.split("=", 1) for p in rule.split(";") if "=" in p)
    freq, every = parts.get("FREQ"), max(1, int(parts.get("INTERVAL", 1)))
    count = int(parts.get("COUNT", 0))
    if "UNTIL" in parts:
        value = parts["UNTIL"]
        last = when({}, value) if "T" in value else datetime.strptime(value + "235959", "%Y%m%d%H%M%S").replace(tzinfo=start.tzinfo)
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


def occurrences(event, start, replaced, latest):
    if "RRULE" not in event or "RECURRENCE-ID" in event:
        return [start]
    uid = first(event, "UID")
    skipped = {when(p, v) for p, value in event.get("EXDATE", []) for v in value.split(",")}
    return [t for t in repeats(start, first(event, "RRULE"), latest) if t not in skipped and (uid, t) not in replaced]


def describe(event):
    words = " ".join(v for name in ("X-GOOGLE-CONFERENCE", "URL", "LOCATION", "DESCRIPTION")
                     for _, v in event.get(name, []))
    found = JOIN.search(words.replace("\\n", " ").replace("\\,", " ").replace("\\;", " "))
    return {"title": plain(first(event, "SUMMARY"))[:80] or "Meeting", "place": plain(first(event, "LOCATION"))[:200],
            "people": people(event)[:300], "notes": plain(first(event, "DESCRIPTION"))[:600],
            "link": found.group(0).rstrip(".)") if found else ""}


def google_calendar(link):
    """The calendar's own name, which Google puts in its iCal address."""
    found = re.search(r"google\.com/calendar/ical/([^/]+)/", link)
    return urllib.parse.unquote(found.group(1)) if found else ""


def page(event, moment, whole_day, owner):
    """Where the event can be seen in a browser. Google leaves it out, so it is made from the event's name."""
    uid = first(event, "UID")
    if not owner or not uid.endswith("@google.com"):
        address = first(event, "URL")
        return address if address.startswith("https://") else ""
    name = uid.removesuffix("@google.com")
    if "RRULE" in event or "RECURRENCE-ID" in event:
        planned = when(*event["RECURRENCE-ID"][0]) if "RECURRENCE-ID" in event else moment
        day = planned.astimezone(timezone.utc).strftime("%Y%m%d" if whole_day else "%Y%m%dT%H%M%SZ")
        name = re.sub(r"_R\d{8}(T\d{6}Z?)?$", "", name) + "_" + day
    code = base64.urlsafe_b64encode(f"{name} {owner}".encode()).decode().rstrip("=")
    return "https://calendar.google.com/calendar/event?eid=" + code


def agenda(text, now, owner=""):
    earliest, latest = now - timedelta(days=366), now + timedelta(days=366)
    all_events = [e for e in events(text) if "DTSTART" in e]
    # A moved or cancelled occurrence replaces the one the rule would make.
    replaced = {(first(e, "UID"), when(*e["RECURRENCE-ID"][0])) for e in all_events if "RECURRENCE-ID" in e}
    result = []
    for event in all_events:
        if first(event, "STATUS") == "CANCELLED":
            continue
        try:
            start = when(*event["DTSTART"][0])
            whole_day = "T" not in first(event, "DTSTART")
            lasts = length(event, start, whole_day)
            about = {**describe(event), "allDay": whole_day}
            result += [{**about, "start": stamp(t, whole_day), "end": stamp(t + lasts, whole_day),
                        "page": page(event, t, whole_day, owner)}
                       for t in occurrences(event, start, replaced, latest) if earliest - lasts < t <= latest]
        except (ValueError, KeyError, OverflowError):
            continue  # one broken event must not hide the others
    # ponytail: the 5000 nearest are kept, read a month at a time if that is ever too few.
    result = sorted(result, key=lambda e: abs(e["start"] - now.timestamp()))[:5000]
    return sorted(result, key=lambda e: (e["start"], e["end"]))


if __name__ == "__main__":
    try:
        link = sys.stdin.readline()
        found = agenda(read(link), datetime.fromtimestamp(time.time()).astimezone(), google_calendar(link))
        print(json.dumps({"events": found}))
    except Exception as error:
        # Never the link itself: it is private.
        reason = "Could not reach the calendar" if isinstance(error, OSError) else "That link is not a calendar"
        print(json.dumps({"problem": reason}))
        sys.exit(1)
