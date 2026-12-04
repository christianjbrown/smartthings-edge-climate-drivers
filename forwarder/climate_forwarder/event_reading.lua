-- Works out whether a capability event is a temperature or humidity reading worth
-- forwarding, and if so returns the measurement's name and its value. Temperatures go
-- out in Celsius whatever unit the driver reported them in.

local TEMPERATURE = "temperature"
local HUMIDITY = "humidity"
local FAHRENHEIT = "F"
local FAHRENHEIT_FREEZING = 32
local CELSIUS_PER_FAHRENHEIT = 5 / 9

-- Capability id, then attribute name, then the measurement it is forwarded as.
local MEASUREMENTS = {
  temperatureMeasurement = { temperature = TEMPERATURE },
  relativeHumidityMeasurement = { humidity = HUMIDITY },
}

local function celsius(value, unit)
  if unit == FAHRENHEIT then
    return (value - FAHRENHEIT_FREEZING) * CELSIUS_PER_FAHRENHEIT
  end
  return value
end

return function(event)
  local attributes = MEASUREMENTS[event.capability.ID]
  local measurement = attributes and attributes[event.attribute.NAME]
  local value = type(event.value) == "table" and event.value.value or event.value
  if measurement == nil or type(value) ~= "number" then
    return nil
  end
  if measurement == TEMPERATURE then
    return measurement, celsius(value, event.value.unit)
  end
  return measurement, value
end
