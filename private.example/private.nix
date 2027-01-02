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

  # public keys that log in to lab, one line each as in ~/.ssh/<key>.pub;
  # `just ssh-key` prints a workstation's
  sshKeys = [ ];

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

  region = {
    timeZone = "Etc/UTC";
    locale = "en_US.UTF-8";
    phoneRegion = "US";
    # tesseract's names, joined with +
    ocrLanguages = "eng";
    # wi-fi regulatory domain, ISO 3166 code
    wifiCountry = "US";
  };

  # joined by soju on libera, so every client, gamja included, is in them
  ircChannels = [ "#example" ];

  # the thread dongle: by its serial number, and what its firmware was built
  # for
  thread = {
    radio = "/dev/serial/by-id/usb-example-if00-port0";
    baudRate = 115200;
    flowControl = false;
  };

  # modules/yass.nix: a substring of the sane device id, and its source
  scanner = {
    device = "example";
    source = "duplex";
  };

  # `just check-usb`: what is plugged in where (settings.nix)
  usb = [
    {
      name = "example dongle";
      id = "1234:5678";
      port = "1-1";
      speed = 12;
    }
  ];

  # pi-hole's allow and deny lists
  piholeDomains = [
    {
      type = "deny";
      kind = "regex";
      domain = "(\\.|^)ads\\.example$";
      comment = "";
    }
  ];

  # youtube channels followed from the start (settings.nix, ytdlSub)
  youtubeShows = {
    "Example" = {
      s01_name = "Videos";
      s01_url = "https://www.youtube.com/@example";
    };
  };

  # modules/home-assistant-*.nix. <id> is the part every entity of a device
  # starts with, sensor.<id>_battery
  homeAssistant = {
    # components for single devices, besides the ones in home-assistant.nix
    integrations = [ ];

    # per kWh, with vat
    electricityPrice = 0.3;

    person = "person.person";
    vacuum = {
      id = "vacuum";
      name = "Vacuum";
      map = "image.vacuum_map";
    };
    phone = {
      id = "phone";
      name = "Phone";
    };
    router = "router";

    lights = [
      {
        entity = "light.lamp";
        name = "Lamp";
      }
    ];
    # the scroll wheel, one entry per setting; the first is for the first
    # light, and so on
    wheel = [
      {
        clockwise = "sensor.wheel_position_1";
        counterclockwise = "sensor.wheel_position_2";
        press = "event.wheel_button_3";
      }
    ];

    heating = {
      radiator = "climate.radiator";
      temperature = "sensor.radiator_temp";
      # the radiator pauses while it stands open. id is part of the helper's
      # and the automation's ids, name of their names
      pauseDoor = {
        entity = "binary_sensor.outside_door";
        id = "outside_door";
        name = "outside door";
      };
    };

    # with a temperature and humidity sensor; the first is the one in the
    # greeting. id and label are for the dew point's sensor
    rooms = [
      {
        id = "room";
        name = "Room";
        label = "Room";
        temp = "sensor.room_temp";
        humidity = "sensor.room_humidity";
      }
    ];

    # the air monitor: its own verdict on the air, co2 and pm2.5
    air = {
      room = "Room";
      quality = "sensor.air_quality";
      co2 = "sensor.co2";
      pm25 = "sensor.pm25";
    };

    # the ways out: a badge while one is open, and counted in the greeting
    openings = [
      {
        entity = "binary_sensor.outside_door";
        name = "Outside door";
      }
    ];
    # all of them, for the tiles
    doors = {
      outside = [
        {
          entity = "binary_sensor.outside_door";
          name = "Outside Door";
        }
      ];
      inside = [
        {
          entity = "binary_sensor.inside_door";
          name = "Inside Door";
        }
      ];
    };
    # the water leak sensor
    leak = {
      entity = "binary_sensor.water_leak";
      name = "Under the sink";
    };

    # what draws power, each once. inWall: a plug of its own, plugged into the
    # wall. a plug that feeds another is listed as what is left of it: less,
    # the power of `all` without that of `part`
    consumers = [
      {
        name = "Desk";
        icon = "mdi:desk";
        less = {
          id = "desk_rest";
          label = "Desk rest";
          all = "sensor.desk_power";
          part = "sensor.server_power";
        };
      }
      {
        name = "Server";
        icon = "mdi:server";
        power = "sensor.server_power";
        energy = "sensor.server_energy";
      }
      {
        name = "Appliance";
        icon = "mdi:power-plug";
        power = "sensor.appliance_power";
        energy = "sensor.appliance_energy";
        inWall = true;
      }
    ];

    # automations made in the ui, listed on the maintenance page
    automations = [
      {
        entity = "automation.example";
        name = "Example";
      }
    ];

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
