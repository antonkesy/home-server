# sensors home assistant works out from others, declared here

{ lib, ... }:

let
  e = import ./home-assistant-entities.nix;

  # within this of its dew point, the air is damp enough to condense on a
  # cold window or wall: about 72 % humidity at 20 °C
  dampSpread = 5; # °C

  # the rooms with a temperature and humidity sensor; the ids of what is
  # worked out for each come from the names, as in e.<room>DewPoint and
  # e.<room>Damp
  rooms = [
    {
      name = "Bedroom";
      temp = e.bedroomTemp;
      humidity = e.bedroomHumidity;
    }
    {
      name = "Kitchen";
      temp = e.kitchenTemp;
      humidity = e.kitchenHumidity;
    }
    {
      name = "Bathroom";
      temp = e.bathroomTemp;
      humidity = e.bathroomHumidity;
    }
  ];

  slug = name: builtins.replaceStrings [ " " ] [ "_" ] (lib.toLower name);

  # the dew point, by the magnus formula (b = 17.62, c = 243.12 °C, good to
  # about 0.1 °C between -45 and 60 °C): the temperature at which the air's
  # water would condense
  dewPoint =
    {
      name,
      temp,
      humidity,
    }:
    {
      name = "${name} dew point";
      unique_id = "${slug name}_dew_point";
      device_class = "temperature";
      state_class = "measurement";
      unit_of_measurement = "°C";
      state = ''
        {%- set t = states('${temp}') | float -%}
        {%- set g = log(states('${humidity}') | float / 100) + 17.62 * t / (243.12 + t) -%}
        {{ (243.12 * g / (17.62 - g)) | round(1) }}'';
      availability = "{{ has_value('${temp}') and states('${humidity}') | float(0) > 0 }}";
    };

  # on while the room's air is near its dew point; off only once it has been
  # drier for 10 minutes, so it does not flicker at the edge
  damp =
    { name, temp, ... }:
    let
      dew = "sensor.${slug name}_dew_point";
    in
    {
      name = "${name} damp";
      unique_id = "${slug name}_damp";
      device_class = "moisture";
      state = "{{ states('${temp}') | float - states('${dew}') | float <= ${toString dampSpread} }}";
      availability = "{{ has_value('${temp}') and has_value('${dew}') }}";
      delay_off = "00:10:00";
    };
in
{
  services.home-assistant.config.template = [
    {
      sensor = map dewPoint rooms;
      binary_sensor = map damp rooms;
    }
  ];
}
