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
  workDesk = "switch.grillplats_plug";
  workDeskPower = "sensor.grillplats_plug_power";
  workDeskEnergy = "sensor.grillplats_plug_energy";
  balconyDoor = "binary_sensor.myggbett_door_window_sensor_door";
  radiator = "climate.radiator_thermostat_ii_m_2";
  # measured at the valve, so warmer than the room while it heats
  radiatorTemp = "sensor.radiator_thermostat_ii_m_temperature_2";
  bedroomTemp = "sensor.timmerflotte_temp_hmd_sensor_temperature_3";
  bedroomHumidity = "sensor.timmerflotte_temp_hmd_sensor_humidity_3";
  # the scroll wheel by the bed, one entry per setting (the dots on its
  # front). each setting is three buttons to matter: turned one way, the
  # other way, and pressed. a turn comes as multi_press_<n>, n the steps
  # turned; a press as multi_press_<n>, n the clicks. paired a second time,
  # hence the _2
  bedWheel =
    map
      (first: {
        clockwise = "event.bilresa_scroll_wheel_button_${toString first}_2";
        counterclockwise = "event.bilresa_scroll_wheel_button_${toString (first + 1)}_2";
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

  # the washing machine's plug is left on; its power says whether it runs
  washingMachinePower = "sensor.grillplats_plug_power_2";
  washingMachineEnergy = "sensor.grillplats_plug_energy_2";
  bathroomTemp = "sensor.timmerflotte_temp_hmd_sensor_temperature_2";
  bathroomHumidity = "sensor.timmerflotte_temp_hmd_sensor_humidity_2";

  vacuum = "vacuum.stephan";
  vacuumMap = "image.stephan_1225";
}
