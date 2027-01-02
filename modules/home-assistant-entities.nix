# the devices, by what they are rather than by their ids; for the dashboard
# (home-assistant-dashboard.nix) and the automations
# (home-assistant-automations.nix).
#
# the entity ids are the ones the integrations gave the devices when they
# were paired. a device paired again gets a new id, with a _2 suffix, and what
# uses it then finds "entity not available" until the id here is updated
#
# the ids themselves are private: homeAssistant in private.nix
# (private.example/private.nix has the list)
private:

let
  inherit (private) ids;
in
rec {
  person = ids.person;
  # set by hand on the dashboard, away whatever the phone says; it stays on
  # until turned off again (home-assistant-automations.nix)
  away = "input_boolean.away";
  weather = "weather.forecast_home";

  # living room and bedroom are one room, a wardrobe between them; one
  # radiator heats both, and the bedroom's sensor reads the air of both
  ceilingLamp = ids.ceilingLamp;
  globeLight = ids.globeLight;
  # the work desk's plug feeds the whole desk, the home lab's plug among it:
  # its power is the pc and the home lab together (the pc alone is worked out
  # in home-assistant-sensors.nix). no switch of either plug is on the
  # dashboard: switched off, the work desk's takes the home lab with it
  deskPower = ids.deskPower;
  homeLabPower = ids.homeLabPower;
  homeLabEnergy = ids.homeLabEnergy;
  balconyDoor = ids.balconyDoor;
  # the door between the bedroom and the hall
  connectingDoor = ids.connectingDoor;
  # ikea's alpstuga by the bed: co2, pm2.5 and its own verdict on the air,
  # with a temperature and humidity of its own besides the room sensor's
  airQuality = ids.airQuality;
  co2 = ids.co2;
  pm25 = ids.pm25;
  radiator = ids.radiator;
  # helpers declared in home-assistant-automations.nix. on while the radiator
  # is off for the open balcony door
  radiatorPaused = "input_boolean.radiator_off_balcony_door";
  # the heating schedule's targets and times. the night's was once the
  # night's and the away's together, hence its id; kept, so is the value set
  # on the dashboard
  heatingComfort = "input_number.heating_comfort";
  heatingNight = "input_number.heating_night_away";
  heatingAway = "input_number.heating_away";
  nightAt = "input_datetime.heating_night";
  morningAt = "input_datetime.heating_morning";
  # measured at the valve, so warmer than the room while it heats
  radiatorTemp = ids.radiatorTemp;
  bedroomTemp = ids.bedroomTemp;
  bedroomHumidity = ids.bedroomHumidity;
  # the scroll wheel by the bed, one entry per setting (the dots on its
  # front). each setting is three buttons to matter: turned one way, the
  # other way, and pressed. a press comes as an event, multi_press_<n> with n
  # the clicks. a turn is read from the buttons' current position sensors
  # (disabled until enabled, see home-assistant-automations.nix): each goes
  # to 1 as the turn starts and again every half second while it lasts. the
  # turn's own event, the steps counted once it stops, comes late and is
  # dropped above 8 steps. paired a second time, hence the _2
  bedWheel = ids.bedWheel;

  kitchenWindow = ids.kitchenWindow;
  # the door sensors' ids do not follow the order they were paired in; the
  # device names in home assistant say which is which
  kitchenDoor = ids.kitchenDoor;
  kettlePower = ids.kettlePower;
  kettleEnergy = ids.kettleEnergy;
  riceCookerPower = ids.riceCookerPower;
  riceCookerEnergy = ids.riceCookerEnergy;
  popcornPower = ids.popcornPower;
  popcornEnergy = ids.popcornEnergy;
  crockPotPower = ids.crockPotPower;
  crockPotEnergy = ids.crockPotEnergy;
  waterFilterPower = ids.waterFilterPower;
  waterFilterEnergy = ids.waterFilterEnergy;
  kitchenTemp = ids.kitchenTemp;
  kitchenHumidity = ids.kitchenHumidity;

  # the washing machine's plug is left on; its power says whether it runs.
  # it is plugged into the bathroom's own plug, which feeds the whole
  # bathroom, the charger among it: the charger alone is worked out in
  # home-assistant-sensors.nix. no switch of either plug is on the dashboard:
  # a tap would cut a wash
  washingMachinePower = ids.washingMachinePower;
  washingMachineEnergy = ids.washingMachineEnergy;
  bathroomAllPower = ids.bathroomAllPower;
  bathroomTemp = ids.bathroomTemp;
  bathroomHumidity = ids.bathroomHumidity;
  bathroomDoor = ids.bathroomDoor;
  # under the sink
  waterLeak = ids.waterLeak;

  frontDoor = ids.frontDoor;
  entranceTemp = ids.entranceTemp;
  entranceHumidity = ids.entranceHumidity;

  # worked out from others (home-assistant-sensors.nix); their ids come from
  # the names there. the dew point from each room's temperature and humidity
  bedroomDewPoint = "sensor.bedroom_dew_point";
  kitchenDewPoint = "sensor.kitchen_dew_point";
  bathroomDewPoint = "sensor.bathroom_dew_point";
  entranceDewPoint = "sensor.entrance_dew_point";
  # the work desk less the home lab
  workDeskPcPower = "sensor.work_desk_pc_power";
  workDeskPcEnergy = "sensor.work_desk_pc_energy";
  # the bathroom less the washing machine
  bathroomChargerPower = "sensor.bathroom_charger_power";
  bathroomChargerEnergy = "sensor.bathroom_charger_energy";
  # every plug in the wall added up, so what all of them draw
  plugsPower = "sensor.plugs_power";
  plugsEnergy = "sensor.plugs_energy";
  # what that energy cost, made by the energy panel itself from its price
  # (home-assistant-energy.nix), so it has no unique id and no settings
  plugsCost = "sensor.plugs_energy_cost";

  # pi-hole (modules/pihole.nix), added once in the ui; the id follows its
  # entry's title, Pi-hole. on while it blocks
  pihole = "switch.pi_hole";

  vacuum = "vacuum.${private.vacuum.id}";
  # the dock's plug, in the bedroom; the router is on it too, so its power is
  # both together, and switched off it takes the network with it
  vacuumDockPower = ids.vacuumDockPower;
  vacuumDockEnergy = ids.vacuumDockEnergy;
  vacuumMap = ids.vacuumMap;

  # what draws power, each once, for the dashboard's power tiles and per-day
  # bars and the energy panel's devices: the work desk's and the bathroom's
  # plugs feed others, so what is left of each is worked out
  # (home-assistant-sensors.nix) and they are not listed. inWall: a plug of
  # its own, plugged into the wall, so in wallPlugs below; a new plug in the
  # wall is only an entry here
  consumers = [
    {
      power = workDeskPcPower;
      energy = workDeskPcEnergy;
      name = "Work Desk PC";
      icon = "mdi:desktop-tower-monitor";
    }
    {
      power = homeLabPower;
      energy = homeLabEnergy;
      name = "Home Lab";
      icon = "mdi:server";
    }
    {
      power = washingMachinePower;
      energy = washingMachineEnergy;
      name = "Washing Machine";
      icon = "mdi:washing-machine";
    }
    {
      power = bathroomChargerPower;
      energy = bathroomChargerEnergy;
      name = "Bathroom Charger";
      icon = "mdi:power-plug-battery";
    }
    {
      power = kettlePower;
      inWall = true;
      energy = kettleEnergy;
      name = "Kettle";
      icon = "mdi:kettle";
    }
    {
      power = riceCookerPower;
      inWall = true;
      energy = riceCookerEnergy;
      name = "Rice Cooker";
      icon = "mdi:rice";
    }
    {
      power = popcornPower;
      inWall = true;
      energy = popcornEnergy;
      name = "Popcorn Maker";
      icon = "mdi:popcorn";
    }
    {
      power = crockPotPower;
      inWall = true;
      energy = crockPotEnergy;
      name = "Crock Pot";
      icon = "mdi:pot-steam";
    }
    {
      power = waterFilterPower;
      inWall = true;
      energy = waterFilterEnergy;
      name = "Water Filter";
      icon = "mdi:water-pump";
    }
    {
      power = vacuumDockPower;
      inWall = true;
      energy = vacuumDockEnergy;
      name = "${private.vacuum.name}'s Dock & Router";
      icon = "mdi:robot-vacuum";
    }
  ];

  # every plug that is plugged into the wall, so the ones they feed are in it
  # once: all the plugs together (home-assistant-sensors.nix)
  wallPlugs = [
    deskPower
    bathroomAllPower
  ]
  ++ map (c: c.power) (builtins.filter (c: c.inWall or false) consumers);
}
