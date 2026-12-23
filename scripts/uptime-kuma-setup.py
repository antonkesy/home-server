# the admin account and the monitors live in uptime kuma's database and
# are only reachable over its socket.io api, so they are reconciled from
# KUMA_MONITORS (a json list of monitors, each the fields uptime kuma's own
# form would send, name and type at least) on every start: missing ones
# are added, changed ones edited back, and ones this script made but no
# longer listed deleted. a monitor added in the ui is left alone.
# KUMA_STATUS_PAGE (slug, title and groups of monitor names) is the status
# page the start page reads (modules/overview.nix): made if missing, and its
# groups set again on every run; a monitor in no group goes in "Other"
import json
import os
import sys
import threading
import time

import socketio

URL = os.environ["KUMA_URL"]
USER = os.environ["KUMA_USER"]
PASS_FILE = os.environ["KUMA_PASS_FILE"]
MONITORS = os.environ["KUMA_MONITORS"]
STATUS_PAGE = os.environ["KUMA_STATUS_PAGE"]

# how a monitor is recognised as this script's
MARK = "from modules/uptime-kuma.nix; edits here are reset on the next switch"

# every monitor, whatever its type: once a minute, and two misses in a row
# before it is down, so a restart during a switch does not alert
COMMON = {
    "interval": 60,
    "retryInterval": 60,
    "maxretries": 1,
    "description": MARK,
}

# what the ui's new-monitor form sends besides; the server stores the
# lists as json and fails on a missing one, and checks the status codes
# even of a monitor that is no http
EMPTY = {
    "accepted_statuscodes": ["200-299"],
    "conditions": [],
    "kafkaProducerBrokers": [],
    "kafkaProducerSaslOptions": {},
    "rabbitmqNodes": [],
}


def wanted(spec):
    return {**COMMON, **spec}


def differs(have, want):
    return any(have.get(k) != v for k, v in want.items())


def main():
    with open(PASS_FILE) as f:
        password = f.read().strip()
    with open(MONITORS) as f:
        desired = {m["name"]: wanted(m) for m in json.load(f)}

    sio = socketio.Client()
    state = {}
    got_info = threading.Event()
    got_monitors = threading.Event()

    # sent on connect, before the server listens for anything else; an event
    # sent ahead of it goes unanswered. slow while its database is busy
    # starting the monitors
    @sio.on("info")
    def on_info(data):
        got_info.set()

    @sio.on("monitorList")
    def on_monitors(data):
        state["monitors"] = data
        got_monitors.set()

    @sio.on("notificationList")
    def on_notifications(data):
        state["notifications"] = data

    # Type=simple on the server: ready is when it answers
    for _ in range(120):
        try:
            sio.connect(URL, transports=["websocket"], wait_timeout=5)
            break
        except socketio.exceptions.ConnectionError:
            time.sleep(1)
    else:
        sys.exit(f"no answer from {URL}")
    if not got_info.wait(120):
        sys.exit("connected, but no info from the server")

    def call(event, *args):
        r = sio.call(event, args if len(args) > 1 else args[0], timeout=30)
        if not r.get("ok"):
            sys.exit(f"{event}: {r.get('msg')}")
        return r

    if sio.call("needSetup", timeout=30):
        call("setup", USER, password)
        print(f"created admin {USER}")

    # the password was changed in the ui; leave the monitors as they are
    # rather than failing the switch
    r = sio.call(
        "login",
        {"username": USER, "password": password, "token": ""},
        timeout=30,
    )
    if not r.get("ok"):
        print(
            f"login as {USER} failed ({r.get('msg')}): set its password to "
            f"{PASS_FILE} under Settings > Security; skipping the monitors",
            file=sys.stderr,
        )
        sio.disconnect()
        return
    if not got_monitors.wait(30):
        sys.exit("no monitor list after login")
    # sent with the monitor list; give it a moment
    time.sleep(1)

    have = {m["name"]: m for m in state["monitors"].values()}
    ids = {name: m["id"] for name, m in have.items()}
    # a notification set to "default enabled" in the ui goes on every new
    # monitor, as the ui's own form does it
    defaults = {
        str(n["id"]): True
        for n in state.get("notifications", [])
        if n.get("isDefault")
    }

    for name, want in desired.items():
        m = have.get(name)
        if m is None:
            r = call("add", {**EMPTY, **want, "notificationIDList": defaults})
            ids[name] = r["monitorID"]
            print(f"added {name}")
        elif differs(m, want):
            call("editMonitor", {**m, **want})
            print(f"updated {name}")

    for name, m in have.items():
        if m.get("description") == MARK and name not in desired:
            call("deleteMonitor", m["id"], False)
            del ids[name]
            print(f"deleted {name}")

    status_page(sio, call, ids)
    sio.disconnect()


def status_page(sio, call, ids):
    with open(STATUS_PAGE) as f:
        page = json.load(f)
    slug = page["slug"]
    r = sio.call("getStatusPage", slug, timeout=30)
    if not r.get("ok"):
        call("addStatusPage", page["title"], slug)
        print(f"added status page {slug}")
        r = call("getStatusPage", slug)
    config = r["config"]
    # saved back as it was; the logo goes separately, and an icon that is
    # still the default stays it
    logo = config.get("icon") or ""
    if logo.startswith("/icon"):
        logo = ""

    groups = []
    placed = set()
    for g in page["groups"]:
        names = [n for n in g["monitors"] if n in ids]
        placed.update(names)
        groups.append({"name": g["name"], "monitorList": [{"id": ids[n]} for n in names]})
    rest = sorted(n for n in ids if n not in placed)
    if rest:
        groups.append({"name": "Other", "monitorList": [{"id": ids[n]} for n in rest]})

    call("saveStatusPage", slug, config, logo, groups)
    print(f"status page {slug}: {sum(len(g['monitorList']) for g in groups)} monitors")


main()
