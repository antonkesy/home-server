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

  # the bed wheel: a setting per light. turned, it changes the light's
  # brightness; a click toggles the light. setting 3 is free. the wheel
  # sends a turn's steps in one go, about half a second after it stops, and
  # a click only once the time for a second one has passed; the light
  # follows from there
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
  # per step turned, in percent
  brightnessStep = 5;

  wheelSetting =
    n:
    { light, name }:
    let
      wheel = builtins.elemAt e.bedWheel (n - 1);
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
            # the steps turned, negative counterclockwise
            steps = "{{ (1 if trigger.id == 'clockwise' else -1) * (trigger.to_state.attributes.event_type | replace('multi_press_', '') | int(1)) }}";
          };
        }
        {
          choose = [
            {
              conditions = [ pressed ];
              sequence = [
                {
                  action = "light.toggle";
                  target.entity_id = light;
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
                  target.entity_id = light;
                  data.brightness_step_pct = "{{ steps * ${toString brightnessStep} }}";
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
