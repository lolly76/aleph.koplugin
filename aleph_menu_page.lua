-- Modified for Aleph, 2026-11-07. Unofficial local-only fork. See NOTICE.
--[[--
A full-screen Aleph page or sheet, drawn with the dashboard's primitives.

The page builds its content with a build function and routes every tap to the
action of the hit area drawn under the finger, like the board's tiles. A sheet
keeps a lightened copy of the screen it opened over as its backdrop, so the
page underneath is never redrawn while the sheet is up and closing it is one
refresh. On a D-pad device the arrow keys move a focus ring between hit areas
and Press runs the focused one.
]]

local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")

local BoardMetrics = require("aleph_board_metrics")
local BoardUI = require("aleph_board_ui")
local KeyNav = require("aleph_keynav")

local Screen = Device.screen
local INK = BoardMetrics.INK
local px = BoardMetrics.px

local MenuPage = InputContainer:extend{
    covers_fullscreen = true,
    -- function(page, w, h) returning the page's widget.
    build = nil,
    -- function(page, action), for actions the page does not handle itself.
    on_action = nil,
    -- function(page, action) returning true when the page handled Back
    -- itself (a page with a stack of its own); otherwise Back closes it.
    on_back = nil,
    on_close = nil,
    -- A sheet: keep the screen underneath, lightened, as the backdrop.
    backdrop = false,
    -- Taps outside panel_rect (set by build) close the page.
    dismiss_outside = false,
    panel_rect = nil,
    -- function(page, ges) returning true when it used a swipe (paged text).
    on_swipe = nil,
    -- function(page, delta): the page-turn keys, for pages that turn.
    on_page_key = nil,
    -- function(page, action): a hold on a hit area (true when used).
    on_hold = nil,
    name = "aleph_menu_page",
}

local SCRIM = 0.62

-- What is on screen, as the backdrop of a sheet, kept in gray: once lightened
-- the colours are not missed, and a gray copy is a quarter of a colour
-- screen's (about 2 MB instead of about 8.5 MB on a Colorsoft; the same on a
-- gray screen). Same rotation and night mode as the screen, so it is copied
-- and drawn back by KOReader's fast blitter. A plain copy if that fails.
function MenuPage.grayBackdrop(w, h)
    local screen_bb = Screen.bb
    if screen_bb:getType() ~= Blitbuffer.TYPE_BB8 then
        local ok, gray = pcall(function()
            local bb = Blitbuffer.new(w, h, Blitbuffer.TYPE_BB8)
            bb:setInverse(screen_bb:getInverse())
            bb:blitFrom(screen_bb, 0, 0, 0, 0, w, h)
            return bb
        end)
        if ok and gray then return gray end
    end
    return screen_bb:copy()
end

function MenuPage:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if self.backdrop then
        self.backdrop_bb = MenuPage.grayBackdrop(self.dimen.w, self.dimen.h)
        self.backdrop_bb:lightenRect(0, 0, self.dimen.w, self.dimen.h, SCRIM)
    end
    self.ges_events = {
        TapPage = { GestureRange:new{ ges = "tap", range = self.dimen } },
        SwipePage = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }
    if self.on_hold then
        self.ges_events.HoldPage = { GestureRange:new{ ges = "hold", range = self.dimen } }
    end
    self.key_events = self.key_events or {}
    if Device:hasKeys() then
        self.key_events.ClosePage = { { Device.input.group.Back } }
    end
    if self.on_page_key and Device:hasKeys() then
        self.key_events.PageKeyFwd = { { Device.input.group.PgFwd } }
        self.key_events.PageKeyBack = { { Device.input.group.PgBack } }
    end
    if KeyNav.enabled() then
        self.key_events.FocusUp = { { "Up" } }
        self.key_events.FocusDown = { { "Down" } }
        self.key_events.FocusLeft = { { "Left" } }
        self.key_events.FocusRight = { { "Right" } }
        self.key_events.PressFocus = { { "Press" } }
    end
    self:rebuild()
end

