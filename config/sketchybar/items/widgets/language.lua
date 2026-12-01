local colors = require("colors")
local icons = require("icons")
local settings = require("settings")

-- Event from https://github.com/FelixKratz/SketchyBar/discussions/345
sbar.add("event", "input_change", "AppleSelectedInputSourcesChangedNotification")

-- ISO codes from https://gist.github.com/ershov/8b31ce19d3be3030891271f17e7bb897
local codes = {
  ABC = "EN", US = "EN", ["USInternational-PC"] = "EN", ["USExtended"] = "EN",
  British = "EN", ["British-PC"] = "EN", Australian = "EN", Canadian = "EN",
  Irish = "EN", Colemak = "EN", Dvorak = "EN", ["ABC-India"] = "EN",
  Hebrew = "HE", ["Hebrew-QWERTY"] = "HE", ["Hebrew-PC"] = "HE",
  Russian = "RU", RussianWin = "RU", ["Russian-Phonetic"] = "RU",
  Ukrainian = "UK", ["Ukrainian-PC"] = "UK", ["Ukrainian-QWERTY"] = "UK",
  German = "DE", ["German-DIN-2137"] = "DE", Austrian = "DE", SwissGerman = "DE",
  ["ABC-QWERTZ"] = "DE",
  French = "FR", ["French-PC"] = "FR", ["ABC-AZERTY"] = "FR", SwissFrench = "FR",
  Spanish = "ES", ["Spanish-ISO"] = "ES", LatinAmerican = "ES",
  Italian = "IT", ["Italian-Pro"] = "IT",
  Portuguese = "PT", Brazilian = "PT", ["Brazilian-Pro"] = "PT", ["Brazilian-ABNT2"] = "PT",
  Dutch = "NL", Belgian = "NL",
  Swedish = "SV", ["Swedish-Pro"] = "SV",
  Norwegian = "NO", Danish = "DA", Finnish = "FI", Icelandic = "IS",
  Polish = "PL", PolishPro = "PL",
  Czech = "CS", Slovak = "SK", Hungarian = "HU", Romanian = "RO",
  Greek = "EL", GreekPolytonic = "EL",
  Arabic = "AR", ["Arabic-QWERTY"] = "AR", ArabicPC = "AR",
  Turkish = "TR", ["Turkish-QWERTY"] = "TR", ["Turkish-Standard"] = "TR",
  ["2SetHangul"] = "KO", Korean = "KO",
  Kotoeri = "JA", Japanese = "JA",
  SCIM = "ZH", TCIM = "ZH", PinyinKeyboard = "ZH",
}

local names = {
  ["U.S."] = "EN", ABC = "EN", British = "EN", Colemak = "EN", Dvorak = "EN",
  Hebrew = "HE", Russian = "RU", Ukrainian = "UK", German = "DE", French = "FR",
  Spanish = "ES", Italian = "IT", Arabic = "AR", Greek = "EL",
}

local function accent(code)
  if code == "EN" then return colors.white end
  if code == "HE" then return colors.orange end
  if code == "RU" then return colors.red end
  if code == "UK" then return colors.yellow end
  if code == "AR" then return colors.green end
  return colors.yellow
end

local function code_from_id(id)
  if not id or id == "" then return nil end
  local suffix = id:match("keylayout%.(.+)$") or id:match("inputmethod%.(.+)$") or id
  if codes[suffix] then return codes[suffix] end
  local last = suffix:match("([^%.]+)$") or suffix
  if codes[last] then return codes[last] end
  local lower = id:lower()
  if lower:find("hebrew", 1, true) then return "HE" end
  if lower:find("russian", 1, true) then return "RU" end
  if lower:find("ukrain", 1, true) then return "UK" end
  if lower:find("arabic", 1, true) then return "AR" end
  if lower:find("german", 1, true) or lower:find("qwertz", 1, true) then return "DE" end
  if lower:find("french", 1, true) or lower:find("azerty", 1, true) then return "FR" end
  if lower:find("spanish", 1, true) then return "ES" end
  if lower:find("kotoeri", 1, true) or lower:find("japanese", 1, true) then return "JA" end
  if lower:find("korean", 1, true) or lower:find("hangul", 1, true) then return "KO" end
  if lower:find("scim", 1, true) or lower:find("pinyin", 1, true) then return "ZH" end
  if lower:find("tcim", 1, true) or lower:find("zhuyin", 1, true) then return "ZH" end
  return last:sub(1, 2):upper()
end

local language = sbar.add("item", "widgets.language", {
  position = "right",
  icon = {
    string = icons.globe,
    font = {
      style = settings.font.style_map["Regular"],
      size = 16.0,
    },
  },
  label = {
    string = "??",
    font = { family = settings.font.numbers },
  },
})

sbar.add("bracket", "widgets.language.bracket", { language.name }, {
  background = { color = colors.bg1 }
})

sbar.add("item", "widgets.language.padding", {
  position = "right",
  width = settings.group_paddings
})

local function apply(out)
  local mode, id, name = out:match("([^\t]*)\t([^\t]*)\t([^\t]*)")
  mode = (mode or ""):gsub("%s+$", "")
  id = (id or ""):gsub("%s+$", "")
  name = (name or ""):gsub("%s+$", "")
  local code = code_from_id(mode) or code_from_id(id) or names[name] or "??"
  local color = accent(code)
  language:set({
    icon = { color = color },
    label = { string = code, color = color },
  })
end

local function refresh()
  sbar.exec([=[
    domain="com.apple.HIToolbox"
    mode=$(defaults read "$domain" AppleSelectedInputSources 2>/dev/null \
      | sed -nE 's/.*"Input Mode" *= *"([^"]+)".*/\1/p' | head -1)
    id=$(defaults read "$domain" AppleCurrentKeyboardLayoutInputSourceID 2>/dev/null)
    name=$(defaults read "$domain" AppleSelectedInputSources 2>/dev/null \
      | sed -nE 's/.*"KeyboardLayout Name" *= *"?([^";]+)"?;.*/\1/p' | head -1)
    printf '%s\t%s\t%s\n' "${mode}" "${id}" "${name}"
  ]=], apply)
end

language:subscribe("input_change", function()
  sbar.delay(0.1, refresh)
end)

language:subscribe({ "forced", "system_woke" }, refresh)

language:subscribe("mouse.clicked", function(env)
  if env.BUTTON == "right" then
    sbar.exec("open 'x-apple.systempreferences:com.apple.Keyboard-Settings.extension'")
    return
  end
  sbar.exec("$CONFIG_DIR/helpers/cycle_input/bin/cycle_input", function()
    sbar.delay(0.1, refresh)
  end)
end)

refresh()
