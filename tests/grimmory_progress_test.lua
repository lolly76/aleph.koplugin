-- Aleph for Grimmory modification, 2026-11-28: reading progress after
-- BookOrbit's plugin: sent as the device sleeps and asked for as it wakes, a
-- place further on in Grimmory never overwritten by one not compared with it,
-- nothing asked again after a reload, and a book Grimmory's KOReader
-- interface does not know going by the account's progress.
-- Run from the plugin folder: luajit tests/grimmory_progress_test.lua
package.path = "./?.lua;" .. package.path

local tmp = os.getenv("ALEPH_TEST_DIR") or "/tmp"
os.remove(tmp .. "/aleph_grimmory_state.lua")
local store = {}
G_reader_settings = {
    readSetting = function(_self, k) return store[k] end,
    saveSetting = function(_self, k, v) store[k] = v end,
    flush = function() end,
}
package.preload["logger"] = function() return { info = function() end, warn = function() end, dbg = function() end } end
package.preload["datastorage"] = function() return { getSettingsDir = function() return tmp end, getDataDir = function() return tmp end } end
package.preload["ffi/sha2"] = function() return { md5 = function(s) return "md5:" .. s end } end
package.preload["ffi/util"] = function() return { template = function(s, ...) local a = { ... }; return (s:gsub("%%(%d)", function(i) return tostring(a[tonumber(i)]) end)) end } end
local connected = true
package.preload["ui/network/manager"] = function() return { isConnected = function() return connected end, runWhenOnline = function() end } end
local toasts = {}
package.preload["aleph_toast"] = function() return { show = function(s) toasts[#toasts + 1] = s end } end
package.preload["ui/uimanager"] = function() return {
    scheduleIn = function(_s, _t, fn) fn() end, nextTick = function(_s, fn) fn() end,
    unschedule = function() end, show = function() end, close = function() end, setDirty = function() end } end
package.preload["aleph_gettext"] = function() return function(s) return s end end
local events = {}
package.preload["ui/event"] = function() return { new = function(_s, name, arg) events[#events + 1] = name .. " " .. tostring(arg); return { name, arg } end } end
package.preload["util"] = function() return { partialMD5 = function() return "hash" end } end
package.preload["aleph_job"] = function() return { available = function() return false end } end
local asked = {}
package.preload["aleph_confirm"] = function() return { show = function(o) asked[#asked + 1] = o end } end

-- The pretend Grimmory: kosync positions by hash, the account's books.
local server = { progress = {}, log = {}, books = {} }
local function route(o)
    local path = o.url:gsub("^https?://[^/]+", "")
    server.log[#server.log + 1] = (o.method or "GET") .. " " .. path
    if path:match("^/api/koreader/") then
        if o.method == "PUT" then
            if o.json.document == "other" then return 404 end
            server.progress[o.json.document] = o.json
            return 200, {}
        end
        local hash = path:match("/syncs/progress/(.+)$")
        local p = hash and server.progress[hash]
        if not p then return 404 end
        return 200, { document = hash, percentage = p.percentage, progress = p.progress, device = p.device, device_id = p.device_id, timestamp = 5 }
    end
    if path == "/api/v1/auth/refresh" then return 200, { accessToken = "A", refreshToken = "R", expires = 7200 } end
    local id = tonumber(path:match("^/api/v1/books/(%d+)$"))
    if id then return 200, server.books[id] or {} end
    if path == "/api/v1/books/progress" and o.method == "POST" then
        server.posted = o.json
        return 204
    end
    return 404
end
package.preload["aleph_grimmory_http"] = function()
    return { request = function(o) return route(o) end, escape = function(s) return s end, query = function() return "" end }
end

local failures, count = 0, 0
local function eq(got, want, what)
    count = count + 1
    if got ~= want then
        failures = failures + 1
        print("FAIL " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end
local function logHas(s)
    for _i, l in ipairs(server.log) do if l == s then return true end end
    return false
end

local Prefs = require("aleph_prefs")
local G = require("aleph_grimmory")
local Api = require("aleph_grimmory_api")
local S = require("aleph_grimmory_sync")

-- ------------------------------------------------------- G.holdBack (pure)
local far = { pct = 0.6, device_id = "phone" }
eq(G.holdBack(far, { pct = 0.01 }, "kobo"), true, "never compared: further place kept")
eq(G.holdBack(far, { pct = 0.01, checked = 0.6 }, "kobo"), false, "compared, then stayed: sent")
eq(G.holdBack(far, { pct = 0.01, checked = 0.4 }, "kobo"), true, "moved since it was compared: kept")
eq(G.holdBack(far, { pct = 0.01, checked = -1 }, "kobo"), true, "Grimmory had none then: kept")
eq(G.holdBack(far, { pct = 0.01, force = true }, "kobo"), false, "the reader chose to stay")
eq(G.holdBack({ pct = 0.6, device_id = "kobo" }, { pct = 0.01 }, "kobo"), false, "this device's own place")
eq(G.holdBack({ pct = 0.3, device_id = "phone" }, { pct = 0.5 }, "kobo"), false, "behind here")
eq(G.holdBack({ pct = 0.503, device_id = "phone" }, { pct = 0.5 }, "kobo"), false, "the same place")
eq(G.holdBack(nil, { pct = 0.5 }, "kobo"), false, "nothing in Grimmory")

-- ------------------------------------------------------- G.work: asked first
local cred = { base = "http://h", user = "kobo", key = "k" }
server.progress.abc = { percentage = 0.6, progress = "/body/x", device = "Phone", device_id = "phone" }
local r = G.work({ cred = cred, push = { { hash = "abc", pct = 0.01 } }, device = "Kobo", device_id = "kobo" })
eq(r.behind.abc and r.behind.abc.pct, 0.6, "held back: Grimmory's place returned")
eq(r.pushed.abc, nil, "held back: not sent")
eq(server.progress.abc.percentage, 0.6, "held back: Grimmory's place kept")
server.log = {}
r = G.work({ cred = cred, push = { { hash = "abc", pct = 0.01, force = true } }, device = "Kobo", device_id = "kobo" })
eq(r.pushed.abc, true, "forced: sent"); eq(server.progress.abc.percentage, 0.01, "forced: Grimmory has it")
eq(#server.log, 1, "forced: no question first")
server.log = {}
r = G.work({ cred = cred, push = { { hash = "new", pct = 0.2 } }, device = "Kobo", device_id = "kobo" })
eq(r.pushed.new, true, "no position yet (404 to the question): sent")
r = G.work({ cred = cred, push = { { hash = "other", pct = 0.2 } }, device = "Kobo", device_id = "kobo" })
eq(r.unknown.other, true, "a book Grimmory does not know")

-- ------------------------------------------------ the reader: open, sleep, wake
Prefs.set("grimmory_url", "http://h"); Prefs.set("grimmory_user", "kobo"); Prefs.set("grimmory_key", "k")
eq(G.enabled(), true, "configured")
local here = { pct = 0.01, pos = "/body/start" }
local ds = { readSetting = function(_s, k) if k == "partial_md5_checksum" then return "abc" end end }
local ui = {
    document = { file = tmp .. "/Dune.epub" },
    doc_settings = ds,
    rolling = { getLastPercent = function() return here.pct end, getLastProgress = function() return here.pos end },
    doc_props = { display_title = "Dune" },
    handleEvent = function() end,
}
server.progress.abc = { percentage = 0.6, progress = "/body/x", device = "Phone", device_id = "phone" }

-- Opened offline: nothing compared; closed after a page: Grimmory's 60% kept.
connected = false
G.open(ui, false)
eq(G.weighedPct("abc"), nil, "offline: not compared")
here.pct = 0.02
G.close(ui)
eq(#G.queue(), 1, "queued offline")
connected = true
G.flush()
eq(server.progress.abc.percentage, 0.6, "a fresh copy's place does not overwrite Grimmory's")
eq(#G.queue(), 0, "held back: no longer waiting")
eq(#asked, 0, "the book is closed: nothing offered")

-- Opened online: offered; "Stay here" sends this place.
G.open(ui, false)
eq(#asked, 1, "offered to go further on")
eq(asked[1].modal, true, "an answer is needed")
asked[1].on_cancel()
eq(G.weighedPct("abc"), 0.02, "stay: compared, with this place now Grimmory's")
eq(server.progress.abc.percentage, 0.02, "stay: this place sent")
asked = {}

-- The device sleeps (offline), another device reads on, the device wakes.
here.pct = 0.05
connected = false
G.save(ui)
eq(#G.queue(), 1, "asleep: where it is waits")
server.progress.abc = { percentage = 0.7, progress = "/body/y", device = "Phone", device_id = "phone" }
connected = true
G.refresh(ui)
eq(server.progress.abc.percentage, 0.7, "woken: the other device's further place kept")
eq(#asked, 1, "woken: offered to go there")
asked[1].on_ok()
eq(events[#events], "GotoXPointer /body/y", "went there")
eq(G.weighedPct("abc"), 0.7, "went: compared")
asked = {}

-- Asked once again within a few seconds (waking, then Wi-Fi): one question.
server.log = {}
G.pull(ui)
eq(#server.log, 0, "not asked again at once")

-- A reload (layout change): closed and opened again, nothing asked.
here.pct = 0.7; here.pos = "/body/y"
G.close(ui)
server.log = {}
G.open(ui, true)
eq(#server.log, 0, "reload: Grimmory not asked again")
eq(#asked, 0, "reload: nothing offered")
eq(G.weighedPct("abc"), 0.7, "reload: still compared")
-- A real open asks again.
G.close(ui)
G._resetWeighed()
G.open(ui, false)
eq(logHas("GET /api/koreader/syncs/progress/abc"), true, "a real open asks")

-- -------------------------------------- account's progress (kosync 404)
local gb = { id = 7, primaryFile = { id = 3, bookType = "EPUB" } }
eq(Api.progressBody(gb, 0.4567, "epub").fileProgress.progressPercent, 45.7, "EPUB: percentage 0..100")
eq(Api.progressBody(gb, 0.4567, "epub").fileProgress.bookFileId, 3, "for the book's main file")
eq(Api.progressBody(gb, 0.4567, "epub").fileProgress.positionData, nil, "no CFI")
local pb_ = { id = 7, primaryFile = { id = 4, bookType = "PDF" } }
eq(Api.progressBody(pb_, 0.5, "pdf", 12).fileProgress.positionData, "12", "PDF: with its page")
eq(Api.progressBody(pb_, 0.5, "epub"), nil, "an EPUB here, a PDF there: nothing")
eq(Api.progressBody({ id = 7, primaryFile = { id = 5, bookType = "CBX" } }, 0.5, "cbz", 3).fileProgress.positionData, "3", "comic: page")
eq(Api.progressBody({ id = 7, primaryFile = { id = 6, bookType = "MOBI" } }, 0.5, "epub") ~= nil, true, "EPUB here, MOBI there: both ebooks")
eq(Api.progressBody({ id = 7 }, 0.5, "epub"), nil, "no file known: nothing")
eq(Api.progressFrom({ epubProgress = { percentage = 42 } }, "epub").pct, 0.42, "EPUB progress read")
eq(Api.progressFrom({ koreaderProgress = { percentage = 30 } }, "epub").pct, 0.3, "else KOReader's")
eq(Api.progressFrom({}, "epub"), nil, "none")

-- Signed in, the book matched as Grimmory's 9.
S._resetState({ ids = { [tmp .. "/Other.epub"] = 9 }, sent = {}, shelves = { books = {}, placed = {} } })
Prefs.set("grimmory_api", { user = "alex", access = "A", access_exp = os.time() + 3600, refresh = "R", refresh_exp = os.time() + 9999 })
eq(S.signedIn(), true, "signed in")
local ods = { readSetting = function(_s, k) if k == "partial_md5_checksum" then return "other" end end }
local oui = {
    document = { file = tmp .. "/Other.epub" }, doc_settings = ods,
    rolling = { getLastPercent = function() return 0.25 end, getLastProgress = function() return "/body/z" end },
    handleEvent = function() end,
}
server.books[9] = { id = 9, primaryFile = { id = 90, bookType = "EPUB" }, epubProgress = { percentage = 10 } }
G._resetWeighed()
G.open(oui, false)
eq(#asked, 0, "account behind here: nothing offered")
eq(G.weighedPct("other"), 0.1, "compared with the account's progress")
G.close(oui)
S.flush()
eq(server.posted and server.posted.bookId, 9, "sent as the account's progress")
eq(server.posted and server.posted.fileProgress.progressPercent, 25, "at 25%")
-- Further on in the account, not compared: kept, and the open book offers it.
server.posted = nil
server.books[9] = { id = 9, primaryFile = { id = 90, bookType = "EPUB" }, epubProgress = { percentage = 80 } }
G._resetWeighed()
connected = false
G.open(oui, false)
connected = true
G.close(oui)
S.flush()
eq(server.posted, nil, "the account's further place kept")
-- Open again: offered from the account.
G.open(oui, false)
eq(#asked, 1, "offered from the account's progress")
eq(asked[1] and asked[1].text, "Grimmory has this book at 80%.", "the account's percentage")
-- Not matched: nothing queued.
S._resetState({ ids = {}, sent = {}, shelves = { books = {}, placed = {} } })
Prefs.set("grimmory_ops", nil)
S.progressFallback({ path = tmp .. "/Other.epub", pct = 0.3 })
eq(#S.ops(), 0, "a book the account did not match: nothing")

print(count .. " checks, " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