function MenuPage:rebuild()
    local widget, hits = BoardUI.collectHits(function()
        return self.build(self, self.dimen.w, self.dimen.h)
    end)
    if self[1] and self[1].free then self[1]:free() end
    self[1] = widget
    self.hits = hits
    if self.focus_index and self.focus_index > #hits then self.focus_index = #hits end
end

-- Rebuilds and repaints. The sheet's backdrop never changes, so a rebuild only
-- needs the panel's rectangle when the panel kept its size.
function MenuPage:refresh(mode)
    local before = self.panel_rect and self.panel_rect:copy() or nil
    self:rebuild()
    local region = self.dimen
    if before and self.panel_rect and before.h == self.panel_rect.h then region = self.panel_rect end
    UIManager:setDirty(self, function() return require("aleph_refresh").mode(mode or "ui", region) end)
end

-- Aleph modification, 2026-11-19 (1.2.49): the screen turned (or changed
-- size) while the page was open. KOReader tells only the reader or the file
-- browser, not the windows over them, so a page opened from a book kept the
-- old size. Now the page sees it when it is next drawn, or when it hears
-- SetDimensions: it is laid out again for the new size. A sheet closes
-- instead: its backdrop is a picture of the screen in the old shape.
-- False when the page is closing and should not be drawn.
function MenuPage:fitScreen()
    local w, h = Screen:getWidth(), Screen:getHeight()
    if w == self.dimen.w and h == self.dimen.h then return true end
    if self.backdrop_bb or self.backdrop then
        if not self._closing_for_size then
            self._closing_for_size = true
            UIManager:nextTick(function() self:close() end)
        end
        return false
    end
    -- In place: the gesture ranges hold this same rectangle.
    self.dimen.w, self.dimen.h = w, h
    BoardMetrics.refresh()
    self:rebuild()
    require("aleph_refresh").dirty(self, "full")
    return true
end

function MenuPage:onSetDimensions()
    if not self.closed then self:fitScreen() end
end

function MenuPage:paintTo(bb, x, y)
    if not self:fitScreen() then return end
    if self.backdrop_bb then
        bb:blitFrom(self.backdrop_bb, 0, 0, 0, 0, self.dimen.w, self.dimen.h)
    else
        bb:paintRect(0, 0, self.dimen.w, self.dimen.h, INK.white)
    end
    self[1]:paintTo(bb, x, y)
    local focused = self.focus_index and self.hits[self.focus_index]
    if focused and focused.dimen then
        local d = focused.dimen
        local ring = math.max(2, px(2.5))
        bb:paintBorder(d.x - ring, d.y - ring, d.w + 2 * ring, d.h + 2 * ring, ring, INK.black, px(8))
    end
end

function MenuPage:onCloseWidget()
    if self.backdrop_bb then
        self.backdrop_bb:free()
        self.backdrop_bb = nil
    end
    if self[1] and self[1].free then self[1]:free() end
end

function MenuPage:close()
    if self.closed then return end
    self.closed = true
    require("aleph_refresh").close(self, "ui")
    if self.on_close then self.on_close(self) end
end

function MenuPage:onClosePage()
    self:runAction({ kind = "back" })
    return true
end

-- The smallest area under the finger wins, so a button drawn inside a row
-- (Test inside the server field) is reachable whatever order they were built.
function MenuPage:hitAt(pos)
    local best, best_index, best_size
    for index = #self.hits, 1, -1 do
        local area = self.hits[index]
        local d = area.dimen
        if d and pos:intersectWith(d) and (not best_size or d.w * d.h < best_size) then
            best, best_index, best_size = area, index, d.w * d.h
        end
    end
    if best then return best, best_index end
    -- A near miss goes to the closest area within a finger's width, which
    -- gives the small pills and stepper buttons a target the size of a tap.
    local slop, best_dist = px(14), nil
    for index, area in ipairs(self.hits) do
        local d = area.dimen
        if d then
            local dx = math.max(d.x - pos.x, 0, pos.x - (d.x + d.w))
            local dy = math.max(d.y - pos.y, 0, pos.y - (d.y + d.h))
            local dist = math.max(dx, dy)
            if dist <= slop and (not best_dist or dist < best_dist) then
                best, best_index, best_dist = area, index, dist
            end
        end
    end
    return best, best_index
