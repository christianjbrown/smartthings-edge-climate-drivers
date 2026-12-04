"""Runs the forwarder's Lua modules on Lua 5.3, with the hub's own libraries stood in for. Needs lupa."""

import pathlib
import sys

from lupa.lua53 import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parent.parent
lua = LuaRuntime()
lua.globals().package.path = f"{ROOT}/forwarder/?.lua;{ROOT}/forwarder/?/init.lua"
try:
    lua.execute((ROOT / "tests" / "forwarder_test.lua").read_text())
except Exception as error:
    sys.exit(f"FAILED: {error}")
