-- Sends a reading to the receiver without holding up the device's own thread.

local TASK_NAME = "forward reading"

return function(post, encode, spawn, url)
  return function(device, measurement, value)
    local body = encode({ deviceId = device.id, label = device.label, measurement = measurement, value = value })
    spawn(function()
      local ran, sent, detail = pcall(post, url, body)
      if ran and sent then
        device.log.info_with({ hub_logs = true }, string.format("Forwarded %s", body))
        return
      end
      device.log.warn_with({ hub_logs = true }, string.format("Could not forward %s: %s", body, tostring(ran and detail or sent)))
    end, TASK_NAME)
  end
end
