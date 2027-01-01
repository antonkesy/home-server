# template for private.nix, with made-up values: CI evaluates with it, and
# nothing can be switched to it (flake.nix). the real one is
# /var/lib/home-server/private.nix, see "Private settings" in
# docs/architecture.md
{
  # stops a switch; leave this line out of the real one
  example = true;

  # the login for the services that want an email, and for let's encrypt
  adminEmail = "me@home.example";
  git = {
    name = "Jane Doe";
    email = "me@home.example";
  };

  # every web ui is at https://<subdomain>.<domain>
  domain = "home.example";

  lan = {
    # the router's address reservation for lab
    address = "192.0.2.29";
    subnet = "192.0.2.0/24";
    router = "192.0.2.1";
  };
  wifiSsid = "example";

  # on libera (soju)
  ircNick = "mynick";

  # the thread dongle, by its serial number
  threadRadio = "/dev/serial/by-id/usb-example-if00-port0";

  # modules/home-assistant-*.nix. <id> is the part every entity of a device
  # starts with, sensor.<id>_battery
  homeAssistant = {
    vacuum = {
      id = "vacuum";
      name = "Vacuum";
    };
    phone = {
      id = "phone";
      name = "Phone";
    };
    router = "router";

    # what each one is: modules/home-assistant-entities.nix
    ids = {
      person = "person.person";
      ceilingLamp = "light.ceiling_lamp";
      globeLight = "light.globe_light";
      deskPower = "sensor.desk_power";
      homeLabPower = "sensor.home_lab_power";
      homeLabEnergy = "sensor.home_lab_energy";
      balconyDoor = "binary_sensor.balcony_door";
      connectingDoor = "binary_sensor.connecting_door";
      airQuality = "sensor.air_quality";
      co2 = "sensor.co2";
      pm25 = "sensor.pm25";
      radiator = "climate.radiator";
      radiatorTemp = "sensor.radiator_temp";
      bedroomTemp = "sensor.bedroom_temp";
      bedroomHumidity = "sensor.bedroom_humidity";
      kitchenWindow = "binary_sensor.kitchen_window";
      kitchenDoor = "binary_sensor.kitchen_door";
      kettlePower = "sensor.kettle_power";
      kettleEnergy = "sensor.kettle_energy";
      riceCookerPower = "sensor.rice_cooker_power";
      riceCookerEnergy = "sensor.rice_cooker_energy";
      popcornPower = "sensor.popcorn_power";
      popcornEnergy = "sensor.popcorn_energy";
      crockPotPower = "sensor.crock_pot_power";
      crockPotEnergy = "sensor.crock_pot_energy";
      waterFilterPower = "sensor.water_filter_power";
      waterFilterEnergy = "sensor.water_filter_energy";
      kitchenTemp = "sensor.kitchen_temp";
      kitchenHumidity = "sensor.kitchen_humidity";
      washingMachinePower = "sensor.washing_machine_power";
      washingMachineEnergy = "sensor.washing_machine_energy";
      bathroomAllPower = "sensor.bathroom_all_power";
      bathroomTemp = "sensor.bathroom_temp";
      bathroomHumidity = "sensor.bathroom_humidity";
      bathroomDoor = "binary_sensor.bathroom_door";
      waterLeak = "binary_sensor.water_leak";
      frontDoor = "binary_sensor.front_door";
      entranceTemp = "sensor.entrance_temp";
      entranceHumidity = "sensor.entrance_humidity";
      vacuumDockPower = "sensor.vacuum_dock_power";
      vacuumDockEnergy = "sensor.vacuum_dock_energy";
      vacuumMap = "image.vacuum_map";
      # one entry per setting of the wheel
      bedWheel = [
        {
          clockwise = "sensor.wheel_position_1";
          counterclockwise = "sensor.wheel_position_2";
          press = "event.wheel_button_3";
        }
        {
          clockwise = "sensor.wheel_position_4";
          counterclockwise = "sensor.wheel_position_5";
          press = "event.wheel_button_6";
        }
        {
          clockwise = "sensor.wheel_position_7";
          counterclockwise = "sensor.wheel_position_8";
          press = "event.wheel_button_9";
        }
      ];
    };

    # the devices on batteries someone has to change
    batteries = [
      {
        entity = "sensor.radiator_battery";
        name = "Radiator";
      }
    ];

    # firmware updates, listed while one is waiting
    updates = [
      "update.radiator_firmware"
    ];
  };
}
