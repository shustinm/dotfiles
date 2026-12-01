local icons = require("icons")
local colors = require("colors")
local settings = require("settings")
local popup = require("popup")

sbar.add("event", "vpn_change")
sbar.exec("killall network_load >/dev/null")

local popup_width = 250
local max_vpns = 8
local vpn_on = false
local link_kind = "wifi"
local link_up = false

local wifi = sbar.add("item", "widgets.wifi", {
  position = "right",
  label = { drawing = false },
  updates = true,
  update_freq = 5,
})

local wifi_bracket = sbar.add("bracket", "widgets.wifi.bracket", { wifi.name }, {
  background = { color = colors.bg1 },
  popup = { align = "center", height = 30 }
})

local ssid = sbar.add("item", {
  position = "popup." .. wifi_bracket.name,
  icon = {
    font = {
      style = settings.font.style_map["Bold"]
    },
    string = icons.wifi.router,
  },
  width = popup_width,
  align = "center",
  label = {
    font = {
      size = 15,
      style = settings.font.style_map["Bold"]
    },
    max_chars = 18,
    string = "????????????",
  },
  background = {
    height = 2,
    color = colors.grey,
    y_offset = -15
  }
})

local hostname = sbar.add("item", {
  position = "popup." .. wifi_bracket.name,
  icon = {
    align = "left",
    string = "Hostname:",
    width = popup_width / 2,
  },
  label = {
    max_chars = 20,
    string = "????????????",
    width = popup_width / 2,
    align = "right",
  }
})

local ip = sbar.add("item", {
  position = "popup." .. wifi_bracket.name,
  icon = {
    align = "left",
    string = "IP:",
    width = popup_width / 2,
  },
  label = {
    string = "???.???.???.???",
    width = popup_width / 2,
    align = "right",
  }
})

local mask = sbar.add("item", {
  position = "popup." .. wifi_bracket.name,
  icon = {
    align = "left",
    string = "Subnet mask:",
    width = popup_width / 2,
  },
  label = {
    string = "???.???.???.???",
    width = popup_width / 2,
    align = "right",
  }
})

local router = sbar.add("item", {
  position = "popup." .. wifi_bracket.name,
  icon = {
    align = "left",
    string = "Router:",
    width = popup_width / 2,
  },
  label = {
    string = "???.???.???.???",
    width = popup_width / 2,
    align = "right",
  },
})

sbar.add("item", {
  position = "popup." .. wifi_bracket.name,
  icon = {
    font = { style = settings.font.style_map["Bold"] },
    string = icons.vpn,
  },
  width = popup_width,
  align = "center",
  label = {
    font = {
      size = 15,
      style = settings.font.style_map["Bold"]
    },
    string = "VPN",
  },
  background = {
    height = 2,
    color = colors.grey,
    y_offset = -15
  }
})

local vpn_rows = {}
local vpn_services = {}

for i = 1, max_vpns do
  local row = sbar.add("item", "wifi.vpn." .. i, {
    position = "popup." .. wifi_bracket.name,
    drawing = false,
    icon = {
      align = "left",
      string = "????",
      width = popup_width / 2,
      font = { style = settings.font.style_map["Bold"] },
    },
    label = {
      string = "Connect",
      width = popup_width / 2,
      align = "right",
    },
  })
  vpn_rows[i] = row
  local index = i
  row:subscribe("mouse.clicked", function()
    local svc = vpn_services[index]
    if not svc then return end
    local action = svc.status == "Connected" and "stop" or "start"
    row:set({ label = { string = action == "stop" and "Disconnecting…" or "Connecting…", color = colors.yellow } })
    sbar.exec('scutil --nc ' .. action .. ' "' .. svc.name .. '"', function()
      sbar.delay(1, function()
        sbar.trigger("vpn_change")
      end)
    end)
  end)
end

sbar.add("item", { position = "right", width = settings.group_paddings })

local function apply_link_icon()
  local icon = icons.wifi.disconnected
  local color = colors.red
  if link_up then
    icon = (link_kind == "ethernet") and icons.wifi.ethernet or icons.wifi.connected
    color = vpn_on and colors.green or colors.white
  end
  wifi:set({
    icon = { string = icon, color = color },
    label = {
      drawing = vpn_on,
      string = icons.vpn,
      color = colors.green,
    },
  })
end

