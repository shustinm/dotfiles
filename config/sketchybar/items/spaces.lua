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
      -- string-only label= clobbers highlight; keep the on-screen chip white.
      spaces[sid]:set({ label = { string = icon_line } })
    end)
  end)
end

local function apply(focused)
  focused = trim(focused)
  -- Monitor id is NSScreen order, which is sketchybar's display index.
  -- Resolved live: a startup snapshot leaves every chip on display 1 after
  -- a second screen appears, so that bar draws no workspaces.
  -- Occupied chips plus the workspace currently shown on each monitor.
  -- Highlight follows --visible, not only --focused, so the unfocused
  -- monitor's on-screen chip is not left grey.
  sbar.exec(
    AERO .. " list-workspaces --monitor all --empty no --format '%{workspace} %{monitor-appkit-nsscreen-screens-id}'"
      .. " && echo VISIBLE && "
      .. AERO .. " list-workspaces --monitor all --visible --format '%{workspace}'",
    function(output)
    local occupied = {}
    local display_of = {}
    local visible = {}
    local section = "occupied"
    for raw in string.gmatch(tostring(output or ""), "[^\n]+") do
      local line = trim(raw)
      if line == "VISIBLE" then
        section = "visible"
      elseif section == "occupied" then
        local ws, nss = line:match("^(%S+)%s+(%d+)$")
        if ws then
          occupied[ws] = true
          display_of[ws] = tonumber(nss)
        end
      else
        local ws = line:match("^(%d+)$")
        if ws then
          visible[ws] = true
        end
      end
    end

    local function paint()
      if focused ~= "" then
        occupied[focused] = true
        visible[focused] = true
      end
      local focused_border = is_fullscreen and colors.yellow or colors.grey
      for i = 1, 10 do
        local sid = tostring(i)
        local show = occupied[sid] == true
        local focused_ws = sid == focused
        local on_screen = visible[sid] == true
        local disp = display_of[sid]
        local item_set = {
          drawing = show,
          icon = { highlight = focused_ws },
          label = { highlight = on_screen },
          background = { border_color = on_screen and colors.black or colors.bg2 },
        }
        local bracket_set = {
          drawing = show,
          background = {
            border_color = focused_ws and focused_border
              or (on_screen and colors.grey or colors.bg2),
          },
        }
        local pad_set = { drawing = show }
        if disp then
          item_set.display = disp
          bracket_set.display = disp
          pad_set.display = disp
        end
        spaces[i]:set(item_set)
        space_brackets[i]:set(bracket_set)
        space_paddings[i]:set(pad_set)
        if show then
          update_apps(i)
        end
      end
    end

    if focused ~= "" and not display_of[focused] then
      sbar.exec(AERO .. " list-workspaces --focused --format '%{workspace} %{monitor-appkit-nsscreen-screens-id}'", function(out)
        local ws, nss = trim(tostring(out or "")):match("^(%S+)%s+(%d+)")
        if ws and nss then
          display_of[ws] = tonumber(nss)
          occupied[ws] = true
          visible[ws] = true
        end
        paint()
      end)
    else
      paint()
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

-- Plug, unplug, and wake reassign workspaces after this event. The second
-- pass waits for AeroSpace to finish moving 6-10 onto the new monitor.
space_window_observer:subscribe({ "display_change", "system_woke" }, function(_)
  refresh()
  sbar.exec("sleep 0.5", function()
    refresh()
  end)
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
