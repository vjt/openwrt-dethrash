-- wifi_authorized.lua — prometheus-node-exporter-lua collector
-- Exports, for every station hostapd knows, whether it finished
-- authentication: wifi_station_authorized{ifname,mac} 1 or 0.
--
-- iwinfo's assoclist (wifi_stations.lua) also lists stations that have only
-- associated. On WPA networks anybody can do that with any MAC and no
-- credential, so presence must not count them.
--
-- Everything is read before the metric is opened: the "# TYPE" line is there
-- only when all interfaces answered, so its absence means "not known", not
-- "nobody".

local ubus = require "ubus"

local function scrape()
  local u = ubus.connect()
  if not u then error("wifi_authorized: no ubus") end

  local stations = {}
  for _, object in ipairs(u:objects()) do
    local ifname = object:match("^hostapd%.(.+)$")
    if ifname then
      local reply = u:call(object, "get_clients", {})
      if not reply then
        u:close()
        error("wifi_authorized: " .. object .. " did not answer get_clients")
      end
      for mac, client in pairs(reply.clients or {}) do
        stations[#stations + 1] = {
          labels = {ifname = ifname, mac = mac},
          authorized = client.authorized == true and 1 or 0,
        }
      end
    end
  end
  u:close()

  local metric_authorized = metric("wifi_station_authorized", "gauge")
  for _, station in ipairs(stations) do
    metric_authorized(station.labels, station.authorized)
  end
end

return {scrape = scrape}
