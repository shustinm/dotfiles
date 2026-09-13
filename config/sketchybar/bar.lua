local colors = require("colors")

-- Equivalent to the --bar domain
sbar.bar({
  height = 40,
  color = colors.bar.bg,
  padding_right = 2,
  padding_left = 2,
  -- Required so sketchybar-toggle can hide this bar for the native menu bar.
  topmost = "window",
})
