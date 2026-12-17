-- Unit tests for the forwarder's modules, run off the hub by tests/run.py.

local event_reading = require "climate_forwarder.event_reading"
local event_observer = require "climate_forwarder.event_observer"
local http_poster = require "climate_forwarder.http_poster"
local lua_attribute_handling = require "climate_forwarder.lua_attribute_handling"
local reading_forwarder = require "climate_forwarder.reading_forwarder"

local function eq(actual, expected, what)
  assert(actual == expected, string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)))
end

local function event(capability, attribute, value)
  return { capability = { ID = capability }, attribute = { NAME = attribute }, value = value }
end

local function new_device()
  local warnings, infos = {}, {}
  return {
    id = "device-1", label = "Sample sensor",
    log = {
      warn_with = function(_, text) table.insert(warnings, text) end,
      info_with = function(_, text) table.insert(infos, text) end
    }
  }, warnings, infos
end

local function run_now(task) task() end

-- event_reading
local measurement, value = event_reading(event("temperatureMeasurement", "temperature", { value = 21.5, unit = "C" }))
eq(measurement, "temperature", "temperature measurement")
eq(value, 21.5, "temperature in Celsius")
measurement, value = event_reading(event("temperatureMeasurement", "temperature", { value = 212, unit = "F" }))
eq(value, 100.0, "temperature from Fahrenheit")
measurement, value = event_reading(event("relativeHumidityMeasurement", "humidity", { value = 64 }))
eq(measurement, "humidity", "humidity measurement")
eq(value, 64, "humidity")
measurement, value = event_reading(event("relativeHumidityMeasurement", "humidity", 55))
eq(value, 55, "a bare value")
eq(event_reading(event("contactSensor", "contact", { value = "open" })), nil, "another capability")
eq(event_reading(event("temperatureMeasurement", "temperatureRange", { value = 5 })), nil, "another attribute")
eq(event_reading(event("temperatureMeasurement", "temperature", { value = "warm" })), nil, "not a number")

-- event_observer
local forwarded = {}
local function forward(device, name, reading) table.insert(forwarded, { device, name, reading }) end
local function emit_answering(...)
  local answer = table.pack(...)
  return function() return table.unpack(answer, 1, answer.n) end
end
local device, warnings = new_device()
local temperature = event("temperatureMeasurement", "temperature", { value = 20, unit = "C" })

local observed = event_observer(emit_answering("sent", nil), event_reading, forward)
local first, second = observed(device, "main", nil, temperature)
eq(first, "sent", "returns what the emitter returned")
eq(second, nil, "and its second value")
eq(#forwarded, 1, "forwards an emitted reading")
eq(forwarded[1][2], "temperature", "forwards the measurement")
eq(forwarded[1][3], 20, "forwards the value")

observed(device, "main", nil, event("contactSensor", "contact", { value = "open" }))
eq(#forwarded, 1, "ignores other events")

first, second = event_observer(emit_answering(nil, "invalid"), event_reading, forward)(device, "main", nil, temperature)
eq(second, "invalid", "passes on the emitter's error")
eq(#forwarded, 1, "does not forward an event that was not emitted")

event_observer(emit_answering("sent"), function() error("broken") end, forward)(device, "main", nil, temperature)
eq(#forwarded, 1, "survives a reading that cannot be worked out")

event_observer(emit_answering("sent"), event_reading, function() error("unreachable") end)(device, "main", nil, temperature)
eq(#warnings, 1, "warns when forwarding fails")
assert(warnings[1]:find("unreachable"), "says why")

-- http_poster
local timeout, request
local function post_answering(...)
  local answer = table.pack(...)
  local http = { request = function(options) request = options; options.create(); return table.unpack(answer, 1, answer.n) end }
  return http_poster(http, { source = { string = function(s) return s end } }, function()
    return { settimeout = function(_, seconds) timeout = seconds end }
  end)
end
local ok, detail = post_answering(1, 204)("http://192.0.2.1:8099/readings", "{}")
eq(ok, true, "2xx succeeds")
eq(detail, "204", "status detail")
eq(timeout, 5, "socket timeout")
eq(request.method, "POST", "method")
eq(request.headers["Content-Type"], "application/json", "content type")
eq(request.headers["Content-Length"], 2, "content length")
ok = post_answering(1, 500)("http://192.0.2.1:8099/readings", "{}")
eq(ok, false, "5xx fails")
ok, detail = post_answering(nil, "connection refused")("http://192.0.2.1:8099/readings", "{}")
eq(ok, false, "transport failure")
eq(detail, "connection refused", "transport detail")
ok = post_answering(1, "not a status")("http://192.0.2.1:8099/readings", "{}")
eq(ok, false, "unreadable status fails")

-- reading_forwarder
local posted
local function encode(t) return string.format("%s|%s|%s|%s", t.deviceId, t.label, t.measurement, tostring(t.value)) end
local infos
device, warnings, infos = new_device()
reading_forwarder(function(url, body) posted = { url, body }; return true, "204" end, encode, run_now, "http://192.0.2.1:8099/readings")(device, "humidity", 64)
eq(posted[1], "http://192.0.2.1:8099/readings", "posts to the receiver")
eq(posted[2], "device-1|Sample sensor|humidity|64", "posts the reading")
eq(#infos, 1, "logs a forwarded reading")

reading_forwarder(function() return false, "500" end, encode, run_now, "http://x/readings")(device, "humidity", 64)
eq(#warnings, 1, "warns on a refused post")
assert(warnings[1]:find("500"), "with the status")
reading_forwarder(function() error("boom") end, encode, run_now, "http://x/readings")(device, "humidity", 64)
eq(#warnings, 2, "warns when posting throws")
assert(warnings[2]:find("boom"), "with the error")

-- lua_attribute_handling
local template = { default_handler_opts = { native_capability_attrs_enabled = true, other = "kept" } }
lua_attribute_handling(template)
eq(template.default_handler_opts.native_capability_attrs_enabled, false, "turns native attribute handling off")
eq(template.default_handler_opts.other, "kept", "keeps the driver's other options")
template = {}
lua_attribute_handling(template)
eq(template.default_handler_opts.native_capability_attrs_enabled, false, "works without options registered")

print("all forwarder tests passed")
