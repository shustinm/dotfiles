local colors = require("colors")
local icons = require("icons")
local settings = require("settings")

local vpn = sbar.add("item", "widgets.vpn", {
  position = "right",
  drawing = false,
  icon = {
    string = icons.vpn,
    color = colors.green,
  },
  label = {
    string = "VPN",
    font = { family = settings.font.numbers },
    color = colors.green,
  },
  updates = true,
  update_freq = 5,
})

local bracket = sbar.add("bracket", "widgets.vpn.bracket", { vpn.name }, {
  drawing = false,
  background = { color = colors.bg1 }
})

local padding = sbar.add("item", "widgets.vpn.padding", {
  position = "right",
  drawing = false,
  width = settings.group_paddings
})

local visible = false
local current = ""

local function set_visible(is_open)
  if visible == is_open then return end
  visible = is_open
  vpn:set({ drawing = is_open })
  bracket:set({ drawing = is_open })
  padding:set({ drawing = is_open })
end

local function display_name(raw)
  if raw:find("Cato", 1, true) then return "Cato" end
  return "WG"
end

local function apply(raw)
  raw = raw:gsub("%s+$", "")
  if raw == "" then
    current = ""
    set_visible(false)
    return
  end
  if current == raw and visible then return end
  current = raw
  local label = display_name(raw)
  vpn:set({
    icon = { color = colors.green },
    label = { string = label, color = colors.green },
  })
  set_visible(true)
end

local function check_vpn()
  sbar.exec([=[ifconfig -v 2>/dev/null | awk '
/^utun[0-9]/ { ip="" }
/^[ \t]*inet / { ip=$2 }
/desc:"VPN:/ {
  line=$0
  sub(/.*desc:"VPN: /, "", line)
  sub(/".*/, "", line)
  if (ip != "") { print line; exit }
}
']=], apply)
end

vpn:subscribe("mouse.clicked", function()
  if current:find("Cato", 1, true) then
    sbar.exec("open -a CatoClient")
  else
    sbar.exec("open -a WireGuard")
  end
end)

vpn:subscribe({ "routine", "system_woke", "forced", "wifi_change" }, check_vpn)

check_vpn()
