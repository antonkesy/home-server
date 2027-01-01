{
  config,
  pkgs,
  settings,
  ...
}:

# home assistant's energy panel (energy in the sidebar), with what the
# electricity costs. there is no meter on the whole flat, so the grid is all
# the plugs together (home-assistant-sensors.nix), and the devices are the
# plugs' consumers (home-assistant-entities.nix). what is on no plug - the
# fridge, the lights, the stove - is in neither

let
  cfg = config.services.home-assistant;
  e = import ./home-assistant-entities.nix settings.homeAssistant;

  # € per kWh, the tariff's working price with vat (28,66 ct without). the
  # cost is counted from the price at the time, so a new price changes only
  # what comes after it
  price = 0.3411;

  # the panel's settings live in this store, written only by the panel's own
  # settings page. written here on every start, like the http store
  # (home-assistant.nix): a change made in the ui lasts until the next restart.
  # the format is upstream's EnergyPreferences (components/energy/data.py)
  energyStore = pkgs.writeText "hass-energy.json" (
    builtins.toJSON {
      version = 1;
      minor_version = 5;
      key = "energy";
      data = {
        energy_sources = [
          {
            type = "grid";
            name = "Plugs";
            stat_energy_from = e.plugsEnergy;
            # null: home assistant makes the cost sensor itself, from the price
            stat_cost = null;
            entity_energy_price = null;
            number_energy_price = price;
            # nothing goes back into the grid
            stat_energy_to = null;
            stat_compensation = null;
            entity_energy_price_export = null;
            number_energy_price_export = null;
            stat_rate = e.plugsPower;
          }
        ];
        device_consumption = map (c: {
          stat_consumption = c.energy;
          stat_rate = c.power;
          inherit (c) name;
        }) e.consumers;
        device_consumption_water = [ ];
        device_consumption_gas = [ ];
      };
    }
  );
in
{
  # the price is in this currency; set in onboarding already, here for good
  services.home-assistant.config.homeassistant.currency = "EUR";

  systemd.services.home-assistant = {
    preStart = ''
      install -D -m 600 ${energyStore} "${cfg.configDir}/.storage/energy"
    '';
    # the store is only read at start
    restartTriggers = [ energyStore ];
  };
}
