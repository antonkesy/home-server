# the admin account and the monitors live in uptime kuma's database and
# are only reachable over its socket.io api, so they are reconciled from
# KUMA_MONITORS (a json list of name, url) on every start: missing ones
# are added, changed ones edited back, and ones this script made but no
# longer listed deleted. a monitor added in the ui is left alone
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

# how a monitor is recognised as this script's
MARK = "from modules/uptime-kuma.nix; edits here are reset on the next switch"

# every monitor: a GET whose status below 500 is up, as the start page
# counts it (modules/overview.nix). no redirects followed: one would lead
# back to the start page itself. two misses in a row before it is down, so
# a restart during a switch does not alert
COMMON = {
    "type": "http",
    "method": "GET",
    "interval": 60,
    "retryInterval": 60,
    "maxretries": 1,
    "timeout": 48,
    "accepted_statuscodes": ["200-499"],
    "maxredirects": 0,
    "description": MARK,
}

# what the ui's new-monitor form sends besides; the server stores these
# as json and fails on a missing one
EMPTY = {
    "conditions": [],
    "kafkaProducerBrokers": [],
    "kafkaProducerSaslOptions": {},
    "rabbitmqNodes": [],
}


def wanted(spec):
    return {**COMMON, "name": spec["name"], "url": spec["url"]}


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
            call("add", {**EMPTY, **want, "notificationIDList": defaults})
            print(f"added {name}")
        elif differs(m, want):
            call("editMonitor", {**m, **want})
            print(f"updated {name}")

    for name, m in have.items():
        if m.get("description") == MARK and name not in desired:
            call("deleteMonitor", m["id"], False)
            print(f"deleted {name}")

    sio.disconnect()


main()
