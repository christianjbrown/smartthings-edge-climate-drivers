-- Added to a copy of one of SmartThings' Zigbee drivers with a single line,
-- require("climate_forwarder").install(template), just before the driver is built. From
-- then on every temperature and humidity reading the driver emits also goes to the
-- receiver on the home network, whichever of the driver's handlers produced it.
--
-- receiver_address.lua is not in the repository: tools/build.py writes it into the
-- packaged copy from the address in build.local.json.

local capabilities = require "st.capabilities"
local cosock = require "cosock"
local json = require "st.json"
local ltn12 = require "ltn12"

local event_observer = require "climate_forwarder.event_observer"
local event_reading = require "climate_forwarder.event_reading"
local http_poster = require "climate_forwarder.http_poster"
local lua_attribute_handling = require "climate_forwarder.lua_attribute_handling"
local reading_forwarder = require "climate_forwarder.reading_forwarder"
local receiver_address = require "climate_forwarder.receiver_address"

local READINGS_URL_FORMAT = "http://%s/readings"
local PROVISIONED = "PROVISIONED"

-- Without this, switching a device over from SmartThings' own driver can leave it marked
-- NONFUNCTIONAL. Configuring it again and marking it provisioned is what joining does.
local function driver_switched(_, device)
  device:configure()
  device:try_update_metadata({ provisioning_state = PROVISIONED })
end

local function install(template)
  local post = http_poster(cosock.asyncify "socket.http", ltn12, cosock.socket.tcp)
  local forward = reading_forwarder(post, json.encode, cosock.spawn, string.format(READINGS_URL_FORMAT, receiver_address))
  capabilities.emit_event = event_observer(capabilities.emit_event, event_reading, forward)
  lua_attribute_handling(template)

  template.lifecycle_handlers = template.lifecycle_handlers or {}
  template.lifecycle_handlers.driverSwitched = template.lifecycle_handlers.driverSwitched or driver_switched
end

return { install = install }
