# SmartThings Climate Drivers 🌡️📡

SmartThings' own Zigbee drivers, each with **one extra line**, so every temperature and humidity reading
your sensors report also goes to a little receiver on your home network. From there it can go wherever
you like (a database, a website, a spreadsheet), without the SmartThings cloud API.

Need a receiver? [smartthings-relay](https://github.com/christianjbrown/smartthings-relay) is one: a tiny
Docker app for a Raspberry Pi that batches the readings up and hands them to
[a cloud function](https://github.com/christianjbrown/cloud-run-function-smartthings-readings-php) every
few minutes. 🥧

Everything else is SmartThings' driver exactly as they ship it: buttons still click, doors still open,
automations still run on the hub. If the receiver is down, the readings just don't get forwarded. 🤷

## What's in here 🗂️

| Folder | What it is |
| --- | --- |
| `drivers/zigbee-button` | SmartThings' Zigbee Button driver |
| `drivers/zigbee-contact` | SmartThings' Zigbee Contact driver |
| `drivers/zigbee-motion-sensor` | SmartThings' Zigbee Motion Sensor driver |
| `drivers/zigbee-humidity-sensor` | SmartThings' Zigbee Humidity Sensor driver |
| `forwarder/climate_forwarder` | The forwarder every driver loads |

Each driver is a copy from
[SmartThingsCommunity/SmartThingsEdgeDrivers](https://github.com/SmartThingsCommunity/SmartThingsEdgeDrivers)
at commit `d8ff489`, minus its tests, with three changes:

1. `src/init.lua` gets `require("climate_forwarder").install(<template>)` just before the driver is built.
2. `config.yml` gets a new name and package key (so it sits beside SmartThings' own) and the `lan` and
   `discovery` permissions, so it can talk to your network.
3. `fingerprints.yml` keeps only the model it's for, so the driver never grabs a new device you pair.

Want a different model? Copy SmartThings' driver for it into `drivers/`, make the same three changes, and
build. 🧩

## How the forwarder works 🔍

`install()` wraps the library's capability event emitter. Whenever the driver emits a temperature or
humidity event (from whichever handler or sub-driver made it), the forwarder posts it, in Celsius, to
`http://<receiver>/readings`:

```json
{ "deviceId": "00000000-0000-0000-0000-000000000000", "label": "Sample sensor", "measurement": "temperature", "value": 21.5 }
```

It posts on its own task with a short timeout, so a slow or missing receiver never holds the device up.
It also adds a `driverSwitched` handler, so a device moved over from SmartThings' own driver comes up
working instead of marked `NONFUNCTIONAL`.

And it turns off `native_capability_attrs_enabled`. With that on, the hub firmware takes over
temperature reports after the first one and never calls the driver again, so the forwarder would see
exactly one reading per device and then silence. 🤐

## Building and installing 🔨

You need the [SmartThings CLI](https://github.com/SmartThingsCommunity/smartthings-cli), logged in, and a
driver channel with your hub enrolled.

```bash
cp build.local.example.json build.local.json
```

Fill in your receiver's address, your channel id and your hub id. That file is gitignored, because those
are yours. Then build everything:

```bash
tools/build.py
```

Or build, upload, assign to your channel and install on your hub in one go:

```bash
tools/build.py --publish
```

Then move a device over:

```bash
smartthings edge:drivers:switch <device-id> --hub <hub-id> --driver <driver-id>
```

Give the receiver a fixed address on your router. It's built into the drivers, so if it moves, build and
publish again. 📌

## Checks 🧪

```bash
tools/check.sh
```

Runs the forwarder's unit tests on Lua 5.3 (through [lupa](https://github.com/scoder/lupa), via `uv`) and
checks every driver still loads the forwarder. CI runs the same script on every pull request, and
`.githooks/pre-push` runs it before anything leaves your machine.

## License

Apache 2.0, the same as SmartThings' drivers this is built from. See `LICENSE`.
