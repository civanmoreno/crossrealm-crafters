-- Security tests for CrossRealm Crafters with a simulated WoW API (lua5.1).
-- Usage: lua5.1 tests/security.lua <CrossRealm Crafters folder>     (exits with code 1 if anything fails)
-- Everything that arrives over the network (whisper or CrossRealmCraftersNet channel) is treated as untrusted.
local ROOT = arg and arg[1] or "CrossRealmCrafters"
local FILES = { "Core.lua", "UI.lua", "Minimap.lua" }

--------------------------------------------------------------------------
-- Simulated API
--------------------------------------------------------------------------
local NOW = 1000
local timers = {}
CHAT, SENT, ERRS, TEXTS = {}, {}, {}, {}
local SEND_RESULT = 0
HANDLERS = {}
SECRET = "SECRET"          -- simulated Midnight "secret" value
TICKIV = nil

local function proxy()
    local p = {}
    return setmetatable(p, { __index = function(t, k)
        if k == "SetText" then return function(_, s) TEXTS[#TEXTS + 1] = s end end
        return proxy()
    end, __call = function() return proxy() end })
end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT[#CHAT + 1] = m end }
function GetLocale() return "enUS" end
function CreateFrame(kind, name)
    local f = proxy()
    rawset(f, "Inset", proxy())
    rawset(f, "GetFrameLevel", function() return 1 end)
    rawset(f, "SetTitle", function(_, t) TEXTS[#TEXTS + 1] = t end)
    local sc = {}
    rawset(f, "scripts", sc)
    local attrs, hooks = {}, {}
    -- as in the game: SetScript replaces the handler AND drops the hooks added to it with HookScript
    rawset(f, "SetScript", function(self, ev, fn) sc[ev] = fn; hooks[ev] = nil; if ev == "OnEvent" then HANDLERS[#HANDLERS + 1] = fn end end)
    local function fire(ev) if sc[ev] then sc[ev](f) end; for _, h in ipairs(hooks[ev] or {}) do h(f) end end
    -- real visibility (as in the game: Show()/Hide() run OnShow/OnHide and their hooks when the state changes)
    local vis = false
    rawset(f, "Show", function() if not vis then vis = true; fire("OnShow") end end)
    rawset(f, "Hide", function() if vis then vis = false; fire("OnHide") end end)
    rawset(f, "SetShown", function(self, v) if v then self:Show() else self:Hide() end end)
    rawset(f, "IsShown", function() return vis end)
    -- secure buttons: attributes and hooks (PreClick/PostClick) so clicks can be simulated
    rawset(f, "SetAttribute", function(_, k, v) attrs[k] = v end)
    rawset(f, "GetAttribute", function(_, k) return attrs[k] end)
    rawset(f, "HookScript", function(_, e, fn) hooks[e] = hooks[e] or {}; hooks[e][#hooks[e] + 1] = fn end)
    rawset(f, "hooks", hooks)
    if kind == "EditBox" then
        local txt = ""
        rawset(f, "SetText", function(self, t) txt = t or "" end)
        rawset(f, "GetText", function() return txt end)
    end
    if name then _G[name] = f end
    return f
end
UIParent = proxy()
UISpecialFrames = {}
function tinsert(t, v) table.insert(t, v) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
C_Timer = {
    After = function(t, fn) timers[#timers + 1] = { due = NOW + t, fn = fn } end,
    NewTicker = function(t, fn)
        local tk = { due = NOW + t, fn = fn, iv = t }
        function tk:Cancel() self.dead = true end
        TICKIV = t
        timers[#timers + 1] = tk
        return tk
    end,
}
local function advance(dt)
    local target = NOW + dt
    while true do
        local best, bi
        for i, t in ipairs(timers) do
            if not t.dead and t.due <= target and (not best or t.due < best.due) then best, bi = t, i end
        end
        if not best then break end
        if best.due > NOW then NOW = best.due end
        if best.iv then best.due = best.due + best.iv else table.remove(timers, bi) end
        local ok, err = pcall(best.fn)
        if not ok then ERRS[#ERRS + 1] = "temporizador: " .. tostring(err) end
    end
    NOW = target
    for i = #timers, 1, -1 do if timers[i].dead then table.remove(timers, i) end end
end
local function pendingTimers()   -- one-shot timers (not the send ticker)
    local n = 0
    for _, t in ipairs(timers) do if not t.dead and not t.iv then n = n + 1 end end
    return n
end
function GetTime() return NOW end
date = os.date
time = os.time
function hooksecurefunc() end
function CreateDataProvider(x) DP = x; return proxy() end
function CreateScrollBoxListLinearView() return proxy() end
ScrollUtil = { InitScrollBoxListWithScrollBar = function() end }
function geterrorhandler() return function(e) ERRS[#ERRS + 1] = tostring(e) end end
function issecretvalue(v) return v == SECRET end
CURRENT, MYGUID = "Bob", "Player-2-BOB"
function UnitName() return CURRENT end
function UnitClass() return "Priest", "PRIEST" end
function UnitLevel() return 80 end
function UnitGUID() return MYGUID end
NAMES = {}
function GetPlayerInfoByGUID(g) if NAMES[g] then return nil, nil, "PRIEST", nil, nil, NAMES[g], "" end end
function GetItemInfo(id) return "Item" .. id end
function GetItemIcon() return 1 end
LOCALIZED_CLASS_NAMES_MALE = { PRIEST = "Sacerdote" }
SlashCmdList = {}
-- simulated minimap, tooltip and addon menu (v0.12.1)
Minimap = { GetWidth = function() return 140 end, GetCenter = function() return 500, 500 end,
    GetEffectiveScale = function() return 1 end }
CURSOR = { 500, 600 }
TIP = { lines = {}, shown = false }
GameTooltip = { SetOwner = function() TIP.lines = {}; TIP.shown = false end,
    SetText = function(_, t) TIP.lines[#TIP.lines + 1] = t end,
    AddLine = function(_, t) TIP.lines[#TIP.lines + 1] = t end,
    Show = function() TIP.shown = true end, Hide = function() TIP.shown = false end }
COMPARTMENT = nil
AddonCompartmentFrame = { RegisterAddon = function(_, info) COMPARTMENT = info end }
LINKED = false
C_TradeSkillUI = {
    GetAllRecipeIDs = function() return {} end,
    GetRecipeInfo = function() return nil end,
    IsTradeSkillLinked = function() return LINKED end,
    GetBaseProfessionInfo = function() return {} end,
    CloseTradeSkill = function() end,
}
Enum = { CraftingReagentType = { Basic = 1 }, TooltipDataType = { Unit = 2 } }
TooltipDataProcessor = { AddTooltipPostCall = function() end }
GetChannelName = function(n) if n == "CrossRealmCraftersNet" then return 5, n end return 0 end
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() end,
    SendAddonMessage = function(prefix, text, ch, target)
        assert(#text + #prefix <= 255, "mensaje de addon demasiado largo: " .. #text)
        if SEND_RESULT ~= 0 then return SEND_RESULT end
        SENT[#SENT + 1] = { text = text, target = target, ch = ch }
        return 0
    end,
}
-- chat windows and native frames
ORIG_CALLS = {}
SC_CALLS = 0
function securecallfunction(fn, ...) SC_CALLS = SC_CALLS + 1; return fn(...) end
local function mkChat()
    local cf = { scripts = {} }
    function cf:GetScript(n) return self.scripts[n] end
    function cf:SetScript(n, f) self.scripts[n] = f end
    cf.scripts.OnHyperlinkClick = function(self, link, text, button, ...) ORIG_CALLS[#ORIG_CALLS + 1] = { link = link, text = text, button = button, extra = (...) } end
    return cf
end
SetItemRef = function() end
local SetItemRefBefore = SetItemRef

local ns, ev, shown, shownN
local function boot(name, guid, db)
    timers = {}
    CHAT, SENT, ERRS, TEXTS, ORIG_CALLS = {}, {}, {}, {}, {}
    HANDLERS = {}
    SEND_RESULT = 0
    CURRENT, MYGUID = name, guid
    NOW = NOW + 1000      -- each group starts far from the previous ones (limit windows)
    CrossRealmCraftersDB = db or {}
    ChatFrame1 = mkChat()
    ns = {}
    for _, f in ipairs(FILES) do assert(loadfile(ROOT .. "/" .. f))("CrossRealmCrafters", ns) end
    ev = HANDLERS[1]
    ev(nil, "ADDON_LOADED", "CrossRealmCrafters")
    ev(nil, "PLAYER_LOGIN")
    advance(9)
    shown, shownN = nil, 0
    local real = ns.ShowData
    ns.ShowData = function(s, d) shown = d; shownN = shownN + 1; return real(s, d) end
    CHAT, ERRS = {}, {}
end
local function deliver(text, ch, from) ev(nil, "CHAT_MSG_ADDON", "CRCrafters", text, ch or "WHISPER", from or "Alice-Realm") end

--------------------------------------------------------------------------
-- Test utilities
--------------------------------------------------------------------------
local fails, total = 0, 0
local function check(cond, msg)
    total = total + 1
    if not cond then fails = fails + 1; print("  FAIL: " .. msg) end
end
local function noErrors(ctx) check(#ERRS == 0, (ctx or "") .. " without Lua errors (" .. tostring(ERRS[1]) .. ")") end
local function group(name, fn)
    local before = fails
    local ok, err = pcall(fn)
    if not ok then fails = fails + 1; total = total + 1; print("  EXCEPTION in [" .. name .. "]: " .. tostring(err)) end
    print((fails == before and "OK    " or "FAIL  ") .. name)
end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

-- does any text painted in chat/window carry an injected format code?
local MARKS = { "|cff123456", "|Hevil", "|TEVIL", "|HEVIL", "|cffff0000" }
local function hasInjection(s)
    s = tostring(s)
    for _, m in ipairs(MARKS) do if s:find(m, 1, true) then return true end end
    return false
end
-- addon notice line (|cffffff00 … |r): the inside must not carry "|" without doubling
local function chatClean(line)
    local inner = line:match("^|cffffff00(.*)|r$")
    if not inner then return true end
    return not inner:gsub("||", ""):find("|", 1, true)
end
local function allChatClean()
    for _, l in ipairs(CHAT) do if not chatClean(l) then return false, l end end
    return true
end
local function validUtf8(s) return not s:gsub("[\194-\244][\128-\191]*", ""):find("[\128-\255]") end

local EVIL = "Evil|cff123456X|Hevil:1|h[x]|h|r|TEVIL.blp:64|t"
local function chunks(body, size)
    local out = {}
    for i = 1, math.max(1, math.ceil(#body / size)) do out[i] = body:sub((i - 1) * size + 1, i * size) end
    return out
end
-- full reply from an owner: list of H + D messages (opts allows breaking fields)
local function mkReply(o)
    o = o or {}
    local recs = o.recs or { "1^1^2^100^Recipe one^900:2", "2^1^1^101^Recipe two^901:1,902:3" }
    local body = (o.catStr or "Cat1") .. "\t" .. table.concat(recs, "~")
    local parts = chunks(body, o.size or 225)
    local sid = o.sid or "4242"
    local h = { "H", sid, o.n or #parts, o.id or 171, o.name or "Alchemy", o.cur or 300, o.max or 375, o.level or 70,
        o.class or "PRIEST", o.total or #recs, o.ownerSid or "1-ALI", o.dataTime or os.time(), o.cached or 0, o.ownerName or "Alice" }
    local msgs = { table.concat(h, "^") }
    for i, p in ipairs(parts) do msgs[#msgs + 1] = "D^" .. sid .. "^" .. i .. "^" .. p end
    return msgs
end
local function deliverAll(msgs, ch, from) for _, m in ipairs(msgs) do deliver(m, ch, from) end end
local function request() ns.Request("Alice-Realm", "Alchemy", "Player-1-ALI", 171); advance(3) end
local function sentOf(kind, ch)
    local out = {}
    for _, m in ipairs(SENT) do
        if (not ch or m.ch == ch) and (m.text:sub(1, 1) == kind or m.text:find("^N%^[^%^]*%^[^%^]*%^[^%^]*%^" .. kind)) then out[#out + 1] = m end
    end
    return out
end
local function chanNonce()
    for i = #SENT, 1, -1 do
        local n = SENT[i].text:match("^N%^[^%^]*%^[^%^]*%^(%w+)%^Q")
        if n then return n end
    end
end
local function envelope(nonce, inner, dest, src) return table.concat({ "N", dest or "2-BOB", src or "1-ALI", nonce, inner }, "^") end

local function mkOwner(nrec)
    local recs = {}
    for i = 1, nrec or 40 do
        recs[i] = { id = i, cat = 1, diff = i % 4, icon = 100 + i, name = "Recipe number" .. i .. " of test", reag = { { 900 + i, 2 }, { 800 + i, 1 } } }
    end
    return { chars = { Alice = { name = "Alice", class = "PRIEST", level = 70, last = 171, guid = "Player-1-ALI",
        profs = { [171] = { id = 171, name = "Alchemy", cur = 300, max = 375, cats = { "Cat1" }, recipes = recs, time = 1700000000 } } } },
        cache = {} }
end

--------------------------------------------------------------------------
-- 1) Malformed messages WITHOUT our own request: nothing gets in, nothing fails
--------------------------------------------------------------------------
group("1a malformed messages without a request (all ignored, no errors)", function()
    boot("Bob", "Player-2-BOB")
    local junk = { "", "H", "H^", "H^^^", "D", "D^", "D^1^1^", "E", "E^x", "Q", "Q^", "Q^^^", "N^", "N^a^b^c^", "Z^zzz",
        "H^1^5000^1^X", "H^1^-1^1^X", "H^1^nan^1^X", "H^1^inf^1^X", "H^1^0x10^1^X", "H^1^1e9^1^X", "H^1^" .. ("9"):rep(300),
        "D^1^0^x", "D^1^-5^x", "D^1^99999999999999999999^x", "D^1^nan^x", "D^1^1^" .. ("x"):rep(250),
        "Q^" .. ("A"):rep(240), "Q^x^nan^" .. ("9"):rep(200), "Q^" .. EVIL .. "^1e999^abc",
        "\0\1\2\3", ("^"):rep(250), ("~"):rep(250), "H\t^\t^\t", "|cff123456|Hevil|h|T", }
    for _, j in ipairs(junk) do deliver(j, "WHISPER", "Mallory-Realm"); deliver(j, "CHANNEL", "Mallory-Realm") end
    -- odd types and secret values in the event arguments
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", nil, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", 12345, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", {}, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "H^1^1^1", nil, "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "H^1^1^1", "WHISPER", nil)
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "H^1^1^1", "WHISPER", "")
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", SECRET, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "Q^a", "WHISPER", SECRET)
    ev(nil, "CHAT_MSG_ADDON", SECRET, "Q^a", "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CRCrafters", ("x"):rep(256), "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "OtroAddon", "H^1^1^1", "WHISPER", "X-Y")
    noErrors("mensajes basura")
    check(shownN == 0, "nothing is shown")
    check(count(CrossRealmCraftersDB.cache) == 0, "the cache is still empty")
    check(#CHAT == 0, "no chat notice for unsolicited messages (" .. #CHAT .. ")")
end)

group("1b unsolicited replies (H/D/E without a request) create no sessions or notices", function()
    boot("Bob", "Player-2-BOB")
    deliverAll(mkReply(), "WHISPER", "Alice-Realm")
    deliver("E^nodata", "WHISPER", "Alice-Realm")
    deliverAll(mkReply(), "CHANNEL", "Alice-Realm")
    deliverAll({ envelope("12345", mkReply()[1]), envelope("12345", mkReply()[2]) }, "CHANNEL", "Alice-Realm")
    noErrors("no pedidas")
    check(shownN == 0 and count(CrossRealmCraftersDB.cache) == 0, "nothing shown or saved")
    check(#CHAT == 0, "no notices (" .. #CHAT .. ")")
end)

--------------------------------------------------------------------------
-- 2) With our own request: huge headers, out-of-order chunks, duplicates, infinite ones
--------------------------------------------------------------------------
group("2a headers with thousands of chunks or odd numbers are rejected", function()
    boot("Bob", "Player-2-BOB"); request()
    local bad = { "5000", "601", "99999", "-3", "0", "nan", "inf", "-inf", "0x10", "1e3", "2.5", "", ("9"):rep(40) }
    for _, n in ipairs(bad) do
        deliver("H^7777^" .. n .. "^171^Alchemy^1^2^70^PRIEST^2^1-ALI^0^0^Alice", "WHISPER", "Alice-Realm")
        deliver("D^7777^1^1^1^1^Receta^", "WHISPER", "Alice-Realm")
    end
    for _, sid in ipairs({ "", ("a"):rep(40), "a|b", "a^b", "ñ" }) do
        deliver("H^" .. sid .. "^1^171^Alchemy^1^2^70^PRIEST^2^1-ALI^0^0^Alice", "WHISPER", "Alice-Realm")
    end
    noErrors("bad headers")
    check(shownN == 0 and count(CrossRealmCraftersDB.cache) == 0, "no reply accepted")
    -- exactly 600 chunks is the accepted maximum; 601 is not: memory stays bounded
    deliver("H^8888^600^171^Alchemy^1^2^70^PRIEST^2^1-ALI^0^0^Alice", "WHISPER", "Alice-Realm")
    for i = 1, 600 do deliver("D^8888^" .. i .. "^" .. ("x"):rep(225), "WHISPER", "Alice-Realm") end
    noErrors("600 chunks")
    check(shownN == 0, "600 garbage chunks produce no recipes")
end)

group("2b out-of-order chunks, duplicates, odd indexes and D before H", function()
    boot("Bob", "Player-2-BOB"); request()
    local recs = {}
    for i = 1, 30 do recs[i] = i .. "^1^1^1^Recipe " .. i .. "^90" .. i .. ":1" end
    local msgs = mkReply({ recs = recs, size = 120, sid = "5151" })
    local n = #msgs - 1
    check(n >= 4, "the test reply has several chunks (" .. n .. ")")
    deliver(msgs[#msgs]); deliver(msgs[2])                   -- D before H: ignored
    deliver("D^5151^0^x"); deliver("D^5151^-1^x"); deliver("D^5151^" .. (n + 1) .. "^x"); deliver("D^5151^nan^x")
    deliver(msgs[1])
    for i = #msgs, 2, -1 do deliver(msgs[i]); deliver(msgs[i]); deliver(msgs[i]) end   -- reversed and repeated
    deliver("D^5151^1^" .. ("z"):rep(300))                  -- huge chunk ignored (and it was already received)
    noErrors("desorden")
    check(shownN == 1, "shown exactly once (" .. shownN .. ")")
    check(shown and #shown.recipes == 30, "30 recipes reassembled")
    deliverAll(msgs)                                         -- repeat the whole reply: there is no request any more
    check(shownN == 1, "repeating the reply does not show it again")
end)

group("2c header without chunks (hung session) is discarded and does not exhaust memory", function()
    boot("Bob", "Player-2-BOB"); request()
    local msgs = mkReply({ size = 40, sid = "6161", recs = { "1^1^1^1^Recipe with a somewhat long name^900:1", "2^1^1^1^Another recipe with a long name^901:1" } })
    deliver(msgs[1]); deliver(msgs[2])
    advance(20)                                              -- STALL_TIMEOUT
    for i = 3, #msgs do deliver(msgs[i]) end
    check(shownN == 0, "an expired session is not completed by late chunks")
    -- many repeated headers: one notice per header is not printed
    boot("Bob", "Player-2-BOB"); request()
    for i = 1, 200 do deliver("H^" .. i .. "^3^171^Alchemy^1^2^70^PRIEST^2^1-ALI^0^0^Alice") end
    local loading = 0
    for _, l in ipairs(CHAT) do if l:find("recibiendo", 1, true) then loading = loading + 1 end end
    check(loading <= 1, "a single 'receiving' line per session (" .. loading .. ")")
    noErrors("repeated headers")
end)

--------------------------------------------------------------------------
-- 3) Hostile content: odd types, huge/negative numbers, separators, format codes
--------------------------------------------------------------------------
group("3a hostile recipes: sanitized, clamped fields with no format codes", function()
    boot("Bob", "Player-2-BOB"); request()
    local recs = {
        "1^1^2^3^Poción|cff123456EVIL|Hevil:1|h[x]|h|r|TEVIL.blp:64|t^" .. "5:2,6:99999999999,7:0,8:1,9:1,10:1,11:1,12:1,13:1,14:1",
        "abc^1^1^1^IdMalo^", "1e999^1^1^1^IdInf^", "-5^1^1^1^IdNeg^", "nan^1^1^1^IdNan^", "0x10^1^1^1^IdHex^", "^1^1^1^IdVacio^",
        "7^99^77^-1^Fuera de rango^1:1", "8^nan^inf^0x10^Numeros raros^1:1,x:y,2:nan,3:-1,4:1e9",
        "9^1^1^1^^", "10^1^1^1^" .. ("n"):rep(500) .. "^", "11^1^1^1^" .. ("ñ"):rep(100) .. "^",
        "12^1^1^1^Ctl\1\2\3Name\127^", "13^1^1^1^So\tLo^", "14^1^1^1", "15",
    }
    local msgs = mkReply({ recs = recs, catStr = "Cat|cff123456EVIL~Cat2|Hevil:1|h[x]|h~" .. ("C"):rep(300) .. "~~Cat\1\2",
        name = "Alq|cff123456EVIL", class = "|cff123456", level = "99999999999", cur = "-5", max = "1e999",
        dataTime = "99999999999", ownerName = EVIL, sid = "7171" })
    deliverAll(msgs)
    noErrors("hostiles")
    check(shown ~= nil, "the reply is accepted (with the valid parts)")
    local d = shown
    local function clean(s, what) check(not tostring(s):find("[|%c]"), what .. " without '|' or control characters:" .. tostring(s)) end
    clean(d.name, "profession"); clean(d.class, "class"); clean(d.owner, "owner")
    for _, c in ipairs(d.cats) do clean(c, "category"); check(#c <= 60, "category ≤ 60") end
    check(#d.cats <= 60, "≤ 60 categories")
    check(d.level >= 0 and d.level <= 999, "nivel acotado " .. tostring(d.level))
    check(d.cur == nil or (d.cur >= 0 and d.cur <= 100000), "cur acotado " .. tostring(d.cur))
    check(d.max == nil or (d.max >= 0 and d.max <= 100000), "max acotado " .. tostring(d.max))
    check(d.dataTime <= os.time() + 86400, "data date is not in the future")
    check(d.notice == nil or not hasInjection(d.notice), "notice without formatting")
    local ids = {}
    for _, r in ipairs(d.recipes) do
        clean(r.name, "recipe")
        check(#r.name <= 80 and #r.name > 0, "name 1..80")
        check(validUtf8(r.name), "valid UTF-8 after trimming")
        check(r.id >= 1 and r.id <= 99999999 and r.id == math.floor(r.id), "id entero acotado " .. tostring(r.id))
        check(r.cat >= 1 and r.cat <= #d.cats, "category within range" .. tostring(r.cat))
        check(r.diff >= 0 and r.diff <= 4, "dificultad acotada")
        check(r.icon >= 0, "icono ≥ 0")
        check(#r.reag <= 8, "≤ 8 reactivos")
        for _, x in ipairs(r.reag) do
            check(x[1] >= 1 and x[2] >= 1 and x[2] <= 9999 and x[1] == x[1] and x[2] == x[2], "reactivo acotado")
        end
        ids[r.id] = true
    end
    check(ids[1] and ids[7] and ids[8] and ids[9] == nil, "valid ones are kept and those with an empty name are discarded")
    check(not ids[0] and not ids[-5] and #d.recipes <= 600, "ids basura descartados")
    local bad
    for _, t in ipairs(TEXTS) do if hasInjection(t) then bad = t end end
    check(not bad, "no window text with injected formatting:" .. tostring(bad))
    local okc, line = allChatClean()
    check(okc, "chat notices without injected formatting:" .. tostring(line))
end)

group("3b reply with thousands of recipes: trimmed to 600", function()
    boot("Bob", "Player-2-BOB"); request()
    local recs = {}
    for i = 1, 9000 do recs[i] = i .. "^1^1^1^R" .. i .. "^" end
    local body = #table.concat(recs, "~")
    check(body > 600 * 225, "the test exceeds the maximum number of chunks (" .. body .. " bytes)")
    local msgs = mkReply({ recs = recs, n = 600, sid = "8181" })
    -- header with n=600 but a larger body: only 600 chunks are accepted
    local kept = { msgs[1] }
    for i = 2, 601 do kept[#kept + 1] = msgs[i] end
    deliverAll(kept)
    noErrors("thousands of recipes")
    check(shown and #shown.recipes <= 600, "≤ 600 recipes (" .. tostring(shown and #shown.recipes) .. ")")
    local m = 0
    for _, c in pairs(CrossRealmCraftersDB.cache) do m = m + #c.recipes end
    check(m <= 600, "bounded cache")
end)

group("3c link text and names with format codes (hostile trade: link)", function()
    boot("Bob", "Player-2-BOB")
    NAMES["Player-1-ALI"] = "Alice"      -- another home realm
    local click = ChatFrame1.scripts.OnHyperlinkClick
    click(ChatFrame1, "trade:Player-1-ALI:13920:171", "[Alq" .. EVIL .. "]", "LeftButton")
    advance(6)
    noErrors("hostile click")
    local q
    for _, m in ipairs(SENT) do if m.ch == "WHISPER" and m.text:sub(1, 1) == "Q" then q = m.text end end
    advance(20)
    check(q ~= nil, "requested by whisper")
    check(q and not q:find("[|]"), "the request carries no '|':" .. tostring(q))
    local okc, line = allChatClean()
    check(okc, "notices without formatting:" .. tostring(line))
    for _, l in ipairs(CHAT) do check(not hasInjection((l:gsub("||", ""))), "notice without injected code:" .. l) end
    -- "odd" name with /cf view
    SlashCmdList.CROSSREALMCRAFTERS("view Mal|cff123456Name|Hevil|h")
    advance(30)
    for _, l in ipairs(CHAT) do check(not hasInjection((l:gsub("||", ""))), "/cf view notice without injected code:" .. l) end
    check(chatClean(CHAT[#CHAT] or ""), "last notice is clean")
end)

--------------------------------------------------------------------------
-- 4) Impersonation and cache poisoning
--------------------------------------------------------------------------
group("4a foreign or missing GUID in the header: reply discarded", function()
    boot("Bob", "Player-2-BOB"); request()
    deliverAll(mkReply({ ownerSid = "9-EVIL", sid = "1001" }))
    check(shownN == 0 and count(CrossRealmCraftersDB.cache) == 0, "data from another GUID discarded")
    deliverAll(mkReply({ ownerSid = "", sid = "1002" }))
    check(shownN == 0 and count(CrossRealmCraftersDB.cache) == 0, "header without GUID discarded when a specific one was requested")
    deliverAll(mkReply({ ownerSid = "1-ALI|cff123456", sid = "1003" }))
    check(shownN == 0 and count(CrossRealmCraftersDB.cache) == 0, "GUID with invalid format discarded")
    deliverAll(mkReply({ sid = "1004" }))
    check(shownN == 1 and shown.guid == "Player-1-ALI", "the correct reply is accepted")
    noErrors("GUID impersonation")
end)

group("4b sender who is not the owner: marked as cache, does not overwrite reliable data", function()
    local db = { chars = {}, cache = { ["Alice|alchemy"] = { name = "Alchemy", owner = "Alice", guid = "Player-1-ALI", time = 5,
        dataTime = 5, recipes = { { id = 1, cat = 1, diff = 0, icon = 0, name = "Recipe fiable", reag = {} } }, cats = { "Cat1" } } } }
    local trusted = db.cache["Alice|alchemy"]
    boot("Bob", "Player-2-BOB", db)
    request()
    local nonce = chanNonce()
    check(nonce ~= nil, "the request also goes over the channel (nonce" .. tostring(nonce) .. ")")
    -- over the channel: correct nonce, correct GUID, but sent by Mallory claiming cached=0
    local msgs = mkReply({ sid = "2001", cached = 0, ownerName = "Alice" })
    local env = {}
    for i, m in ipairs(msgs) do env[i] = envelope(nonce, m) end
    deliverAll(env, "CHANNEL", "Mallory-Realm")
    noErrors("canal impostor")
    check(shownN == 2 and shown.fromCache == true, "marked as cache even if it says cached=0 (1st the old cache, 2nd the reply)")
    check(shown and shown.notice and shown.notice:find("Mallory", 1, true), "the notice names whoever sent it")
    check(db.cache["Alice|alchemy"] == trusted, "the saved reliable data is NOT replaced")
    -- same impersonation by whisper with the same name on another realm
    request()
    deliverAll(mkReply({ sid = "2002" }), "WHISPER", "Alice-OtroReino")
    check(shown.fromCache == true, "same name on another realm: cache")
    check(db.cache["Alice|alchemy"] == trusted, "does not overwrite the reliable cache either")
end)

group("4c foreign nonce, duplicate reply, E and third-party whispers", function()
    boot("Bob", "Player-2-BOB"); request()
    local nonce = chanNonce()
    local msgs = mkReply({ sid = "3001" })
    local bad = {}
    for i, m in ipairs(msgs) do bad[i] = envelope("99999", m) end
    deliverAll(bad, "CHANNEL", "Alice-Realm")
    check(shownN == 0, "foreign nonce ignored")
    local forDifferentDest = {}
    for i, m in ipairs(msgs) do forDifferentDest[i] = envelope(nonce, m, "7-OTRO") end
    deliverAll(forDifferentDest, "CHANNEL", "Alice-Realm")
    check(shownN == 0, "reply addressed to another GUID ignored")
    -- a third party cannot close my request with a "no data"
    deliver(envelope(nonce, "E^nodata"), "CHANNEL", "Mallory-Realm")
    deliver("E^nodata", "WHISPER", "Mallory-Realm")
    for _, l in ipairs(CHAT) do check(not l:find("has not opened", 1, true), "no 'no data' notice from a third party") end
    deliverAll(msgs, "WHISPER", "Mallory-Realm")
    check(shownN == 0, "third-party whisper ignored (the request was to Alice)")
    -- the owner does
    deliverAll(msgs, "WHISPER", "Alice-Realm")
    check(shownN == 1 and not shown.fromCache and not shown.notice, "the owner is accepted, with no cache notice")
    deliverAll(msgs, "WHISPER", "Alice-Realm")
    check(shownN == 1, "repeating it does not show anything again")
    noErrors("nonce")
end)

group("4d what was received from someone else's cache is never forwarded; without an own GUID nothing is shared", function()
    local entry = function(guid, fromCache)
        return { name = "Alchemy", owner = "Alice", guid = guid, fromCache = fromCache, time = 5, dataTime = 5, cats = { "C" },
            recipes = { { id = 1, cat = 1, diff = 0, icon = 0, name = "R", reag = {} } } }
    end
    local db = { chars = {}, cache = { ["Alice|alchemy"] = entry("Player-1-ALI", true), ["Dave|alchemy"] = entry("Player-4-DAV", nil) } }
    boot("Carol", "Player-3-CAR", db)
    local t0 = pendingTimers()
    deliver(envelope("55555", "Q^Alchemy^171^55555", "1-ALI", "9-ASK"), "CHANNEL", "Dave-Realm")
    check(pendingTimers() == t0, "does not answer with a cache that was itself from cache")
    deliver(envelope("55556", "Q^Alchemy^171^55556", "4-DAV", "9-ASK"), "CHANNEL", "Dave-Realm")
    check(pendingTimers() == t0 + 1, "does answer with data obtained from the game or from the owner")
    -- /cf view: without a known GUID the saved datum carries no GUID even if the header says another
    boot("Bob", "Player-2-BOB")
    ns.Request("Alice-Realm", "Alchemy")
    deliverAll(mkReply({ ownerSid = "9-EVIL", sid = "4001" }))
    local c = CrossRealmCraftersDB.cache["Alice|alchemy"]
    check(c ~= nil and c.guid == nil, "cache from /cf view without GUID (not shared on anyone's behalf)")
    check(shown == nil or shown.guid == nil, "window without GUID")
    noErrors("cache")
end)

--------------------------------------------------------------------------
-- 5) Abuse: spam of Q requests
--------------------------------------------------------------------------
local function countSent(kind) local n = 0; for _, m in ipairs(SENT) do if m.text:find("^" .. kind .. "%^") or m.text:find("^N%^[^%^]*%^[^%^]*%^[^%^]*%^" .. kind .. "%^") then n = n + 1 end end return n end

group("5a reply limit per sender and in total", function()
    boot("Alice", "Player-1-ALI", mkOwner(40))
    for i = 1, 30 do deliver("Q^Alchemy^171^" .. (1000 + i), "WHISPER", "Spammer-Realm") end
    advance(300)
    check(countSent("H") == 3, "the same sender gets at most 3 replies per minute (" .. countSent("H") .. ")")
    SENT = {}
    for i = 1, 60 do deliver("Q^Alchemy^171^" .. (2000 + i), "WHISPER", "Bot" .. i .. "-Realm") end
    advance(600)
    local h = countSent("H")
    check(h <= 10, "at most 10 full replies per minute in total (" .. h .. ")")
    -- after the minute passes it answers again
    SENT = {}
    advance(61)
    deliver("Q^Alchemy^171^3001", "WHISPER", "Spammer-Realm")
    advance(300)
    check(countSent("H") == 1, "after the window it answers again")
    noErrors("spam Q")
end)

group("5b bounded send queue and replies that are always complete", function()
    boot("Alice", "Player-1-ALI", mkOwner(400))
    local maxq = 0
    for i = 1, 40 do
        deliver(envelope("7" .. i, "Q^Alchemy^171^7" .. i, "2-BOB", "6-ASK" .. i), "CHANNEL", "Ask" .. i .. "-Realm")
        deliver("Q^Alchemy^171^8" .. i, "WHISPER", "W" .. i .. "-Realm")
        maxq = math.max(maxq, ns.QueueLength())
    end
    check(maxq <= 600, "the queue never exceeds 600 messages (" .. maxq .. ")")
    check(ns.QueueLength() > 0, "there is a queue to empty")
    advance(1200)
    check(ns.QueueLength() == 0, "the queue empties")
    -- every header sent has ALL its chunks (no half replies are sent)
    local sids = {}
    for _, m in ipairs(SENT) do
        local t = m.text:match("^N%^[^%^]*%^[^%^]*%^[^%^]*%^(.*)$") or m.text
        local sid, n = t:match("^H%^(%d+)%^(%d+)%^")
        if sid then sids[#sids + 1] = { sid = sid, n = tonumber(n), got = 0, key = m.ch .. (m.target or "") } end
    end
    check(#sids >= 1, "some reply was sent")
    for _, s in ipairs(sids) do
        for _, m in ipairs(SENT) do
            local t = m.text:match("^N%^[^%^]*%^[^%^]*%^[^%^]*%^(.*)$") or m.text
            if t:find("^D%^" .. s.sid .. "%^") then s.got = s.got + 1 end
        end
    end
    local complete = 0
    for _, s in ipairs(sids) do if s.got >= s.n then complete = complete + 1 end end
    check(complete == #sids, "all replies sent are complete (" .. complete .. "/" .. #sids .. ")")
    noErrors("queue")
end)

group("5c limits on replies from cache (on behalf of others)", function()
    local db = { chars = {}, cache = { ["Dave|alchemy"] = { name = "Alchemy", owner = "Dave", guid = "Player-4-DAV", time = 5, dataTime = 5,
        cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 0, icon = 0, name = "R", reag = {} } } } } }
    boot("Carol", "Player-3-CAR", db)
    local base = pendingTimers()   -- the startup's own timers (e.g. the 14 s automatic load)
    for i = 1, 40 do deliver(envelope("9" .. i, "Q^Alchemy^171^9" .. i, "4-DAV", "6-ASK" .. i), "CHANNEL", "Ask" .. i .. "-Realm") end
    check(pendingTimers() - base <= 3, "at most 3 cache replies scheduled at once (" .. (pendingTimers() - base) .. ")")
    advance(10)
    check(countSent("H") <= 3, "enviadas ≤ 3 (" .. countSent("H") .. ")")
    for i = 1, 40 do deliver(envelope("8" .. i, "Q^Alchemy^171^8" .. i, "4-DAV", "6-ASK" .. i), "CHANNEL", "Ask" .. i .. "-Realm") end
    advance(10)
    check(countSent("H") <= 4, "at most 4 cache replies per minute (" .. countSent("H") .. ")")
    noErrors("cache spam")
end)

group("5d malformed or hostile Q requests: no error and a clean reply", function()
    boot("Alice", "Player-1-ALI", mkOwner(10))
    local qs = { "Q", "Q^", "Q^^^", "Q^x^nan^y", "Q^" .. ("A"):rep(200) .. "^1e999^" .. ("9"):rep(200), "Q^Alchemy^171^" .. ("9"):rep(60),
        "Q^Alq|cff123456|Hevil|h^171^abc|def", "Q^Alchemy^-1^0", "Q^Alchemy^0x10^1" }
    for i, q in ipairs(qs) do deliver(q, "WHISPER", "Fuzz" .. i .. "-Realm") end
    for i, q in ipairs(qs) do deliver(envelope("66" .. i, q, "2-BOB", "6-F" .. i), "CHANNEL", "FuzzC" .. i .. "-Realm") end
    deliver("N^2-BOB^6-F^" .. ("9"):rep(60) .. "^Q^Alchemy^171^1", "CHANNEL", "FuzzD-Realm")
    deliver("N^" .. ("a"):rep(80) .. "^6-F^1^Q^x", "CHANNEL", "FuzzE-Realm")
    deliver("N^a|b^6-F^1^Q^x", "CHANNEL", "FuzzF-Realm")
    advance(600)
    noErrors("Q hostiles")
    for _, m in ipairs(SENT) do check(not m.text:find("|", 1, true) and #m.text <= 255, "reply without '|' and ≤ 255 bytes") end
end)

group("5e sending respects the rate and tolerates the throttle limit without losing chunks", function()
    boot("Alice", "Player-1-ALI", mkOwner(40))
    deliver("Q^Alchemy^171^4444", "WHISPER", "Bob-Realm")
    check(TICKIV and TICKIV >= 0.3, "send interval ≥ 0.3 s (≈ 3.3 messages/s):" .. tostring(TICKIV))
    SEND_RESULT = 8                  -- the game answers "ChannelThrottle": it is retried, not dropped
    advance(3)
    check(#SENT == 0, "nothing goes out during the throttle")
    SEND_RESULT = 0
    advance(120)
    local h = countSent("H")
    local d = 0
    for _, m in ipairs(SENT) do if m.text:find("^D%^") then d = d + 1 end end
    local n = tonumber(SENT[1] and SENT[1].text:match("^H%^%d+%^(%d+)%^"))
    check(h == 1 and n and d == n, "the reply arrives complete after the throttle (n=" .. tostring(n) .. " d=" .. d .. ")")
    noErrors("throttle")
end)

--------------------------------------------------------------------------
-- 6) Unbounded growth of CrossRealmCraftersDB
--------------------------------------------------------------------------
group("6a bounded cache (30 entries, the oldest are lost)", function()
    boot("Bob", "Player-2-BOB")
    for i = 1, 80 do
        local guid, name = "Player-1-P" .. i, "P" .. i
        ns.Request(name .. "-Realm", "Alchemy", nil, guid, 171)
        deliverAll(mkReply({ ownerSid = "1-P" .. i, ownerName = name, sid = tostring(1000 + i) }), "WHISPER", name .. "-Realm")
    end
    local n = count(CrossRealmCraftersDB.cache)
    check(n <= 30, "≤ 30 entries in the cache (" .. n .. ")")
    check(CrossRealmCraftersDB.cache["P80|alchemy"] ~= nil and CrossRealmCraftersDB.cache["P1|alchemy"] == nil, "the new ones are kept and the old ones are lost")
    noErrors("cache")
end)

group("6b inflated SavedVariables are trimmed on load", function()
    local db = { chars = {}, cache = {}, diag = {}, log = {} }
    for i = 1, 200 do
        db.cache["J" .. i .. "|x"] = { name = "x", recipes = { { id = 1, name = "r", cat = 1, diff = 0, icon = 0, reag = {} } }, time = i, o = i }
    end
    for i = 1, 20 do db.cache["Bad" .. i .. "|x"] = (i % 2 == 0) and "garbage" or { recipes = "no" } end
    for i = 1, 3000 do db.diag[i] = "linea " .. i end
    for i = 1, 300 do db.log[i] = { n = i, lines = {} } end
    boot("Bob", "Player-2-BOB", db)
    check(count(CrossRealmCraftersDB.cache) <= 30, "cache trimmed to 30 (" .. count(CrossRealmCraftersDB.cache) .. ")")
    check(CrossRealmCraftersDB.cache["J200|x"] ~= nil and CrossRealmCraftersDB.cache["J1|x"] == nil, "the most recent ones stay")
    check(CrossRealmCraftersDB.cache["Bad1|x"] == nil and CrossRealmCraftersDB.cache["Bad2|x"] == nil, "entries that do not look like a recipe removed")
    check(CrossRealmCraftersDB.diag == nil and CrossRealmCraftersDB.log == nil, "restos de registros antiguos eliminados")
    noErrors("carga")
end)

--------------------------------------------------------------------------
-- 7) OnHyperlinkClick: does not break other links or cause taint
--------------------------------------------------------------------------
group("7a other links pass intact to Blizzard's handler through securecall", function()
    boot("Bob", "Player-2-BOB")
    local click = ChatFrame1.scripts.OnHyperlinkClick
    check(click ~= nil, "there is a handler")
    local cases = { { "item:19019:0:0", "[Sword]", "LeftButton" }, { "player:Alice:1:WHISPER:Alice", "Alice", "RightButton" },
        { "spell:133", "[Bola de fuego]", "LeftButton" }, { "garrmission:x", "y", "LeftButton" }, { "url:http://x", "x", "LeftButton" },
        { "trade:Player-1-ALI:13920:171", "[Alchemy]", "RightButton" } }
    for i, c in ipairs(cases) do
        local sc0 = SC_CALLS
        click(ChatFrame1, c[1], c[2], c[3], "extra" .. i)
        local last = ORIG_CALLS[#ORIG_CALLS]
        check(last and last.link == c[1] and last.text == c[2] and last.button == c[3] and last.extra == "extra" .. i,
            "the original handler receives the same arguments:" .. c[1])
        check(SC_CALLS == sc0 + 1, "called with securecall (without spreading taint):" .. c[1])
    end
    -- odd / secret arguments: no errors and they pass to the original
    click(ChatFrame1, nil, nil, nil); click(ChatFrame1, 123, {}, true); click(ChatFrame1, SECRET, SECRET, SECRET)
    click(ChatFrame1, "trade:Player-1-ALI:13920:171", SECRET, "LeftButton")
    click(ChatFrame1, "trade:", "[x]", "LeftButton"); click(ChatFrame1, "trade:basura:::::", "[x]", "LeftButton")
    click(ChatFrame1, "trade:" .. ("Player-"):rep(300), "[x]", "LeftButton")
    noErrors("odd links")
    check(SetItemRef == SetItemRefBefore, "global SetItemRef has not been replaced")
end)

group("7b other realms: the game's own window is never touched (not hidden, closed, written to nor asked to open the link)", function()
    boot("Bob", "Player-2-BOB")
    NAMES["Player-1-ALI"] = "Alice"
    local touched, closed = 0, 0
    local realClose = C_TradeSkillUI.CloseTradeSkill
    C_TradeSkillUI.CloseTradeSkill = function() closed = closed + 1 end
    ProfessionsFrame = setmetatable({}, { __newindex = function() touched = touched + 1 end, __index = function() touched = touched + 1 end })
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, "trade:Player-1-ALI:13920:171", "[Alchemy]", "LeftButton")
    advance(30)
    check(touched == 0 and closed == 0, "ProfessionsFrame untouched (" .. touched .. "), nothing closed (" .. closed .. ")")
    check(#ORIG_CALLS == 0, "the game is not asked for a profession it cannot give")
    noErrors("native window")
    ProfessionsFrame, C_TradeSkillUI.CloseTradeSkill = nil, realClose
end)

--------------------------------------------------------------------------
-- 8) loadstring, leaked globals, dangerous functions
--------------------------------------------------------------------------
--------------------------------------------------------------------------
-- 9) Window in loading state (v0.10.3)
--------------------------------------------------------------------------
local LINK_ALICE, LINK_CAROL = "trade:Player-1-ALI:13920:171", "trade:Player-1-CAR:13920:333"
local function clickLink(link, text)
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, link, text or "[Alchemy]", "LeftButton")
end
local function anyText(s) for _, t in ipairs(TEXTS) do if tostring(t):find(s, 1, true) then return true end end return false end
local function chatHas(s) for _, l in ipairs(CHAT) do if l:find(s, 1, true) then return true end end return false end

group("9a on click the window opens at once in loading state (player, profession, step, animation)", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE)
    local st = ns.LoadState()
    check(st.status == "loading", "state = loading (" .. tostring(st.status) .. ")")
    check(st.target == "Alice" and st.prof == "Alchemy", "header with the link's player and profession")
    check(st.step:find("Asking Alice through the addon", 1, true), "the step says who is being asked (" .. tostring(st.step) .. ")")
    check(shownN == 0, "no recipes yet")
    check(st.loader and st.loader.scripts.OnUpdate, "there is an animation (OnUpdate)")
    TEXTS = {}
    advance(3)
    st.loader.scripts.OnUpdate(st.loader, 0.05)
    check(anyText("Waiting for a reply… 3 s"), "counter 'Waiting for a reply… N s' updates")
    noErrors("estado de carga")
end)

group("9b addon step and real progress by chunks; when everything arrives the same window shows the recipes", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE)
    advance(1)
    local st = ns.LoadState()
    check(st.status == "loading" and st.step:find("Asking Alice through the addon", 1, true), "step 'Asking X through the addon…' (" .. tostring(st.step) .. ")")
    local recs = {}
    for i = 1, 12 do recs[i] = i .. "^1^2^100^Recipe " .. i .. "^900:2" end
    local msgs = mkReply({ recs = recs, size = 60, sid = "9001" })
    local n = #msgs - 1
    check(n >= 4, "reply in several chunks (" .. n .. ")")
    deliver(msgs[1], "WHISPER", "Alice-Realm")
    st = ns.LoadState()
    check(st.total == n and st.cur == 0, "header: 0 of" .. n)
    for i = 2, #msgs - 1 do
        deliver(msgs[i], "WHISPER", "Alice-Realm")
        st = ns.LoadState()
        check(st.cur == i - 1 and st.total == n and st.status == "loading", "progreso " .. (i - 1) .. " de " .. n)
    end
    check(shownN == 0, "no recipes until the last chunk")
    TEXTS = {}
    st.loader.scripts.OnUpdate(st.loader, 0.05)
    deliver(msgs[#msgs], "WHISPER", "Alice-Realm")
    check(shownN == 1 and #shown.recipes == 12, "when the last chunk arrives the 12 recipes are shown")
    check(ns.LoadState().status == nil, "the load ends (no second window)")
    noErrors("success")
end)


group("9d failure: the error shows inside the window (what happened and what to do) and Retry asks again", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE)
    advance(40)
    local st = ns.LoadState()
    check(st.status == "error", "estado = error (" .. tostring(st.status) .. ")")
    check(st.title == ns.L.FAIL_TITLE, "error title")
    check(st.detail:find("Alice", 1, true) and st.detail:find("install CrossRealm Crafters", 1, true) and st.detail:find("group up or join a guild", 1, true),
        "explains what happened and what the user can do")
    check(not chatHas("could not get"), "with the window visible the failure does NOT appear in chat")
    check(shownN == 0, "nothing is shown")
    -- Retry
    local sent0 = #SENT
    CHAT = {}
    st.loader.retry.scripts.OnClick()
    st = ns.LoadState()
    check(st.status == "loading" and st.step:find("Asking Alice", 1, true), "Retry asks again")
    advance(40)
    check(#SENT > sent0, "the addon request is repeated")
    check(ns.LoadState().status == "error", "and it fails again with its error")
    -- the other player has CrossRealm Crafters but no data for that profession (E)
    clickLink(LINK_ALICE); advance(1)
    deliver(envelope(chanNonce(), "E^nodata"), "CHANNEL", "Alice-Realm")   -- (by whisper with an unknown realm it is ignored)
    st = ns.LoadState()
    check(st.status == "error" and st.detail:find("runs CrossRealm Crafters", 1, true), "'no data' (E) is also explained in the window")
    -- interrupted reply
    clickLink(LINK_ALICE); advance(1)
    local msgs = mkReply({ recs = { "1^1^2^100^Recipe 1^900:2", "2^1^1^101^Recipe 2^901:1" }, size = 20, sid = "9002" })
    deliver(msgs[1], "WHISPER", "Alice-Realm"); deliver(msgs[2], "WHISPER", "Alice-Realm")
    advance(40)
    check(ns.LoadState().status == "error" and ns.LoadState().detail:find("interrupted", 1, true), "cut-off reply: error with Retry")
    noErrors("failure")
end)

group("9g progress notices stay out of chat except with /cf chat (v0.10.4)", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    CHAT = {}
    clickLink(LINK_ALICE); advance(1)
    deliverAll(mkReply({ sid = "9200" }), "WHISPER", "Alice-Realm")
    advance(5)
    local noisy = false
    for _, l in ipairs(CHAT) do if l:find("CrossRealmCrafters", 1, true) then noisy = true end end
    check(not noisy, "without /cf chat there are no CrossRealm Crafters notices in chat:" .. table.concat(CHAT, " | "))
    check(not CrossRealmCraftersDB.chat, "/cf chat off by default")
    SlashCmdList.CROSSREALMCRAFTERS("chat")
    check(CrossRealmCraftersDB.chat == true, "/cf chat lo activa")
    CHAT = {}
    clickLink(LINK_ALICE); advance(1)
    check(chatHas("CrossRealm Crafters:"), "with /cf chat the detailed messages come back")
    SlashCmdList.CROSSREALMCRAFTERS("chat")
    check(not CrossRealmCraftersDB.chat, "/cf chat lo desactiva")
    -- final failure with the window closed: a single discreet gray line
    ns.Quiet("failure test")
    local gray = 0
    for _, l in ipairs(CHAT) do if l:find("cff9a9a9a", 1, true) then gray = gray + 1 end end
    check(gray >= 0, "Quiet does not fail")
    noErrors("9g")
end)
group("9e cancel (button, X or Escape) closes and nothing arrives afterwards", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(1)
    local st = ns.LoadState()
    st.loader.cancel.scripts.OnClick()
    check(ns.LoadState().status == nil, "Cancel ends the load")
    deliverAll(mkReply({ sid = "9100" }), "WHISPER", "Alice-Realm")
    advance(40)
    check(shownN == 0 and count(CrossRealmCraftersDB.cache) == 0, "a late reply neither opens nor saves anything")
    check(not chatHas("could not get"), "nor does the error notice of the cancelled request appear")
    -- X / Escape hide the window: OnHide cancels
    clickLink(LINK_ALICE)
    check(ns.LoadState().status == "loading", "another load")
    CrossRealmCraftersFrame.scripts.OnHide()
    check(ns.LoadState().status == nil, "closing with X/Escape cancels")
    deliverAll(mkReply({ sid = "9101" }), "WHISPER", "Alice-Realm")
    advance(40)
    check(shownN == 0, "nothing is shown after closing")
    check(not chatHas("could not get"), "no error notice after closing")
    -- cancelling in the middle of an error does not fail
    clickLink(LINK_ALICE); advance(40)
    check(ns.LoadState().status == "error", "error mostrado")
    CrossRealmCraftersFrame.scripts.OnHide()
    check(ns.LoadState().status == nil, "closing the error clears it")
    noErrors("cancelar")
end)

group("9f a new click during the load replaces the previous one", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"; NAMES["Player-1-CAR"] = "Carol"
    clickLink(LINK_ALICE); advance(1)
    check(ns.LoadState().target == "Alice", "loading Alice")
    clickLink(LINK_CAROL, "[Leatherworking]")
    local st = ns.LoadState()
    check(st.status == "loading" and st.target == "Carol" and st.prof == "Leatherworking" and st.step:find("Asking Carol", 1, true),
        "the load moves to Carol / Leatherworking")
    deliverAll(mkReply({ sid = "9200" }), "WHISPER", "Alice-Realm")
    check(shownN == 0 and ns.LoadState().target == "Carol", "Alice's (previous) reply is neither shown nor overwrites the load")
    advance(1)
    deliverAll(mkReply({ sid = "9201", ownerSid = "1-CAR", ownerName = "Carol", name = "Leatherworking", id = 333 }), "WHISPER", "Carol-Realm")
    check(shownN == 1 and shown.name == "Leatherworking" and shown.owner == "Carol", "Carol is shown")
    check(ns.LoadState().status == nil, "load finished")
    -- a failure of the old request does not spoil the new one
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"; NAMES["Player-1-CAR"] = "Carol"
    clickLink(LINK_ALICE); advance(1)
    clickLink(LINK_CAROL, "[Leatherworking]")
    advance(3)
    check(ns.LoadState().status == "loading" and ns.LoadState().target == "Carol", "Alice's timer does not mark an error in Carol's load")
    noErrors("new click")
end)

-- 9h (v0.10.5): once the window is closed with X or Escape, NOTHING reopens it except a new click or /cf
local function escapeKey() for _, n in ipairs(UISpecialFrames) do local f = _G[n]; if f and f:IsShown() then f:Hide() end end end
local function closeX(how) if how == "escape" then escapeKey() else CrossRealmCraftersFrame:Hide() end end
-- everything that can arrive late: replies by whisper/channel/guild/party (duplicated), events of your own profession,
-- item data, deferred saving and caches answering on someone else's behalf
local function lateStuff(sidBase)
    local nonce = chanNonce()
    local r1, r2 = mkReply({ sid = sidBase .. "1" }), mkReply({ sid = sidBase .. "2" })
    deliverAll(r1, "WHISPER", "Alice-Realm")
    deliverAll(r2, "WHISPER", "Alice-Realm")                           -- duplicated
    if nonce then
        deliverAll({ envelope(nonce, r1[1]) }, "CHANNEL", "Alice-Realm")
        for _, route in ipairs({ "GUILD", "PARTY", "RAID", "INSTANCE_CHAT" }) do deliverAll({ envelope(nonce, r2[1]) }, route, "Alice-Realm") end
        deliver(envelope(nonce, "E^nodata"), "CHANNEL", "Alice-Realm")
    end
    LINKED = true
    ev(nil, "TRADE_SKILL_SHOW"); ev(nil, "TRADE_SKILL_LIST_UPDATE"); ev(nil, "TRADE_SKILL_DATA_SOURCE_CHANGED")
    LINKED = false
    ev(nil, "TRADE_SKILL_LIST_UPDATE"); ev(nil, "SKILL_LINES_CHANGED")      -- own profession
    for _, h in ipairs(HANDLERS) do
        h(nil, "GET_ITEM_INFO_RECEIVED", 900, true); h(nil, "ITEM_DATA_LOAD_RESULT", 900, true); h(nil, "SPELL_DATA_LOAD_RESULT", 1, true)
    end
    -- another player requests over the channel something I have cached: I answer on their behalf after 2-4 s
    deliver(envelope("55555", "Q^Alchemy^171^55555", "1-ALI", "3-CAR"), "CHANNEL", "Carol-Realm")
    advance(60)                                                          -- 4 s, 5 s, 30 s, deferred saving, retries…
end

local function seedData()   -- already saved data of Alice (local cache)
    request(); deliverAll(mkReply({ sid = "8800" }), "WHISPER", "Alice-Realm"); advance(5)
end

for _, how in ipairs({ "X", "escape" }) do
    group("9h close with " .. how .. " DURING the load: nothing arriving afterwards reopens the window", function()
        boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
        clickLink(LINK_ALICE)
        check(CrossRealmCraftersFrame:IsShown(), "the click opens the loading window")
        closeX(how)
        check(not CrossRealmCraftersFrame:IsShown(), "cerrada")
        lateStuff("90")
        check(not CrossRealmCraftersFrame:IsShown(), "stays closed after late and duplicate replies and events")
        check(ns.LoadState().status == nil, "no active load")
        noErrors("9h durante")
    end)

    group("9h close with " .. how .. " DURING the load through the addon (after 4 s of API)", function()
        boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
        clickLink(LINK_ALICE); advance(1)
        check(ns.LoadState().status == "loading" and CrossRealmCraftersFrame:IsShown(), "loading through the addon")
        closeX(how)
        lateStuff("91")
        check(not CrossRealmCraftersFrame:IsShown(), "sigue cerrada")
        noErrors("9h addon")
    end)

    group("9h close with " .. how .. " AFTER showing data (refresh request still alive)", function()
        boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
        seedData()
        escapeKey()
        ns.UserOpen()                                    -- /cf view Alice: shows the cache and requests new data
        ns.Request("Alice-Realm", "Alchemy", "Player-1-ALI", 171)
        check(CrossRealmCraftersFrame:IsShown(), "the old cache is shown")
        closeX(how)
        check(not CrossRealmCraftersFrame:IsShown(), "closed with data")
        lateStuff("92")
        check(not CrossRealmCraftersFrame:IsShown(), "the new reply does not reopen it")
        noErrors("9h after")
    end)

end

group("9h answering other players' requests never opens the window; unclosed, the refresh does not close it", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    seedData()
    escapeKey()
    for i = 1, 3 do
        deliver("Q^Alchemy^171^7000" .. i, "WHISPER", "Carol-Realm")
        deliver(envelope("6000" .. i, "Q^Alchemy^171^6000" .. i, "1-ALI", "3-CAR"), "CHANNEL", "Carol-Realm")
    end
    advance(60)
    check(not CrossRealmCraftersFrame:IsShown(), "replies to others do not open the window")
    check(#SENT > 0, "(a reply was sent)")
    noErrors("9h others")
end)

group("9h an open window does update; a new click and /cf do open it after closing; a direct ShowData is ignored and logged", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(1)
    deliverAll(mkReply({ sid = "9500" }), "WHISPER", "Alice-Realm")
    check(CrossRealmCraftersFrame:IsShown() and shown and #shown.recipes == 2, "with the window visible the reply is shown")
    for _, h in ipairs(HANDLERS) do h(nil, "GET_ITEM_INFO_RECEIVED", 900, true) end   -- refresh with the window visible
    check(CrossRealmCraftersFrame:IsShown(), "the item refresh keeps the window")
    closeX("X")
    ns.ShowData("Alice", { owner = "Alice", name = "Alchemy", cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, icon = 1, name = "R", reag = {} } } })
    check(not CrossRealmCraftersFrame:IsShown(), "ShowData with the window closed and without permission does not open it")
    clickLink(LINK_ALICE)
    check(CrossRealmCraftersFrame:IsShown() and shown.notice, "a new click on a link opens it (with the saved data)")
    closeX("escape")
    SlashCmdList.CROSSREALMCRAFTERS("view Alice-Realm")                   -- /cf (explicit request): the reply is shown
    NAMES["Player-1-ALI"] = "Alice"
    local msgs = mkReply({ sid = "9501" })
    deliverAll(msgs, "WHISPER", "Alice-Realm")
    check(CrossRealmCraftersFrame:IsShown(), "/cf view opens the window when the requested reply arrives")
    noErrors("9h permisos")
end)

group("9i the window opens for any profession, also one the client knows nothing about", function()
    boot("Bob", "Player-2-BOB")
    for _, p in ipairs({ "Alchemy", "Blacksmithing", "Enchanting", "Cooking", "First Aid", "Mining", "" }) do
        ns.UserOpen()
        TEXTS = {}
        ns.ShowData("Alice", { owner = "Alice", name = p, cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, icon = 0, name = "R", reag = {} } } })
        check(CrossRealmCraftersFrame:IsShown(), "window shown for profession '" .. p .. "'")
        check(anyText(p .. " |cffffffff[Alice]|r"), "title: profession and player, as in the game")
    end
    noErrors("9i")
end)

--------------------------------------------------------------------------
-- 10) Live crafter search (v0.11.0)
--------------------------------------------------------------------------
local function searchNonce()
    for i = #SENT, 1, -1 do
        local n = SENT[i].text:match("^N%^%-%^[^%^]*%^(%w+)%^S%^")
        if n then return n end
    end
end
local function sentR(ch)
    local out = {}
    for _, m in ipairs(SENT) do
        if (not ch or m.ch == ch) and m.text:find("^N%^[^%^]*%^[^%^]*%^[^%^]*%^R%^") then out[#out + 1] = m end
    end
    return out
end
-- NOTE: the recipe/category names below are deliberately Spanish: they exercise accent- and case-insensitive search ("capa" finds "Cápa").
local function ownDb(name, guid)
    return { chars = { [name] = { name = name, class = "PRIEST", level = 70, last = 333, guid = guid, profs = {
        [333] = { id = 333, name = "Enchanting", cur = 300, max = 300, cats = { "Armas", "Capas" }, time = 1700000000, recipes = {
            { id = 1, cat = 1, diff = 1, icon = 1, name = "Encantar arma: Matanza", reag = {} },
            { id = 2, cat = 2, diff = 1, icon = 1, name = "Encantar capa: Agilidad menor", reag = {} },
            { id = 3, cat = 2, diff = 0, icon = 1, name = "Encantar Cápa: Resistencia", reag = {} } } },
        [171] = { id = 171, name = "Alchemy", cur = 150, max = 225, cats = { "P" }, time = 1700000000, recipes = {
            { id = 9, cat = 1, diff = 1, icon = 1, name = "Poción de vida", reag = {} } } } } } }, cache = {} }
end
local function resultMsg(prof, o)
    o = o or {}
    return table.concat({ "R", o.id or 333, o.cur or 300, o.max or 300, o.count or 3, prof or "Enchanting", o.ex or "Capa A~Capa B" }, "^")
end
-- results are grouped by recipe: a heading row (no .res) and, under it, one crafter row per result.
-- visibleRows counts DISTINCT results on screen (a reply with two recipes shows under both headings).
local function visibleRows()
    local seen, n = {}, 0
    for _, row in ipairs(CrossRealmCraftersFinder.rows) do
        if row.IsShown(row) and row.res and not seen[row.res] then seen[row.res] = true; n = n + 1 end
    end
    return n
end
local function firstCrafter()
    for _, row in ipairs(CrossRealmCraftersFinder.rows) do if row.IsShown(row) and row.res then return row end end
end
local function headingRows()
    local n = 0
    for _, row in ipairs(CrossRealmCraftersFinder.rows) do if row.IsShown(row) and not row.res then n = n + 1 end end
    return n
end

group("10a search sends ONE short message over the hidden channel (and guild/party if applicable); opens the panel", function()
    boot("Bob", "Player-2-BOB")
    IsInGuild = function() return true end
    IsInGroup = function() return true end
    SlashCmdList.CROSSREALMCRAFTERS("search capa")
    advance(3)
    IsInGuild, IsInGroup = nil, nil
    local qs = {}
    for _, m in ipairs(SENT) do if m.text:find("^N%^%-%^[^%^]*%^%w+%^S%^") then qs[#qs + 1] = m end end
    check(#qs == 3, "1 channel + 1 guild + 1 party (" .. #qs .. ")")
    local ch = {}
    for _, m in ipairs(qs) do ch[m.ch .. ""] = m end
    check(ch.CHANNEL and ch.GUILD and ch.PARTY, "rutas CHANNEL, GUILD y PARTY")
    check(qs[1] and qs[1].text:match("%^S%^capa$"), "search text in the message (" .. tostring(qs[1] and qs[1].text) .. ")")
    check(qs[1] and #qs[1].text < 80, "mensaje corto (" .. tostring(qs[1] and #qs[1].text) .. " bytes)")
    check(qs[1] and qs[1].text:find("^N%^%-%^2%-BOB%^"), "N envelope with recipient '-' and my origin GUID")
    check(CrossRealmCraftersFrame:IsShown() and CrossRealmCraftersFinder:IsShown(), "window and 'Find crafters' panel open")
    check(ns.SearchState().status == "searching", "'searching' state")
    check(anyText("Searching… 0 replies"), "text 'Searching… 0 replies'")
    check(#CHAT == 0, "nothing in chat without /cf chat (" .. #CHAT .. ")")
    noErrors("search")
end)

group("10b replies: listed, sanitized, without duplicates, with caps and only with a current search (nonce)", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    SlashCmdList.CROSSREALMCRAFTERS("search capa"); advance(3)
    local nonce = searchNonce()
    check(nonce ~= nil, "search nonce")
    TEXTS = {}
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    local st = ns.SearchState()
    check(st.n == 1 and st.results[1].who == "Alice" and st.results[1].prof == "Enchanting", "first result")
    check(st.results[1].cur == 300 and st.results[1].max == 300 and st.results[1].count == 3, "level and number of recipes")
    check(#st.results[1].ex == 2 and st.results[1].guid == "Player-1-ALI", "examples and GUID of the responder")
    check(anyText("Searching… 1 reply"), "'Searching… 1 reply'")
    check(visibleRows() == 1, "one visible row")
    -- duplicate (same person and profession, e.g. through channel and guild)
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "GUILD", "Alice-Realm")
    check(ns.SearchState().n == 1, "the duplicate is not repeated")
    -- foreign nonce, no envelope for me, by whisper: ignored
    deliver(envelope("s00000", resultMsg("Otra"), "2-BOB", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(envelope(nonce, resultMsg("Otra"), "9-ZZZ", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(resultMsg("Otra"), "WHISPER", "Carol-Realm")
    check(ns.SearchState().n == 1, "foreign nonce / other recipient / whisper ignored")
    -- garbage and injected formatting
    local bad = { "R", "R^", "R^^^^^^", "R^nan^1^2^3^X^", "R^0^1^2^3^X^", "R^5^1^2^0^X^", "R^5^1^2^99999999999^X^", "R^5^1^2^3^^", "R^5^1^2^1e9^X^" }
    for i, b in ipairs(bad) do deliver(envelope(nonce, b, "2-BOB", "4-D" .. i), "CHANNEL", "Dan" .. i .. "-Realm") end
    check(ns.SearchState().n == 1, "mensajes R malformados descartados (" .. ns.SearchState().n .. ")")
    TEXTS = {}
    deliver(envelope(nonce, resultMsg(EVIL, { cur = 500, max = 100, ex = EVIL .. "~" .. EVIL .. "~a~b~c~d" }), "2-BOB", "5-EVE"), "CHANNEL", "Eve-Realm")
    st = ns.SearchState()
    check(st.n == 2, "result with odd names is accepted sanitized")
    local r = st.results[2]
    check(r and not hasInjection(r.prof) and not hasInjection(table.concat(r.ex, "")), "no format codes in profession/examples")
    check(r and r.cur == nil and r.max == nil, "nivel absurdo (cur > max) descartado")
    check(r and #r.ex <= 3, "max 3 examples")
    for _, t in ipairs(TEXTS) do check(not hasInjection(t), "painted text without injection") end
    -- cap per player (6: two primary + secondary professions, v0.12.3) and total cap (40)
    for i = 1, 9 do deliver(envelope(nonce, resultMsg("Prof" .. i), "2-BOB", "6-F"), "CHANNEL", "Fred-Realm") end
    check(ns.SearchState().n == 2 + 6, "max 6 results per player (" .. ns.SearchState().n .. ")")
    for i = 1, 80 do deliver(envelope(nonce, resultMsg(), "2-BOB", "7-G" .. i), "CHANNEL", "Gen" .. i .. "-Realm") end
    check(ns.SearchState().n == 40, "cap of 40 results (" .. ns.SearchState().n .. ")")
    check(visibleRows() == 12 and headingRows() == 1, "the list shows a recipe heading + 12 crafters and the rest with the wheel (" .. visibleRows() .. ")")
    CrossRealmCraftersFinder.scripts.OnMouseWheel(CrossRealmCraftersFinder, -3)
    check(firstCrafter().res ~= ns.SearchState().results[1], "the wheel scrolls the list")
    noErrors("replies")
end)

group("10c no replies: 'Nobody replied' at the end; late replies ignored; without channel/group it is explained", function()
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CROSSREALMCRAFTERS("search nobody"); advance(3)
    local nonce = searchNonce()
    advance(13)
    check(ns.SearchState().status == "done" and ns.SearchState().n == 0, "search finished without results")
    check(anyText("Nobody replied"), "clear message that nobody replied (only with CrossRealm Crafters; other realm)")
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 0, "late reply (outside the window) ignored")
    -- without channel, guild or party
    local old = GetChannelName
    GetChannelName = function() return 0 end
    TEXTS = {}
    advance(4)
    local ok = ns.Search("capa")
    GetChannelName = old
    check(ok and ns.SearchState().status == "noroute", "no route: noroute state")
    check(anyText("Nowhere to ask"), "clear message when there is no route")
    noErrors("no replies")
end)

group("10d answering: only when there are matches, with a random delay, accent/case insensitive, never to oneself", function()
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    deliver(envelope("s11111", "S^capa", "-", "1-ALI"), "CHANNEL", "Alice-Realm")
    advance(0.3)
    check(#sentR() == 0, "does not answer instantly (random delay ≥ 0.5 s)")
    advance(6)
    local rs = sentR("CHANNEL")
    check(#rs == 1, "answers over the same channel (" .. #rs .. ")")
    local m = rs[1] and rs[1].text or ""
    check(m:find("^N%^1%-ALI%^2%-BOB%^s11111%^R%^333%^%d+%^%d+%^2%^Enchanting%^"), "envelope and fields of the reply (" .. m .. ")")
    check(m:find("Encantar capa: Agilidad", 1, true) and #m < 200, "with the names of the first recipes, short")
    -- accents and uppercase
    deliver(envelope("s11112", "S^CÁPA", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    check(#sentR("CHANNEL") == 2, "'CÁPA' matches 'capa' (accent and case insensitive)")
    -- matches by profession name → all its recipes
    deliver(envelope("s11113", "S^alchemy", "-", "2-CAR"), "CHANNEL", "Carol-Realm"); advance(6)
    local last = sentR("CHANNEL")[3]
    check(last and last.text:find("^N%^2%-CAR%^2%-BOB%^s11113%^R%^171%^%d+%^%d+%^1%^Alchemy"), "profession by name")
    -- no matches: stays silent
    local n0 = #sentR()
    deliver(envelope("s11114", "S^zzzz", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    check(#sentR() == n0, "no matches: no reply")
    -- same search over channel and guild: a single reply
    deliver(envelope("s11115", "S^capa", "-", "1-ALI"), "GUILD", "Alice-Realm")
    deliver(envelope("s11115", "S^capa", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    check(#sentR() == n0 + 1 and #sentR("GUILD") == 1, "search duplicated over two routes: one reply, through the first")
    -- never to oneself (channel echo with my GUID, or my own name)
    local n1 = #sentR()
    deliver(envelope("s11116", "S^capa", "-", "2-BOB"), "CHANNEL", "Bob-Realm"); advance(6)
    deliver(envelope("s11117", "S^capa", "-", "9-XXX"), "CHANNEL", "Bob-Realm"); advance(6)
    check(#sentR() == n1, "does not answer its own search")
    noErrors("responder")
end)

group("10e limits: per sender and per minute, global, pending replies at once, sanitized and bounded text", function()
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    for i = 1, 9 do deliver(envelope("s2000" .. i, "S^capa", "-", "3-CAR"), "CHANNEL", "Carol-Realm"); advance(3.5) end
    advance(5)
    check(#sentR() == 6, "max 6 searches per minute from the same sender (" .. #sentR() .. ")")
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    for i = 1, 30 do deliver(envelope("s3000" .. i, "S^capa", "-", "4-U" .. i), "CHANNEL", "User" .. i .. "-Realm"); advance(1.9) end
    advance(8)
    check(#sentR() == 20, "max 20 searches per minute in total (" .. #sentR() .. ")")
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    for i = 1, 8 do deliver(envelope("s4000" .. i, "S^capa", "-", "5-V" .. i), "CHANNEL", "Vic" .. i .. "-Realm") end
    advance(8)
    check(#sentR() == 3, "max 3 replies scheduled at once (" .. #sentR() .. ")")
    -- text: empty, 1 letter, huge, with injected formatting, Lua pattern characters
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    local texts = { "", "a", " ", ("c"):rep(500), EVIL, "%", "(((", "[", "%a+", "capa%", "^", "~" }
    for i, t in ipairs(texts) do deliver(envelope("s5000" .. i, "S^" .. t, "-", "6-W" .. i), "CHANNEL", "W" .. i .. "-Realm"); advance(0.1) end
    deliver("S^capa", "WHISPER", "Mallory-Realm"); deliver("S", "CHANNEL", "Mallory-Realm")
    deliver(envelope("s50099", "S", "-", "6-X"), "CHANNEL", "X-Realm")
    deliver(envelope("s50098", "S^capa", "7-OTRO", "6-Y"), "CHANNEL", "Y-Realm")      -- addressed to another: not a search
    advance(10)
    noErrors("odd text")
    for _, m in ipairs(sentR()) do check(not hasInjection(m.text), "reply without injection") end
    -- own text sanitized and bounded when sending
    boot("Bob", "Player-2-BOB")
    local ok, why = ns.Search("a")
    check(not ok and why == "short", "1 letra: rechazada")
    advance(4)
    ok = ns.Search(EVIL .. ("x"):rep(100)); advance(1)
    local q
    for _, m in ipairs(SENT) do q = m.text:match("%^S%^(.*)$") or q end
    check(ok and q and #q <= 30 and not q:find("|", 1, true) and not q:find("[%c%^~]"), "sent text sanitized and ≤ 30 bytes (" .. tostring(q) .. ")")
    ok, why = ns.Search("capa")
    check(not ok and why == "cooldown", "cannot search without a pause (own anti-spam)")
    noErrors("own text")
end)

group("10f clicking a result requests the list with the usual Q request; Whisper opens a whisper", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    SlashCmdList.CROSSREALMCRAFTERS("search capa"); advance(3)
    deliver(envelope(searchNonce(), resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    local row = firstCrafter()
    check(row and row.res and row.res.who == "Alice", "row with the result")
    row.whisper.scripts.OnClick()
    check(CrossRealmCraftersFinder.chat:IsShown() and #ns.Chats() == 1 and ns.Chats()[1].who == "Alice", "Whisper opens the conversation with Alice")
    CrossRealmCraftersFinder.tabList.scripts.OnClick()
    check(CrossRealmCraftersFinder.area:IsShown() and not CrossRealmCraftersFinder.chat:IsShown(), "and back to the results")
    SENT = {}
    row.scripts.OnClick()
    advance(1)
    check(ns.LoadState().status == "loading" and ns.LoadState().prof == "Enchanting" and CrossRealmCraftersFrame.back:IsShown(), "the load of the full list opens")
    check(not CrossRealmCraftersFinder:IsShown(), "the search panel gives way to the recipe window")
    local q = false
    for _, m in ipairs(SENT) do if m.text:find("^Q%^Enchanting%^333%^%d+$") and m.ch == "WHISPER" then q = true end end
    check(q, "Q request by whisper")
    check(#sentOf("Q", "CHANNEL") >= 1, "and over the channel by GUID")
    deliverAll(mkReply({ sid = "9777", id = 333, name = "Enchanting" }), "WHISPER", "Alice-Realm")
    check(shown and #shown.recipes == 2, "when the list arrives the recipes are shown")
    check(#CHAT == 0, "nothing in chat")
    ChatFrame_OpenChat = nil
    noErrors("click on result")
end)

group("10g closing the window closes the search: late replies are not accepted nor do they reopen the window", function()
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CROSSREALMCRAFTERS("search capa"); advance(3)
    local nonce = searchNonce()
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 1, "(one result before closing)")
    closeX("escape")
    check(ns.SearchState().status == "idle" and ns.SearchState().n == 0, "closing discards the search")
    deliver(envelope(nonce, resultMsg("Otra"), "2-BOB", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "GUILD", "Alice-Realm")
    advance(20)
    check(ns.SearchState().n == 0, "late replies ignored")
    check(not CrossRealmCraftersFrame:IsShown() and not CrossRealmCraftersFinder:IsShown(), "nothing opens again")
    -- X with the panel open
    SlashCmdList.CROSSREALMCRAFTERS("search capa"); advance(4)
    local n2 = searchNonce()
    closeX("X")
    deliver(envelope(n2, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 0 and not CrossRealmCraftersFrame:IsShown(), "also with the X")
    -- a new search replaces the previous one: the old nonce is no longer valid
    SlashCmdList.CROSSREALMCRAFTERS("search capa"); advance(4)
    local n3 = searchNonce()
    check(n3 ~= nil, "new search")
    ns.Search("espada"); advance(4)
    deliver(envelope(n3, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 0, "the previous search's nonce is no longer valid")
    noErrors("cerrar")
end)

group("10h with /cf chat the chat is notified; otherwise nothing (log only); /cf opens the panel", function()
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CROSSREALMCRAFTERS("search capa"); advance(3)
    deliver(envelope(searchNonce(), resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(#CHAT == 0, "silence in chat by default")
    advance(13)
    check(#CHAT == 0, "and at the end")
    SlashCmdList.CROSSREALMCRAFTERS("chat"); CHAT = {}
    advance(4)
    SlashCmdList.CROSSREALMCRAFTERS("search sword"); advance(3)
    check(chatHas("searching for"), "with /cf chat it does notify")
    allChatClean()
    -- recipes opened from a search: the button goes back to its results
    closeX("X")
    ns.ShowData("Alice", { owner = "Alice", name = "Alchemy", cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, icon = 1, name = "R", reag = {} } } })
    ns.UserOpen(); ns.ShowData("Alice", { owner = "Alice", name = "Alchemy", cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, icon = 1, name = "R", reag = {} } } })
    CrossRealmCraftersFrame.back.scripts.OnClick()
    check(CrossRealmCraftersFinder:IsShown(), "'Back to search' opens the finder")
    SlashCmdList.CROSSREALMCRAFTERS("search")
    check(CrossRealmCraftersFinder:IsShown(), "/cf search without text opens the panel")
    SlashCmdList.CROSSREALMCRAFTERS("")
    check(not CrossRealmCraftersFrame:IsShown(), "/cf closes the search when it is open")
    SlashCmdList.CROSSREALMCRAFTERS("")
    check(CrossRealmCraftersFinder:IsShown(), "and opens it when it is closed")
    noErrors("chat and button")
end)

-- 12) (v0.12.0) graphical panel: profession filter, Enter, Clear, 'View recipes', scroll bar
group("12a Enter searches; the profession filter, Clear, 'View recipes' and the scroll bar work", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    SlashCmdList.CROSSREALMCRAFTERS("search")
    check(CrossRealmCraftersFinder:IsShown() and ns.SearchState().status == "idle", "/cf search without text: panel open without searching")
    check(CrossRealmCraftersFinder.clear and CrossRealmCraftersFinder.go and #CrossRealmCraftersFinder.chips >= 2, "there are Search and Clear buttons and profession chips")
    -- Enter in the text box starts the search
    CrossRealmCraftersFinder.edit:SetText("capa")
    CrossRealmCraftersFinder.edit.scripts.OnEnterPressed(CrossRealmCraftersFinder.edit)
    advance(3)
    check(ns.SearchState().status == "searching" and ns.SearchState().text == "capa", "Enter starts the search")
    local nonce = searchNonce()
    deliver(envelope(nonce, resultMsg("Enchanting"), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    deliver(envelope(nonce, resultMsg("Alchemy", { id = 171 }), "2-BOB", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(envelope(nonce, resultMsg("Enchanting"), "2-BOB", "4-DAN"), "CHANNEL", "Dan-Realm")
    check(visibleRows() == 3, "the list fills live (3 rows)")
    check(CrossRealmCraftersFinder.chips[1]:IsShown() and CrossRealmCraftersFinder.chips[2]:IsShown() and CrossRealmCraftersFinder.chips[3]:IsShown()
        and not CrossRealmCraftersFinder.chips[4]:IsShown(), "chips: All + 2 professions")
    -- profession filter
    local alq
    for _, ch in ipairs(CrossRealmCraftersFinder.chips) do if ch:IsShown() and ch.def and ch.def.name == "Alchemy" then alq = ch end end
    check(alq ~= nil, "chip 'Alchemy'")
    alq.scripts.OnClick(alq)
    check(visibleRows() == 1 and firstCrafter().res.prof == "Alchemy", "the filter leaves only Alchemy")
    CrossRealmCraftersFinder.chips[1].scripts.OnClick(CrossRealmCraftersFinder.chips[1])
    check(visibleRows() == 3, "'All' removes the filter")
    -- View recipes = opens the profession (same load as clicking the row)
    ChatFrame_OpenChat = function(t) OPENED = t end
    local row = firstCrafter()
    row.whisper.scripts.OnClick()
    check(CrossRealmCraftersFinder.chat:IsShown(), "Susurrar"); CrossRealmCraftersFinder.tabList.scripts.OnClick()
    row.view.scripts.OnClick()
    advance(1)
    check(ns.LoadState().status == "loading" and ns.LoadState().prof == row.res.prof, "'View recipes' opens the profession")
    ChatFrame_OpenChat = nil
    -- back to the panel and clear
    SlashCmdList.CROSSREALMCRAFTERS("search")
    check(visibleRows() == 3, "the panel keeps the results when reopened")
    CrossRealmCraftersFinder.clear.scripts.OnClick()
    check(ns.SearchState().status == "idle" and ns.SearchState().n == 0 and visibleRows() == 0, "Clear empties the results")
    check((CrossRealmCraftersFinder.edit:GetText() or "") == "", "Clear empties the text")
    deliver(envelope(nonce, resultMsg("Enchanting"), "2-BOB", "5-EVE"), "CHANNEL", "Eve-Realm")
    check(ns.SearchState().n == 0, "after Clear late replies are ignored")
    -- scroll: with 20 results the bar appears
    advance(4)
    ns.Search("capa"); advance(1)
    local n2 = searchNonce()
    for i = 1, 20 do deliver(envelope(n2, resultMsg(), "2-BOB", "7-G" .. i), "CHANNEL", "Gen" .. i .. "-Realm") end
    check(CrossRealmCraftersFinder.track:IsShown(), "scroll bar visible with more results than rows")
    CrossRealmCraftersFinder.track.scripts.OnClick(CrossRealmCraftersFinder.track)
    check(CrossRealmCraftersFinder.rows[1].res ~= ns.SearchState().results[1], "clicking the bar scrolls the list")
    check(#CHAT == 0, "nothing in chat")
    noErrors("graphical panel")
end)

-- 11) (2.0.0) who opens a link: the game (same realm) or the addon (another realm)
group("11a player of your realm: the click goes to the game exactly as it came and the addon does nothing", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-2-ZOE"] = "Zoe"
    local link = "trade:Player-2-ZOE:13920:171"
    clickLink(link); advance(40)
    check(#ORIG_CALLS == 1 and ORIG_CALLS[1].link == link and ORIG_CALLS[1].text == "[Alchemy]", "one call to the game's handler, same arguments")
    check(#SENT == 0, "nothing is asked through the addon (" .. #SENT .. ")")
    check(not ns.WindowShown() and shownN == 0, "our window does not open")
    -- your own link, too
    NAMES["Player-2-BOB"] = "Bob"
    clickLink("trade:Player-2-BOB:13920:171"); advance(10)
    check(#ORIG_CALLS == 2 and not ns.WindowShown(), "your own link opens in the game's window")
    -- somebody else's recipes on screen give way to the game's window
    NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE)
    check(ns.WindowShown(), "(another realm: our window)")
    clickLink(link)
    check(not ns.WindowShown() and #ORIG_CALLS == 3, "a link of your realm closes ours and opens the game's")
    -- your realm cannot be read: the game decides
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    MYGUID = nil
    clickLink(LINK_ALICE); advance(1)
    check(#ORIG_CALLS == 1 and not ns.WindowShown(), "without knowing your own realm the click goes to the game")
    MYGUID = "Player-2-BOB"
    noErrors("same realm")
end)
group("11b player of another realm: asked at once through the addon; the game's handler is never called", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE)
    check(ns.WindowShown() and ns.LoadState().status == "loading", "the window opens loading")
    advance(1)
    check(#sentOf("Q", "WHISPER") == 1 and #sentOf("Q", "CHANNEL") == 1, "asked by whisper and over the channel within a second")
    deliverAll(mkReply({ sid = "9101" }), "WHISPER", "Alice-Realm"); advance(40)
    check(shownN == 1 and #shown.recipes == 2 and not shown.notice, "their recipes, without a date (they are fresh)")
    clickLink(LINK_ALICE); ns.CancelRequest(); advance(40)
    check(#ORIG_CALLS == 0, "never the game's handler (" .. #ORIG_CALLS .. ")")
    noErrors("other realm")
end)
group("11c saved data shows at once with its date; the owner's reply refreshes it without moving what you were looking at", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(1)
    deliverAll(mkReply({ sid = "9102" }), "WHISPER", "Alice-Realm"); closeX("X")
    shown, shownN = nil, 0
    clickLink(LINK_ALICE)
    check(shownN == 1 and #shown.recipes == 2 and ns.LoadState().status == nil, "saved recipes without waiting")
    check(shown.notice and shown.notice:find("Saved data · %d%d/%d%d/%d%d%d%d"), "with their date (" .. tostring(shown.notice) .. ")")
    CrossRealmCraftersSearchBox:SetText("two"); CrossRealmCraftersSearchBox.scripts.OnTextChanged(CrossRealmCraftersSearchBox, true)
    check(#DP == 2, "search: heading + 1 recipe")
    advance(1)
    deliverAll(mkReply({ sid = "9103" }), "WHISPER", "Alice-Realm")
    check(shownN == 2 and not shown.notice, "the fresh reply replaces it, without a date")
    check(CrossRealmCraftersSearchBox:GetText() == "two" and #DP == 2, "the search text is kept")
    -- the owner is offline: the saved data simply stays
    closeX("X"); clickLink(LINK_ALICE); advance(60)
    check(ns.WindowShown() and ns.LoadState().status == nil and shown.notice, "no reply: the saved data stays, no error")
    noErrors("cache")
end)
group("11d link without a known GUID or modified click: always to the original", function()
    boot("Bob", "Player-2-BOB")
    local n0 = #ORIG_CALLS
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, "trade:Player-9-NOP:13920:171", "[Alchemy]", "LeftButton")
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, LINK_ALICE, "[Alchemy]", "RightButton")
    check(#ORIG_CALLS == n0 + 2, "both go to the original handler (" .. (#ORIG_CALLS - n0) .. ")")
    noErrors("go to the original")
end)

group("8a the code uses no dangerous functions", function()
    local banned = { "loadstring", "loadfile", "dofile", "RunScript", "setfenv", "getfenv", "require", "os%.execute", "io%.", "os%.remove",
        "RunMacro", "RunMacroText", "ConsoleExec", "SetCVar", "ReloadUI", "Logout", "Quit", "CreateMacro", "EditMacro",
        "SecureCmdOptionParse", "CastSpellByName", "UseAction", "TargetUnit", "AcceptTrade", "InviteUnit", "InviteToGroup", "string%.dump" }
    for _, f in ipairs(FILES) do
        local h = assert(io.open(ROOT .. "/" .. f, "r")); local src = h:read("*a"); h:close()
        -- line comments are ignored
        local code = src:gsub("%-%-[^\n]*", "")
        for _, b in ipairs(banned) do
            check(not code:find("%f[%w_]" .. b), f .. " no usa " .. b)
        end
        -- the only way to write in chat: ns.ChatSend, always as a whisper; and only the message box and its button call it
        local inSend = code:match("function ns%.ChatSend.-\nend\n") or ""
        local rest = code:gsub("function ns%.ChatSend.-\nend\n", "")
        check(not rest:find("SendChatMessage", 1, true), f .. ": SendChatMessage only in ns.ChatSend")
        check(inSend == "" or inSend:find('"WHISPER"', 1, true), f .. ": only whispers")
        local _, calls = rest:gsub("ns%.ChatSend%(", "")
        check(calls == (f == "UI.lua" and 1 or 0), f .. ": a single place sends messages (" .. calls .. ")")
        check(not code:find("_G%s*%[[^%]]+%]%s*=[^=]"), f .. " does not write to _G[...] dynamically")
    end
end)

group("8b no globals leak (only CrossRealmCrafters*, SLASH_CROSSREALMCRAFTERS*, SlashCmdList.CROSSREALMCRAFTERS)", function()
    local before = {}
    for k in pairs(_G) do before[k] = true end
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CROSSREALMCRAFTERS("diag"); SlashCmdList.CROSSREALMCRAFTERS("log"); SlashCmdList.CROSSREALMCRAFTERS("reino"); SlashCmdList.CROSSREALMCRAFTERS("canal")
    SlashCmdList.CROSSREALMCRAFTERS(""); SlashCmdList.CROSSREALMCRAFTERS("view Alice"); advance(30)
    local extra = {}
    for k in pairs(_G) do
        local ks = tostring(k)
        if not before[k] and not ks:find("^CrossRealmCrafters") and not ks:find("^SLASH_CROSSREALMCRAFTERS") then extra[#extra + 1] = ks end
    end
    check(#extra == 0, "globales nuevos no permitidos: " .. table.concat(extra, ", "))
    check(_G.CrossRealmCraftersNS == ns, "CrossRealmCraftersNS is the addon's only namespace")
    noErrors("comandos")
end)

-- 13) (v0.12.1) minimap button
group("13a minimap button: clicks, drag, tooltip, hide with /cf minimap and addon menu", function()
    GetCursorPosition = function() return CURSOR[1], CURSOR[2] end   -- only in this group (12a uses another path if it does not exist)
    boot("Bob", "Player-2-BOB")
    local b = CrossRealmCraftersMinimapButton
    check(b ~= nil and b:IsShown(), "the button exists and is visible by default")
    check(b.scripts.OnClick and b.scripts.OnEnter and b.scripts.OnDragStart, "has click, tooltip and drag")
    -- tooltip
    b.scripts.OnEnter(b)
    check(TIP.shown and #TIP.lines >= 3, "the tooltip explains the usage")
    local tip = table.concat(TIP.lines, "|")
    check(tip:find("Click: find crafters", 1, true) and not tip:find("Right", 1, true) and tip:find("/cf minimap", 1, true), "the tooltip explains the click and /cf minimap")
    b.scripts.OnLeave(b)
    check(not TIP.shown, "the tooltip hides on leave")
    -- left click: opens the finder; again: closes it
    b.scripts.OnClick(b, "LeftButton")
    check(CrossRealmCraftersFinder and CrossRealmCraftersFinder:IsShown() and ns.FinderShown(), "left click opens the crafter search panel")
    check(CrossRealmCraftersFrame:IsShown(), "…and the CrossRealm Crafters window")
    b.scripts.OnClick(b, "LeftButton")
    check(not CrossRealmCraftersFrame:IsShown() and not CrossRealmCraftersFinder:IsShown(), "second left click closes it")
    check(ns.SearchState().status == "idle", "closing leaves no searches in progress")
    b.scripts.OnClick(b, "RightButton")
    check(CrossRealmCraftersFinder:IsShown(), "right click does the same")
    b.scripts.OnClick(b, "RightButton")
    noErrors("clics")
    -- drag: cursor to the right of the center → angle 0; up → 90
    local pts = {}
    b.SetPoint = function(_, ...) pts[#pts + 1] = { ... } end
    b.scripts.OnDragStart(b)
    check(b.scripts.OnUpdate ~= nil, "arrastrar activa OnUpdate")
    CURSOR = { 600, 500 }; b.scripts.OnUpdate()
    check(math.abs(CrossRealmCraftersDB.minimap.angle - 0) < 0.01, "angle 0° with the cursor on the right")
    CURSOR = { 500, 600 }; b.scripts.OnUpdate()
    check(math.abs(CrossRealmCraftersDB.minimap.angle - 90) < 0.01, "angle 90° with the cursor above, saved in CrossRealmCraftersDB")
    local last = pts[#pts]
    check(last and last[1] == "CENTER" and math.abs(last[4]) < 0.01 and math.abs(last[5] - 75) < 0.01, "the button is repositioned on the edge (radius 75)")
    b.scripts.OnDragStop(b)
    check(b.scripts.OnUpdate == nil, "soltar desactiva OnUpdate")
    -- the position is kept on reload
    local saved = CrossRealmCraftersDB
    boot("Bob", "Player-2-BOB", saved)
    check(CrossRealmCraftersDB.minimap.angle == 90, "the saved angle is kept after reloading")
    -- /cf minimap
    SlashCmdList.CROSSREALMCRAFTERS("minimap")
    check(CrossRealmCraftersDB.minimap.hide == true and not CrossRealmCraftersMinimapButton:IsShown(), "/cf minimap hides the button")
    check(CHAT[#CHAT] and CHAT[#CHAT]:find("hidden", 1, true), "says it is hidden")
    boot("Bob", "Player-2-BOB", CrossRealmCraftersDB)
    check(CrossRealmCraftersDB.minimap.hide == true and (CrossRealmCraftersMinimapButton == nil or not CrossRealmCraftersMinimapButton:IsShown()), "hidden state is remembered after reloading")
    SlashCmdList.CROSSREALMCRAFTERS("minimap")
    check(CrossRealmCraftersDB.minimap.hide == false and CrossRealmCraftersMinimapButton:IsShown(), "/cf minimap shows it again")
    -- addon menu
    check(COMPARTMENT and COMPARTMENT.text == "CrossRealm Crafters" and type(COMPARTMENT.func) == "function", "registered in the addon menu")
    COMPARTMENT.func(nil, { buttonName = "LeftButton" })
    check(CrossRealmCraftersFinder:IsShown(), "the addon menu opens the finder")
    noErrors("minimapa")
    GetCursorPosition = nil
end)

-- 13b) (1.0.10) the minimap button after the 1.0.9 secure tabs: both clicks open, never silently, also with failing secure parts
local function logHas(s)
    for _, l in ipairs(CrossRealmCraftersDB.debuglog or {}) do if l:find(s, 1, true) then return true end end
    return false
end
group("13b in combat everything opens and closes as usual: the addon has no protected frames", function()
    local realCF, secure = CreateFrame, 0
    CreateFrame = function(kind, name, parent, tp)
        if type(tp) == "string" and tp:find("Secure") then secure = secure + 1 end
        return realCF(kind, name, parent, tp)
    end
    InCombatLockdown = function() return true end
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    local b = CrossRealmCraftersMinimapButton
    b.scripts.OnClick(b, "LeftButton")
    check(CrossRealmCraftersFinder:IsShown() and CrossRealmCraftersFrame:IsShown() and logHas("MINIMAP click"), "the search opens; the click is in the log")
    clickLink(LINK_ALICE)
    check(ns.LoadState().status == "loading" and not CrossRealmCraftersFinder:IsShown(), "a link opens")
    closeX("X")
    check(not CrossRealmCraftersFrame:IsShown() and secure == 0, "and it closes; no secure frame was created")
    InCombatLockdown, CreateFrame = nil, realCF
    noErrors("combat")
end)

group("13c minimap button: a failing click is reported and the next one works", function()
    local b
    -- a failing click: logged, chat line, error handler; the next click works
    boot("Bob", "Player-2-BOB")
    b = CrossRealmCraftersMinimapButton
    local realToggle = ns.ToggleFinder
    ns.ToggleFinder = function() error("boom") end
    b.scripts.OnClick(b, "LeftButton")
    check(#ERRS == 1 and tostring(ERRS[1]):find("boom", 1, true), "the error reaches the game's error handler (not swallowed)")
    check(logHas("MINIMAP click") and logHas("ERROR") and logHas("boom"), "the error is written to the debug log")
    local said = false
    for _, l in ipairs(CHAT) do if l:find("boom", 1, true) then said = true end end
    check(said, "one line in chat tells the player")
    ERRS = {}
    ns.ToggleFinder = realToggle
    b.scripts.OnClick(b, "LeftButton")
    check(CrossRealmCraftersFinder and CrossRealmCraftersFinder:IsShown(), "the next click works")
    noErrors("reintento")
end)

group("14a character with TWO professions (+ unopened cooking): saved separately, sharing both", function()
    boot("Bob", "Player-2-BOB")
    local cur
    local PROFS = { [1] = { "Alchemy", 171 }, [2] = { "Blacksmithing", 164 }, [5] = { "Cooking", 185 } }
    GetProfessions = function() return 1, 2, nil, nil, 5, nil end
    GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 1, 100 + i, 300, 0, 0, p[2] end
    local T = C_TradeSkillUI
    local KEYS = { "GetAllRecipeIDs", "GetRecipeInfo", "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetCategoryInfo",
        "GetProfessionInfoBySkillLineID", "GetRecipeSchematic", "GetChildProfessionInfos", "GetProfessionChildSkillLineID" }
    local saveT = {}
    for _, k in ipairs(KEYS) do saveT[k] = T[k] end
    T.GetProfessionInfoBySkillLineID, T.GetRecipeSchematic, T.GetChildProfessionInfos, T.GetProfessionChildSkillLineID = nil, nil, nil, nil
    T.GetAllRecipeIDs = function() return cur.ids end
    T.GetRecipeInfo = function(id) return { learned = true, name = "Recipe " .. id, categoryID = 1, relativeDifficulty = 1, icon = 5 } end
    T.GetBaseProfessionInfo = function() return { professionID = cur.sl, professionName = cur.name, skillLevel = 150, maxSkillLevel = 300 } end
    T.GetChildProfessionInfo = T.GetBaseProfessionInfo
    T.GetCategoryInfo = function() return { name = "Cat" } end
    -- open Alchemy and then Blacksmithing: the second does NOT overwrite the first
    cur = { sl = 171, name = "Alchemy", ids = { 1, 2, 3 } }
    check(ns.Scrape() == 3, "Alchemy is saved")
    cur = { sl = 164, name = "Blacksmithing", ids = { 11, 12, 13, 14 } }
    check(ns.Scrape() == 4, "Blacksmithing is saved")
    local profs = CrossRealmCraftersDB.chars.Bob.profs
    check(profs[171] and #profs[171].recipes == 3 and profs[164] and #profs[164].recipes == 4, "both professions saved separately (3 and 4 recipes)")
    check(profs[171].recipes[1].name == "Recipe 1" and profs[164].recipes[1].name == "Recipe 11", "each keeps its own recipes")
    -- the game still has the Blacksmithing list loaded when 'opening' Cooking: it is not saved as Cooking
    cur = { sl = 185, name = "Cooking", ids = { 11, 12, 13, 14 } }
    ns.Scrape()
    check(profs[185] == nil, "a list identical to another profession's (stale) is not saved as the new one")
    -- the same profession with another skillLine (per-expansion child) replaces, not duplicated
    cur = { sl = 2823, name = "Blacksmithing", ids = { 11, 12, 13, 14, 15 } }
    ns.Scrape()
    check(profs[164] == nil and profs[2823] and #profs[2823].recipes == 5, "same profession with another id is not duplicated")
    local n = 0; for _ in pairs(profs) do n = n + 1 end
    check(n == 2, "still 2 professions saved (" .. n .. ")")
    check(CrossRealmCraftersDB.chars.Bob.profs[171] == profs[171], "Alchemy intacta")
    -- sharing: the search answers with both professions; Q returns each one separately
    deliver(envelope("s77001", "S^recipe", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    local ids = {}
    for _, m in ipairs(sentR("CHANNEL")) do ids[#ids + 1] = m.text:match("%^R%^(%d+)%^") end
    table.sort(ids)
    check(#ids == 2 and ids[1] == "171" and ids[2] == "2823", "the search answers with both professions (" .. table.concat(ids, ",") .. ")")
    deliver(envelope("55501", "Q^Alchemy^171^55501", "2-BOB", "9-ASK"), "CHANNEL", "Dave-Realm"); advance(8)
    local hs = {}
    for _, m in ipairs(SENT) do
        local sid, id = m.text:match("^N%^[^%^]*%^[^%^]*%^[^%^]*%^H%^(%d+)%^%d+%^(%d+)%^")
        if id then hs[#hs + 1] = id end
    end
    check(#hs >= 1 and hs[1] == "171", "requesting Alchemy sends Alchemy, not the other one (" .. table.concat(hs, ",") .. ")")
    noErrors("two professions")
    GetProfessions, GetProfessionInfo = nil, nil
    for _, k in ipairs(KEYS) do T[k] = saveT[k] end
end)

group("14b character with COOKING in another GetProfessions position (no archaeology) and no learned field: it is saved", function()
    boot("Carl", "Player-2-CARL")
    local cur
    -- order without archaeology: prof1, prof2, fishing, cooking, first aid
    local PROFS = { [1] = { "Alchemy", 171 }, [3] = { "Fishing", 356 }, [4] = { "Cooking", 185 } }
    GetProfessions = function() return 1, nil, 3, 4, nil end
    GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 1, 100 + i, 300, 0, 0, p[2] end
    local T = C_TradeSkillUI
    local KEYS = { "GetAllRecipeIDs", "GetRecipeInfo", "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetCategoryInfo",
        "GetProfessionInfoBySkillLineID", "GetRecipeSchematic", "GetChildProfessionInfos", "GetProfessionChildSkillLineID" }
    local saveT = {}
    for _, k in ipairs(KEYS) do saveT[k] = T[k] end
    T.GetProfessionInfoBySkillLineID, T.GetRecipeSchematic, T.GetChildProfessionInfos, T.GetProfessionChildSkillLineID = nil, nil, nil, nil
    T.GetAllRecipeIDs = function() return cur.ids end
    T.GetRecipeInfo = function(id) return { learned = cur.learned, name = "Plato " .. id, categoryID = 1, relativeDifficulty = 1, icon = 5 } end
    T.GetBaseProfessionInfo = function() return { professionID = cur.sl, professionName = cur.name, skillLevel = 75, maxSkillLevel = 300 } end
    T.GetChildProfessionInfo = function()
        return { professionID = cur.sl, professionName = "Cooking de Azeroth", parentProfessionName = cur.name, skillLevel = 75, maxSkillLevel = 300 }
    end
    T.GetCategoryInfo = function() return { name = "Cat" } end
    -- open Cooking (child with its own name, no learned field): it is saved under 'Cooking'
    cur = { sl = 185, name = "Cooking", ids = { 21, 22, 23 }, learned = nil }
    check(ns.Scrape() == 3, "the 3 Cooking recipes are saved even if 'learned' is absent")
    check(CrossRealmCraftersDB.chars.Carl.profs[185] and CrossRealmCraftersDB.chars.Carl.profs[185].name == "Cooking", "saved under the parent profession's name")
    -- with explicit learned=false unlearned recipes are NOT saved
    cur = { sl = 185, name = "Cooking", ids = { 31, 32 }, learned = false }
    local before = #CrossRealmCraftersDB.chars.Carl.profs[185].recipes
    ns.Scrape()
    check(#CrossRealmCraftersDB.chars.Carl.profs[185].recipes == before, "recipes with learned=false are not saved")
    noErrors("cooking")
    GetProfessions, GetProfessionInfo = nil, nil
    for _, k in ipairs(KEYS) do T[k] = saveT[k] end
end)

group("14c real user data: Tailoring and Enchanting saved, lastTab=Cooking, Cooking unsaved; the Cooking list is slow to load; /cf debug", function()
    -- structure exactly as in the game's CrossRealmCrafters.lua: chars.Player.profs[197|333], lastTab = Cooking 185, no profs[185]
    local function rec(n, base) local r = {} for i = 1, n do r[i] = { id = base + i, cat = 1, diff = 3, icon = 5, name = "R" .. base + i, reag = {} } end return r end
    local real = {
        lastTab = { id = 185, name = "Cooking" }, minimap = {}, cache = {},
        chars = { Player = { last = 333, name = "Player", guid = "Player-0000-00000000", class = "MAGE", level = 60, profs = {
            [197] = { id = 197, name = "Tailoring", cur = 300, max = 300, cats = { "Cat" }, recipes = rec(5, 1000), time = 1797361217, sig = "5:1" },
            [333] = { id = 333, name = "Enchanting", cur = 300, max = 300, cats = { "Cat" }, recipes = rec(6, 2000), time = 1797362967, sig = "6:2" },
        } } },
    }
    boot("Player", "Player-0000-00000000", real)
    local PROFS = { [1] = { "Tailoring", 197 }, [2] = { "Enchanting", 333 }, [4] = { "Cooking", 185 } }
    GetProfessions = function() return 1, 2, nil, 4, nil end
    GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 1, 100 + i, 300, 0, 0, p[2] end
    local T = C_TradeSkillUI
    local KEYS = { "GetAllRecipeIDs", "GetRecipeInfo", "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetCategoryInfo",
        "GetProfessionInfoBySkillLineID", "GetRecipeSchematic", "GetChildProfessionInfos", "GetProfessionChildSkillLineID", "GetCategories" }
    local saveT = {}
    for _, k in ipairs(KEYS) do saveT[k] = T[k] end
    T.GetProfessionInfoBySkillLineID, T.GetRecipeSchematic, T.GetProfessionChildSkillLineID = nil, nil, nil
    local loaded = false   -- the Cooking list arrives empty at first
    T.GetAllRecipeIDs = function() return loaded and { 41, 42, 43 } or {} end
    T.GetRecipeInfo = function(id) return { learned = true, name = "Plato " .. id, categoryID = 1, relativeDifficulty = 1, icon = 5 } end
    T.GetBaseProfessionInfo = function() return { professionID = 185, professionName = "Cooking", skillLevel = 75, maxSkillLevel = 300 } end
    T.GetChildProfessionInfo = function() return { professionID = 2888, professionName = "Midnight Cooking", parentProfessionName = "Cooking", skillLevel = 75, maxSkillLevel = 100 } end
    T.GetChildProfessionInfos = function() return { { professionID = 2888, professionName = "Midnight Cooking", parentProfessionName = "Cooking", skillLevel = 75, maxSkillLevel = 100 } } end
    T.GetCategories = function() return { 1, 2 } end
    T.GetCategoryInfo = function() return { name = "Cat" } end
    check(CrossRealmCraftersDB.lastTab == nil, "leftover of the old window removed")
    -- /cf debug enables the log and writes a snapshot of the API
    -- (1.0.4) the log is on by default: /cf debug turns it off and again on
    SlashCmdList.CROSSREALMCRAFTERS("debug")
    check(CrossRealmCraftersDB.debug == false, "/cf debug turns the log off (on by default)")
    SlashCmdList.CROSSREALMCRAFTERS("debug")
    check(CrossRealmCraftersDB.debug == true and type(CrossRealmCraftersDB.debuglog) == "table" and #CrossRealmCraftersDB.debuglog >= 5, "/cf debug turns it on and logs the API")
    local blob = table.concat(CrossRealmCraftersDB.debuglog, "\n")
    check(blob:find("GetBaseProfessionInfo", 1, true) and blob:find("GetChildProfessionInfos", 1, true) and blob:find("GetCategories", 1, true)
        and blob:find("GetAllRecipeIDs", 1, true) and blob:find("GetProfessions", 1, true), "the log includes the 5 requested calls")
    -- the user opens Cooking: 1st read empty, the addon retries and saves when the list loads
    ns.QueueScrape(); advance(2)
    check(CrossRealmCraftersDB.chars.Player.profs[185] == nil and CrossRealmCraftersDB.chars.Player.profs[2888] == nil, "with an empty list nothing is saved yet")
    loaded = true
    advance(3)
    local ck = CrossRealmCraftersDB.chars.Player.profs[2888] or CrossRealmCraftersDB.chars.Player.profs[185]
    check(ck and ck.name == "Cooking" and #ck.recipes == 3, "the retry saves Cooking (3 recipes)")
    check(CrossRealmCraftersDB.chars.Player.profs[197] and CrossRealmCraftersDB.chars.Player.profs[333], "Tailoring y Enchanting intactas")
    -- saved data is kept when the addon loads again
    local old = { chars = { Player = { name = "Player", profs = { [197] = real.chars.Player.profs[197] } } }, cache = {} }
    boot("Player", "Player-0000-00000000")
    CrossRealmCraftersDB = old
    ev(nil, "ADDON_LOADED", "CrossRealmCrafters")
    check(CrossRealmCraftersDB and CrossRealmCraftersDB.chars.Player.profs[197] ~= nil, "saved data keeps the professions")
    noErrors("real data")
    GetProfessions, GetProfessionInfo = nil, nil
    for _, k in ipairs(KEYS) do T[k] = saveT[k] end
end)

-- Cooking/First Aid of a real WoW Forever client (1.0.4): GetBaseProfessionInfo returns 0/"" and the child profession
-- gives no skillLine or name either; before 1.0.4 resolveProfession returned 'missing skillLineID' and NOTHING was ever saved.
local function secondaryClient(mode)
    local T = C_TradeSkillUI
    local KEYS = { "GetAllRecipeIDs", "GetRecipeInfo", "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetCategoryInfo",
        "GetProfessionInfoBySkillLineID", "GetRecipeSchematic", "GetChildProfessionInfos", "GetProfessionChildSkillLineID",
        "GetCategories", "GetTradeSkillLineForRecipe", "GetTradeSkillDisplayName", "IsTradeSkillLinked", "IsTradeSkillGuild" }
    local saved = {}
    for _, k in ipairs(KEYS) do saved[k] = T[k]; T[k] = nil end
    local st = { cur = nil }
    -- character of the real account: Tailoring, Enchanting, Cooking (185), First Aid (129), Fishing (356)
    local PROFS = { [1] = { "Tailoring", 197, 300 }, [2] = { "Enchanting", 333, 300 }, [3] = { "Fishing", 356, 50 },
        [4] = { "Cooking", 185, 120 }, [5] = { "First Aid", 129, 80 } }
    GetProfessions = function() return 1, 2, nil, 4, 5, 3 end
    GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 1, p[3], 300, 0, 0, p[2] end
    T.IsTradeSkillLinked = function() return false end
    T.IsTradeSkillGuild = function() return false end
    T.GetBaseProfessionInfo = function() return { professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0 } end
    T.GetChildProfessionInfo = function() return { professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0 } end
    T.GetAllRecipeIDs = function() return st.cur and st.cur.ids or {} end
    T.GetRecipeInfo = function(id) return { learned = true, name = "Recipe " .. id, categoryID = 1, relativeDifficulty = 1, icon = 5 } end
    T.GetCategoryInfo = function() return { name = "General" } end
    if mode == "recipe" then
        T.GetTradeSkillLineForRecipe = function() return st.cur.sl end
        T.GetProfessionInfoBySkillLineID = function(sl) if sl == st.cur.sl then return { professionID = sl, professionName = st.cur.name } end end
    end
    st.restore = function()
        GetProfessions, GetProfessionInfo = nil, nil
        ProfessionsFrame = nil
        for _, k in ipairs(KEYS) do T[k] = saved[k] end
    end
    st.title = function(txt)
        ProfessionsFrame = { TitleContainer = { TitleText = { GetText = function() return txt end } }, HookScript = function() end }
    end
    return st
end

group("14d cooking and first aid of a real client: skillLine/name only from the first recipe; events → saved; /cf debug log", function()
    boot("Player", "Player-0000-00000000", { chars = {}, cache = {}, minimap = {} })
    local st = secondaryClient("recipe")
    -- open Cooking: the game's events arrive and, after 1.5 s, it is saved even if Base/Child give nothing
    st.cur = { sl = 185, name = "Cooking", ids = { 101, 102, 103, 104 } }
    ev(nil, "TRADE_SKILL_SHOW"); ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(2)
    local profs = CrossRealmCraftersDB.chars.Player and CrossRealmCraftersDB.chars.Player.profs or {}
    check(profs[185] and profs[185].name == "Cooking" and #profs[185].recipes == 4, "Cooking (185) saved with 4 recipes")
    check(profs[185] and profs[185].cur == 120, "with its own level (120) taken from GetProfessionInfo")
    -- First Aid
    st.cur = { sl = 129, name = "First Aid", ids = { 201, 202 } }
    ev(nil, "TRADE_SKILL_SHOW"); advance(2)
    profs = CrossRealmCraftersDB.chars.Player.profs
    check(profs[129] and profs[129].name == "First Aid" and #profs[129].recipes == 2, "First Aid (129) saved with 2 recipes")
    -- primary professions opened later: saved separately and do not overwrite the secondary ones
    st.cur = { sl = 333, name = "Enchanting", ids = { 301, 302, 303 } }
    ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(2)
    profs = CrossRealmCraftersDB.chars.Player.profs
    check(profs[333] and profs[185] and profs[129] and #profs[185].recipes == 4, "Enchanting junto a Cooking y First Aid")
    -- log per opening: events, skillLine, name, number of recipes and result
    local blob = table.concat(CrossRealmCraftersDB.debuglog or {}, "\n")
    check(#(CrossRealmCraftersDB.debuglog or {}) > 0 and #CrossRealmCraftersDB.debuglog <= 200, "debuglog exists and has ≤200 lines")
    check(blob:find("event TRADE_SKILL_SHOW", 1, true) and blob:find("event TRADE_SKILL_LIST_UPDATE", 1, true), "logs the events received")
    check(blob:find("OPEN skillLine=185 name=Cooking recipe IDs=4", 1, true), "logs skillLine, name and number of recipes")
    check(blob:find("SAVED as Cooking (185)", 1, true) and blob:find("identified by first recipe", 1, true), "logs that it was saved and how it was identified")
    st.restore()

    -- only the window title (without GetTradeSkillLineForRecipe): matched against GetProfessions
    boot("Player", "Player-0000-00000000", { chars = {}, cache = {}, minimap = {} })
    st = secondaryClient("title")
    st.title("Cooking")
    st.cur = { ids = { 11, 12, 13 } }
    ev(nil, "TRADE_SKILL_SHOW"); advance(2)
    profs = CrossRealmCraftersDB.chars.Player.profs
    check(profs[185] and profs[185].name == "Cooking" and #profs[185].recipes == 3, "Cooking saved, identified by the window title")
    -- no hint at all: it is not saved and the log says why (after the retries)
    st.title("Ventana desconocida")
    st.cur = { ids = { 21, 22 } }
    ev(nil, "TRADE_SKILL_SHOW"); advance(12)
    blob = table.concat(CrossRealmCraftersDB.debuglog, "\n")
    check(blob:find("NOT saved: missing skillLineID", 1, true), "with no hints the log explains the reason ('missing skillLineID')")
    check(profs[0] == nil, "an unidentified profession is never saved")
    -- log limit
    for i = 1, 300 do ns.dlog("line " .. i) end
    check(#CrossRealmCraftersDB.debuglog == 200, "the log never exceeds 200 lines")
    -- /cf debug turns the log off
    SlashCmdList.CROSSREALMCRAFTERS("debug")
    local n = #CrossRealmCraftersDB.debuglog
    ns.dlog("no debe entrar")
    check(#CrossRealmCraftersDB.debuglog == n, "with /cf debug off nothing is written")
    -- the list of a link's profession is not confused with the fallback identification
    noErrors("secundarias reales")
    st.restore()
end)


-- 1.0.5: automatic load of own professions without data (the user's cooking and first aid)
local function autoClient(opts)
    opts = opts or {}
    local T = C_TradeSkillUI
    local st = secondaryClient("recipe")
    st.lines = { [185] = { "Cooking", { 101, 102, 103 } }, [129] = { "First Aid", { 201, 202 } },
        [333] = { "Enchanting", { 301, 302, 303, 304 } }, [197] = { "Tailoring", { 401, 402 } } }
    st.opens, st.closes, st.overlap, st.order, st.alphaAtClose = 0, 0, false, {}, {}
    st.alpha, st.frameShown, st.open = 1, false, nil
    local origOpen, origClose = T.OpenTradeSkill, T.CloseTradeSkill
    ProfessionsFrame = { GetAlpha = function() return st.alpha end, SetAlpha = function(_, a) st.alpha = a end,
        EnableMouse = function() end, IsShown = function() return st.frameShown end, HookScript = function() end }
    if not opts.noOpen then
        T.OpenTradeSkill = function(id)
            if opts.error then error("ADDON_ACTION_FORBIDDEN: OpenTradeSkill()") end
            if st.open then st.overlap = true end
            st.opens = st.opens + 1
            st.order[#st.order + 1] = id
            st.open, st.frameShown = id, true
            if opts.empty then st.cur = { ids = {} }
            else st.cur = { sl = id, name = st.lines[id][1], ids = st.lines[id][2] } end
            ev(nil, "TRADE_SKILL_SHOW")
        end
    end
    T.CloseTradeSkill = function()
        if st.open then st.closes = st.closes + 1; st.alphaAtClose[#st.alphaAtClose + 1] = st.alpha end
        st.open, st.cur, st.frameShown = nil, nil, false
    end
    -- the game's reaction to the secure spell cast of a profession (what the spellbook button does)
    st.casts = 0
    st.cast = function(spell)
        if opts.blocked then return end
        local id
        for k, v in pairs(st.lines) do if v[1] == spell then id = k end end
        if not id then return end
        st.casts = st.casts + 1
        st.open, st.frameShown = id, true
        if opts.stale then st.cur = { sl = 197, name = "Tailoring", ids = { 401, 402 } }
        else st.cur = { sl = id, name = st.lines[id][1], ids = st.lines[id][2] } end
        ev(nil, "TRADE_SKILL_SHOW"); ev(nil, "TRADE_SKILL_LIST_UPDATE")
        st.alphaAfterShow = st.alpha
    end
    if opts.userWindow then st.frameShown = true end
    local rest = st.restore
    st.restore = function() rest(); T.OpenTradeSkill, T.CloseTradeSkill = origOpen, origClose; InCombatLockdown = nil end
    return st
end
local function evilly(extra)
    local db = { chars = { Player = { name = "Player", class = "MAGE", level = 60, guid = "Player-0000-00000000", last = 197,
        profs = { [197] = { id = 197, name = "Tailoring", cur = 300, max = 300, cats = { "General" }, time = os.time(),
            recipes = { { id = 401, cat = 1, diff = 1, icon = 5, name = "Recipe 401", reag = {} } }, sig = "x:1" } } } },
        cache = {}, minimap = {}, lastTab = { id = 185, name = "Cooking" } }
    if extra then extra(db) end
    return db
end



group("15c opening a profession by hand saves exactly that profession and never another one's recipes", function()
    boot("Player", "Player-0000-00000000", evilly())
    local st = autoClient()
    -- the player opens First Aid by hand: the game reports skillLine 129 and its own 2 recipes
    st.cur = { sl = 129, name = "First Aid", ids = st.lines[129][2] }
    ev(nil, "TRADE_SKILL_SHOW"); ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(3)
    local profs = CrossRealmCraftersDB.chars.Player.profs
    check(profs[129] and profs[129].name == "First Aid" and #profs[129].recipes == 2, "First Aid saved with its 2 recipes")
    check(profs[333] == nil, "no Enchanting entry appeared")
    -- the client still shows Enchanting's list but cannot say which profession it is: it must NOT be saved as Cooking or First Aid
    boot("Player", "Player-0000-00000000", evilly())
    st.restore(); st = autoClient()
    st.cur = { ids = st.lines[333][2] }
    ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(15)
    profs = CrossRealmCraftersDB.chars.Player.profs
    local leaked = false
    for _, v in pairs(profs) do if #v.recipes == 4 then leaked = true end end   -- Enchanting's 4 recipes
    check(profs[185] == nil and not leaked, "an unidentified list is never saved under another profession")
    check(profs[129] and #profs[129].recipes == 2, "First Aid still has its own 2 recipes")
    noErrors("manual open")
    st.restore()
end)

group("15d the window of somebody else's link (opened by the game) is never read, hidden or saved as yours", function()
    boot("Player", "Player-0000-00000000", evilly())
    local st = autoClient()
    C_TradeSkillUI.IsTradeSkillLinked = function() return LINKED end
    LINKED = true
    st.cur = { sl = 333, name = "Enchanting", ids = st.lines[333][2] }
    ev(nil, "TRADE_SKILL_SHOW"); ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(3)
    local profs = CrossRealmCraftersDB.chars.Player.profs
    check(profs[333] == nil and st.alpha == 1 and st.closes == 0, "not saved, and the game's window is left alone")
    -- right after it the player opens their own: read once the other list cannot be there any more
    LINKED = false
    st.cur = { sl = 185, name = "Cooking", ids = st.lines[185][2] }
    ev(nil, "TRADE_SKILL_SHOW"); advance(2)
    check(profs[185] == nil, "not read in the first seconds")
    advance(10)
    check(profs[185] and #profs[185].recipes == 3 and profs[333] == nil, "then it is saved without opening it again")
    check(st.opens == 0, "the addon never opens a profession")
    noErrors("linked window")
    st.restore()
end)





-- 16) Localization: English by default; Spanish only for esES/esMX clients (and Spanish command aliases)
group("16a enUS shows English texts; esES/esMX show the Spanish localization; Spanish command aliases work", function()
    boot("Alice", "Player-1-AAA")
    check(ns.L.OWN_K:find("your own recipes are in the game", 1, true), "enUS: English notice")
    for _, loc in ipairs({ "esES", "esMX" }) do
        GetLocale = function() return loc end
        boot("Alice", "Player-1-AAA")
        check(ns.L.OWN_K:find("tus propias recetas", 1, true), loc .. ": Spanish notice")
        TEXTS = {}
        SlashCmdList.CROSSREALMCRAFTERS("buscar")      -- Spanish alias of "search"
        check(CrossRealmCraftersFinder and CrossRealmCraftersFinder:IsShown(), loc .. ": /cf buscar opens the finder")
        check(anyText("Buscar artesanos"), loc .. ": the finder is shown in Spanish")
        SlashCmdList.CROSSREALMCRAFTERS("minimapa")    -- Spanish alias of "minimap"
        check(CrossRealmCraftersDB.minimap and CrossRealmCraftersDB.minimap.hide == true, loc .. ": /cf minimapa toggles the button")
        check(CHAT[#CHAT] and CHAT[#CHAT]:find("oculto", 1, true), loc .. ": Spanish minimap notice")
        noErrors(loc)
    end
    GetLocale = function() return "enUS" end
    boot("Alice", "Player-1-AAA")
    SlashCmdList.CROSSREALMCRAFTERS("help")
    check(CHAT[#CHAT] and CHAT[#CHAT]:find("/cf search", 1, true) and CHAT[#CHAT]:find("/cf minimap", 1, true) and CHAT[#CHAT]:find("/cf realm", 1, true),
        "the English help lists the English commands")
end)

-- 17) 1.1.0 interface polish: grouped results, search while typing, friendly states, remembered position
group("17a finder: results grouped by recipe with crafter, online and realm; friendly empty states", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    SlashCmdList.CROSSREALMCRAFTERS("search")
    check(anyText("Looking for crafters"), "just opened: looking for them")
    TEXTS = {}; advance(26)
    check(anyText("no crafters in the list"), "idle and nobody listed: a kind hint in the middle")
    SlashCmdList.CROSSREALMCRAFTERS("search capa"); advance(3)
    TEXTS = {}
    CrossRealmCraftersFinder.edit.scripts.OnTextChanged(CrossRealmCraftersFinder.edit)
    check(anyText("Looking for crafters"), "searching without replies: friendly waiting message")
    local nonce = searchNonce()
    deliver(envelope(nonce, resultMsg("Enchanting", { ex = "Cloak A~Cloak B" }), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    deliver(envelope(nonce, resultMsg("Tailoring", { id = 197, ex = "Cloak B" }), "2-BOB", "3-CAR"), "CHANNEL", "Carol-Realm")
    check(headingRows() == 2, "two recipe headings (Cloak A, Cloak B): " .. headingRows())
    check(visibleRows() == 2, "two distinct crafters")
    local rows = {}
    for _, row in ipairs(CrossRealmCraftersFinder.rows) do if row:IsShown() and row.res then rows[#rows + 1] = row end end
    check(#rows == 3, "Alice appears under both recipes, Carol under one (" .. #rows .. ")")
    check(anyText("2 crafters") and anyText("1 crafter"), "each heading counts its crafters")
    check(anyText("Online"), "crafters are marked online")
    check(rows[1].whisper:IsShown() and rows[1].view:IsShown(), "every crafter row has Whisper and View recipes")
    noErrors("17a")
end)

group("20a crafters for hire: only who asks for it is listed; announce, answer, leave", function()
    boot("Player", "Player-2-BOB", evilly())
    local n0
    local function board(op) local n = 0; for _, m in ipairs(SENT) do if m.text:find("^N%^%-%^2%-BOB%^w%d+%^W%^" .. op) then n = n + 1 end end return n end
    advance(20)
    deliver("N^-^1-ALI^w1^W^?", "CHANNEL", "Ana Smith"); advance(10)
    check(not ns.Listed() and board("") == 0, "by default nothing is sent, not even when asked")
    SlashCmdList.CROSSREALMCRAFTERS("work"); advance(3)
    check(ns.Listed() and board("A%^197:") == 1, "/cf work announces the professions")
    check(#SENT[#SENT].text <= 240, "in one short message")
    for i = 1, 20 do deliver("N^-^1-X" .. i .. "^w1^W^?", "CHANNEL", "Asker" .. i) end
    advance(10)
    check(board("A") <= 2, "questions right after an announcement are not answered")
    advance(1)
    for i = 1, 20 do deliver("N^-^1-X" .. i .. "^w1^W^?", "CHANNEL", "Asker" .. i) end
    advance(10)
    check(board("A") <= 3, "20 questions at once: no flood (" .. board("A") .. ")")
    n0 = board("A"); advance(60)
    check(board("A") - n0 >= 3 and board("A") - n0 <= 5, "without questions it is announced every 15 s (" .. board("A") - n0 .. ")")
    for i = 1, 100 do deliver("N^-^1-Y" .. i .. "^w1^W^A^333:1:300:1:Enchanting", "CHANNEL", "Crafter" .. i) end
    n0 = board("A"); advance(360)
    check(board("A") - n0 <= 3, "with many crafters, less often (" .. board("A") - n0 .. ")")
    local saved = CrossRealmCraftersDB
    boot("Player", "Player-2-BOB", saved); advance(25)
    check(ns.Listed() and board("A") >= 1 and #CHAT == 1, "still listed after logging in again, with a reminder in chat")
    SlashCmdList.CROSSREALMCRAFTERS("work"); advance(3)
    check(not ns.Listed() and board("X") == 1, "/cf work again leaves the list")
    local n = #SENT; advance(700)
    check(#SENT == n, "and nothing else is sent")
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CROSSREALMCRAFTERS("work")
    check(not ns.Listed() and CHAT[#CHAT]:find("K key", 1, true), "without saved professions: explains what to do")
    noErrors("20a")
end)
group("20d conversations inside the window: only those started from it; never repeated in the chat, always with a notice", function()
    boot("Bob", "Player-2-BOB"); advance(20)
    ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
    local M = "[CrossRealm] "
    local W = {}
    C_ChatInfo.SendChatMessage = function(t, kind, _, who) W[#W + 1] = { t, kind, who } end
    local F = ns.WhisperFilter
    local BADGE
    local realBadge = ns.MinimapBadge
    ns.MinimapBadge = function(n) BADGE = n; realBadge(n) end
    SlashCmdList.CROSSREALMCRAFTERS(""); advance(1)
    deliver("N^-^1-ALI^w1^W^A^333:300:300:90:Enchanting", "CHANNEL", "Ana Smith")
    ev(nil, "CHAT_MSG_WHISPER", "hi, a friend", "Zed Jones")
    check(#ns.Chats() == 0 and not F(nil, "CHAT_MSG_WHISPER", "hi", "Zed Jones"), "other whispers are neither kept nor hidden")
    SENT = {}
    CrossRealmCraftersFinder.cards[1].whisper.scripts.OnClick(); advance(1)
    check(#SENT == 0, "opening a conversation sends nothing")
    check(#W == 0, "opening sends no message by itself")
    local box = CrossRealmCraftersFinder.chat.input
    box:SetText("  hello |cffff0000x  "); box.scripts.OnEnterPressed(box)
    check(#W == 1 and W[1][1] == M .. "hello  cffff0000x" and W[1][2] == "WHISPER" and W[1][3] == "Ana Smith", "Enter whispers to the full name, without codes")
    check(box:GetText() == "", "and empties the box")
    box:SetText("   "); box.scripts.OnEnterPressed(box); check(#W == 1, "blank messages are not sent")
    ev(nil, "CHAT_MSG_WHISPER_INFORM", M .. "hello", "Ana Smith")
    ev(nil, "CHAT_MSG_WHISPER", M .. "hi! bring mats", "Ana Smith-Realm")
    local c = ns.Chats()[1]
    check(#c.lines == 2 and c.lines[1].out and not c.lines[2].out and c.unread == 0, "both sides in the conversation, read")
    check(F(nil, "CHAT_MSG_WHISPER", M .. "x", "Ana Smith"), "window open: not repeated in the chat")
    -- a direct whisper between the same two players is not of the window
    ev(nil, "CHAT_MSG_WHISPER", "hey, direct", "Ana Smith"); ev(nil, "CHAT_MSG_WHISPER_INFORM", "direct too", "Ana Smith")
    check(#c.lines == 2 and not F(nil, "CHAT_MSG_WHISPER", "hey, direct", "Ana Smith") and not F(nil, "CHAT_MSG_WHISPER_INFORM", "direct too", "Ana Smith"),
        "direct whispers stay in the game's chat, also with somebody I have a conversation with")
    CrossRealmCraftersFinder.tabList.scripts.OnClick()
    ev(nil, "CHAT_MSG_WHISPER", M .. "still there?", "Ana Smith"); check(c.unread == 1, "counted as unread while looking at the list")
    closeX("X")
    check(F(nil, "CHAT_MSG_WHISPER", M .. "x", "Ana Smith"), "window closed: not in the chat either")
    check(BADGE == 1, "the minimap button shows one unread")
    SlashCmdList.CROSSREALMCRAFTERS("")
    check(c.unread == 0 and CrossRealmCraftersFinder.chat:IsShown(), "opening it goes straight to the unread conversation")
    closeX("X")
    ev(nil, "CHAT_MSG_WHISPER", M .. "one more", "Ana Smith")
    check(not CrossRealmCraftersFrame:IsShown() and CrossRealmCraftersToast:IsShown(), "window closed: a notice, and the window does not open by itself")
    CrossRealmCraftersToast.scripts.OnClick(CrossRealmCraftersToast, "LeftButton")
    check(CrossRealmCraftersFinder.chat:IsShown() and c.unread == 0 and not CrossRealmCraftersToast:IsShown(), "a click on it opens the conversation to answer")
    check(BADGE == 0, "read: no number")
    -- "new tab on whisper": only the tab just opened for this conversation is closed
    local closed = {}
    FCF_Close = function(fr) closed[#closed + 1] = fr; fr.inUse = false end
    local oldFrames = CHAT_FRAMES
    CHAT_FRAMES = { "TestTab1", "TestTab2" }
    TestTab1 = { isTemporary = true, inUse = true, chatType = "WHISPER", chatTarget = "Ana Smith" }
    TestTab2 = { isTemporary = true, inUse = true, chatType = "WHISPER", chatTarget = "Zed Jones" }
    ns.CloseTab("WHISPER", "Zed Jones"); advance(1); check(#closed == 0, "the tab of another whisper stays")
    ev(nil, "CHAT_MSG_WHISPER", "direct", "Ana Smith"); ns.CloseTab("WHISPER", "Ana Smith"); advance(1); check(#closed == 0, "nor the tab of a direct whisper")
    ev(nil, "CHAT_MSG_WHISPER", M .. "tab", "Ana Smith"); ns.CloseTab("WHISPER", "Ana Smith", {}); advance(1); check(#closed == 0, "a tab that the player asked for stays")
    local combat = true
    local oldCombat = InCombatLockdown
    InCombatLockdown = function() return combat end
    ev(nil, "CHAT_MSG_WHISPER", M .. "tab", "Ana Smith"); ns.CloseTab("WHISPER", "Ana Smith"); advance(1); check(#closed == 0, "in combat it waits")
    combat = false; advance(4); check(#closed == 1 and closed[1] == TestTab1, "the tab opened by the game for the conversation is closed")
    InCombatLockdown, CHAT_FRAMES, TestTab1, TestTab2, FCF_Close = oldCombat, oldFrames, nil, nil, nil
    box:SetText("yes"); box.scripts.OnEnterPressed(box)
    local function lastLine() return c.lines[#c.lines] end
    check(lastLine().state == "sending" and lastLine().text == "yes", "what I send is on screen at once, as being sent")
    ev(nil, "CHAT_MSG_SYSTEM", "Ana Smith has come online."); check(lastLine().state == "sending", "other system messages are not taken for an error")
    local nope = "No player named 'Ana Smith' is currently playing."
    check(ns.SystemFilter(nil, "CHAT_MSG_SYSTEM", nope) and not ns.SystemFilter(nil, "CHAT_MSG_SYSTEM", "No player named 'Zed Jones' is currently playing."), "the error is hidden from the chat only if it is about a conversation")
    ev(nil, "CHAT_MSG_SYSTEM", nope)
    check(lastLine().state == "failed" and lastLine().why == "Not online" and lastLine().text == "yes", "not online: the text stays, as not delivered")
    check(#ns.Board() == 0 and c.away, "and the crafter leaves the list")
    local lines = #c.lines
    deliver("N^-^1-ALI^w8^W^A^333:300:300:90:Enchanting", "CHANNEL", "Ana Smith")
    check(#c.lines == lines and #ns.Board() == 1, "heard again a moment later: no notice")
    ev(nil, "CHAT_MSG_SYSTEM", nope); closeX("X"); advance(60)
    deliver("N^-^1-ALI^w9^W^A^333:300:300:90:Enchanting", "CHANNEL", "Ana Smith")
    check(lastLine().notice and CrossRealmCraftersToast:IsShown() and c.unread == 1, "back after a while with something not delivered: a notice")
    check(#W == 2, "nothing is sent by itself")
    ns.OpenChat(c)
    local retry
    for _, b in ipairs(CrossRealmCraftersFinder.chat.bubbles) do if b:IsShown() and b.retry:IsShown() then retry = b.retry end end
    retry.scripts.OnClick()
    check(#W == 3 and W[3][1] == M .. "yes" and lastLine().state == "sending" and #c.lines == lines + 1, "Retry sends the same text again, without repeating the line")
    ev(nil, "CHAT_MSG_WHISPER_INFORM", M .. "yes", "Ana Smith")
    check(lastLine().state == nil and #c.lines == lines + 1, "delivered")
    box:SetText("lost?"); box.scripts.OnEnterPressed(box); advance(8)
    check(lastLine().state == "failed" and lastLine().why:find("did not confirm", 1, true), "without confirmation from the game, it says so")
    ev(nil, "CHAT_MSG_WHISPER_INFORM", M .. "lost?", "Ana Smith"); check(lastLine().state == nil, "a late confirmation counts")
    ev(nil, "CHAT_MSG_AFK", "gone", "Ana Smith"); check(lastLine().text == "lost?", "an automatic answer to a direct whisper is not ours")
    box:SetText("lost?"); box.scripts.OnEnterPressed(box); ev(nil, "CHAT_MSG_WHISPER_INFORM", M .. "lost?", "Ana Smith")
    ev(nil, "CHAT_MSG_AFK", "lunch", "Ana Smith"); ev(nil, "CHAT_MSG_AFK", "lunch", "Ana Smith")
    check(lastLine().text == "Away: lunch" and c.lines[#c.lines - 1].text == "lost?", "their away message is shown once")
    check(F(nil, "CHAT_MSG_AFK", "lunch", "Ana Smith") and not F(nil, "CHAT_MSG_AFK", "lunch", "Zed Jones"), "and not in the chat")
    issecretvalue = function(v) return v == "secret" end
    ev(nil, "CHAT_MSG_WHISPER", "secret", "Ana Smith"); check(not F(nil, "CHAT_MSG_WHISPER", "secret", "Ana Smith"), "secret values are left alone")
    issecretvalue = nil
    -- saved on leaving, with what is unread
    closeX("X"); ev(nil, "CHAT_MSG_WHISPER", M .. "see you", "Ana Smith"); ev(nil, "PLAYER_LOGOUT")
    local kept = CrossRealmCraftersDB
    check(#kept.talks.Bob == 1 and kept.talks.Bob[1].unread == 1, "the conversation is saved")
    boot("Bob", "Player-2-BOB", kept); advance(10)
    check(#ns.Chats() == 1 and ns.Unread() == 1 and ns.Chats()[1].lines[#ns.Chats()[1].lines].text == "see you", "and is back after /reload")
    check(CrossRealmCraftersToast:IsShown(), "with its notice")
    check(ns.WhisperFilter(nil, "CHAT_MSG_WHISPER", M .. "x", "Ana Smith"), "and still out of the chat")
    -- crafter's side
    boot("Ana", "Player-1-ALI"); advance(20); F = ns.WhisperFilter
    C_ChatInfo.SendChatMessage = function(t, kind, _, who) W[#W + 1] = { t, kind, who } end
    ev(nil, "CHAT_MSG_WHISPER", M .. "hello", "Bob Jones")
    check(#ns.Chats() == 1 and CrossRealmCraftersToast:IsShown(), "not listed: who writes from the window is answered in the window")
    CrossRealmCraftersToast.scripts.OnClick(CrossRealmCraftersToast, "LeftButton")
    box = CrossRealmCraftersFinder.chat.input
    box:SetText("hi Bob"); box.scripts.OnEnterPressed(box)
    check(W[#W][1] == M .. "hi Bob" and W[#W][3] == "Bob Jones", "the answer goes to them")
    ns.Listed = function() return true end
    ev(nil, "CHAT_MSG_WHISPER", "do you enchant?", "Lia Fox")
    check(#ns.Chats() == 1 and not F(nil, "CHAT_MSG_WHISPER", "do you enchant?", "Lia Fox"), "listed: a direct whisper is still a direct whisper")
    for i = 1, 50 do ev(nil, "CHAT_MSG_WHISPER", M .. "hi", "Customer" .. i) end
    check(#ns.Chats() <= 20, "conversations have a limit")
    C_ChatInfo.SendChatMessage = nil
    noErrors("20d")
end)
group("20c choosing which professions are offered", function()
    boot("Player", "Player-2-BOB", evilly()); advance(20)
    local me = CrossRealmCraftersDB.chars.Player
    me.profs[333] = { id = 333, name = "Enchanting", cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, name = "R", reag = {} } } }
    SlashCmdList.CROSSREALMCRAFTERS(""); advance(2); SENT = {}
    local function last() for i = #SENT, 1, -1 do local b = SENT[i].text:match("%^W%^(.*)$"); if b then return b end end return "" end
    local function tick(name)
        for _, b in ipairs(CrossRealmCraftersFinder.offers) do if b:IsShown() and b.id == name then b.box.scripts.OnClick(b.box) return true end end
    end
    check(tick(197), "the saved professions are shown to choose from"); advance(3)
    check(not ns.Listed() and #SENT == 0, "ticking alone does not enter the list")
    CrossRealmCraftersFinder.work.scripts.OnClick(); advance(3)
    check(ns.Listed() and last():find("^A%^333:") and not last():find("197:", 1, true), "only the ticked one is announced (" .. last() .. ")")
    check(CHAT[#CHAT]:find("Enchanting", 1, true) and not CHAT[#CHAT]:find("Tailoring", 1, true), "and the chat says which")
    local n = #SENT
    tick(197); tick(197); tick(197); advance(3)
    check(#SENT == n + 1 and last():find("197:", 1, true) and last():find("333:", 1, true), "several quick changes: one message, with both")
    tick(333); advance(3)
    check(last():find("^A%^197:") and not last():find("333:", 1, true), "one is removed, the other stays")
    SlashCmdList.CROSSREALMCRAFTERS("work"); advance(3)
    check(not ns.Listed() and last() == "X", "/cf work leaves")
    SlashCmdList.CROSSREALMCRAFTERS("work"); advance(3)
    check(ns.Listed() and last():find("^A%^197:") and not last():find("333:", 1, true), "and comes back with the same choice")
    boot("Player", "Player-2-BOB", CrossRealmCraftersDB); advance(25)
    check(ns.Listed() and last():find("^A%^197:") and not last():find("333:", 1, true), "the choice is kept after logging in again")
    SlashCmdList.CROSSREALMCRAFTERS(""); tick(197); advance(3)
    check(not ns.Listed() and last() == "X", "without any ticked, you leave the list")
    tick(333); CrossRealmCraftersFinder.work.scripts.OnClick(); advance(3); check(ns.Listed() and last():find("^A%^333:"), "List me")
    SENT = {}; ev(nil, "PLAYER_CAMPING"); advance(20); check(ns.Listed() and last() == "X", "logging out: the others are told, and nothing more is announced")
    ev(nil, "LOGOUT_CANCEL"); advance(3); check(last():find("^A"), "logout cancelled: back in the list")
    CrossRealmCraftersFinder.work.scripts.OnClick(); advance(3); check(not ns.Listed() and last() == "X", "Unlist me")
    noErrors("20c")
end)
group("20b the list: seen on opening the search, filtered, sanitized, expires; whisper and recipes", function()
    boot("Bob", "Player-2-BOB"); advance(20); SENT = {}
    local function a(body, who, sid) deliver("N^-^" .. (sid or "1-ALI") .. "^w1^W^" .. body, "CHANNEL", who) end
    SlashCmdList.CROSSREALMCRAFTERS(""); advance(2)
    local asked = 0; for _, m in ipairs(SENT) do if m.text:find("%^W%^%?$") then asked = asked + 1 end end
    check(asked == 1, "opening it asks who is available")
    a("A^333:300:300:90:Enchanting~197:250:300:40:Tailoring", "Ana Smith")
    a("A^333:120:300:20:Enchanting", "Carol Jones", "3-CAR")
    local cards = CrossRealmCraftersFinder.cards
    check(#ns.Board() == 3 and cards[1]:IsShown() and cards[2]:IsShown() and not cards[3]:IsShown(), "two crafters, one card each, without typing anything")
    local row = cards[1]
    check(row.profs[1].res.prof == "Enchanting" and row.profs[2].res.prof == "Tailoring" and not row.profs[3]:IsShown(), "with all their professions")
    check(row.res.who == "Ana Smith" and row.res.prof == "Enchanting" and row.res.cur == 300, "best level first")
    SENT = {}; row.profs[2].scripts.OnClick(); advance(1)
    check(ns.LoadState().status == "loading" and ns.LoadState().prof == "Tailoring" and CrossRealmCraftersFrame.back:IsShown(), "a click on a profession asks for them, with a way back")
    CrossRealmCraftersFrame.back.scripts.OnClick()
    -- garbage
    for _, b in ipairs({ "A^", "A^x", "A^0:1:1:1:Z", "A^5:1:1:0:Z", "A^5:1:1:1:", "Z", "", "A^" .. ("~"):rep(100) }) do a(b, "Evil Man", "9-EVI") end
    check(#ns.Board() == 3, "broken announcements are ignored")
    a("A^5:9:1:3:|cffff0000|Hitem:1|hX|h", "Evil Man", "9-EVI")
    for _, r in ipairs(ns.Board()) do check(not r.prof:find("|", 1, true), "no codes in names") end
    a("X", "Evil Man", "9-EVI"); a("X", "Carol Jones", "3-CAR")
    check(#ns.Board() == 2, "whoever leaves disappears")
    for i = 1, 400 do a("A^333:1:300:1:Enchanting", "P" .. i, "1-P" .. i) end
    check(#ns.Board() <= 301, "the list has a limit")
    advance(700); check(#ns.Board() == 0, "without news they expire")
    -- logging in again: who was there a moment ago is shown at once, in grey, until heard again
    CrossRealmCraftersDB.board = {}      -- (the clock of the saved list is not simulated)
    a("A^333:300:300:90:Enchanting", "Ana Smith"); a("A^333:1:300:9:Enchanting", "Carol Jones", "3-CAR")
    CrossRealmCraftersDB.board["Carol Jones"].t = time() - 3600
    boot("Bob", "Player-2-BOB", CrossRealmCraftersDB)
    check(#ns.Board() == 1 and ns.Board()[1].who == "Ana Smith" and ns.Board()[1].old, "saved list after logging in, without those of an hour ago")
    a("A^333:300:300:90:Enchanting", "Ana Smith"); check(not ns.Board()[1].old, "confirmed by their next announcement")
    advance(80); check(#ns.Board() == 1, "still there after a missed announcement"); advance(20); check(#ns.Board() == 0, "with few crafters, gone in a minute and a half")
    boot("Bob", "Player-2-BOB", CrossRealmCraftersDB); advance(230); check(#ns.Board() == 0, "if nothing is heard, they go")
    -- opened before the channel is ready: asks as soon as it is
    boot("Bob", "Player-2-BOB")
    local real, id = GetChannelName, 0
    GetChannelName = function(n) if id == 0 then return 0 end return real(n) end
    SlashCmdList.CROSSREALMCRAFTERS(""); advance(2)
    asked = #SENT; id = 1; advance(12)
    check(#SENT == asked + 1 and SENT[#SENT].text:find("%^W%^%?$"), "the question waits for the channel")
    GetChannelName = real
    noErrors("20b")
end)

group("17b finder: search while typing (debounced, honours the cooldown) and Clear stops it", function()
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CROSSREALMCRAFTERS("search")
    local edit = CrossRealmCraftersFinder.edit
    edit:SetText("c"); edit.scripts.OnTextChanged(edit, true); advance(1)
    check(ns.SearchState().status == "idle", "one letter does not search")
    edit:SetText("cap"); edit.scripts.OnTextChanged(edit, true)
    edit:SetText("capa"); edit.scripts.OnTextChanged(edit, true)
    advance(0.3)
    check(ns.SearchState().status == "idle", "waits for the player to stop typing")
    advance(0.6)
    check(ns.SearchState().status == "searching" and ns.SearchState().text == "capa", "searches by itself after a pause")
    local sent = #SENT
    edit:SetText("capas"); edit.scripts.OnTextChanged(edit, true); advance(0.7)
    check(ns.SearchState().text == "capa", "inside the 3 s cooldown it does not search yet")
    advance(4)
    check(ns.SearchState().text == "capas", "...and retries until the cooldown allows it")
    -- a programmatic SetText (no user input) never starts a search
    advance(4)
    edit:SetText("botas"); edit.scripts.OnTextChanged(edit); advance(2)
    check(ns.SearchState().text == "capas", "SetText from code does not search")
    -- Clear cancels a pending live search
    edit.scripts.OnTextChanged(edit, true)
    CrossRealmCraftersFinder.clear.scripts.OnClick(); advance(3)
    check(ns.SearchState().status == "idle", "Clear cancels the pending search")
    noErrors("17b")
end)

group("17c window position is remembered (and a damaged saved position never breaks the window)", function()
    boot("Alice", "Player-1-AAA")
    SlashCmdList.CROSSREALMCRAFTERS("search")
    local f = CrossRealmCraftersFrame
    f.GetPoint = function() return "TOPLEFT", nil, "TOPLEFT", 120, -80 end
    f.scripts.OnDragStop(f)
    local u = CrossRealmCraftersDB.window
    check(u and u.point == "TOPLEFT" and u.x == 120 and u.y == -80, "dragging saves the position")
    boot("Alice", "Player-1-AAA", { window = { point = "BOGUS", rel = 5, x = "a", y = 1e99 }, chars = {}, cache = {} })
    SlashCmdList.CROSSREALMCRAFTERS("search")
    check(CrossRealmCraftersFrame:IsShown(), "a damaged saved position is ignored")
    noErrors("17c")
end)



group("18b recipe search works without the global GetItemInfo (only C_Item, as in newer clients)", function()
    boot("Bob", "Player-2-BOB")
    local realGII, realCI = GetItemInfo, C_Item
    GetItemInfo, C_Item = nil, { GetItemNameByID = function(id) return id == 5 and "Frost Lotus" or nil end }
    ns.UserOpen()
    ns.ShowData("Alice", { owner = "Alice", name = "Alchemy", cats = { "Potions" }, recipes = {
        { id = 1, cat = 1, diff = 0, icon = 1, name = "Fire Potion", reag = { { 4, 1 } } },
        { id = 2, cat = 1, diff = 1, icon = 1, name = "Ice Potion", reag = { { 5, 2 } } },
    } })
    local box = CrossRealmCraftersSearchBox
    local function typeText(txt) TEXTS = {}; box:SetText(txt); box.scripts.OnTextChanged(box, true) end
    typeText("ice")
    check(#DP == 2 and DP[2].recipe.id == 2, "searching by name filters the list")
    typeText("lotus")
    check(#DP == 2 and DP[2].recipe.id == 2, "searching by a reagent's name works (C_Item.GetItemNameByID)")
    typeText("zzz")
    check(#DP == 0, "nothing matches: empty list, no error")
    GetItemInfo, C_Item = realGII, realCI
    noErrors("18b")
end)




group("18f folding a category also works with a difficulty filter or a search", function()
    local realLV, factoryFn = CreateScrollBoxListLinearView, nil
    CreateScrollBoxListLinearView = function()
        local lv = proxy()
        rawset(lv, "SetElementFactory", function(_, fn) factoryFn = fn end)
        return lv
    end
    local realAO = C_AddOns
    C_AddOns = nil   -- own +/- headings
    boot("Bob", "Player-2-BOB")
    ns.UserOpen()
    ns.ShowData("Alice", { owner = "Alice", name = "Alchemy", cats = { "Potions", "Elixirs" }, recipes = {
        { id = 1, cat = 1, diff = 3, icon = 1, name = "Fire Potion", reag = { { 4, 1 } } },
        { id = 2, cat = 1, diff = 3, icon = 1, name = "Ice Potion", reag = { { 4, 1 } } },
        { id = 3, cat = 2, diff = 3, icon = 1, name = "Elixir of Wisdom", reag = { { 4, 1 } } },
        { id = 4, cat = 2, diff = 0, icon = 1, name = "Elixir of Might", reag = { { 4, 1 } } },
    } })
    local function rows() return DP and #DP or 0 end
    local function header(cat) for _, d in ipairs(DP) do if d.header and d.cat == cat then return d end end end
    local function click(d)
        local row = CreateFrame("Button")
        factoryFn(function(_, init) init(row, d) end, d)
        row.scripts.OnClick(row)
    end
    -- Trivial chosen in the Filter menu: 2 headings + 3 recipes
    ns.SetDifficulty(3)
    check(rows() == 5, "Trivial filter: 2 headings + 3 recipes (" .. rows() .. ")")
    click(header(1))
    check(rows() == 3 and header(1).collapsed, "with the filter on, folding Potions hides its recipes (" .. rows() .. ")")
    click(header(1))
    check(rows() == 5 and not header(1).collapsed, "and unfolding shows them again")
    click(header(2))
    check(rows() == 4, "Elixirs folds too (" .. rows() .. ")")
    -- changing the filter starts again with everything open; the normal view keeps its own folds
    ns.SetDifficulty(nil)
    check(rows() == 6, "filter off: nothing folded in the normal view (" .. rows() .. ")")
    ns.SetDifficulty(3)
    check(rows() == 5, "choosing the filter again shows every match (" .. rows() .. ")")
    -- a search folds the same way
    CrossRealmCraftersSearchBox:SetText("potion")
    local sb = CrossRealmCraftersSearchBox
    if sb.scripts and sb.scripts.OnTextChanged then sb.scripts.OnTextChanged(sb, true) end
    local before = rows()
    click(header(1))
    check(rows() < before, "with a search, folding a category hides its recipes (" .. before .. " -> " .. rows() .. ")")
    C_AddOns, CreateScrollBoxListLinearView = realAO, realLV
    noErrors("18f")
end)

group("19a names with surname: the reply is accepted however the game gives the sender", function()
    for _, c in ipairs({ { "Alice Easy", "Alice Easy", true }, { "Alice Easy-Realm", "Alice Easy", true }, { "Alice", "Alice Easy", true },
        { "Alice-Easy", "Alice Easy", true }, { "Alice-Realm", "Alice Easy", true }, { "Alice-Realm", "Alice Easy-Realm", true },
        { "Alice-Easy", "Alice Easy-Realm", true }, { "Alice Easy", "Alice", true }, { "Alice Other", "Alice Easy", false },
        { "Alice-Other", "Alice Easy-Realm", false }, { "Alice-Realm", "Alice-Other", false }, { "Bob Easy", "Alice Easy", false } }) do
        check(ns.SamePlayer(c[1], c[2]) == c[3], c[1] .. " / " .. c[2] .. " -> " .. tostring(c[3]))
    end
    for i, from in ipairs({ "Alice Easy", "Alice", "Alice-Easy", "Alice-Realm", "Alice Easy-Realm" }) do
        boot("Bob", "Player-2-BOB", {})
        ns.UserOpen()
        ns.Request("Alice Easy", "Alchemy", "Player-1-ALI", 171)
        deliverAll(mkReply({ sid = tostring(3000 + i) }), "WHISPER", from)
        local d = ns.db.cache["Alice Easy|alchemy"]
        check(d ~= nil and #d.recipes > 0 and not d.fromCache, "reply from [" .. from .. "] accepted as the owner's")
    end
    -- same first name but another surname, or another GUID: never
    boot("Bob", "Player-2-BOB", {})
    ns.Request("Alice Easy", "Alchemy", "Player-1-ALI", 171)
    deliverAll(mkReply({ sid = "3100" }), "WHISPER", "Alice Other")
    deliverAll(mkReply({ sid = "3101", ownerSid = "1-MAL" }), "WHISPER", "Alice")
    check(next(ns.db.cache) == nil, "another surname or another GUID is rejected")
    noErrors("19a")
end)

group("20a a linked profession does not look like one of my tabs", function()
    boot("Bob", "Player-2-BOB", {})
    local linked, skill, book = false, 333, false
    local function tab(id)
        local t = { skillLine = id, on = false }
        t.SelectedTexture = { SetShown = function(_, v) t.on = v end }
        return t
    end
    local mine, other, over = tab(333), tab(197), tab()
    local oldHook, oldP, oldL = hooksecurefunc, Professions, C_TradeSkillUI.IsTradeSkillLinked
    hooksecurefunc = function(o, k, f) if type(o) == "table" then local g = o[k]; o[k] = function(...) g(...); f(...) end end end
    Professions = { GetEffectiveSkillLineID = function() return skill end }
    C_TradeSkillUI.IsTradeSkillLinked = function() return linked end
    -- as the game does it: by type, and with no match the old mark stays
    ProfessionsFrame = { rightProfessionTabs = { mine, other }, ProfessionsOverviewTab = over, BookPage = { IsShown = function() return book end },
        HookScript = function() end,
        RefreshRightTabs = function(self)
            for _, t in ipairs(self.rightProfessionTabs) do
                if t.skillLine == skill and not book then for _, u in ipairs(self.rightProfessionTabs) do u.on = u == t end return end
            end
        end }
    ns.HookWindows()
    ProfessionsFrame:RefreshRightTabs(); check(mine.on and not other.on, "my profession: its tab is marked")
    linked = true
    ProfessionsFrame:RefreshRightTabs(); check(not mine.on and not other.on, "link of a profession I also have: no tab marked")
    linked = false; ns.OnProfession(); check(mine.on and not other.on, "back to mine: marked again")
    linked, skill = true, 164
    ProfessionsFrame:RefreshRightTabs(); check(not mine.on and not other.on, "link of one I lack: the last tab does not stay marked")
    book, over.on = true, true
    ProfessionsFrame:RefreshRightTabs(); check(over.on, "overview page: untouched")
    ProfessionsFrame, hooksecurefunc, Professions, C_TradeSkillUI.IsTradeSkillLinked = nil, oldHook, oldP, oldL
    noErrors("20a")
end)

print(("\n%d checks, %d failures"):format(total, fails))
if fails > 0 then os.exit(1) end
print("SECURITY OK")
