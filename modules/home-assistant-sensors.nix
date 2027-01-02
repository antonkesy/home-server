# sensors home assistant works out from others, declared here
{ settings, ... }:

let
  e = import ./home-assistant-entities.nix settings.homeAssistant;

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

  # a plug's power less that of the plug plugged into it. the two measure a
  # little apart; at 0 rather than a few watts below while nothing else draws
  powerLess = name: id: all: part: {
    inherit name;
    unique_id = id;
    device_class = "power";
    state_class = "measurement";
    unit_of_measurement = "W";
    state = "{{ [states('${all}') | float - states('${part}') | float, 0] | max | round(1) }}";
    availability = "{{ has_value('${all}') and has_value('${part}') }}";
  };
  energyOf = name: id: source: {
    platform = "integration";
    inherit name source;
    unique_id = id;
    unit_prefix = "k";
    unit_time = "h";
    method = "left";
    round = 3;
  };
in
{
  services.home-assistant.config.template = [
    {
      sensor =
        map (r: dewPoint "${r.label} dew point" "${r.id}_dew_point" r.temp r.humidity) e.rooms
        # a plug that feeds another: its power less the other's
        ++ map (r: powerLess "${r.label} power" "${r.id}_power" r.all r.part) e.remainders
        ++ [
          # all the plugs together, the energy panel's grid (home-assistant-energy.nix).
          # a plug that is gone counts as 0 rather than taking the rest with it
          {
            name = "Plugs power";
            unique_id = "plugs_power";
            device_class = "power";
            state_class = "measurement";
            unit_of_measurement = "W";
            state = "{{ (${
              builtins.concatStringsSep " + " (map (p: "states('${p}') | float(0)") e.wallPlugs)
            }) | round(1) }}";
            availability = "{{ ${
              builtins.concatStringsSep " or " (map (p: "has_value('${p}')") e.wallPlugs)
            } }}";
          }
        ];
    }
  ];

  # the remainders' and all the plugs' energy, summed from their
  # power: the difference of two plugs' counters would jump whenever one of
  # them starts again from 0, and a sum of them would drop whenever one
  # is gone
  services.home-assistant.config.sensor =
    map (r: energyOf "${r.label} energy" "${r.id}_energy" "sensor.${r.id}_power") e.remainders
    ++ [
      (energyOf "Plugs energy" "plugs_energy" e.plugsPower)
    ];
}
