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

  # every plug that is plugged into the wall, so the ones they feed are in it
  # once (home-assistant-entities.nix)
  wallPlugs = [
    e.deskPower
    e.bathroomAllPower
    e.kettlePower
    e.riceCookerPower
    e.popcornPower
    e.crockPotPower
    e.waterFilterPower
    e.vacuumDockPower
  ];
in
{
  services.home-assistant.config.template = [
    {
      sensor = [
        (dewPoint "Bedroom dew point" "bedroom_dew_point" e.bedroomTemp e.bedroomHumidity)
        (dewPoint "Kitchen dew point" "kitchen_dew_point" e.kitchenTemp e.kitchenHumidity)
        (dewPoint "Bathroom dew point" "bathroom_dew_point" e.bathroomTemp e.bathroomHumidity)
        (dewPoint "Entrance dew point" "entrance_dew_point" e.entranceTemp e.entranceHumidity)

        # the home lab's plug is plugged into the work desk's, so the desk's
        # power less the home lab's is the pc (with the monitors and the rest
        # of the desk)
        (powerLess "Work Desk PC power" "work_desk_pc_power" e.deskPower e.homeLabPower)
        # the same in the bathroom: the washing machine's plug is in the
        # bathroom's, and what is left is the charger
        (powerLess "Bathroom charger power" "bathroom_charger_power" e.bathroomAllPower
          e.washingMachinePower
        )

        # all the plugs together, the energy panel's grid (home-assistant-energy.nix).
        # a plug that is gone counts as 0 rather than taking the rest with it
        {
          name = "Plugs power";
          unique_id = "plugs_power";
          device_class = "power";
          state_class = "measurement";
          unit_of_measurement = "W";
          state = "{{ (${
            builtins.concatStringsSep " + " (map (p: "states('${p}') | float(0)") wallPlugs)
          }) | round(1) }}";
          availability = "{{ ${builtins.concatStringsSep " or " (map (p: "has_value('${p}')") wallPlugs)} }}";
        }
      ];
    }
  ];

  # the pc's, the charger's and all the plugs' energy, summed from their
  # power: the difference of two plugs' counters would jump whenever one of
  # them starts again from 0, and a sum of them would drop whenever one
  # is gone
  services.home-assistant.config.sensor = [
    (energyOf "Work Desk PC energy" "work_desk_pc_energy" e.workDeskPcPower)
    (energyOf "Bathroom charger energy" "bathroom_charger_energy" e.bathroomChargerPower)
    (energyOf "Plugs energy" "plugs_energy" e.plugsPower)
  ];
}
