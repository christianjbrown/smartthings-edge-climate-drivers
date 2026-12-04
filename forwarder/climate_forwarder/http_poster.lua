-- Posts a JSON body over HTTP. Its collaborators are passed in so it can be tested off the hub.

local METHOD = "POST"
local CONTENT_TYPE = "application/json"
local TIMEOUT_SECONDS = 5
local FIRST_SUCCESS_STATUS = 200
local LAST_SUCCESS_STATUS = 299

return function(http, ltn12, new_tcp_socket)
  return function(url, body)
    local ok, status = http.request({
      url = url,
      method = METHOD,
      headers = { ["Content-Type"] = CONTENT_TYPE, ["Content-Length"] = #body },
      source = ltn12.source.string(body),
      create = function()
        local socket = new_tcp_socket()
        socket:settimeout(TIMEOUT_SECONDS)
        return socket
      end
    })

    if not ok then
      return false, tostring(status)
    end
    local code = tonumber(status)
    local succeeded = code ~= nil and code >= FIRST_SUCCESS_STATUS and code <= LAST_SUCCESS_STATUS
    return succeeded, tostring(status)
  end
end
