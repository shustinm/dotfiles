-- FelixKratz workspace chips, driven by AeroSpace instead of yabai.
-- Visuals match items/spaces.lua from https://github.com/FelixKratz/dotfiles
-- Use item (not space): space is Mission Control-only.
-- https://github.com/FelixKratz/SbarLua/issues/49

local colors = require("colors")
local settings = require("settings")
local app_icons = require("helpers.app_icons")

local AERO = "/opt/homebrew/bin/aerospace"

sbar.add("event", "aerospace_workspace_change")
sbar.add("event", "aerospace_focus_change")
sbar.add("event", "aerospace_fullscreen_change")

local spaces = {}
local space_brackets = {}
local space_paddings = {}
local is_fullscreen = false

local main_sb, sec_sb = 1, 1
do
  local handle = io.popen(AERO .. " list-monitors --format '%{monitor-id} %{monitor-appkit-nsscreen-screens-id} %{monitor-is-main}' 2>/dev/null")
  if handle then
    for line in handle:read("*a"):gmatch("[^\n]+") do
      local nss, is_main = line:match("%S+%s+(%S+)%s+(%S+)")
      if is_main == "true" then
        main_sb = tonumber(nss) or 1
      elseif nss then
        sec_sb = tonumber(nss) or main_sb
      end
    end
    handle:close()
  end
  if not sec_sb then sec_sb = main_sb end
end

local function display_for(sid)
  if sid <= 5 then return main_sb end
  return sec_sb
end

local function trim(s)
  return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function update_apps(sid)
  sbar.exec(AERO .. " list-windows --workspace " .. sid .. " --format '%{app-name}'", function(output)
    local icon_line = ""
    local seen = {}
    local no_app = true
    for app in string.gmatch(output or "", "[^\n]+") do
      if app ~= "" and not seen[app] then
        seen[app] = true
        no_app = false
        local lookup = app_icons[app]
        icon_line = icon_line .. ((lookup == nil) and app_icons["Default"] or lookup)
      end
    end
    if no_app then
      icon_line = " —"
    end
    sbar.animate("tanh", 10, function()
      spaces[sid]:set({ label = icon_line })
    end)
  end)
end

local function apply(focused)
  focused = trim(focused)
  sbar.exec(AERO .. " list-workspaces --monitor all --empty no", function(output)
    local occupied = {}
    for ws in string.gmatch(output or "", "[^\n]+") do
      occupied[trim(ws)] = true
    end
    if focused ~= "" then
      occupied[focused] = true
    end
    local selected_border = is_fullscreen and colors.yellow or colors.grey
    for i = 1, 10 do
      local show = occupied[tostring(i)] == true
      local selected = tostring(i) == focused
      spaces[i]:set({
        drawing = show,
        icon = { highlight = selected },
        label = { highlight = selected },
        background = { border_color = selected and colors.black or colors.bg2 },
      })
      space_brackets[i]:set({
        drawing = show,
        background = { border_color = selected and selected_border or colors.bg2 },
      })
      space_paddings[i]:set({ drawing = show })
      if show then
        update_apps(i)
      end
    end
  end)
end

local function refresh(focused)
  if focused and focused ~= "" then
    apply(focused)
  else
    sbar.exec(AERO .. " list-workspaces --focused", function(out)
      apply(out)
    end)
  end
end

for i = 1, 10, 1 do
  local space = sbar.add("item", "space." .. i, {
    display = display_for(i),
    icon = {
      font = { family = settings.font.numbers },
      string = i,
      padding_left = 15,
      padding_right = 8,
      color = colors.white,
      highlight_color = colors.red,
    },
    label = {
      padding_right = 20,
      color = colors.grey,
      highlight_color = colors.white,
      font = "sketchybar-app-font:Regular:16.0",
      y_offset = -1,
    },
    padding_right = 1,
    padding_left = 1,
    drawing = false,
    background = {
      color = colors.bg1,
      border_width = 1,
      height = 26,
      border_color = colors.black,
    },
  })

  spaces[i] = space

  local space_bracket = sbar.add("bracket", { space.name }, {
    drawing = false,
    background = {
      color = colors.transparent,
      border_color = colors.bg2,
      height = 28,
      border_width = 2,
    },
  })
  space_brackets[i] = space_bracket

  space_paddings[i] = sbar.add("item", "space.padding." .. i, {
    display = display_for(i),
    drawing = false,
    script = "",
    width = settings.group_paddings,
  })

  space:subscribe("mouse.clicked", function(_)
    sbar.exec(AERO .. " workspace " .. i)
  end)
end

local space_window_observer = sbar.add("item", {
  drawing = false,
  updates = true,
})

space_window_observer:subscribe({
  "forced",
  "aerospace_workspace_change",
  "aerospace_focus_change",
  "front_app_switched",
}, function(env)
  refresh(env.FOCUSED_WORKSPACE)
end)

space_window_observer:subscribe("aerospace_fullscreen_change", function(env)
  is_fullscreen = trim(env.IS_FULLSCREEN) == "true"
  refresh(env.FOCUSED_WORKSPACE)
end)

-- Seed fullscreen state (alt-f / on-focus-changed keep it in sync after).
sbar.exec(AERO .. " list-windows --focused --format '%{window-is-fullscreen}'", function(out)
  is_fullscreen = trim(out) == "true"
  refresh()
end)
