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

        # the home lab's plug is plugged into the work desk's, so the desk's
        # power less the home lab's is the pc (with the monitors and the rest
        # of the desk). the two plugs measure a little apart; at 0 rather than
        # a few watts below while the pc is off
        {
          name = "Work Desk PC power";
          unique_id = "work_desk_pc_power";
          device_class = "power";
          state_class = "measurement";
          unit_of_measurement = "W";
          state = "{{ [states('${e.deskPower}') | float - states('${e.homeLabPower}') | float, 0] | max | round(1) }}";
          availability = "{{ has_value('${e.deskPower}') and has_value('${e.homeLabPower}') }}";
        }
      ];
    }
  ];

  # the pc's energy, summed from its power: the difference of the two plugs'
  # counters would jump whenever one of them starts again from 0
  services.home-assistant.config.sensor = [
    {
      platform = "integration";
      name = "Work Desk PC energy";
      unique_id = "work_desk_pc_energy";
      source = e.workDeskPcPower;
      unit_prefix = "k";
      unit_time = "h";
      method = "left";
      round = 3;
    }
  ];
}
