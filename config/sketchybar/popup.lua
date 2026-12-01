local hides = {}

local watcher = sbar.add("item", "popup.dismiss", {
  drawing = false,
  updates = true,
})

local function close_all()
  for _, hide in pairs(hides) do
    hide()
  end
end

watcher:subscribe("front_app_switched", close_all)

local M = {}

function M.register(name, hide, items)
  hides[name] = hide
  for i = 1, #items do
    items[i]:subscribe("mouse.exited.global", hide)
  end
end

function M.close_others(name)
  for n, hide in pairs(hides) do
    if n ~= name then
      hide()
    end
  end
end

return M
