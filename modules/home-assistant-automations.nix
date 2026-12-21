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
    ];
  };
}
