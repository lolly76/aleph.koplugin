-- Aleph for Grimmory modification, 2026-11-28: Aleph's screens on a Kaleido
-- colour screen (Kobo Libra Colour...) are refreshed with its colour
-- waveforms (aleph_refresh.lua). Run from the plugin folder: luajit tests/refresh_test.lua
package.path = "./?.lua;" .. package.path

local calls = {}
package.preload["ui/uimanager"] = function() return {
    setDirty = function(_s, w, m, r, d) calls[#calls + 1] = { "dirty", w, m, r, d } end,
    show = function(_s, w, m, r, x, y, d) calls[#calls + 1] = { "show", w, m, r, d } end,
    close = function(_s, w, m, r, d) calls[#calls + 1] = { "close", w, m, r, d } end,
} end
local kaleido, colour = true, true
package.preload["device"] = function() return {
    hasKaleidoWfm = function() return kaleido end,
    screen = { isColorEnabled = function() return colour end },
} end

local R = require("aleph_refresh")
local failures, count = 0, 0
local function eq(got, want, what)
    count = count + 1
    if got ~= want then
        failures = failures + 1
        print("FAIL " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end

local region = { x = 1 }
local m, r, d = R.mode("ui", region)
eq(m, "[partial]", "Kaleido: ui becomes a REAGL refresh"); eq(r, region, "same region"); eq(d, true, "asked to dither (GLRC16)")
m, r, d = R.mode("full")
eq(m, "full", "full stays full"); eq(d, true, "dithered (GCC16)")
eq((R.mode("flashui")), "full", "flashui (black and white there) becomes full")
m, r, d = R.mode("fast", region)
eq(m, "fast", "a pressed button stays fast"); eq(d, nil, "not dithered")
eq((R.mode("partial")), "[partial]", "never promoted to a flash")

colour = false
m, r, d = R.mode("ui", region)
eq(m, "ui", "KOReader's colour off: unchanged"); eq(d, nil, "no dither")
colour, kaleido = true, false
m, r, d = R.mode("ui", region, true)
eq(m, "ui", "no Kaleido: unchanged"); eq(d, true, "its own dither kept")
kaleido = true

R.show("page", "ui")
eq(calls[1][1], "show", "show"); eq(calls[1][3], "[partial]", "show: mode"); eq(calls[1][5], true, "show: dither")
R.dirty("page", "ui", region)
eq(calls[2][3], "[partial]", "dirty: mode"); eq(calls[2][4], region, "dirty: region")
R.close("page", "ui")
eq(calls[3][1], "close", "close"); eq(calls[3][5], true, "close: dither")

-- Aleph's own screens all go through it.
local files = { "aleph_actions_page.lua", "aleph_sheet_ui.lua", "aleph_reader_sheet.lua", "aleph_topmenu_page.lua",
    "aleph_bingo_page.lua", "aleph_bookmarks.lua", "aleph_settings_page.lua", "aleph_text_pages.lua",
    "aleph_bookends_page.lua", "aleph_toc.lua", "aleph_owner.lua", "aleph_page_browser.lua", "aleph_browser.lua",
    "aleph_menu_page.lua", "aleph_keynav.lua", "aleph_search.lua", "aleph_panel.lua" }
for _i, f in ipairs(files) do
    local s = io.open(f):read("*a")
    eq(s:find('UIManager:show%(page, "ui"%)') == nil and s:find('UIManager:show%(self, "ui"') == nil
        and s:find('return "ui", ') == nil and s:find('return mode or "ui"') == nil, true, f .. ": through aleph_refresh")
end

print(count .. " checks, " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
