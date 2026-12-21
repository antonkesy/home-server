# sensors home assistant works out from others, declared here

let
  e = import ./home-assistant-entities.nix;

  # the dew point, by the magnus formula (b = 17.62, c = 243.12 °C, good to
  # about 0.1 °C between -45 and 60 °C): the temperature at which the air's
  # water would condense, on a cold window or wall
  dewPoint = name: id: temp: humidity: {
    inherit name;
    unique_id = id;
    device_class = "temperature";
    state_class = "measurement";
    unit_of_measurement = "°C";
    state = ''
      {%- set t = states('${temp}') | float -%}
      {%- set g = log(states('${humidity}') | float / 100) + 17.62 * t / (243.12 + t) -%}
      {{ (243.12 * g / (17.62 - g)) | round(1) }}'';
    availability = "{{ has_value('${temp}') and states('${humidity}') | float(0) > 0 }}";
  };
in
{
  services.home-assistant.config.template = [
    {
      sensor = [
        (dewPoint "Bedroom dew point" "bedroom_dew_point" e.bedroomTemp e.bedroomHumidity)
        (dewPoint "Kitchen dew point" "kitchen_dew_point" e.kitchenTemp e.kitchenHumidity)
        (dewPoint "Bathroom dew point" "bathroom_dew_point" e.bathroomTemp e.bathroomHumidity)
      ];
    }
  ];
}
