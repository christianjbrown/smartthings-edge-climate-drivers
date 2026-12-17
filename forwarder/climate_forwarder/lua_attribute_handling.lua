-- Keeps attribute reports going through the driver's Lua handlers.
--
-- Several of SmartThings' drivers register their default handlers with
-- native_capability_attrs_enabled. After a device's first temperature report, the hub
-- firmware then takes over handling temperature for that device and stops calling the
-- driver, so the forwarder never sees another reading. Turning the option off leaves every
-- report with the driver, as it was before the hub had that shortcut.

local NATIVE_ATTRIBUTES_OPTION = "native_capability_attrs_enabled"

return function(template)
  template.default_handler_opts = template.default_handler_opts or {}
  template.default_handler_opts[NATIVE_ATTRIBUTES_OPTION] = false
end
