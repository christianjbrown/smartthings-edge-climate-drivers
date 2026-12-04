#!/bin/sh
# Runs the forwarder's unit tests on Lua 5.3 through lupa, then checks every driver still
# carries its one line installing the forwarder.
set -e
cd "$(dirname "$0")/.."

uv run --quiet --with lupa python tests/run.py
for driver in drivers/*/; do
    grep -q 'require("climate_forwarder").install(' "$driver/src/init.lua" || {
        echo "$driver does not install the forwarder"
        exit 1
    }
done
echo "every driver installs the forwarder"
