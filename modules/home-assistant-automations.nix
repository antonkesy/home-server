# automations declared here, next to the ones made in the ui
# (automations.yaml, modules/home-assistant.nix). these are read-only in the
# ui; change them here. each has an id, so its traces are kept

{
  config,
  lib,
  pkgs,
  settings,
  ...
}:

let
  cfg = config.services.home-assistant;
  e = import ./home-assistant-entities.nix settings.homeAssistant;

  inherit (e)
    radiatorPaused
    heatingComfort
    heatingNight
    heatingAway
    nightAt
    morningAt
    pauseDoor
    ;

  radiatorIs = state: {
    condition = "state";
    entity_id = e.radiator;
    inherit state;
  };
  setRadiator = mode: {
    action = "climate.set_hvac_mode";
    target.entity_id = e.radiator;
    data.hvac_mode = mode;
  };

  # the heating schedule: the radiator's target is the comfort temperature
  # while someone is home by day, the night one at night and the away one
  # while nobody is home, night or day. the three temperatures and the two
  # times are all on the dashboard. only the target is set, never the mode:
  # off stays off (as for the open door below)
  # away is the away switch on, or the person in any state but home, a zone
  # other than home too; unknown, as right after a restart, counts as home.
  # the night may also begin after midnight, before the morning; both at the
  # same time, there is none
  heatingTarget = ''
    {%- set away = is_state('${e.away}', 'on') or states('${e.person}') not in ['home', 'unknown', 'unavailable'] -%}
    {%- set m = today_at(states('${morningAt}')) -%}
    {%- set n = today_at(states('${nightAt}')) -%}
    {%- set night = (now() >= n or now() < m) if m < n else (n <= now() < m) -%}
    {{ states('${heatingAway}' if away else '${heatingNight}' if night else '${heatingComfort}') | float }}'';
  heatingSlider = name: icon: min: max: {
    inherit
      name
      icon
      min
      max
      ;
    step = 0.5;
    unit_of_measurement = "°C";
    mode = "slider";
  };

  # the scroll wheel by the bed: a setting per light, in the order of both
  # lists. each setting is three buttons to matter: turned one way, the other
  # way, and pressed. a press comes as an event, multi_press_<n> with n the
  # clicks. a turn is read from the buttons' current position sensors
  # (disabled until enabled, below): each goes to 1 as the turn starts and
  # again every half second while it lasts. the turn's own event, the steps
  # counted once it stops, comes late and is dropped above 8 steps.
  # turned, it changes the light's
  # brightness, a step at the start of a turn and one every half second
  # while it goes on, however fast; a click toggles the light, once the time
  # for a second click has passed. a setting without a light is free
  # per step, in percent
  brightnessStep = 10;

  wheelSetting =
    n:
    { entity, name }:
    let
      wheel = builtins.elemAt e.wheel (n - 1);
      # a click, or a double click, which the wheel only counts as one when
      # quick; slower, it comes as two clicks
      pressed = {
        condition = "template";
        value_template = "{{ trigger.id == 'press' and trigger.to_state.attributes.event_type in ['multi_press_1', 'multi_press_2'] }}";
      };
      turned = {
        condition = "trigger";
        id = [
          "clockwise"
          "counterclockwise"
        ];
      };
    in
    {
      id = "bed_wheel_setting_${toString n}";
      alias = "Bed wheel setting ${toString n} → ${name}";
      # a turn is a step every half second; none is dropped
      mode = "queued";
      max = 10;
      triggers = [
        {
          id = "press";
          trigger = "state";
          entity_id = wheel.press;
        }
        {
          id = "clockwise";
          trigger = "state";
          entity_id = wheel.clockwise;
          from = "0";
          to = "1";
        }
        {
          id = "counterclockwise";
          trigger = "state";
          entity_id = wheel.counterclockwise;
          from = "0";
          to = "1";
        }
      ];
      # an event entity's state is the time of its last event; the change to
      # or from unavailable, as around a restart, is no event
      conditions = [
        {
          condition = "template";
          value_template = "{{ trigger.id != 'press' or (trigger.from_state is not none and trigger.from_state.state != 'unavailable' and trigger.to_state.state not in ['unavailable', 'unknown']) }}";
        }
      ];
      actions = [
        {
          choose = [
            {
              conditions = [ pressed ];
              sequence = [
                {
                  action = "light.toggle";
                  target.entity_id = entity;
                }
              ];
            }
            # brightness, clockwise brighter; turned up, an off light comes
            # on, turned down to nothing, it goes off
            {
              conditions = [ turned ];
              sequence = [
                {
                  action = "light.turn_on";
                  target.entity_id = entity;
                  data.brightness_step_pct = "{{ (1 if trigger.id == 'clockwise' else -1) * ${toString brightnessStep} }}";
                }
              ];
            }
          ];
        }
      ];
    };

  # the position sensors the wheel's turns are read from come disabled; they
  # are enabled on every start, in the entity registry, for the settings in
  # use (a sensor that is not there yet is left to the integration)
  wheelSensors = builtins.concatMap (w: [
    w.clockwise
    w.counterclockwise
  ]) (lib.take (builtins.length e.lights) e.wheel);
  enableWheelSensors = pkgs.writeShellScript "hass-enable-wheel-sensors" ''
    f="${cfg.configDir}/.storage/core.entity_registry"
    [ -s "$f" ] || exit 0
    ${lib.getExe pkgs.jq} --argjson ids '${builtins.toJSON wheelSensors}' \
      '.data.entities |= map(if (.entity_id | IN($ids[])) and .disabled_by == "integration" then .disabled_by = null else . end)' \
      "$f" > "$f.new"
    mv "$f.new" "$f"
  '';
