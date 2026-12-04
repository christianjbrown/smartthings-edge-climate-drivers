#!/usr/bin/env python3
"""Packages the drivers with the receiver's address built in, and optionally publishes them.

    tools/build.py                    build every driver into build/<driver>.zip
    tools/build.py zigbee-button      build just that one
    tools/build.py --publish ...      build, upload, assign to your channel and install on your hub

The address, channel and hub come from build.local.json (copy build.local.example.json),
which is gitignored: they are yours, not the repository's.
"""

import argparse
import json
import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DRIVERS = ROOT / "drivers"
FORWARDER = ROOT / "forwarder" / "climate_forwarder"
BUILD = ROOT / "build"
LOCAL_SETTINGS = ROOT / "build.local.json"
ADDRESS_MODULE = "receiver_address.lua"
# host:port, the host a name or an IPv4 address.
ADDRESS_PATTERN = re.compile(r"^[A-Za-z0-9.-]+:\d{1,5}$")
CLI = "smartthings"


def settings() -> dict[str, str]:
    if not LOCAL_SETTINGS.exists():
        sys.exit(f"{LOCAL_SETTINGS.name} is missing: copy build.local.example.json and fill it in")
    values: dict[str, str] = json.loads(LOCAL_SETTINGS.read_text())
    if not ADDRESS_PATTERN.match(values.get("receiverAddress", "")):
        sys.exit('receiverAddress must look like "<address>:<port>"')
    return values


def stage(driver: str, address: str) -> pathlib.Path:
    """A copy of the driver with the forwarder and its address added."""
    staged = BUILD / driver
    shutil.rmtree(staged, ignore_errors=True)
    shutil.copytree(DRIVERS / driver, staged)
    target = staged / "src" / FORWARDER.name
    shutil.copytree(FORWARDER, target)
    (target / ADDRESS_MODULE).write_text(f"return {json.dumps(address)}\n")
    return staged


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("drivers", nargs="*", help="driver folders under drivers/ (default: all)")
    parser.add_argument("--publish", action="store_true", help="upload, assign to the channel and install on the hub")
    args = parser.parse_args()

    values = settings()
    drivers = args.drivers or sorted(path.name for path in DRIVERS.iterdir() if path.is_dir())
    for driver in drivers:
        if not (DRIVERS / driver).is_dir():
            sys.exit(f"no such driver: {driver}")
        staged = stage(driver, values["receiverAddress"])
        command = [CLI, "edge:drivers:package", str(staged)]
        if args.publish:
            command += ["--channel", values["channelId"], "--hub", values["hubId"]]
        else:
            command += ["--build-only", str(BUILD / f"{driver}.zip")]
        print(f"== {driver}", flush=True)
        subprocess.run(command, check=True)


if __name__ == "__main__":
    main()
