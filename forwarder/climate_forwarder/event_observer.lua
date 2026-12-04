-- Wraps the library's capability event emitter so that every event a driver emits
-- successfully is also offered to the forwarder. Whatever happens while forwarding, the
-- event itself, and what the emitter returned, are untouched.

return function(emit, event_reading, forward)
  return function(device, component_id, sock, event)
    local emitted = table.pack(emit(device, component_id, sock, event))
    if emitted[1] ~= nil then
      local read, measurement, value = pcall(event_reading, event)
      if read and measurement ~= nil then
        local sent, err = pcall(forward, device, measurement, value)
        if not sent then
          device.log.warn_with({ hub_logs = true }, string.format("Could not forward %s: %s", measurement, tostring(err)))
        end
      end
    end
    return table.unpack(emitted, 1, emitted.n)
  end
end
