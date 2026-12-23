# the devices, by what they are rather than by their ids; for the dashboard
# (home-assistant-dashboard.nix) and the automations
# (home-assistant-automations.nix).
#
# the entity ids are the ones the integrations gave the devices when they
# were paired. a device paired again gets a new id, with a _2 suffix, and what
# uses it then finds "entity not available" until the id here is updated
{
  person = "person.anton_kesy";
  weather = "weather.forecast_home";

  # living room and bedroom are one room, a wardrobe between them; one
  # radiator heats both, and the bedroom's sensor reads the air of both
  ceilingLamp = "light.h60a1";
  globeLight = "light.kajplats_e27_cws_globe_1055lm";
  # the work desk's plug feeds the whole desk, the home lab's plug among it:
  # its power is the pc and the home lab together (the pc alone is worked out
  # in home-assistant-sensors.nix). no switch of either plug is on the
  # dashboard: switched off, the work desk's takes the home lab with it
  deskPower = "sensor.grillplats_plug_power";
  homeLabPower = "sensor.grillplats_plug_power_3";
  homeLabEnergy = "sensor.grillplats_plug_energy_3";
  balconyDoor = "binary_sensor.myggbett_door_window_sensor_door";
  radiator = "climate.radiator_thermostat_ii_m_2";
  # measured at the valve, so warmer than the room while it heats
  radiatorTemp = "sensor.radiator_thermostat_ii_m_temperature_2";
  bedroomTemp = "sensor.timmerflotte_temp_hmd_sensor_temperature_3";
  bedroomHumidity = "sensor.timmerflotte_temp_hmd_sensor_humidity_3";
  # the scroll wheel by the bed, one entry per setting (the dots on its
  # front). each setting is three buttons to matter: turned one way, the
  # other way, and pressed. a press comes as an event, multi_press_<n> with n
  # the clicks. a turn is read from the buttons' current position sensors
  # (disabled until enabled, see home-assistant-automations.nix): each goes
  # to 1 as the turn starts and again every half second while it lasts. the
  # turn's own event, the steps counted once it stops, comes late and is
  # dropped above 8 steps. paired a second time, hence the _2
  bedWheel =
    map
      (first: {
        clockwise = "sensor.bilresa_scroll_wheel_current_switch_position_${toString first}_2";
        counterclockwise = "sensor.bilresa_scroll_wheel_current_switch_position_${toString (first + 1)}_2";
        press = "event.bilresa_scroll_wheel_button_${toString (first + 2)}_2";
      })
      [
        1
        4
        7
      ];

  kitchenWindow = "binary_sensor.myggbett_door_window_sensor_door_2";
  kitchenTemp = "sensor.timmerflotte_temp_hmd_sensor_temperature";
  kitchenHumidity = "sensor.timmerflotte_temp_hmd_sensor_humidity";

  # the washing machine's plug is left on; its power says whether it runs.
  # it is plugged into the bathroom's own plug, which feeds the whole
  # bathroom, the charger among it: the charger alone is worked out in
  # home-assistant-sensors.nix. no switch of either plug is on the dashboard:
  # a tap would cut a wash
  washingMachinePower = "sensor.grillplats_plug_power_2";
  washingMachineEnergy = "sensor.grillplats_plug_energy_2";
  bathroomAllPower = "sensor.grillplats_plug_power_8";
  bathroomTemp = "sensor.timmerflotte_temp_hmd_sensor_temperature_2";
  bathroomHumidity = "sensor.timmerflotte_temp_hmd_sensor_humidity_2";

  # worked out from others (home-assistant-sensors.nix); their ids come from
  # the names there. the dew point from each room's temperature and humidity
  bedroomDewPoint = "sensor.bedroom_dew_point";
  kitchenDewPoint = "sensor.kitchen_dew_point";
  bathroomDewPoint = "sensor.bathroom_dew_point";
  # the work desk less the home lab
  workDeskPcPower = "sensor.work_desk_pc_power";
  workDeskPcEnergy = "sensor.work_desk_pc_energy";
  # the bathroom less the washing machine
  bathroomChargerPower = "sensor.bathroom_charger_power";
  bathroomChargerEnergy = "sensor.bathroom_charger_energy";

  vacuum = "vacuum.stephan";
  vacuumMap = "image.stephan_1225";
}