local function parse_vpns(out)
  local services = {}
  local connected = false
  for line in out:gmatch("[^\r\n]+") do
    local status, name = line:match("^(Connected)\t(.+)$")
    if not status then
      status, name = line:match("^(Disconnected)\t(.+)$")
    end
    if status and name then
      name = name:gsub("%s+$", "")
      services[#services + 1] = { status = status, name = name }
      if status == "Connected" then connected = true end
    end
  end
  return services, connected
end

local function check_vpn()
  sbar.exec([=[scutil --nc list | awk '
/VPN \(/ {
  status = ($0 ~ /\(Connected\)/) ? "Connected" : "Disconnected"
  n = split($0, a, "\"")
  if (n >= 2) print status "\t" a[2]
}']=], function(out)
    local services, connected = parse_vpns(out)
    vpn_on = connected
    apply_link_icon()
    for i = 1, max_vpns do
      local svc = services[i]
      vpn_services[i] = svc
      if svc then
        local is_on = svc.status == "Connected"
        vpn_rows[i]:set({
          drawing = true,
          icon = {
            string = svc.name,
            color = is_on and colors.green or colors.white,
          },
          label = {
            string = is_on and "Connected" or "Connect",
            color = is_on and colors.green or colors.grey,
          },
        })
      else
        vpn_rows[i]:set({ drawing = false })
      end
    end
  end)
end

local function refresh_link()
  sbar.exec([=[
    iface=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
    [ -z "$iface" ] && iface=en0
    port=$(networksetup -listallhardwareports | awk -v d="$iface" '
      /^Hardware Port:/ { p=$0; sub(/^Hardware Port: /,"",p) }
      /^Device: / && $2==d { print p; exit }
    ')
    ip=$(ipconfig getifaddr "$iface" 2>/dev/null)
    printf '%s\t%s\t%s\n' "$iface" "$port" "$ip"
  ]=], function(out)
    local iface, port, ipaddr = out:match("([^\t]*)\t([^\t]*)\t([^\n]*)")
    iface = iface or "en0"
    port = port or ""
    ipaddr = (ipaddr or ""):gsub("%s+$", "")
    link_up = ipaddr ~= ""
    if port:find("Wi-Fi", 1, true) or port == "" then
      link_kind = "wifi"
    else
      link_kind = "ethernet"
    end
    apply_link_icon()
  end)
end

local function refresh_details()
  sbar.exec([=[
    iface=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
    [ -z "$iface" ] && iface=en0
    port=$(networksetup -listallhardwareports | awk -v d="$iface" '
      /^Hardware Port:/ { p=$0; sub(/^Hardware Port: /,"",p) }
      /^Device: / && $2==d { print p; exit }
    ')
    [ -z "$port" ] && port="Wi-Fi"
    ip=$(ipconfig getifaddr "$iface" 2>/dev/null)
    ssid=$("$CONFIG_DIR/helpers/wifi_ssid/bin/WiFiSSID.app/Contents/MacOS/wifi_ssid" 2>/dev/null)
    [ "$ssid" = "<redacted>" ] && ssid=""
    [ -z "$ssid" ] && ssid="$port"
    info=$(networksetup -getinfo "$port")
    mask=$(printf '%s\n' "$info" | awk -F 'Subnet mask: ' '/^Subnet mask: / {print $2}')
    router=$(printf '%s\n' "$info" | awk -F 'Router: ' '/^Router: / {print $2}')
    host=$(networksetup -getcomputername)
    printf '%s\n' "$host" "$ssid" "$ip" "$mask" "$router"
  ]=], function(out)
    local host, title, ipaddr, netmask, gw = out:match("([^\n]*)\n([^\n]*)\n([^\n]*)\n([^\n]*)\n([^\n]*)")
    hostname:set({ label = host })
    ssid:set({
      icon = { string = link_kind == "ethernet" and icons.wifi.ethernet or icons.wifi.router },
      label = title,
    })
    ip:set({ label = ipaddr })
    mask:set({ label = netmask })
    router:set({ label = gw })
  end)
end

local function hide_details()
  wifi_bracket:set({ popup = { drawing = false } })
end

local function toggle_details()
  local should_draw = wifi_bracket:query().popup.drawing == "off"
  if should_draw then
    popup.close_others("wifi")
    wifi_bracket:set({ popup = { drawing = true }})
    refresh_details()
    check_vpn()
  else
    hide_details()
  end
end

wifi:subscribe("mouse.clicked", toggle_details)
popup.register("wifi", hide_details, { wifi })

wifi:subscribe({ "wifi_change", "system_woke", "forced", "routine", "vpn_change" }, function()
  refresh_link()
  check_vpn()
end)

local function copy_label_to_clipboard(env)
  local label = sbar.query(env.NAME).label.value
  sbar.exec("echo \"" .. label .. "\" | pbcopy")
  sbar.set(env.NAME, { label = { string = icons.clipboard, align="center" } })
  sbar.delay(1, function()
    sbar.set(env.NAME, { label = { string = label, align = "right" } })
  end)
end

ssid:subscribe("mouse.clicked", copy_label_to_clipboard)
hostname:subscribe("mouse.clicked", copy_label_to_clipboard)
ip:subscribe("mouse.clicked", copy_label_to_clipboard)
mask:subscribe("mouse.clicked", copy_label_to_clipboard)
router:subscribe("mouse.clicked", copy_label_to_clipboard)

refresh_link()
check_vpn()
