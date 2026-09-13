-- Require the sketchybar module
sbar = require("sketchybar")

-- Set the bar name, if you are using another bar instance than sketchybar
-- sbar.set_bar_name("bottom_bar")

-- Bundle the entire initial configuration into a single message to sketchybar
sbar.begin_config()
require("bar")
require("default")
require("items")
sbar.end_config()

-- sketchybar-toggle is managed by LaunchAgent com.sketchybar-toggle.agent
-- (see config/sketchybar/com.sketchybar-toggle.agent.plist). Do not pkill it
-- from here — config reloads were leaving the bar with no toggle running.

-- Run the event loop of the sketchybar module (without this there will be no
-- callback functions executed in the lua module)
sbar.event_loop()
