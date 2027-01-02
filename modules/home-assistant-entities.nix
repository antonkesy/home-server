# what the dashboard (home-assistant-dashboard.nix), the automations
# (home-assistant-automations.nix) and the energy panel
# (home-assistant-energy.nix) share, by what it is rather than by its id.
#
# the home itself - rooms, doors, lights, plugs, and the ids the integrations
# gave them - is private: homeAssistant in private.nix, every attribute of it
# in private.example/private.nix. a device paired again gets a new id, with a
# _2 suffix, and what uses it then finds "entity not available" until the id
# there is updated
private:

rec {
  inherit (private)
    person
    lights
    wheel
    rooms
    air
    openings
    doors
    leak
    ;
  # set by hand on the dashboard, away whatever the phone says; it stays on
  # until turned off again (home-assistant-automations.nix)
  away = "input_boolean.away";
  weather = "weather.forecast_home";

  inherit (private.heating) radiator;
  # measured at the valve, so warmer than the room while it heats
  radiatorTemp = private.heating.temperature;
  # the door or window the radiator pauses for while it stands open
  pauseDoor = private.heating.pauseDoor;
  # helpers declared in home-assistant-automations.nix. on while the radiator
  # is off for that door
  radiatorPaused = "input_boolean.radiator_off_${pauseDoor.id}";
  # the heating schedule's targets and times. the night's was once the
  # night's and the away's together, hence its id; kept, so is the value set
  # on the dashboard
  heatingComfort = "input_number.heating_comfort";
  heatingNight = "input_number.heating_night_away";
  heatingAway = "input_number.heating_away";
  nightAt = "input_datetime.heating_night";
  morningAt = "input_datetime.heating_morning";

  # worked out from others (home-assistant-sensors.nix); their ids come from
  # the names there. every plug in the wall added up, so what all of them draw
  plugsPower = "sensor.plugs_power";
  plugsEnergy = "sensor.plugs_energy";
  # what that energy cost, made by the energy panel itself from its price
  # (home-assistant-energy.nix), so it has no unique id and no settings
  plugsCost = "sensor.plugs_energy_cost";

  # pi-hole (modules/pihole.nix), added once in the ui; the id follows its
  # entry's title, Pi-hole. on while it blocks
  pihole = "switch.pi_hole";

  vacuum = "vacuum.${private.vacuum.id}";
  vacuumMap = private.vacuum.map;

  # what draws power, each once, for the dashboard's power tiles and per-day
  # bars and the energy panel's devices. a plug that feeds another one is not
  # listed itself, but as what is left of it: `less`, worked out in
  # home-assistant-sensors.nix
  consumers = map (
    c:
    {
      inherit (c) name icon;
    }
    // (
      if c ? less then
        {
          power = "sensor.${c.less.id}_power";
          energy = "sensor.${c.less.id}_energy";
        }
      else
        { inherit (c) power energy; }
    )
  ) private.consumers;
  remainders = map (c: c.less) (builtins.filter (c: c ? less) private.consumers);

  # every plug that is plugged into the wall, so the ones they feed are in it
  # once: all the plugs together (home-assistant-sensors.nix)
  wallPlugs =
    map (r: r.all) remainders
    ++ map (c: c.power) (builtins.filter (c: c.inWall or false) private.consumers);
}
