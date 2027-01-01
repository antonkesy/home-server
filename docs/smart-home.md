# Smart home

Home Assistant (`modules/home-assistant.nix`) is the hub: Matter and Thread
devices through matter-server and the border router, Zigbee through ZHA on
its own dongle, Bluetooth sensors nearby, and the Roborock through its cloud
account.

## The dashboard

The page Home Assistant opens on, _Overview_ in the sidebar, is declared in
`modules/home-assistant-dashboard.nix`, so it is read-only in the UI; change
it there and `just switch`. It is a sections dashboard grouped by what
things do rather than by room, built only from cards Home Assistant ships:

- **Home**: a greeting with the weather and what is on or open, the forecast,
  then a section each for the lights; the heating (the radiator and the
  heating schedule's sliders and times); the climate (temperature and
  humidity per room, the bedroom's air quality, CO₂ and PM2.5); 24-hour
  graphs of those, with the dew point worked out from temperature and
  humidity (`modules/home-assistant-sensors.nix`); the doors and windows and
  the water leak sensor under the bathroom sink; the power of everything on a
  plug and of all of them together, their energy and its cost today, this
  month and this year, and the energy per day; the vacuum with its
  map; and the router and Pi-hole. A plug that feeds another (the work desk's, the bathroom's) is
  shown as what is left of it, so nothing is counted twice. Badges along the
  top only appear when something needs a look - the front door, balcony door
  or kitchen window open, water under the sink, the air poor enough to open
  a window, the vacuum off its dock or stuck, the internet down, ad blocking off - and a
  battery tile only below 20 %. The doors inside get no badge; they stand
  open most of the day.
- **Maintenance**: every battery, the vacuum's brushes and filters and its
  dock, pending firmware updates, backups, the automations.

It is the default for everyone who has not picked another dashboard in their
profile; the module writes that into `.storage/frontend.system_data` on every
start. Entities are listed in `modules/home-assistant-entities.nix`, their ids in
`private.nix` ([private settings](architecture.md#private-settings)): a
device paired again gets a new id (`_2`), and its card says _entity not
available_ until the id there is updated.

## Energy

_Energy_ in the sidebar is Home Assistant's own energy panel, declared in
`modules/home-assistant-energy.nix` and written into `.storage/energy` on
every start, so a change in its settings lasts until the next restart. There
is no meter on the whole flat, so its grid is all the plugs added up
(_Plugs power_ and _Plugs energy_, `modules/home-assistant-sensors.nix`), at
34,11 ct/kWh (28,66 ct without VAT), and its devices are the same ones as the
dashboard's power tiles. What is on no plug, such as the fridge, the lights or
the stove, is not counted. The cost counts from the first start with it, at the
price of the time: a new price changes only what comes after it.

## Pi-hole

The _pi_hole_ integration is built in; add it once in Home Assistant:
_Settings > Devices & services > Add integration > Pi-hole_, host
`127.0.0.1`, port `4000`, location as suggested, the password from
`just passwords` (Pi-hole's own), SSL off. The dashboard's Network section
then has four buttons: one that turns blocking off and on, and three that pause
it for 5 minutes, 15 minutes or an hour, for a site that breaks with it on.
While blocking is off, a badge says so. After
`just set-pihole-pw` the integration asks for the new password.

## Automations

Automations made in the UI go to `automations.yaml` in Home Assistant's
state. A few are declared in `modules/home-assistant-automations.nix`
instead, read-only in the UI:

- **Heating schedule**: the radiator's target temperature is _Comfort_
  while you are home by day, _Night_ from _Night from_ to _Morning from_,
  and _Away_ while you are away, night or day (10 minutes gone, so a GPS fix
  off for a moment changes nothing; back home it is at once). All five are
  under the radiator on the dashboard, the temperatures as sliders, the
  times opening a picker on a tap, and last a restart. The night may begin
  after midnight. It sets only the target, never the mode, so a radiator
  turned off stays off. A target set by hand on the thermostat lasts until
  the next change: the night, the morning, leaving, coming home or one of
  the five. On the very first start the sliders sit at their minimum, 15,
  10 and 10 °C, and both times at 00:00, which is no night at all.
- **Radiator off while balcony door open**: the balcony door open for a
  minute turns the radiator off, if it was heating when the door opened.
  Closing the door turns it back on, unless someone has turned it on in the
  meantime. The helper _Radiator off for balcony door_ remembers that it was
  turned off, even across a restart.
- **Bed wheel**: the scroll wheel by the bed, setting 1 the ceiling lamp,
  setting 2 the globe light, setting 3 free. Turning dims the light
  (clockwise brighter; turned up, an off light comes on), a click toggles
  it. A turn is read from the wheel's _Current switch position_ sensors,
  which say at once that it turns and then every half second while it
  does, so it is a 10 % step per half second, however fast the wheel goes.
  Its own turn events come only after it stops, and are dropped by Home
  Assistant above 8 steps. The sensors come disabled; the module enables
  them on every start.

## Matter

Matter (`modules/matter.nix`). `matter-server` is the controller; Home
Assistant reaches it at `ws://localhost:5580/ws`, which has no login and so
is not open in the firewall. Once, in Home Assistant: _Settings > Devices &
services > Add integration > Matter_, keep the suggested URL. Pair devices
with _Add device_ in the Companion app (not the browser): it uses the
phone's Bluetooth to commission them onto the Wi-Fi. Matter runs
over IPv6 and finds devices by mDNS, hence UDP 5353 and 5540. Thread
devices go through the border router below.

## Thread

Thread (`modules/thread.nix`). `otbr-agent` is the border router, on
the Sonoff Dongle Plus MG24 (`thread.radio`, by its `/dev/serial/by-id/`
path, since the Zigbee dongle has the same USB id). It forms the Thread
network on `wpan0` and advertises the routes to it on `wlo1`
(`thread.backbone`), so matter-server reaches a Thread device like a Wi-Fi
one. With no IPv6 from the router, the border router advertises a prefix
of its own for the LAN; `thread-onlink-route` gives lab the route back to
it, without which phones cannot reach the mesh and Android hangs at
_checking connectivity to Thread network_. The dongle has to run
OpenThread RCP firmware, at the baud rate and flow control in
`thread.baudRate` and `thread.flowControl`. Its REST API
at `http://127.0.0.1:8081` has no login and stays local. The network and
its key live in `/var/lib/thread`, which is in the backup. Flashing the
dongle and the setup in Home Assistant are [below](#thread-devices).

## Zigbee

Zigbee goes through ZHA, built into Home Assistant, on the Sonoff
ZBDongle-P (`check-usb`). Once: _Settings > Devices & services > Add
integration > Zigbee Home Automation_, and pick the dongle by its
`/dev/serial/by-id/` path. Bosch devices only join with their install code:
_Add device > Add via QR code_. The Bosch radiator thermostat [+M] defaults
to Matter; after a factory reset, hold its button 3 s until it shows "Z",
and build the code from its label as
`RB01SG0D83101826480080000000000000000000<IEEE address>DLK<install code>`.

## Thread devices

A Matter device that speaks Thread instead of Wi-Fi reaches lab through the
border router on the Sonoff Dongle Plus MG24 ([above](#thread)). The
dongle ships with Zigbee firmware (`just thread-radio` reports `EZSP`), and
the border router fails to start on it with
`Init() at spinel_driver.cpp:87: Failure`. Once, on lab:

1. Fetch Sonoff's OpenThread RCP build for the dongle, `dongle-pmg24` /
   `openthread_rcp` in the
   [list their web flasher reads](https://raw.githubusercontent.com/SONOFF-Technologies/sonoff-dongle-series-open-source-firmware/refs/heads/main/firmwares.json),
   which also has each file's sha256. The stable one, 2.7.2.0:

   ```sh
   curl -fLo /tmp/ot-rcp.gbl https://raw.githubusercontent.com/SONOFF-Technologies/sonoff-dongle-series-open-source-firmware/main/firmwares/nerivec/sonoff_dongle-pmg24_openthread_rcp_2.7.2.0_GitHub-fb0446f53_460800_sw_flow.gbl
   echo "a3cf53efb565b1492a1d9062a18ff3c4c0200941f79c7bfa3211f10e756d4ade  /tmp/ot-rcp.gbl" | sha256sum -c
   ```

2. `just thread-radio /tmp/ot-rcp.gbl` flashes it and probes again; the last
   line reads `Detected ApplicationType.SPINEL ... at 460800 baudrate`. The
   bootloader stays, so a failed flash can simply be repeated. The rate and
   the flow control are also in the file name (`460800_sw_flow`), and have
   to match `thread.baudRate` and `thread.flowControl` (`sw_flow`: off);
   with hardware flow control on, the agent fails the same way as on the
   Zigbee firmware.
3. If `settings.nix` or `private.nix` changed for it, `just install`; otherwise
   `sudo systemctl restart otbr-agent`. The Thread card on
   [https://lab.home.example](https://lab.home.example) then answers, with
   "disabled; no network formed yet" until the next step.
4. Home Assistant: _Settings > Devices & services > Add integration > Open
   Thread Border Router_, URL `http://127.0.0.1:8081` (or accept it where it
   is already discovered). It forms the network; the card turns to "leader
   of the network".
5. _Settings > Devices & services > Thread_: make that network the
   preferred one (⋮ > _Set as preferred network_ if it is under _Other
   networks_), so Matter commissions onto it. Home Assistant only does this
   itself when it hears the border router over mDNS while storing the
   network, and tries once.
6. In the Companion app, _Settings > Companion app > Troubleshooting > Sync
   Thread credentials_; it answers _Added network from Home Assistant to
   this device_. The phone hands the network to a device it pairs. Not
   _Send credentials to Home Assistant_ on the Thread page, which goes the
   other way and, with nothing on the phone, says _You don't have any
   credentials to import_. Without the credentials, Android stops pairing
   with "no router" or "check device instructions", and the device never
   shows up in `sudo ot-ctl child table`.

A Thread device then pairs like any Matter device, with _Settings > Devices
& services > Devices > Add device > Add Matter device_ in the Companion app,
not Android's own Matter scanner or Google Home, which want a Google border
router. The Bosch radiator thermostat [+M] pairs this way out of a factory
reset ([Zigbee](#zigbee) for its Zigbee mode).
