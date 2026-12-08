#!/usr/bin/env python3
"""In-memory mock CalDAV server for automated integration and fault-injection tests."""

import argparse
import base64
import json
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse
from xml.sax.saxutils import escape


class CalDAVState:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.reset()

    def reset(self) -> None:
        self.etag_seq = 0
        self.sync_seq = 1
        self.calendars: dict[str, dict] = {}
        self.modes = {
            "force_401": False,
            "force_429": False,
            "force_500": False,
            "sync_collection_fail_412": False,
            "put_status": 204,
            "omit_put_etag": False,
            "put_delay_ms": 0,
            "sync_delay_ms": 0,
            "move_405": False,
            "weak_etags": False,
            "redirect_307": False,
            "force_403_files": [],
        }
        self.stats = {
            "calendar_propfind_depth1": 0,
            "calendar_propfind_depth0": 0,
            "sync_collection_calls": 0,
            "etag_report_calls": 0,
            "get_counts": {},
            "sync_home_calls": 0,
        }

    def next_etag(self) -> str:
        self.etag_seq += 1
        return f'"etag-{self.etag_seq}"'

    def next_token(self) -> str:
        self.sync_seq += 1
        return f"http://mock.local/sync/{self.sync_seq}"

    def ensure_calendar(self, slug: str, name: str, color: str = "#3584e4", description: str = "") -> dict:
        if slug not in self.calendars:
            self.calendars[slug] = {
                "name": name,
                "color": color,
                "description": description,
                "sync_token": self.next_token(),
                "items": {},       # filename -> {"ics": str, "etag": str, "seq": int}
                "deleted": {},     # filename -> seq
                "order": [],       # explicit ordering for initial REPORT responses
            }
        return self.calendars[slug]

    def put_item_unlocked(self, slug: str, filename: str, ics: str) -> str:
        cal = self.calendars[slug]
        etag = self.next_etag()
        cal["sync_token"] = self.next_token()
        cal["items"][filename] = {"ics": ics, "etag": etag, "seq": self.sync_seq}
        cal["deleted"].pop(filename, None)
        if filename not in cal["order"]:
            cal["order"].append(filename)
        return etag

    def delete_item_unlocked(self, slug: str, filename: str) -> bool:
        cal = self.calendars[slug]
        if filename not in cal["items"]:
            return False
        del cal["items"][filename]
        if filename in cal["order"]:
            cal["order"].remove(filename)
        cal["sync_token"] = self.next_token()
        cal["deleted"][filename] = self.sync_seq
        return True

    def seed(self) -> None:
        self.reset()
        cal = self.ensure_calendar("tasks", "Work Tasks", "#3584e4")
        self.ensure_calendar("archive", "Second List", "#26a269")

        # Seed task with VTIMEZONE BEFORE VTODO, Cyrillic, labels, RRULE, third-party fields,
        # absolute future VALARM and relative VALARM.
        rich_ics = (
            "BEGIN:VCALENDAR\r\n"
            "VERSION:2.0\r\n"
            "PRODID:-//Tasks.org//EN\r\n"
            "BEGIN:VTIMEZONE\r\n"
            "TZID:Europe/Moscow\r\n"
            "BEGIN:STANDARD\r\n"
            "DTSTART:19700101T000000\r\n"
            "TZOFFSETFROM:+0300\r\n"
            "TZOFFSETTO:+0300\r\n"
            "END:STANDARD\r\n"
            "END:VTIMEZONE\r\n"
            "BEGIN:VTODO\r\n"
            "UID:rich-1\r\n"
            "DTSTAMP:20261208T100000Z\r\n"
            "DTSTART:20261209T090000Z\r\n"
            "DUE;TZID=Europe/Moscow:20261215T143000\r\n"
            "RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=MO,WE,FR\r\n"
            "SUMMARY:Купить молоко и проверить CalDAV\r\n"
            "DESCRIPTION:Описание с кириллицей и запятой, тест\r\n"
            "LOCATION:Москва, офис\r\n"
            "URL:https://example.com/spec/42\r\n"
            "X-CUSTOM-CLIENT:tasks-org\r\n"
            "CATEGORIES:работа,срочно\r\n"
            "PRIORITY:1\r\n"
            "STATUS:NEEDS-ACTION\r\n"
            "BEGIN:VALARM\r\n"
            "ACTION:DISPLAY\r\n"
            "DESCRIPTION:Relative alarm\r\n"
            "TRIGGER:-PT15M\r\n"
            "END:VALARM\r\n"
            "BEGIN:VALARM\r\n"
            "ACTION:DISPLAY\r\n"
            "DESCRIPTION:Absolute alarm\r\n"
            "TRIGGER;VALUE=DATE-TIME:20301215T110000Z\r\n"
            "END:VALARM\r\n"
            "END:VTODO\r\n"
            "END:VCALENDAR\r\n"
        )
        self.put_item_unlocked("tasks", "rich-1.ics", rich_ics)

        # Deliberately insert task referencing section sec-1 BEFORE sec-1 itself
        # to verify out-of-order initial sync resolves section_id instead of parent_id.
        sec_task_ics = (
            "BEGIN:VCALENDAR\r\n"
            "VERSION:2.0\r\n"
            "BEGIN:VTODO\r\n"
            "UID:sec-task-1\r\n"
            "DTSTAMP:20261208T100000Z\r\n"
            "SUMMARY:Задача внутри секции\r\n"
            "RELATED-TO:sec-1\r\n"
            "STATUS:NEEDS-ACTION\r\n"
            "END:VTODO\r\n"
            "END:VCALENDAR\r\n"
        )
        self.put_item_unlocked("tasks", "sec-task-1.ics", sec_task_ics)

        section_ics = (
            "BEGIN:VCALENDAR\r\n"
            "VERSION:2.0\r\n"
            "BEGIN:VTODO\r\n"
            "UID:sec-1\r\n"
            "DTSTAMP:20261208T100000Z\r\n"
            "SUMMARY:List : Секция 1\r\n"
            "STATUS:NEEDS-ACTION\r\n"
            "END:VTODO\r\n"
            "END:VCALENDAR\r\n"
        )
        self.put_item_unlocked("tasks", "sec-1.ics", section_ics)

        # 5 items for concurrent PUT ETag race testing
        for idx in range(5):
            uid = f"race-{idx}"
            ics = (
                "BEGIN:VCALENDAR\r\n"
                "VERSION:2.0\r\n"
                "BEGIN:VTODO\r\n"
                f"UID:{uid}\r\n"
                "DTSTAMP:20261208T100000Z\r\n"
                f"SUMMARY:Parallel task {idx}\r\n"
                "STATUS:NEEDS-ACTION\r\n"
                "END:VTODO\r\n"
                "END:VCALENDAR\r\n"
            )
            self.put_item_unlocked("tasks", f"{uid}.ics", ics)

        # Normalize sync_token after seed
        cal["sync_token"] = self.next_token()


