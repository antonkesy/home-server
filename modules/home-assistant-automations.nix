# automations declared here, next to the ones made in the ui
# (automations.yaml, modules/home-assistant.nix). these are read-only in the
# ui; change them here. each has an id, so its traces are kept

let
  e = import ./home-assistant-entities.nix;
in
{
  services.home-assistant.config."automation nixos" = [
    {
      # the radiator heats the balcony otherwise. only when it was already
      # heating as the door opened: turned on while the door stands open, it
      # is left alone. not turned back on once the door closes
      id = "radiator_off_balcony_door_open";
      alias = "Radiator off while balcony door open";
      # the door opened again starts the minute over
      mode = "restart";
      triggers = [
        {
          trigger = "state";
          entity_id = e.balconyDoor;
          # not from unavailable, as after a restart
          from = "off";
          to = "on";
        }
      ];
      conditions = [
        {
          condition = "state";
          entity_id = e.radiator;
          state = "heat";
        }
      ];
      actions = [
        {
          wait_for_trigger = [
            {
              trigger = "state";
              entity_id = e.balconyDoor;
              to = "off";
            }
          ];
          timeout = "00:01:00";
          continue_on_timeout = true;
        }
        # closed within the minute
        {
          condition = "template";
          value_template = "{{ wait.trigger is none }}";
        }
        # and still heating
        {
          condition = "state";
          entity_id = e.radiator;
          state = "heat";
        }
        {
          action = "climate.set_hvac_mode";
          target.entity_id = e.radiator;
          data.hvac_mode = "off";
        }
      ];
    }
  ];
}
