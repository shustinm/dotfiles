local colors = require("colors")
local settings = require("settings")

sbar.add("event", "cursor_agent")

local cursor = sbar.add("item", "widgets.cursor", {
  position = "right",
  drawing = false,
  icon = {
    string = ":cursor:",
    font = "sketchybar-app-font:Regular:16.0",
    color = colors.grey,
  },
  label = {
    string = "ready",
    font = { family = settings.font.numbers },
    color = colors.grey,
  },
  updates = true,
  update_freq = 2,
})

local bracket = sbar.add("bracket", "widgets.cursor.bracket", { cursor.name }, {
  drawing = false,
  background = { color = colors.bg1 }
})

local padding = sbar.add("item", "widgets.cursor.padding", {
  position = "right",
  drawing = false,
  width = settings.group_paddings
})

local visible = false

local function apply(status, count)
  count = tonumber(count) or 0
  local color = colors.green
  local label = "ready"
  if status == "running" then
    color = colors.yellow
    label = count > 1 and ("run " .. count) or "running"
  end
  cursor:set({
    icon = { color = color },
    label = { string = label, color = color },
  })
end

local function set_visible(is_open)
  if visible == is_open then return end
  visible = is_open
  cursor:set({ drawing = is_open })
  bracket:set({ drawing = is_open })
  padding:set({ drawing = is_open })
  if not is_open then
    sbar.exec('rm -rf "$HOME/.cache/cursor-agent-status"')
    apply("ready", 0)
  end
end

local function check_app()
  sbar.exec("lsappinfo find LSDisplayName=Cursor", function(out)
    set_visible(out:find('"Cursor"', 1, true) ~= nil)
  end)
end

-- Markers linger when stop/sessionEnd is missed; drop idle ones (15m) and refresh label.
local function sync_status()
  sbar.exec(
    [[sh -c 'dir="$HOME/.cache/cursor-agent-status"; find "$dir" -maxdepth 1 -type f ! -name ".*" -mmin +15 -delete 2>/dev/null; n=$(find "$dir" -maxdepth 1 -type f ! -name ".*" 2>/dev/null | wc -l); n=${n// /}; now=$(date +%s); if [ -f "$dir/.hold" ] && [ "$now" -lt "$(tr -d " \n" < "$dir/.hold")" ]; then echo "running 1"; elif [ "${n:-0}" -gt 0 ]; then echo "running $n"; else rm -f "$dir/.hold"; echo "ready 0"; fi']],
    function(out)
      local status, count = out:match("(%S+)%s+(%d+)")
      apply(status, count)
      check_app()
    end
  )
end

cursor:subscribe("cursor_agent", function(env)
  set_visible(true)
  apply(env.STATUS, env.COUNT)
end)

cursor:subscribe("mouse.clicked", function()
  sbar.exec("open -a Cursor")
end)

cursor:subscribe({ "routine", "system_woke", "forced" }, sync_status)

cursor:subscribe("front_app_switched", function(env)
  if env.INFO == "Cursor" then
    set_visible(true)
  else
    check_app()
  end
end)

sync_status()