STATE = CalDAVState()


def make_handler(expected_user: str, expected_pass: str):
    expected_auth = "Basic " + base64.b64encode(f"{expected_user}:{expected_pass}".encode()).decode()

    class MockCalDAVHandler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt, *args):
            pass

        def _read_body(self) -> str:
            length = int(self.headers.get("Content-Length", "0") or "0")
            if length <= 0:
                return ""
            return self.rfile.read(length).decode("utf-8", errors="replace")

        def _send(self, code: int, body: str = "", content_type: str = "text/plain; charset=utf-8", headers: dict | None = None):
            data = body.encode("utf-8")
            self.send_response(code)
            if headers:
                for k, v in headers.items():
                    self.send_header(k, v)
            if content_type:
                self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            if self.command != "HEAD" and data:
                self.wfile.write(data)

        def _wire_etag(self, strong_etag: str) -> str:
            with STATE.lock:
                weak = STATE.modes["weak_etags"]
            return f"W/{strong_etag}" if weak else strong_etag

        def _normalize_path_or_redirect(self, raw_path: str) -> str | None:
            with STATE.lock:
                do_redir = STATE.modes["redirect_307"]
            if do_redir and raw_path.startswith("/dav/"):
                self._send(307, "", headers={"Location": "/dav2" + raw_path[4:]})
                return None
            if raw_path.startswith("/dav2/"):
                return "/dav" + raw_path[5:]
            return raw_path

        def _check_auth_and_faults(self) -> bool:
            with STATE.lock:
                force_401 = STATE.modes["force_401"]
                force_429 = STATE.modes["force_429"]
                force_500 = STATE.modes["force_500"]

            if force_401 or self.headers.get("Authorization") != expected_auth:
                self._send(401, "Unauthorized", headers={"WWW-Authenticate": 'Basic realm="MockCalDAV"'})
                return False
            if force_429:
                self._send(429, "Too Many Requests")
                return False
            if force_500:
                self._send(500, "Internal Server Error")
                return False
            return True

        def do_POST(self):
            path = urlparse(self.path).path
            body = self._read_body()
            payload = json.loads(body) if body.strip() else {}

            if path == "/__control/seed":
                with STATE.lock:
                    STATE.seed()
                self._send(200, json.dumps({"ok": True}), "application/json")
                return

            if path == "/__control/set-mode":
                with STATE.lock:
                    for k, v in payload.items():
                        if k in STATE.modes:
                            STATE.modes[k] = v
                self._send(200, json.dumps({"ok": True, "modes": STATE.modes}), "application/json")
                return

            if path == "/__control/remote-edit":
                slug = payload["calendar"]
                filename = payload["filename"]
                ics = payload["ics"]
                with STATE.lock:
                    etag = STATE.put_item_unlocked(slug, filename, ics)
                    token = STATE.calendars[slug]["sync_token"]
                self._send(200, json.dumps({"etag": etag, "sync_token": token}), "application/json")
                return

            if path == "/__control/remote-delete":
                slug = payload["calendar"]
                filename = payload["filename"]
                with STATE.lock:
                    deleted = STATE.delete_item_unlocked(slug, filename)
                    token = STATE.calendars[slug]["sync_token"]
                self._send(200, json.dumps({"deleted": deleted, "sync_token": token}), "application/json")
                return

            if path == "/__control/inspect":
                with STATE.lock:
                    out = {
                        "stats": STATE.stats,
                        "calendars": {
                            slug: {
                                "name": cal["name"],
                                "color": cal["color"],
                                "description": cal["description"],
                                "sync_token": cal["sync_token"],
                                "items": {fn: {"etag": it["etag"], "ics": it["ics"]} for fn, it in cal["items"].items()},
                            }
                            for slug, cal in STATE.calendars.items()
                        },
                    }
                self._send(200, json.dumps(out), "application/json")
                return

            self._send(404, "Unknown control endpoint")

        def do_GET(self):
            raw_path = urlparse(self.path).path
            if raw_path == "/.well-known/caldav":
                self._send(301, "", headers={"Location": "/dav/"})
                return
            if not self._check_auth_and_faults():
                return
            path = self._normalize_path_or_redirect(raw_path)
            if path is None:
                return

            parts = [p for p in path.split("/") if p]
            if len(parts) == 5 and parts[0] == "dav" and parts[1] == "calendars":
                slug, filename = parts[3], parts[4]
                with STATE.lock:
                    cal = STATE.calendars.get(slug)
                    item = cal["items"].get(filename) if cal else None
                    if item is not None:
                        STATE.stats["get_counts"][filename] = STATE.stats["get_counts"].get(filename, 0) + 1
                if item is None:
                    self._send(404, "Not Found")
                    return
                self._send(200, item["ics"], "text/calendar; charset=utf-8", {"ETag": self._wire_etag(item["etag"])})
                return

            self._send(404, "Not Found")

        def do_HEAD(self):
            if not self._check_auth_and_faults():
                return
            path = self._normalize_path_or_redirect(urlparse(self.path).path)
            if path is None:
                return
            parts = [p for p in path.split("/") if p]
            if len(parts) == 5 and parts[0] == "dav" and parts[1] == "calendars":
                slug, filename = parts[3], parts[4]
                with STATE.lock:
                    cal = STATE.calendars.get(slug)
                    item = cal["items"].get(filename) if cal else None
                if item is None:
                    self._send(404, "")
                    return
                self._send(200, "", "text/calendar; charset=utf-8", {"ETag": self._wire_etag(item["etag"])})
                return
            self._send(404, "")

        def do_PROPFIND(self):
            self._read_body()
            if not self._check_auth_and_faults():
                return
            path = self._normalize_path_or_redirect(urlparse(self.path).path)
            if path is None:
                return
            depth = self.headers.get("Depth", "0")

            if path in ("/dav", "/dav/"):
                xml = (
                    '<?xml version="1.0" encoding="utf-8"?>'
                    '<d:multistatus xmlns:d="DAV:">'
                    "<d:response><d:href>/dav/</d:href><d:propstat><d:prop>"
                    "<d:current-user-principal><d:href>/dav/principals/testuser/</d:href></d:current-user-principal>"
                    "</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
                    "</d:multistatus>"
                )
                self._send(207, xml, "application/xml; charset=utf-8")
                return

            if path == "/dav/principals/testuser/":
                xml = (
                    '<?xml version="1.0" encoding="utf-8"?>'
                    '<d:multistatus xmlns:d="DAV:" xmlns:cal="urn:ietf:params:xml:ns:caldav" xmlns:s="http://sabredav.org/ns">'
                    "<d:response><d:href>/dav/principals/testuser/</d:href><d:propstat><d:prop>"
                    "<cal:calendar-home-set><d:href>/dav/calendars/testuser/</d:href></cal:calendar-home-set>"
                    "<d:displayname>Test User</d:displayname>"
                    "<s:email-address>test@example.com</s:email-address>"
                    "</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
                    "</d:multistatus>"
                )
                self._send(207, xml, "application/xml; charset=utf-8")
                return

            if path == "/dav/calendars/testuser/":
                with STATE.lock:
                    delay_ms = STATE.modes["sync_delay_ms"]
                    STATE.stats["sync_home_calls"] += 1
                if delay_ms > 0:
                    time.sleep(delay_ms / 1000.0)
                with STATE.lock:
                    responses = [
                        "<d:response><d:href>/dav/calendars/testuser/</d:href>"
                        "<d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>"
                        "<d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
                    ]
                    for slug, cal in STATE.calendars.items():
                        responses.append(
                            f"<d:response><d:href>/dav/calendars/testuser/{slug}/</d:href>"
                            "<d:propstat><d:prop>"
                            "<d:resourcetype><d:collection/><cal:calendar/></d:resourcetype>"
                            f"<d:displayname>{escape(cal['name'])}</d:displayname>"
                            f"<d:sync-token>{escape(cal['sync_token'])}</d:sync-token>"
                            f"<ical:calendar-color>{escape(cal['color'])}</ical:calendar-color>"
                            f"<cal:calendar-description>{escape(cal['description'])}</cal:calendar-description>"
                            '<cal:supported-calendar-component-set><cal:comp name="VTODO"/></cal:supported-calendar-component-set>'
                            "</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
                        )
                xml = (
                    '<?xml version="1.0" encoding="utf-8"?>'
                    '<d:multistatus xmlns:d="DAV:" xmlns:ical="http://apple.com/ns/ical/" xmlns:cal="urn:ietf:params:xml:ns:caldav">'
                    + "".join(responses)
                    + "</d:multistatus>"
                )
                self._send(207, xml, "application/xml; charset=utf-8")
                return

            parts = [p for p in path.split("/") if p]
            if len(parts) == 4 and parts[0] == "dav" and parts[1] == "calendars":
                slug = parts[3]
                with STATE.lock:
                    if depth == "0":
                        STATE.stats["calendar_propfind_depth0"] += 1
                    else:
                        STATE.stats["calendar_propfind_depth1"] += 1
                    cal = STATE.calendars.get(slug)
                    if cal is None:
                        self._send(404, "Not Found")
                        return
                    xml = (
                        '<?xml version="1.0" encoding="utf-8"?>'
                        '<d:multistatus xmlns:d="DAV:" xmlns:ical="http://apple.com/ns/ical/" xmlns:cal="urn:ietf:params:xml:ns:caldav">'
                        f"<d:response><d:href>/dav/calendars/testuser/{slug}/</d:href>"
                        "<d:propstat><d:prop>"
                        "<d:resourcetype><d:collection/><cal:calendar/></d:resourcetype>"
                        f"<d:displayname>{escape(cal['name'])}</d:displayname>"
                        f"<d:sync-token>{escape(cal['sync_token'])}</d:sync-token>"
                        f"<ical:calendar-color>{escape(cal['color'])}</ical:calendar-color>"
                        f"<cal:calendar-description>{escape(cal['description'])}</cal:calendar-description>"
                        '<cal:supported-calendar-component-set><cal:comp name="VTODO"/></cal:supported-calendar-component-set>'
                        "</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
                        "</d:multistatus>"
                    )
                self._send(207, xml, "application/xml; charset=utf-8")
                return

            self._send(404, "Not Found")

        def do_REPORT(self):
            body = self._read_body()
            if not self._check_auth_and_faults():
                return
            path = self._normalize_path_or_redirect(urlparse(self.path).path)
            if path is None:
                return
            parts = [p for p in path.split("/") if p]
            if len(parts) != 4 or parts[0] != "dav" or parts[1] != "calendars":
                self._send(404, "Not Found")
                return
            slug = parts[3]

            if "sync-collection" in body:
                with STATE.lock:
                    STATE.stats["sync_collection_calls"] += 1
                    if STATE.modes["sync_collection_fail_412"]:
                        self._send(412, "Precondition Failed")
                        return
                    cal = STATE.calendars.get(slug)
                    if cal is None:
                        self._send(404, "Not Found")
                        return
                    since_seq = 0
                    start = body.find("<d:sync-token>")
                    end = body.find("</d:sync-token>")
                    if start != -1 and end != -1:
                        tok = body[start + 14 : end].strip()
                        if tok.startswith("http://mock.local/sync/"):
                            try:
                                since_seq = int(tok.rsplit("/", 1)[-1])
                            except ValueError:
                                since_seq = 0
                    responses = []
                    for fn in cal["order"]:
                        it = cal["items"][fn]
                        if it["seq"] > since_seq:
                            wire = f"W/{it['etag']}" if STATE.modes["weak_etags"] else it["etag"]
                            responses.append(
                                f"<d:response><d:href>/dav/calendars/testuser/{slug}/{fn}</d:href>"
                                "<d:propstat><d:prop>"
                                f"<d:getetag>{escape(wire)}</d:getetag>"
                                "<d:getcontenttype>text/calendar; component=vtodo</d:getcontenttype>"
                                "</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
                            )
                    for fn, del_seq in cal["deleted"].items():
                        if del_seq > since_seq:
                            responses.append(
                                f"<d:response><d:href>/dav/calendars/testuser/{slug}/{fn}</d:href>"
                                "<d:status>HTTP/1.1 404 Not Found</d:status></d:response>"
                            )
                    xml = (
                        '<?xml version="1.0" encoding="utf-8"?>'
                        '<d:multistatus xmlns:d="DAV:">'
                        + "".join(responses)
                        + f"<d:sync-token>{escape(cal['sync_token'])}</d:sync-token>"
                        + "</d:multistatus>"
                    )
                self._send(207, xml, "application/xml; charset=utf-8")
                return

            # calendar-query REPORT (full calendar-data or ETag-only)
            include_data = "calendar-data" in body
            with STATE.lock:
                if not include_data:
                    STATE.stats["etag_report_calls"] += 1
                cal = STATE.calendars.get(slug)
                if cal is None:
                    self._send(404, "Not Found")
                    return
                responses = []
                for fn in cal["order"]:
                    it = cal["items"][fn]
                    wire = f"W/{it['etag']}" if STATE.modes["weak_etags"] else it["etag"]
                    data_tag = f"<cal:calendar-data>{escape(it['ics'])}</cal:calendar-data>" if include_data else ""
                    responses.append(
                        f"<d:response><d:href>/dav/calendars/testuser/{slug}/{fn}</d:href>"
                        "<d:propstat><d:prop>"
                        f"<d:getetag>{escape(wire)}</d:getetag>"
                        f"{data_tag}"
                        "</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>"
                    )
                xml = (
                    '<?xml version="1.0" encoding="utf-8"?>'
                    '<d:multistatus xmlns:d="DAV:" xmlns:cal="urn:ietf:params:xml:ns:caldav">'
                    + "".join(responses)
                    + "</d:multistatus>"
                )
            self._send(207, xml, "application/xml; charset=utf-8")

        def do_PUT(self):
            body = self._read_body()
            if not self._check_auth_and_faults():
                return
            path = self._normalize_path_or_redirect(urlparse(self.path).path)
            if path is None:
                return
            parts = [p for p in path.split("/") if p]
            if len(parts) != 5 or parts[0] != "dav" or parts[1] != "calendars":
                self._send(404, "Not Found")
                return
            slug, filename = parts[3], parts[4]

            with STATE.lock:
                if filename in STATE.modes["force_403_files"]:
                    self._send(403, "Forbidden")
                    return
                delay_ms = STATE.modes["put_delay_ms"]
            if delay_ms > 0:
                time.sleep(delay_ms / 1000.0)

            with STATE.lock:
                cal = STATE.calendars.get(slug)
                if cal is None:
                    self._send(404, "Not Found")
                    return
                existing = cal["items"].get(filename)
                if_match = self.headers.get("If-Match")
                if if_match and existing and if_match.strip() != existing["etag"]:
                    self._send(412, "Precondition Failed")
                    return
                existed = existing is not None
                new_etag = STATE.put_item_unlocked(slug, filename, body)
                put_status = STATE.modes["put_status"] if existed else 201
                omit_etag = STATE.modes["omit_put_etag"]
                wire_etag = f"W/{new_etag}" if STATE.modes["weak_etags"] else new_etag

            headers = {} if omit_etag else {"ETag": wire_etag}
            self._send(put_status, "", "", headers)

        def do_DELETE(self):
            if not self._check_auth_and_faults():
                return
            path = self._normalize_path_or_redirect(urlparse(self.path).path)
            if path is None:
                return
            parts = [p for p in path.split("/") if p]
            if len(parts) == 5 and parts[0] == "dav" and parts[1] == "calendars":
                slug, filename = parts[3], parts[4]
                with STATE.lock:
                    cal = STATE.calendars.get(slug)
                    if cal is None:
                        self._send(404, "Not Found")
                        return
                    existing = cal["items"].get(filename)
                    if existing is None:
                        self._send(404, "Not Found")
                        return
                    if_match = self.headers.get("If-Match")
                    if if_match and if_match.strip() != existing["etag"]:
                        self._send(412, "Precondition Failed")
                        return
                    STATE.delete_item_unlocked(slug, filename)
                self._send(204, "", "")
                return
            self._send(404, "Not Found")

        def do_MOVE(self):
            if not self._check_auth_and_faults():
                return
            with STATE.lock:
                if STATE.modes["move_405"]:
                    self._send(405, "Method Not Allowed")
                    return
            src_parts = [p for p in urlparse(self.path).path.split("/") if p]
            dst_hdr = self.headers.get("Destination", "")
            dst_parts = [p for p in urlparse(dst_hdr).path.split("/") if p]
            if len(src_parts) != 5 or len(dst_parts) != 5:
                self._send(400, "Bad Request")
                return
            with STATE.lock:
                src_cal = STATE.calendars.get(src_parts[3])
                dst_cal = STATE.calendars.get(dst_parts[3])
                if not src_cal or not dst_cal or src_parts[4] not in src_cal["items"]:
                    self._send(404, "Not Found")
                    return
                ics = src_cal["items"][src_parts[4]]["ics"]
                STATE.put_item_unlocked(dst_parts[3], dst_parts[4], ics)
                STATE.delete_item_unlocked(src_parts[3], src_parts[4])
            self._send(204, "", "")

        def do_PROPPATCH(self):
            body = self._read_body()
            if not self._check_auth_and_faults():
                return
            path = self._normalize_path_or_redirect(urlparse(self.path).path)
            if path is None:
                return
            parts = [p for p in path.split("/") if p]
            if len(parts) != 4 or parts[0] != "dav" or parts[1] != "calendars":
                self._send(404, "Not Found")
                return
            slug = parts[3]
            import xml.etree.ElementTree as ET
            try:
                root = ET.fromstring(body)
            except ET.ParseError:
                self._send(400, "Bad XML")
                return
            with STATE.lock:
                cal = STATE.calendars.get(slug)
                if cal is None:
                    self._send(404, "Not Found")
                    return
                for elem in root.iter():
                    tag = elem.tag.split("}")[-1]
                    if tag == "displayname" and elem.text is not None:
                        cal["name"] = elem.text
                    elif tag == "calendar-color" and elem.text is not None:
                        cal["color"] = elem.text
                    elif tag == "calendar-description":
                        cal["description"] = elem.text or ""
            xml = (
                '<?xml version="1.0" encoding="utf-8"?>'
                '<d:multistatus xmlns:d="DAV:">'
                f"<d:response><d:href>/dav/calendars/testuser/{slug}/</d:href>"
                "<d:propstat><d:prop/><d:status>HTTP/1.1 200 OK</d:status></d:propstat>"
                "</d:response></d:multistatus>"
            )
            self._send(207, xml, "application/xml; charset=utf-8")

    return MockCalDAVHandler


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=0)
    parser.add_argument("--user", default="testuser")
    parser.add_argument("--password", default="testpass")
    args = parser.parse_args()

    STATE.seed()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(args.user, args.password))
    actual_port = server.server_address[1]
    print(f"READY {actual_port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