in
{
  systemd.services.home-assistant.preStart = lib.mkAfter ''
    ${enableWheelSensors}
  '';

  services.home-assistant.config = {
    # on while the radiator is off because its door stands open; it
    # lasts a restart (no initial value), so the door closed after one still
    # turns the radiator back on
    input_boolean = {
      "radiator_off_${pauseDoor.id}" = {
        name = "Radiator off for ${pauseDoor.name}";
        icon = "mdi:radiator-off";
      };
      # away by hand, for when the phone stays home or reports nothing; no
      # initial value either, so it stays on over a restart until turned off
      away = {
        name = "Away";
        icon = "mdi:home-export-outline";
      };
    };

    # no initial value, so a value set on the dashboard lasts a restart; the
    # very first start begins at the minimum
    input_number = {
      heating_comfort = heatingSlider "Heating comfort" "mdi:sun-thermometer" 15 25;
      heating_night_away = heatingSlider "Heating night" "mdi:snowflake-thermometer" 10 20;
      heating_away = heatingSlider "Heating away" "mdi:home-export-outline" 10 20;
    };
    # the same for the times; the first start begins at 00:00 for both, which
    # is no night at all
    input_datetime = {
      heating_night = {
        name = "Heating night from";
        icon = "mdi:weather-night";
        has_date = false;
        has_time = true;
      };
      heating_morning = {
        name = "Heating morning from";
        icon = "mdi:weather-sunset-up";
        has_date = false;
        has_time = true;
      };
    };

    "automation nixos" = [
      {
        # the target worked out anew on whatever could change it; setting
        # the one it already has does nothing
        id = "heating_schedule";
        alias = "Heating schedule";
        mode = "queued";
        triggers = [
          {
            trigger = "time";
            at = nightAt;
          }
          {
            trigger = "time";
            at = morningAt;
          }
          {
            trigger = "state";
            entity_id = e.person;
            to = "home";
          }
          # gone for 10 minutes, so a gps fix off for a moment changes nothing
          {
            trigger = "state";
            entity_id = e.person;
            not_to = [
              "home"
              "unknown"
              "unavailable"
            ];
            for = "00:10:00";
          }
          {
            trigger = "state";
            entity_id = [
              e.away
              heatingComfort
              heatingNight
              heatingAway
              nightAt
              morningAt
            ];
          }
          # back on the mesh, after a battery change or a restart
          {
            trigger = "state";
            entity_id = e.radiator;
            from = "unavailable";
          }
          {
            trigger = "homeassistant";
            event = "start";
          }
        ];
        conditions = [
          {
            condition = "template";
            value_template = "{{ has_value('${e.radiator}') }}";
          }
        ];
        actions = [
          {
            action = "climate.set_temperature";
            target.entity_id = e.radiator;
            data.temperature = heatingTarget;
          }
        ];
      }

      {
        # the radiator heats the outside otherwise. only when it was already
        # heating as the door opened: turned on while the door stands open,
        # it is left alone. on again when the door closes, but only if this
        # turned it off and nobody has turned it on since
        id = "radiator_off_${pauseDoor.id}_open";
        alias = "Radiator off while ${pauseDoor.name} open";
        # the door closed within the minute cancels the waiting run; opened
        # again, the minute starts over
        mode = "restart";
        triggers = [
          {
            id = "opened";
            trigger = "state";
            entity_id = pauseDoor.entity;
            # not from unavailable, as after a restart
            from = "off";
            to = "on";
          }
          {
            # from anything: a door closed during a restart comes back from
            # unavailable
            id = "closed";
            trigger = "state";
            entity_id = pauseDoor.entity;
            to = "off";
          }
        ];
        actions = [
          {
            choose = [
              {
                conditions = [
                  {
                    condition = "trigger";
                    id = "opened";
                  }
                  (radiatorIs "heat")
                ];
                sequence = [
                  { delay = "00:01:00"; }
                  # and still heating
                  (radiatorIs "heat")
                  (setRadiator "off")
                  {
                    action = "input_boolean.turn_on";
                    target.entity_id = radiatorPaused;
                  }
                ];
              }
              {
                conditions = [
                  {
                    condition = "trigger";
                    id = "closed";
                  }
                  {
                    condition = "state";
                    entity_id = radiatorPaused;
                    state = "on";
                  }
                ];
                sequence = [
                  {
                    action = "input_boolean.turn_off";
                    target.entity_id = radiatorPaused;
                  }
                  # still off; turned on by hand meanwhile, there is nothing
                  # to do
                  (radiatorIs "off")
                  (setRadiator "heat")
                ];
              }
            ];
          }
        ];
      }
    ]
    ++ builtins.genList (i: wheelSetting (i + 1) (builtins.elemAt e.lights i)) (
      builtins.length e.lights
    );
  };
}
