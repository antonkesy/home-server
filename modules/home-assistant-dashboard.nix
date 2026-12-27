{
  config,
  lib,
  pkgs,
  ...
}:

# home assistant's start page, a sections dashboard by room. made only of
# cards home assistant ships, so nothing extra is loaded in the browser. it is
# read-only in the ui ("edit dashboard" is greyed out); change it here. the
# devices' ids are in home-assistant-entities.nix

let
  cfg = config.services.home-assistant;

  # the dashboard's url path; home assistant wants a dash in it
  urlPath = "dashboard-home";

  e = import ./home-assistant-entities.nix;

  # helpers for the cards used over and over
  heading = text: icon: badges: {
    type = "heading";
    heading = text;
    inherit icon;
    badges = map (entity: {
      type = "entity";
      inherit entity;
      show_state = true;
      show_icon = true;
    }) badges;
  };
  # a small heading inside a section, between groups of cards
  subheading = text: {
    type = "heading";
    heading = text;
    heading_style = "subtitle";
  };
  tile =
    entity: name: extra:
    {
      type = "tile";
      inherit entity name;
    }
    // extra;
  # shown only while the entity is in the given state
  onlyWhen = state: entity: [
    {
      condition = "state";
      inherit entity state;
    }
  ];
  onlyUnless = state: entity: [
    {
      condition = "state";
      inherit entity;
      state_not = state;
    }
  ];
  brightness = [ { type = "light-brightness"; } ];
  trend = [ { type = "trend-graph"; } ];
  slider = [
    {
      type = "numeric-input";
      style = "slider";
    }
  ];

  # the devices on batteries someone has to change; the vacuum and the phone
  # charge themselves
  batteries = [
    {
      entity = "sensor.radiator_thermostat_ii_m_battery_2";
      name = "Radiator";
    }
    {
      entity = "sensor.timmerflotte_temp_hmd_sensor_battery_3";
      name = "Bedroom sensor";
    }
    {
      entity = "sensor.timmerflotte_temp_hmd_sensor_battery";
      name = "Kitchen sensor";
    }
    {
      entity = "sensor.timmerflotte_temp_hmd_sensor_battery_2";
      name = "Bathroom sensor";
    }
    {
      entity = "sensor.timmerflotte_temp_hmd_sensor_battery_4";
      name = "Entrance sensor";
    }
    {
      entity = "sensor.myggbett_door_window_sensor_battery";
      name = "Balcony door";
    }
    {
      entity = "sensor.myggbett_door_window_sensor_battery_2";
      name = "Kitchen window";
    }
    {
      entity = "sensor.myggbett_door_window_sensor_battery_3";
      name = "Front door";
    }
    {
      entity = "sensor.myggbett_door_window_sensor_battery_5";
      name = "Kitchen door";
    }
    {
      entity = "sensor.myggbett_door_window_sensor_battery_6";
      name = "Bathroom door";
    }
    {
      entity = "sensor.myggbett_door_window_sensor_battery_4";
      name = "Connecting door";
    }
    {
      entity = "sensor.klippbok_water_leak_sensor_battery";
      name = "Water leak sensor";
    }
    {
      entity = "sensor.bilresa_dual_button_battery_2";
      name = "Room switch";
    }
    {
      entity = "sensor.bilresa_scroll_wheel_battery_2";
      name = "Scroll wheel";
    }
  ];

  # the ways out; the doors inside stand open most of the day, so they get no
  # badge and do not count in the greeting
  openings = [
    {
      entity = e.balconyDoor;
      name = "Balcony door";
    }
    {
      entity = e.kitchenWindow;
      name = "Kitchen window";
    }
    {
      entity = e.frontDoor;
      name = "Front door";
    }
  ];

  # one entry per room with a temperature and humidity sensor, for the tiles
  # and the graphs
  rooms = [
    {
      name = "Living & Bedroom";
      temp = e.bedroomTemp;
      humidity = e.bedroomHumidity;
      dewPoint = e.bedroomDewPoint;
    }
    {
      name = "Kitchen";
      temp = e.kitchenTemp;
      humidity = e.kitchenHumidity;
      dewPoint = e.kitchenDewPoint;
    }
    {
      name = "Bathroom";
      temp = e.bathroomTemp;
      humidity = e.bathroomHumidity;
      dewPoint = e.bathroomDewPoint;
    }
    {
      name = "Entrance";
      temp = e.entranceTemp;
      humidity = e.entranceHumidity;
      dewPoint = e.entranceDewPoint;
    }
  ];
  roomGraph = title: key: {
    type = "history-graph";
    inherit title;
    hours_to_show = 24;
    entities = map (r: {
      entity = r.${key};
      inherit (r) name;
    }) rooms;
  };

  # the air monitor's own verdict on the air, mostly its co2; from poor on
  # it is worth airing
  badAir = [
    "poor"
    "very_poor"
    "extremely_poor"
  ];

  # the energy and cost cards' periods, from the start of the day, month or
  # year to now
  periods = [
    {
      period = "day";
      name = "Today";
    }
    {
      period = "month";
      name = "This month";
    }
    {
      period = "year";
      name = "This year";
    }
  ];
  statistic =
    entity: p: extra:
    {
      type = "statistic";
      inherit entity;
      inherit (p) name;
      stat_type = "change";
      period.calendar.period = p.period;
    }
    // extra;
  usedIn = p: statistic e.plugsEnergy p { icon = "mdi:lightning-bolt"; };
  # the cost's unit is EUR; the euro sign reads better
  costIn =
    p:
    statistic e.plugsCost p {
      icon = "mdi:currency-eur";
      unit = "€";
    };

  # markdown here turns every line break into one, so a paragraph is one line
  greeting = ''
    {%- set h = now().hour -%}
    {%- set name = (state_attr('${e.person}', 'friendly_name') or 'there').split(' ')[0] -%}
    {%- set lights = states.light | selectattr('state', 'eq', 'on') | list | count -%}
    {%- set open = [ ${
      lib.concatMapStringsSep ", " (o: "'${o.entity}'") openings
    } ] | select('is_state', 'on') | list | count -%}
    ## {{ 'Good morning' if 5 <= h < 12 else 'Good afternoon' if 12 <= h < 18 else 'Good evening' if 18 <= h < 23 else 'Good night' }}, {{ name }}
    {{ state_attr('${e.weather}', 'temperature') | float(0) | round(0) | int }} °C and {{ states('${e.weather}') | replace('-', ' ') | replace('partlycloudy', 'partly cloudy') }} outside, {{ states('${e.bedroomTemp}') | float(0) | round(1) }} °C inside. {{ 'No lights on' if lights == 0 else (lights ~ ' light' ~ ('s' if lights > 1 else ''') ~ ' on') }}, {{ 'everything closed' if open == 0 else (open ~ ' window' ~ ('s' if open > 1 else ''') ~ ' or door open') }}.
  '';

  # by what things do rather than by room
  home = {
    title = "Home";
    path = "home";
    icon = "mdi:home";
    type = "sections";
    max_columns = 4;
    dense_section_placement = true;

    # along the top; most only appear when something needs a look
    badges = [
      # where the phone is, and in its place "Away" while the away switch is
      # on (home-assistant-automations.nix), the person's state being the
      # phone's alone
      {
        type = "entity";
        entity = e.person;
        show_name = false;
        visibility = onlyUnless "on" e.away;
      }
      {
        type = "entity";
        entity = e.person;
        name = "Away";
        icon = "mdi:home-export-outline";
        color = "deep-orange";
        show_name = true;
        show_state = false;
        visibility = onlyWhen "on" e.away;
      }
      {
        type = "entity";
        entity = e.weather;
        state_content = [
          "state"
          "temperature"
        ];
      }
      {
        type = "entity";
        entity = e.radiator;
        name = "Heating";
        state_content = [
          "hvac_action"
          "current_temperature"
        ];
      }
    ]
    ++ map (o: {
      type = "entity";
      inherit (o) entity name;
      color = "red";
      visibility = onlyWhen "on" o.entity;
    }) openings
    ++ [
      {
        type = "entity";
        entity = e.waterLeak;
        name = "Water leak";
        color = "red";
        visibility = onlyWhen "on" e.waterLeak;
      }
      {
        type = "entity";
        entity = e.co2;
        name = "Time to air";
        icon = "mdi:window-open-variant";
        color = "orange";
        visibility = [
          {
            condition = "state";
            entity = e.airQuality;
            state = badAir;
          }
        ];
      }
      {
        type = "entity";
        entity = e.vacuum;
        visibility = onlyUnless "docked" e.vacuum;
      }
      {
        type = "entity";
        entity = "sensor.stephan_vacuum_error";
        name = "Stephan";
        color = "red";
        visibility = onlyUnless "none" "sensor.stephan_vacuum_error";
      }
      {
        type = "entity";
        entity = "binary_sensor.archer_be550_wan_status";
        name = "Internet";
        color = "red";
        visibility = onlyWhen "off" "binary_sensor.archer_be550_wan_status";
      }
      {
        type = "entity";
        entity = e.pihole;
        name = "Ad blocking off";
        icon = "mdi:shield-off-outline";
        color = "orange";
        show_state = false;
        visibility = onlyWhen "off" e.pihole;
      }
    ];

    sections = [
      # a row is as tall as its tallest section, so each row holds ones of
      # about the same height: the short ones first, then heating, climate,
      # doors and power, then the graphs, cleaning and energy
      {
        type = "grid";
        column_span = 2;
        cards = [
          {
            type = "markdown";
            text_only = true;
            content = greeting;
          }
          # away by hand (home-assistant-automations.nix): a tap turns it on,
          # and it stays on until tapped again
          (tile e.away "Away" {
            color = "deep-orange";
            tap_action.action = "toggle";
            icon_tap_action.action = "toggle";
          })
          {
            type = "weather-forecast";
            entity = e.weather;
            show_current = true;
            show_forecast = true;
            forecast_type = "hourly";
          }
          # one tile per battery below 20 %, none while all are fine; an
          # entity-filter card left an empty box in the section when empty
        ]
        ++ map (
          b:
          tile b.entity b.name {
            color = "red";
            visibility = [
              {
                condition = "numeric_state";
                inherit (b) entity;
                below = 20;
              }
            ];
          }
        ) batteries;
      }

      {
        type = "grid";
        cards = [
          (heading "Lights" "mdi:lightbulb-group" [ ])
          (tile e.ceilingLamp "Ceiling Lamp" { features = brightness; })
          (tile e.globeLight "Globe Light" { features = brightness; })
        ];
      }

      {
        type = "grid";
        cards = [
          (heading "Network" "mdi:router-wireless" [
            "binary_sensor.archer_be550_wan_status"
          ])
          (tile "sensor.archer_be550_download_speed" "Download" { features = trend; })
          (tile "sensor.archer_be550_upload_speed" "Upload" { features = trend; })
          (subheading "Pi-hole")
          # a tap turns blocking off until tapped again; the others turn it
          # off for a while, for a site that breaks with it on, and pi-hole
          # turns itself on again after
          (tile e.pihole "Ad blocking" {
            icon = "mdi:shield-check-outline";
            tap_action.action = "toggle";
            icon_tap_action.action = "toggle";
          })
        ]
        ++
          map
            (
              p:
              let
                pause = {
                  action = "perform-action";
                  perform_action = "pi_hole.disable";
                  target.entity_id = e.pihole;
                  data.duration = p.duration;
                };
              in
              tile e.pihole "Pause ${p.name}" {
                icon = "mdi:timer-pause-outline";
                hide_state = true;
                tap_action = pause;
                icon_tap_action = pause;
              }
            )
            [
              {
                name = "5 min";
                duration = "00:05:00";
              }
              {
                name = "15 min";
                duration = "00:15:00";
              }
              {
                name = "1 h";
                duration = "01:00:00";
              }
            ];
      }

      {
        type = "grid";
        cards = [
          (heading "Heating" "mdi:radiator" [ e.radiatorTemp ])
          {
            type = "thermostat";
            entity = e.radiator;
            name = "Radiator";
            features = [
              {
                type = "climate-hvac-modes";
                hvac_modes = [
                  "heat"
                  "off"
                ];
              }
            ];
          }
          # off for the open balcony door (home-assistant-automations.nix)
          (tile "input_boolean.radiator_off_balcony_door" "Off for the balcony door" {
            color = "orange";
            visibility = onlyWhen "on" "input_boolean.radiator_off_balcony_door";
          })
          # the heating schedule (home-assistant-automations.nix): its three
          # targets, and when the night begins and ends; a tap on a time
          # opens its picker
          (subheading "Schedule")
          (tile "input_number.heating_comfort" "Comfort" { features = slider; })
          (tile "input_number.heating_night_away" "Night" { features = slider; })
          (tile "input_number.heating_away" "Away" { features = slider; })
          (tile "input_datetime.heating_night" "Night from" { })
          (tile "input_datetime.heating_morning" "Morning from" { })
        ];
      }

      {
        type = "grid";
        cards = [
          (heading "Climate" "mdi:thermometer" [ ])
          (subheading "Temperature")
        ]
        ++ map (r: tile r.temp r.name { }) rooms
        ++ [ (subheading "Humidity") ]
        ++ map (r: tile r.humidity r.name { }) rooms
        ++ [
          (subheading "Air")
          (tile e.airQuality "Air quality" { })
          (tile e.co2 "CO₂" { features = trend; })
          (tile e.pm25 "PM2.5" { })
        ];
      }

      {
        type = "grid";
        cards = [
          (heading "Doors & windows" "mdi:door" [ ])
          (tile e.frontDoor "Front Door" { })
          (tile e.balconyDoor "Balcony Door" { })
          (tile e.kitchenWindow "Kitchen Window" { })
          (subheading "Inside")
          (tile e.connectingDoor "Connecting Door" { })
          (tile e.kitchenDoor "Kitchen Door" { })
          (tile e.bathroomDoor "Bathroom Door" { })
          (subheading "Water")
          (tile e.waterLeak "Under the bathroom sink" { })
        ];
      }

      # the plugs' switches are left out on purpose: a tap would cut a wash,
      # or the home lab
      {
        type = "grid";
        cards = [
          (heading "Power" "mdi:flash" [ ])
          # every plug together, so what all of them draw
          (tile e.plugsPower "All plugs" {
            icon = "mdi:power-socket-de";
            features = trend;
          })
          (subheading "By device")
        ]
        ++ map (
          c:
          tile c.power c.name {
            inherit (c) icon;
            features = trend;
          }
        ) e.consumers;
      }

      {
        type = "grid";
        column_span = 2;
        cards = [
          (heading "Climate history" "mdi:chart-line" [ ])
          (roomGraph "Temperature" "temp")
          (roomGraph "Humidity" "humidity")
          # close to the temperature of a cold window or wall, water
          # condenses there
          (roomGraph "Dew point" "dewPoint")
          {
            type = "history-graph";
            title = "CO₂";
            hours_to_show = 24;
            entities = [
              {
                entity = e.co2;
                name = "Living & Bedroom";
              }
            ];
          }
        ];
      }

      {
        type = "grid";
        cards = [
          (heading "Cleaning" "mdi:robot-vacuum" [
            "sensor.stephan_battery"
          ])
          (tile e.vacuum "Stephan" {
            state_content = [
              "state"
              "fan_speed"
            ];
            features = [
              {
                type = "vacuum-commands";
                commands = [
                  "start_pause"
                  "stop"
                  "return_home"
                ];
              }
            ];
          })
          (tile "select.stephan_cleaning_mode" "Mode" {
            features = [ { type = "select-options"; } ];
          })
          # while a run is on
          (tile "sensor.stephan_cleaning_progress" "Progress" {
            visibility = onlyWhen "on" "binary_sensor.stephan_cleaning";
          })
          (tile "sensor.stephan_current_room" "Room" {
            visibility = onlyWhen "on" "binary_sensor.stephan_cleaning";
          })
          # what needs a hand at the dock
          (tile "binary_sensor.stephan_water_shortage" "Water low" {
            visibility = onlyWhen "on" "binary_sensor.stephan_water_shortage";
          })
          (tile "binary_sensor.stephan_dock_clean_water_box" "Clean water tank" {
            visibility = onlyWhen "on" "binary_sensor.stephan_dock_clean_water_box";
          })
          (tile "binary_sensor.stephan_dock_dirty_water_box" "Dirty water tank" {
            visibility = onlyWhen "on" "binary_sensor.stephan_dock_dirty_water_box";
          })
          (tile "sensor.stephan_vacuum_error" "Error" {
            visibility = onlyUnless "none" "sensor.stephan_vacuum_error";
          })
          (tile "sensor.stephan_dock_dock_error" "Dock error" {
            visibility = onlyUnless "ok" "sensor.stephan_dock_dock_error";
          })
          {
            type = "picture-entity";
            entity = e.vacuumMap;
            show_name = false;
            show_state = false;
          }
        ];
      }

      {
        type = "grid";
        cards = [
          (heading "Energy" "mdi:lightning-bolt" [ ])
        ]
        # all the plugs' energy and what it cost, today, this month and this
        # year; the energy panel has the same by day, week, month and year
        ++ lib.concatMap (p: [
          (usedIn p)
          (costIn p)
        ]) periods
        ++ [
          {
            type = "statistics-graph";
            title = "Per day";
            chart_type = "bar";
            period = "day";
            days_to_show = 7;
            stat_types = [ "change" ];
            entities = map (c: {
              entity = c.energy;
              inherit (c) name;
            }) e.consumers;
          }
        ];
      }
    ];
  };

  # the things looked at now and then rather than every day
  maintenance = {
    title = "Maintenance";
    path = "maintenance";
    icon = "mdi:wrench";
    type = "sections";
    max_columns = 4;
    sections = [
      {
        type = "grid";
        cards = [
          (heading "Batteries" "mdi:battery" [ ])
        ]
        ++ map (b: tile b.entity b.name { }) batteries
        ++ [
          (tile "sensor.stephan_battery" "Stephan" { })
          (tile "sensor.pixel_9a_battery_level" "Pixel 9a" { })
        ];
      }
      {
        type = "grid";
        cards = [
          (heading "Stephan" "mdi:robot-vacuum" [ ])
          (tile "sensor.stephan_main_brush_time_left" "Main brush" { })
          (tile "sensor.stephan_side_brush_time_left" "Side brush" { })
          (tile "sensor.stephan_filter_time_left" "Filter" { })
          (tile "sensor.stephan_sensor_time_left" "Sensors" { })
          (tile "sensor.stephan_dock_strainer_time_left" "Dock strainer" { })
          (subheading "Dock")
          (tile "switch.stephan_dock_dust_emptying" "Dust emptying" { })
          (tile "switch.stephan_dock_mop_washing" "Mop washing" { })
          (tile "switch.stephan_dock_mop_drying" "Mop drying" { })
          (tile "switch.stephan_do_not_disturb" "Do not disturb" { })
          (subheading "Last run")
          (tile "sensor.stephan_last_clean_end" "Finished" { })
          (tile "sensor.stephan_cleaning_area" "Area" { })
          (tile "sensor.stephan_total_cleaning_count" "Runs" { })
        ];
      }
      {
        type = "grid";
        cards = [
          (heading "Updates" "mdi:update" [ ])
          # only the devices with an update waiting. a device paired again
          # leaves its old entity behind, unavailable; the one listed is the
          # one that reports
          {
            type = "entity-filter";
            card.type = "entities";
            entities = [
              "update.radiator_thermostat_ii_m_firmware_2"
              "update.timmerflotte_temp_hmd_sensor_firmware"
              "update.timmerflotte_temp_hmd_sensor_firmware_2"
              "update.timmerflotte_temp_hmd_sensor_firmware_3"
              "update.timmerflotte_temp_hmd_sensor_firmware_4"
              "update.alpstuga_air_quality_monitor_firmware"
              "update.myggbett_door_window_sensor_firmware"
              "update.myggbett_door_window_sensor_firmware_2"
              "update.myggbett_door_window_sensor_firmware_3"
              "update.myggbett_door_window_sensor_firmware_4"
              "update.myggbett_door_window_sensor_firmware_5"
              "update.myggbett_door_window_sensor_firmware_6"
              "update.klippbok_water_leak_sensor_firmware"
              "update.bilresa_dual_button_firmware_2"
              "update.bilresa_scroll_wheel_firmware_2"
              "update.grillplats_plug_firmware"
              "update.grillplats_plug_firmware_2"
              "update.grillplats_plug_firmware_3"
              "update.grillplats_plug_firmware_4"
              "update.grillplats_plug_firmware_5"
              "update.grillplats_plug_firmware_6"
              "update.grillplats_plug_firmware_7"
              "update.grillplats_plug_firmware_8"
              "update.grillplats_plug_firmware_9"
              "update.grillplats_plug_firmware_10"
              "update.h60a1_firmware"
              "update.kajplats_e27_cws_globe_1055lm_firmware"
            ];
            state_filter = [ "on" ];
            show_empty = true;
          }
          (subheading "Backup")
          (tile "sensor.backup_last_successful_automatic_backup" "Last backup" { })
          (tile "sensor.backup_next_scheduled_automatic_backup" "Next backup" { })
        ];
      }
      {
        type = "grid";
        cards = [
          (heading "Automations" "mdi:robot" [ ])
          (tile "automation.toggle_living_room_light" "Room switch → Ceiling Lamp" { })
          (tile "automation.globe_light_toggle" "Room switch → Globe Light" { })
          (tile "automation.radiator_off_while_balcony_door_open" "Balcony door → Radiator off & on" { })
          (tile "automation.heating_schedule" "Heating schedule" { })
          (tile "automation.bed_wheel_setting_1_ceiling_lamp" "Bed wheel 1 → Ceiling Lamp" { })
          (tile "automation.bed_wheel_setting_2_globe_light" "Bed wheel 2 → Globe Light" { })
          (subheading "Sun")
          (tile "sensor.sun_next_rising" "Sunrise" { })
          (tile "sensor.sun_next_setting" "Sunset" { })
        ];
      }
    ];
  };

  # the page a browser lands on, for everyone who has not picked another in
  # their profile. the frontend keeps it in this store, next to the onboarding
  # flags; only the one key is set, the rest is left as it is
  setDefault = pkgs.writeShellScript "hass-default-dashboard" ''
    f="${cfg.configDir}/.storage/frontend.system_data"
    if [ -s "$f" ]; then
      ${lib.getExe pkgs.jq} --arg p ${urlPath} '.data.core.default_panel = $p' "$f" > "$f.new"
    else
      ${lib.getExe pkgs.jq} -n --arg p ${urlPath} \
        '{version: 1, minor_version: 1, key: "frontend.system_data", data: {core: {default_panel: $p}}}' > "$f.new"
    fi
    mv "$f.new" "$f"
  '';
in
{
  services.home-assistant = {
    lovelaceConfig = {
      title = "Home";
      views = [
        home
        maintenance
      ];
    };
    # in place of the module's own entry at /nixos-lovelace. not titled home:
    # that is the frontend's built-in area page, also in the sidebar
    config.lovelace.dashboards = {
      nixos-lovelace = null;
      ${urlPath} = {
        mode = "yaml";
        filename = "ui-lovelace.yaml";
        title = "Overview";
        icon = "mdi:home-variant";
        show_in_sidebar = true;
      };
    };
  };

  systemd.services.home-assistant.preStart = lib.mkAfter ''
    ${setDefault}
  '';
}
