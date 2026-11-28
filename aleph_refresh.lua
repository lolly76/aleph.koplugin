-- Aleph for Grimmory modification, 2026-11-28: how Aleph's own screens are
-- refreshed on a colour e-ink screen.
--[[--
A Kaleido colour screen (Kobo Libra Colour, Clara Colour, Elipsa 2E...:
KOReader's Device:hasKaleidoWfm()) shows colour through its own waveforms
only, and KOReader picks them for a refresh that is "partial" or "full" and
asked to dither (ffi/framebuffer_mxcfb.lua, mxc_update). A "ui" refresh,
which Aleph's pages used (as BookOrbit's plugin, which they come from,
does), never uses them, whether asked to dither or not: Home, the library,
the book pages and the sheets were refreshed in black and white over
colour (washed out colours, ghosts of the page before, tints that did not
change) until a full refresh.

So on such a screen, with KOReader's colour on, Aleph refreshes its screens
"[partial]" (REAGL, with no flash and never promoted to a flashing one
after a number of pages, unlike "partial") asking to dither, which becomes
GLRC16; a "full" one asks to dither too (GCC16), and a "flashui", which
stays black and white there, becomes that "full". Elsewhere, nothing
changes.

  local Refresh = require("aleph_refresh")
  Refresh.mode("ui", region)          -- mode, region, dither
  Refresh.dirty(widget, "ui", region) -- UIManager:setDirty with them
  Refresh.show(widget, "ui", region)  -- UIManager:show with them
  Refresh.close(widget, "ui", region) -- UIManager:close with them
]]

local R = {}

-- (Tests set it.)
R._colour = nil

-- A colour screen with Kaleido waveforms, KOReader's colour on.
function R.colour()
    if R._colour ~= nil then return R._colour end
    local ok, on = pcall(function()
        local Device = require("device")
        return Device.hasKaleidoWfm ~= nil and Device:hasKaleidoWfm()
            and Device.screen ~= nil and Device.screen:isColorEnabled()
    end)
    return ok and on and true or false
end

local CHANGE = {
    ui = "[partial]", ["[ui]"] = "[partial]", partial = "[partial]", ["[partial]"] = "[partial]",
    flashui = "full", full = "full", flashpartial = "full",
}

-- The refresh for one of Aleph's screens: mode, region, dither. "fast" and
-- "a2" (a button pressed) are left as they are: the screen is refreshed
-- again just after.
function R.mode(mode, region, dither)
    if R.colour() and CHANGE[mode] then return CHANGE[mode], region, true end
    return mode, region, dither
end

function R.dirty(widget, mode, region, dither)
    local UIManager = require("ui/uimanager")
    local m, r, d = R.mode(mode, region, dither)
    return UIManager:setDirty(widget, m, r, d)
end

function R.show(widget, mode, region, x, y, dither)
    local UIManager = require("ui/uimanager")
    local m, r, d = R.mode(mode, region, dither)
    return UIManager:show(widget, m, r, x, y, d)
end

function R.close(widget, mode, region, dither)
    local UIManager = require("ui/uimanager")
    local m, r, d = R.mode(mode, region, dither)
    return UIManager:close(widget, m, r, d)
end

return R