end

function MenuPage:onTapPage(_, ges)
    local area = ges and ges.pos and self:hitAt(ges.pos)
    if area then
        -- Where the finger landed, for controls that care (a slider).
        self.last_tap = ges.pos
        self:runAction(area.action)
    elseif self.dismiss_outside and self.panel_rect and ges and ges.pos and not ges.pos:intersectWith(self.panel_rect) then
        self:close()
    end
    return true
end

function MenuPage:onHoldPage(_, ges)
    local area = ges and ges.pos and self:hitAt(ges.pos)
    if area and area.action and self.on_hold then self.on_hold(self, area.action) end
    return true
end

-- KOReader's top menu, of the book open or else the file browser: what a
-- swipe down from the top edge opens everywhere else in KOReader. True when
-- it was shown.
function MenuPage.showKOReaderMenu()
    for _i, mod in ipairs({ "apps/reader/readerui", "apps/filemanager/filemanager" }) do
        local ok, UI = pcall(require, mod)
        local menu = ok and UI and UI.instance and UI.instance.menu
        if menu and menu.onShowMenu then
            local shown = pcall(menu.onShowMenu, menu)
            if shown then return true end
        end
    end
    return false
end

-- A sheet closes when pushed back up; pages ignore swipes unless they turn.
-- On a full page (Settings, the library, a book's page) a swipe down from
-- the top edge opens KOReader's top menu over it: the page covers the reader
-- or file browser, which would otherwise never see the gesture.
function MenuPage:onSwipePage(_, ges)
    if not self.backdrop and ges and ges.direction == "south" and ges.pos
            and ges.pos.y < self.dimen.h / 8 and MenuPage.showKOReaderMenu() then
        return true
    end
    if self.on_swipe and ges and self.on_swipe(self, ges) then return true end
    if self.dismiss_outside and ges and ges.direction == "north" then self:close() end
    return true
end

function MenuPage:onPageKeyFwd()
    if self.on_page_key then self.on_page_key(self, 1) end
    return true
end

function MenuPage:onPageKeyBack()
    if self.on_page_key then self.on_page_key(self, -1) end
    return true
end

function MenuPage:runAction(action)
    if not action or action.kind == "noop" then return end
    if action.kind == "back" or action.kind == "close" then
        if action.kind == "back" and self.on_back and self.on_back(self, action) then return end
        self:close()
        return
    end
    if self.on_action then self.on_action(self, action) end
end

-- ------------------------------------------------------------------ focus
function MenuPage:moveFocus(dx, dy)
    local hits = self.hits or {}
    if #hits == 0 then return true end
    local current = self.focus_index and hits[self.focus_index]
    local old = current and current.dimen and current.dimen:copy()
    local best
    if not current or not current.dimen then
        best = 1
    else
        -- The nearest area that way (aleph_keynav.lua, shared with Home).
        best = KeyNav.next(hits, self.focus_index, dx, dy)
    end
    if not best then return true end
    self.focus_index = best
    local ring = math.max(2, px(2.5))
    local function grow(d) return Geom:new{ x = d.x - ring, y = d.y - ring, w = d.w + 2 * ring, h = d.h + 2 * ring } end
    local new = hits[best].dimen
    if old then UIManager:setDirty(self, function() return "fast", grow(old) end) end
    if new then UIManager:setDirty(self, function() return "fast", grow(new) end) end
    return true
end

function MenuPage:onFocusUp() return self:moveFocus(0, -1) end
function MenuPage:onFocusDown() return self:moveFocus(0, 1) end
function MenuPage:onFocusLeft() return self:moveFocus(-1, 0) end
function MenuPage:onFocusRight() return self:moveFocus(1, 0) end

function MenuPage:onPressFocus()
    local area = self.focus_index and self.hits[self.focus_index]
    if area then self:runAction(area.action) end
    return true
end

-- Opens a page over whatever is on screen.
function MenuPage.show(opts)
    local page = MenuPage:new(opts)
    require("aleph_refresh").show(page, "ui")
    return page
end

MenuPage.Blitbuffer = Blitbuffer

return MenuPage
