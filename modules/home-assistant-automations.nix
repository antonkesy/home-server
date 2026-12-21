# automations declared here, next to the ones made in the ui
# (automations.yaml, modules/home-assistant.nix). these are read-only in the
# ui; change them here. each has an id, so its traces are kept

let
  e = import ./home-assistant-entities.nix;

  radiatorPaused = "input_boolean.radiator_off_balcony_door";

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

  # the bed wheel: a setting per light. pressed, the light toggles; turned,
  # its brightness changes. pressed twice, turning changes its warmth
  # instead, for as long as the wheel keeps turning with no pause longer than
  # warmthWindow. setting 3 is free
  wheelLights = [
    {
      light = e.ceilingLamp;
      name = "Ceiling Lamp";
    }
    {
      light = e.globeLight;
      name = "Globe Light";
    }
  ];
  # per step turned
  brightnessStep = 5; # percent
  warmthStep = 150; # kelvin
  warmthWindow = "00:00:04";

  warmthTimer = n: "timer.bed_wheel_warmth_${toString n}";

  wheelSetting =
    n:
    { light, name }:
    let
      wheel = builtins.elemAt e.bedWheel (n - 1);
      timer = warmthTimer n;
      is = id: {
        condition = "trigger";
        inherit id;
      };
      turned = [
        "clockwise"
        "counterclockwise"
      ];
    in
    {
      id = "bed_wheel_setting_${toString n}";
      alias = "Bed wheel setting ${toString n} → ${name}";
      # a turn comes as several events in a row; none is dropped
      mode = "queued";
      max = 20;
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
        }
        {
          id = "counterclockwise";
          trigger = "state";
          entity_id = wheel.counterclockwise;
        }
      ];
      # an event entity's state is the time of its last event; the change to
      # or from unavailable, as around a restart, is no event
      conditions = [
        {
          condition = "template";
          value_template = "{{ trigger.from_state is not none and trigger.from_state.state != 'unavailable' and trigger.to_state.state not in ['unavailable', 'unknown'] }}";
        }
      ];
      actions = [
        {
          variables = {
            event = "{{ trigger.to_state.attributes.event_type }}";
            steps = "{{ trigger.to_state.attributes.event_type | replace('multi_press_', '') | int(1) }}";
            direction = "{{ 1 if trigger.id == 'clockwise' else -1 }}";
          };
        }
        {
          choose = [
            {
              conditions = [
                (is "press")
                {
                  condition = "template";
                  value_template = "{{ event == 'multi_press_1' }}";
                }
              ];
              sequence = [
                {
                  action = "light.toggle";
                  target.entity_id = light;
                }
              ];
            }
            {
              conditions = [
                (is "press")
                {
                  condition = "template";
                  value_template = "{{ event == 'multi_press_2' }}";
                }
              ];
              sequence = [
                {
                  action = "timer.start";
                  target.entity_id = timer;
                }
              ];
            }
            # warmth: clockwise warmer, so fewer kelvin; kept within what the
            # light can do, and no lower than 2000 K, as the ceiling lamp
            # reports a minimum of 15 K
            {
              conditions = [
                (is turned)
                {
                  condition = "state";
                  entity_id = timer;
                  state = "active";
                }
                {
                  condition = "state";
                  entity_id = light;
                  state = "on";
                }
              ];
              sequence = [
                # the window starts over with every step
                {
                  action = "timer.start";
                  target.entity_id = timer;
                }
                {
                  action = "light.turn_on";
                  target.entity_id = light;
                  data.color_temp_kelvin = ''
                    {%- set lo = [state_attr('${light}', 'min_color_temp_kelvin') | int(2000), 2000] | max -%}
                    {%- set hi = state_attr('${light}', 'max_color_temp_kelvin') | int(6500) -%}
                    {%- set k = state_attr('${light}', 'color_temp_kelvin') | int(3000) -%}
                    {{ [[k - direction * steps * ${toString warmthStep}, lo] | max, hi] | min }}'';
                }
              ];
            }
            # brightness; turned up, an off light comes on, turned down to
            # nothing, it goes off
            {
              conditions = [
                (is turned)
              ];
              sequence = [
                {
                  action = "light.turn_on";
                  target.entity_id = light;
                  data.brightness_step_pct = "{{ direction * steps * ${toString brightnessStep} }}";
                }
              ];
            }
          ];
        }
      ];
    };
in
{
  services.home-assistant.config = {
    # on while the radiator is off because the balcony door stands open; it
    # lasts a restart (no initial value), so the door closed after one still
    # turns the radiator back on
    input_boolean.radiator_off_balcony_door = {
      name = "Radiator off for balcony door";
      icon = "mdi:radiator-off";
    };

    # the bed wheel's warmth windows, one per setting
    timer = builtins.listToAttrs (
      builtins.genList (i: {
        name = "bed_wheel_warmth_${toString (i + 1)}";
        value = {
          name = "Bed wheel setting ${toString (i + 1)} warmth";
          duration = warmthWindow;
        };
      }) (builtins.length wheelLights)
    );

    "automation nixos" = [
      {
        # the radiator heats the balcony otherwise. only when it was already
        # heating as the door opened: turned on while the door stands open,
        # it is left alone. on again when the door closes, but only if this
        # turned it off and nobody has turned it on since
        id = "radiator_off_balcony_door_open";
        alias = "Radiator off while balcony door open";
        # the door closed within the minute cancels the waiting run; opened
        # again, the minute starts over
        mode = "restart";
        triggers = [
          {
            id = "opened";
            trigger = "state";
            entity_id = e.balconyDoor;
            # not from unavailable, as after a restart
            from = "off";
            to = "on";
          }
          {
            # from anything: a door closed during a restart comes back from
            # unavailable
            id = "closed";
            trigger = "state";
            entity_id = e.balconyDoor;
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
    ++ builtins.genList (i: wheelSetting (i + 1) (builtins.elemAt wheelLights i)) (
      builtins.length wheelLights
    );
  };
}
