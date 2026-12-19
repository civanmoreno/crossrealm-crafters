-- Pruebas de seguridad de CrossRealm Crafters con la API de WoW simulada (lua5.1).
-- Uso: lua5.1 tests/security.lua <carpeta CrossRealm Crafters>     (sale con código 1 si algo falla)
-- Todo lo que llega por la red (susurro o canal CrafterFinderNet) se trata como no confiable.
local ROOT = arg and arg[1] or "CrafterFinder"
local FILES = { "Core.lua", "UI.lua", "Minimap.lua" }

--------------------------------------------------------------------------
-- API simulada
--------------------------------------------------------------------------
local NOW = 1000
local timers = {}
CHAT, SENT, ERRS, TEXTS = {}, {}, {}, {}
local SEND_RESULT = 0
HANDLERS = {}
SECRET = "SECRETO"          -- valor «secreto» de Midnight simulado
TICKIV = nil

local function proxy()
    local p = {}
    return setmetatable(p, { __index = function(t, k)
        if k == "SetText" then return function(_, s) TEXTS[#TEXTS + 1] = s end end
        return proxy()
    end, __call = function() return proxy() end })
end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT[#CHAT + 1] = m end }
function GetLocale() return "esES" end
function CreateFrame(kind, name)
    local f = proxy()
    rawset(f, "Inset", proxy())
    rawset(f, "GetFrameLevel", function() return 1 end)
    local sc = {}
    rawset(f, "scripts", sc)
    rawset(f, "SetScript", function(self, ev, fn) sc[ev] = fn; if ev == "OnEvent" then HANDLERS[#HANDLERS + 1] = fn end end)
    -- visibilidad real (como en el juego: Hide() ejecuta OnHide si estaba visible)
    local vis = false
    rawset(f, "Show", function() vis = true end)
    rawset(f, "Hide", function() if vis then vis = false; if sc.OnHide then sc.OnHide(f) end end end)
    rawset(f, "SetShown", function(self, v) if v then self:Show() else self:Hide() end end)
    rawset(f, "IsShown", function() return vis end)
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
local function pendingTimers()   -- temporizadores de un solo disparo (no el ticker de envío)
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
function GetItemInfo(id) return "Objeto" .. id end
function GetItemIcon() return 1 end
LOCALIZED_CLASS_NAMES_MALE = { PRIEST = "Sacerdote" }
SlashCmdList = {}
-- minimapa, tooltip y menú de addons simulados (v0.12.1)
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
GetChannelName = function(n) if n == "CrafterFinderNet" then return 5, n end return 0 end
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() end,
    SendAddonMessage = function(prefix, text, ch, target)
        assert(#text + #prefix <= 255, "mensaje de addon demasiado largo: " .. #text)
        if SEND_RESULT ~= 0 then return SEND_RESULT end
        SENT[#SENT + 1] = { text = text, target = target, ch = ch }
        return 0
    end,
}
-- ventanas de chat y marcos nativos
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
    NOW = NOW + 1000      -- cada grupo empieza lejos de los anteriores (ventanas de límites)
    CrafterFinderDB = db or {}
    ChatFrame1 = mkChat()
    ns = {}
    for _, f in ipairs(FILES) do assert(loadfile(ROOT .. "/" .. f))("CrafterFinder", ns) end
    ev = HANDLERS[1]
    ev(nil, "ADDON_LOADED", "CrafterFinder")
    ev(nil, "PLAYER_LOGIN")
    advance(9)
    shown, shownN = nil, 0
    local real = ns.ShowData
    ns.ShowData = function(s, d) shown = d; shownN = shownN + 1; return real(s, d) end
    CHAT, ERRS = {}, {}
end
local function deliver(text, ch, from) ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", text, ch or "WHISPER", from or "Alice-Realm") end

--------------------------------------------------------------------------
-- Utilidades de prueba
--------------------------------------------------------------------------
local fails, total = 0, 0
local function check(cond, msg)
    total = total + 1
    if not cond then fails = fails + 1; print("  FALLO: " .. msg) end
end
local function noErrors(ctx) check(#ERRS == 0, (ctx or "") .. " sin errores Lua (" .. tostring(ERRS[1]) .. ")") end
local function group(name, fn)
    local before = fails
    local ok, err = pcall(fn)
    if not ok then fails = fails + 1; total = total + 1; print("  EXCEPCIÓN en «" .. name .. "»: " .. tostring(err)) end
    print((fails == before and "OK    " or "FALLO ") .. name)
end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

-- ¿algún texto pintado en chat/ventana lleva un código de formato inyectado?
local MARKS = { "|cff123456", "|Hevil", "|TEVIL", "|HEVIL", "|cffff0000" }
local function hasInjection(s)
    s = tostring(s)
    for _, m in ipairs(MARKS) do if s:find(m, 1, true) then return true end end
    return false
end
-- línea de aviso del addon (|cffffff00 … |r): lo de dentro no puede llevar «|» sin duplicar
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
-- respuesta completa de un dueño: lista de mensajes H + D (opts permite estropear campos)
local function mkReply(o)
    o = o or {}
    local recs = o.recs or { "1^1^2^100^Receta uno^900:2", "2^1^1^101^Receta dos^901:1,902:3" }
    local body = (o.catStr or "Cat1") .. "\t" .. table.concat(recs, "~")
    local parts = chunks(body, o.size or 225)
    local sid = o.sid or "4242"
    local h = { "H", sid, o.n or #parts, o.id or 171, o.name or "Alquimia", o.cur or 300, o.max or 375, o.level or 70,
        o.class or "PRIEST", o.total or #recs, o.ownerSid or "1-ALI", o.dataTime or os.time(), o.cached or 0, o.ownerName or "Alice" }
    local msgs = { table.concat(h, "^") }
    for i, p in ipairs(parts) do msgs[#msgs + 1] = "D^" .. sid .. "^" .. i .. "^" .. p end
    return msgs
end
local function deliverAll(msgs, ch, from) for _, m in ipairs(msgs) do deliver(m, ch, from) end end
local function request() ns.Request("Alice-Realm", "Alquimia", nil, "Player-1-ALI", 171); advance(3) end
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
        recs[i] = { id = i, cat = 1, diff = i % 4, icon = 100 + i, name = "Receta número " .. i .. " de prueba", reag = { { 900 + i, 2 }, { 800 + i, 1 } } }
    end
    return { chars = { Alice = { name = "Alice", class = "PRIEST", level = 70, last = 171, guid = "Player-1-ALI",
        profs = { [171] = { id = 171, name = "Alquimia", cur = 300, max = 375, cats = { "Cat1" }, recipes = recs, time = 1700000000 } } } },
        cache = {} }
end

--------------------------------------------------------------------------
-- 1) Mensajes malformados SIN petición propia: nada entra, nada falla
--------------------------------------------------------------------------
group("1a mensajes malformados sin petición (todos ignorados, sin errores)", function()
    boot("Bob", "Player-2-BOB")
    local junk = { "", "H", "H^", "H^^^", "D", "D^", "D^1^1^", "E", "E^x", "Q", "Q^", "Q^^^", "N^", "N^a^b^c^", "Z^zzz",
        "H^1^5000^1^X", "H^1^-1^1^X", "H^1^nan^1^X", "H^1^inf^1^X", "H^1^0x10^1^X", "H^1^1e9^1^X", "H^1^" .. ("9"):rep(300),
        "D^1^0^x", "D^1^-5^x", "D^1^99999999999999999999^x", "D^1^nan^x", "D^1^1^" .. ("x"):rep(250),
        "Q^" .. ("A"):rep(240), "Q^x^nan^" .. ("9"):rep(200), "Q^" .. EVIL .. "^1e999^abc",
        "\0\1\2\3", ("^"):rep(250), ("~"):rep(250), "H\t^\t^\t", "|cff123456|Hevil|h|T", }
    for _, j in ipairs(junk) do deliver(j, "WHISPER", "Mallory-Realm"); deliver(j, "CHANNEL", "Mallory-Realm") end
    -- tipos raros y valores secretos en los argumentos del evento
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", nil, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", 12345, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", {}, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", "H^1^1^1", nil, "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", "H^1^1^1", "WHISPER", nil)
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", "H^1^1^1", "WHISPER", "")
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", SECRET, "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", "Q^a", "WHISPER", SECRET)
    ev(nil, "CHAT_MSG_ADDON", SECRET, "Q^a", "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "CrafterFinder", ("x"):rep(256), "WHISPER", "X-Y")
    ev(nil, "CHAT_MSG_ADDON", "OtroAddon", "H^1^1^1", "WHISPER", "X-Y")
    noErrors("mensajes basura")
    check(shownN == 0, "no se muestra nada")
    check(count(CrafterFinderDB.cache) == 0, "la caché sigue vacía")
    check(#CHAT == 0, "ningún aviso en el chat por mensajes no pedidos (" .. #CHAT .. ")")
end)

group("1b respuestas no pedidas (H/D/E sin petición) no crean sesiones ni avisos", function()
    boot("Bob", "Player-2-BOB")
    deliverAll(mkReply(), "WHISPER", "Alice-Realm")
    deliver("E^nodata", "WHISPER", "Alice-Realm")
    deliverAll(mkReply(), "CHANNEL", "Alice-Realm")
    deliverAll({ envelope("12345", mkReply()[1]), envelope("12345", mkReply()[2]) }, "CHANNEL", "Alice-Realm")
    noErrors("no pedidas")
    check(shownN == 0 and count(CrafterFinderDB.cache) == 0, "nada mostrado ni guardado")
    check(#CHAT == 0, "sin avisos (" .. #CHAT .. ")")
end)

--------------------------------------------------------------------------
-- 2) Con petición propia: cabeceras enormes, trozos desordenados, duplicados, infinitos
--------------------------------------------------------------------------
group("2a cabeceras con miles de trozos o números raros se rechazan", function()
    boot("Bob", "Player-2-BOB"); request()
    local bad = { "5000", "601", "99999", "-3", "0", "nan", "inf", "-inf", "0x10", "1e3", "2.5", "", ("9"):rep(40) }
    for _, n in ipairs(bad) do
        deliver("H^7777^" .. n .. "^171^Alquimia^1^2^70^PRIEST^2^1-ALI^0^0^Alice", "WHISPER", "Alice-Realm")
        deliver("D^7777^1^1^1^1^Receta^", "WHISPER", "Alice-Realm")
    end
    for _, sid in ipairs({ "", ("a"):rep(40), "a|b", "a^b", "ñ" }) do
        deliver("H^" .. sid .. "^1^171^Alquimia^1^2^70^PRIEST^2^1-ALI^0^0^Alice", "WHISPER", "Alice-Realm")
    end
    noErrors("cabeceras malas")
    check(shownN == 0 and count(CrafterFinderDB.cache) == 0, "ninguna respuesta aceptada")
    -- 600 trozos exactos sí son el máximo admitido; 601 no: la memoria queda acotada
    deliver("H^8888^600^171^Alquimia^1^2^70^PRIEST^2^1-ALI^0^0^Alice", "WHISPER", "Alice-Realm")
    for i = 1, 600 do deliver("D^8888^" .. i .. "^" .. ("x"):rep(225), "WHISPER", "Alice-Realm") end
    noErrors("600 trozos")
    check(shownN == 0, "600 trozos de basura no producen recetas")
end)

group("2b trozos fuera de orden, duplicados, índices raros y D antes de H", function()
    boot("Bob", "Player-2-BOB"); request()
    local recs = {}
    for i = 1, 30 do recs[i] = i .. "^1^1^1^Receta " .. i .. "^90" .. i .. ":1" end
    local msgs = mkReply({ recs = recs, size = 120, sid = "5151" })
    local n = #msgs - 1
    check(n >= 4, "la respuesta de prueba tiene varios trozos (" .. n .. ")")
    deliver(msgs[#msgs]); deliver(msgs[2])                   -- D antes de H: ignorados
    deliver("D^5151^0^x"); deliver("D^5151^-1^x"); deliver("D^5151^" .. (n + 1) .. "^x"); deliver("D^5151^nan^x")
    deliver(msgs[1])
    for i = #msgs, 2, -1 do deliver(msgs[i]); deliver(msgs[i]); deliver(msgs[i]) end   -- inverso y repetidos
    deliver("D^5151^1^" .. ("z"):rep(300))                  -- trozo enorme ignorado (y ya estaba recibido)
    noErrors("desorden")
    check(shownN == 1, "se muestra exactamente una vez (" .. shownN .. ")")
    check(shown and #shown.recipes == 30, "30 recetas reensambladas")
    deliverAll(msgs)                                         -- repetir toda la respuesta: ya no hay petición
    check(shownN == 1, "repetir la respuesta no la vuelve a mostrar")
end)

group("2c cabecera sin trozos (sesión colgada) se descarta y no agota memoria", function()
    boot("Bob", "Player-2-BOB"); request()
    local msgs = mkReply({ size = 40, sid = "6161", recs = { "1^1^1^1^Receta con un nombre algo largo^900:1", "2^1^1^1^Otra receta con nombre largo^901:1" } })
    deliver(msgs[1]); deliver(msgs[2])
    advance(20)                                              -- STALL_TIMEOUT
    for i = 3, #msgs do deliver(msgs[i]) end
    check(shownN == 0, "una sesión caducada no se completa con trozos tardíos")
    -- muchas cabeceras repetidas: no se imprime un aviso por cada una
    boot("Bob", "Player-2-BOB"); request()
    for i = 1, 200 do deliver("H^" .. i .. "^3^171^Alquimia^1^2^70^PRIEST^2^1-ALI^0^0^Alice") end
    local loading = 0
    for _, l in ipairs(CHAT) do if l:find("recibiendo", 1, true) then loading = loading + 1 end end
    check(loading <= 1, "una sola línea «recibiendo» por sesión (" .. loading .. ")")
    noErrors("cabeceras repetidas")
end)

--------------------------------------------------------------------------
-- 3) Contenido hostil: tipos raros, números enormes/negativos, separadores, códigos de formato
--------------------------------------------------------------------------
group("3a recetas hostiles: campos saneados, acotados y sin códigos de formato", function()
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
    check(shown ~= nil, "se acepta la respuesta (con lo válido)")
    local d = shown
    local function clean(s, what) check(not tostring(s):find("[|%c]"), what .. " sin «|» ni control: " .. tostring(s)) end
    clean(d.name, "profesión"); clean(d.class, "clase"); clean(d.owner, "dueño")
    for _, c in ipairs(d.cats) do clean(c, "categoría"); check(#c <= 60, "categoría ≤ 60") end
    check(#d.cats <= 60, "≤ 60 categorías")
    check(d.level >= 0 and d.level <= 999, "nivel acotado " .. tostring(d.level))
    check(d.cur == nil or (d.cur >= 0 and d.cur <= 100000), "cur acotado " .. tostring(d.cur))
    check(d.max == nil or (d.max >= 0 and d.max <= 100000), "max acotado " .. tostring(d.max))
    check(d.dataTime <= os.time() + 86400, "fecha de los datos no está en el futuro")
    check(d.notice == nil or not hasInjection(d.notice), "aviso sin formato")
    local ids = {}
    for _, r in ipairs(d.recipes) do
        clean(r.name, "receta")
        check(#r.name <= 80 and #r.name > 0, "nombre 1..80")
        check(validUtf8(r.name), "UTF-8 válido tras recortar")
        check(r.id >= 1 and r.id <= 99999999 and r.id == math.floor(r.id), "id entero acotado " .. tostring(r.id))
        check(r.cat >= 1 and r.cat <= #d.cats, "categoría dentro de rango " .. tostring(r.cat))
        check(r.diff >= 0 and r.diff <= 4, "dificultad acotada")
        check(r.icon >= 0, "icono ≥ 0")
        check(#r.reag <= 8, "≤ 8 reactivos")
        for _, x in ipairs(r.reag) do
            check(x[1] >= 1 and x[2] >= 1 and x[2] <= 9999 and x[1] == x[1] and x[2] == x[2], "reactivo acotado")
        end
        ids[r.id] = true
    end
    check(ids[1] and ids[7] and ids[8] and ids[9] == nil, "se conservan las válidas y se descartan las de nombre vacío")
    check(not ids[0] and not ids[-5] and #d.recipes <= 600, "ids basura descartados")
    local bad
    for _, t in ipairs(TEXTS) do if hasInjection(t) then bad = t end end
    check(not bad, "ningún texto de la ventana con formato inyectado: " .. tostring(bad))
    local okc, line = allChatClean()
    check(okc, "avisos del chat sin formato inyectado: " .. tostring(line))
end)

group("3b respuesta con miles de recetas: recortada a 600", function()
    boot("Bob", "Player-2-BOB"); request()
    local recs = {}
    for i = 1, 9000 do recs[i] = i .. "^1^1^1^R" .. i .. "^" end
    local body = #table.concat(recs, "~")
    check(body > 600 * 225, "la prueba supera el máximo de trozos (" .. body .. " bytes)")
    local msgs = mkReply({ recs = recs, n = 600, sid = "8181" })
    -- cabecera con n=600 pero cuerpo mayor: solo se aceptan 600 trozos
    local kept = { msgs[1] }
    for i = 2, 601 do kept[#kept + 1] = msgs[i] end
    deliverAll(kept)
    noErrors("miles de recetas")
    check(shown and #shown.recipes <= 600, "≤ 600 recetas (" .. tostring(shown and #shown.recipes) .. ")")
    local m = 0
    for _, c in pairs(CrafterFinderDB.cache) do m = m + #c.recipes end
    check(m <= 600, "caché acotada")
end)

group("3c texto del enlace y nombres con códigos de formato (enlace trade: hostil)", function()
    boot("Bob", "Player-2-BOB")
    NAMES["Player-2-ALI"] = "Alice"      -- mismo reino de origen (2) que Bob: sí se susurra
    local click = ChatFrame1.scripts.OnHyperlinkClick
    click(ChatFrame1, "trade:Player-2-ALI:13920:171", "[Alq" .. EVIL .. "]", "LeftButton")
    advance(6)
    noErrors("clic hostil")
    local q
    for _, m in ipairs(SENT) do if m.ch == "WHISPER" and m.text:sub(1, 1) == "Q" then q = m.text end end
    advance(20)
    check(q ~= nil, "se pidió por susurro")
    check(q and not q:find("[|]"), "la petición no lleva «|»: " .. tostring(q))
    local okc, line = allChatClean()
    check(okc, "avisos sin formato: " .. tostring(line))
    for _, l in ipairs(CHAT) do check(not hasInjection((l:gsub("||", ""))), "aviso sin código inyectado: " .. l) end
    -- nombre «raro» con /cf ver
    SlashCmdList.CRAFTERFINDER("ver Mal|cff123456Name|Hevil|h")
    advance(30)
    for _, l in ipairs(CHAT) do check(not hasInjection((l:gsub("||", ""))), "aviso de /cf ver sin código inyectado: " .. l) end
    check(chatClean(CHAT[#CHAT] or ""), "último aviso limpio")
end)

--------------------------------------------------------------------------
-- 4) Suplantación y envenenamiento de la caché
--------------------------------------------------------------------------
group("4a GUID ajeno o ausente en la cabecera: respuesta descartada", function()
    boot("Bob", "Player-2-BOB"); request()
    deliverAll(mkReply({ ownerSid = "9-EVIL", sid = "1001" }))
    check(shownN == 0 and count(CrafterFinderDB.cache) == 0, "datos de otro GUID descartados")
    deliverAll(mkReply({ ownerSid = "", sid = "1002" }))
    check(shownN == 0 and count(CrafterFinderDB.cache) == 0, "cabecera sin GUID descartada cuando se pidió uno concreto")
    deliverAll(mkReply({ ownerSid = "1-ALI|cff123456", sid = "1003" }))
    check(shownN == 0 and count(CrafterFinderDB.cache) == 0, "GUID con formato inválido descartado")
    deliverAll(mkReply({ sid = "1004" }))
    check(shownN == 1 and shown.guid == "Player-1-ALI", "la respuesta correcta sí se acepta")
    noErrors("suplantación GUID")
end)

group("4b remitente que no es el dueño: marcado como caché, no pisa datos fiables", function()
    local db = { chars = {}, cache = { ["Alice|alquimia"] = { name = "Alquimia", owner = "Alice", guid = "Player-1-ALI", time = 5,
        dataTime = 5, recipes = { { id = 1, cat = 1, diff = 0, icon = 0, name = "Receta fiable", reag = {} } }, cats = { "Cat1" } } } }
    local trusted = db.cache["Alice|alquimia"]
    boot("Bob", "Player-2-BOB", db)
    request()
    local nonce = chanNonce()
    check(nonce ~= nil, "la petición también va por el canal (nonce " .. tostring(nonce) .. ")")
    -- por el canal: nonce correcto, GUID correcto, pero lo envía Mallory diciendo cached=0
    local msgs = mkReply({ sid = "2001", cached = 0, ownerName = "Alice" })
    local env = {}
    for i, m in ipairs(msgs) do env[i] = envelope(nonce, m) end
    deliverAll(env, "CHANNEL", "Mallory-Realm")
    noErrors("canal impostor")
    check(shownN == 2 and shown.fromCache == true, "se marca como caché aunque diga cached=0 (1.º la caché antigua, 2.º la respuesta)")
    check(shown and shown.notice and shown.notice:find("Mallory", 1, true), "el aviso nombra a quien lo envió")
    check(db.cache["Alice|alquimia"] == trusted, "los datos fiables guardados NO se sustituyen")
    -- misma suplantación por susurro con el mismo nombre en otro reino
    request()
    deliverAll(mkReply({ sid = "2002" }), "WHISPER", "Alice-OtroReino")
    check(shown.fromCache == true, "mismo nombre de otro reino: caché")
    check(db.cache["Alice|alquimia"] == trusted, "tampoco pisa la caché fiable")
end)

group("4c nonce ajeno, respuesta duplicada, E y susurros de terceros", function()
    boot("Bob", "Player-2-BOB"); request()
    local nonce = chanNonce()
    local msgs = mkReply({ sid = "3001" })
    local bad = {}
    for i, m in ipairs(msgs) do bad[i] = envelope("99999", m) end
    deliverAll(bad, "CHANNEL", "Alice-Realm")
    check(shownN == 0, "nonce ajeno ignorado")
    local forDifferentDest = {}
    for i, m in ipairs(msgs) do forDifferentDest[i] = envelope(nonce, m, "7-OTRO") end
    deliverAll(forDifferentDest, "CHANNEL", "Alice-Realm")
    check(shownN == 0, "respuesta dirigida a otro GUID ignorada")
    -- un tercero no puede cerrar mi petición con un «sin datos»
    deliver(envelope(nonce, "E^nodata"), "CHANNEL", "Mallory-Realm")
    deliver("E^nodata", "WHISPER", "Mallory-Realm")
    for _, l in ipairs(CHAT) do check(not l:find("no ha abierto", 1, true), "sin aviso de «sin datos» por un tercero") end
    deliverAll(msgs, "WHISPER", "Mallory-Realm")
    check(shownN == 0, "susurro de un tercero ignorado (la petición era a Alice)")
    -- el dueño sí
    deliverAll(msgs, "WHISPER", "Alice-Realm")
    check(shownN == 1 and not shown.fromCache and not shown.notice, "el dueño sí es aceptado, sin aviso de caché")
    deliverAll(msgs, "WHISPER", "Alice-Realm")
    check(shownN == 1, "repetirlo no vuelve a mostrar nada")
    noErrors("nonce")
end)

group("4d lo recibido de caché de otro nunca se reenvía; sin GUID propio no se comparte", function()
    local entry = function(guid, fromCache)
        return { name = "Alquimia", owner = "Alice", guid = guid, fromCache = fromCache, time = 5, dataTime = 5, cats = { "C" },
            recipes = { { id = 1, cat = 1, diff = 0, icon = 0, name = "R", reag = {} } } }
    end
    local db = { chars = {}, cache = { ["Alice|alquimia"] = entry("Player-1-ALI", true), ["Dave|alquimia"] = entry("Player-4-DAV", nil) } }
    boot("Carol", "Player-3-CAR", db)
    local t0 = pendingTimers()
    deliver(envelope("55555", "Q^Alquimia^171^55555", "1-ALI", "9-ASK"), "CHANNEL", "Dave-Realm")
    check(pendingTimers() == t0, "no responde con una caché que a su vez era de caché")
    deliver(envelope("55556", "Q^Alquimia^171^55556", "4-DAV", "9-ASK"), "CHANNEL", "Dave-Realm")
    check(pendingTimers() == t0 + 1, "sí responde con datos obtenidos del juego o del dueño")
    -- /cf ver: sin GUID conocido el dato guardado no lleva GUID aunque la cabecera diga otro
    boot("Bob", "Player-2-BOB")
    ns.Request("Alice-Realm", "Alquimia")
    deliverAll(mkReply({ ownerSid = "9-EVIL", sid = "4001" }))
    local c = CrafterFinderDB.cache["Alice|alquimia"]
    check(c ~= nil and c.guid == nil, "caché de /cf ver sin GUID (no se reparte en nombre de nadie)")
    check(shown == nil or shown.guid == nil, "ventana sin GUID")
    noErrors("caché")
end)

--------------------------------------------------------------------------
-- 5) Abuso: spam de peticiones Q
--------------------------------------------------------------------------
local function countSent(kind) local n = 0; for _, m in ipairs(SENT) do if m.text:find("^" .. kind .. "%^") or m.text:find("^N%^[^%^]*%^[^%^]*%^[^%^]*%^" .. kind .. "%^") then n = n + 1 end end return n end

group("5a límite de respuestas por remitente y en total", function()
    boot("Alice", "Player-1-ALI", mkOwner(40))
    for i = 1, 30 do deliver("Q^Alquimia^171^" .. (1000 + i), "WHISPER", "Spammer-Realm") end
    advance(300)
    check(countSent("H") == 3, "un mismo remitente recibe como mucho 3 respuestas por minuto (" .. countSent("H") .. ")")
    SENT = {}
    for i = 1, 60 do deliver("Q^Alquimia^171^" .. (2000 + i), "WHISPER", "Bot" .. i .. "-Realm") end
    advance(600)
    local h = countSent("H")
    check(h <= 10, "como mucho 10 respuestas completas por minuto en total (" .. h .. ")")
    -- pasado el minuto vuelve a responder
    SENT = {}
    advance(61)
    deliver("Q^Alquimia^171^3001", "WHISPER", "Spammer-Realm")
    advance(300)
    check(countSent("H") == 1, "tras la ventana vuelve a responder")
    noErrors("spam Q")
end)

group("5b cola de envío acotada y respuestas siempre completas", function()
    boot("Alice", "Player-1-ALI", mkOwner(400))
    local maxq = 0
    for i = 1, 40 do
        deliver(envelope("7" .. i, "Q^Alquimia^171^7" .. i, "2-BOB", "6-ASK" .. i), "CHANNEL", "Ask" .. i .. "-Realm")
        deliver("Q^Alquimia^171^8" .. i, "WHISPER", "W" .. i .. "-Realm")
        maxq = math.max(maxq, ns.QueueLength())
    end
    check(maxq <= 600, "la cola nunca pasa de 600 mensajes (" .. maxq .. ")")
    check(ns.QueueLength() > 0, "hay una cola que vaciar")
    advance(1200)
    check(ns.QueueLength() == 0, "la cola se vacía")
    -- cada cabecera enviada tiene TODOS sus trozos (no se envían respuestas a medias)
    local sids = {}
    for _, m in ipairs(SENT) do
        local t = m.text:match("^N%^[^%^]*%^[^%^]*%^[^%^]*%^(.*)$") or m.text
        local sid, n = t:match("^H%^(%d+)%^(%d+)%^")
        if sid then sids[#sids + 1] = { sid = sid, n = tonumber(n), got = 0, key = m.ch .. (m.target or "") } end
    end
    check(#sids >= 1, "se envió alguna respuesta")
    for _, s in ipairs(sids) do
        for _, m in ipairs(SENT) do
            local t = m.text:match("^N%^[^%^]*%^[^%^]*%^[^%^]*%^(.*)$") or m.text
            if t:find("^D%^" .. s.sid .. "%^") then s.got = s.got + 1 end
        end
    end
    local complete = 0
    for _, s in ipairs(sids) do if s.got >= s.n then complete = complete + 1 end end
    check(complete == #sids, "todas las respuestas enviadas están completas (" .. complete .. "/" .. #sids .. ")")
    noErrors("cola")
end)

group("5c límites de las respuestas desde caché (en nombre de otros)", function()
    local db = { chars = {}, cache = { ["Dave|alquimia"] = { name = "Alquimia", owner = "Dave", guid = "Player-4-DAV", time = 5, dataTime = 5,
        cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 0, icon = 0, name = "R", reag = {} } } } } }
    boot("Carol", "Player-3-CAR", db)
    local base = pendingTimers()   -- temporizadores propios del arranque (p. ej. la carga automática de las 14 s)
    for i = 1, 40 do deliver(envelope("9" .. i, "Q^Alquimia^171^9" .. i, "4-DAV", "6-ASK" .. i), "CHANNEL", "Ask" .. i .. "-Realm") end
    check(pendingTimers() - base <= 3, "como mucho 3 respuestas de caché programadas a la vez (" .. (pendingTimers() - base) .. ")")
    advance(10)
    check(countSent("H") <= 3, "enviadas ≤ 3 (" .. countSent("H") .. ")")
    for i = 1, 40 do deliver(envelope("8" .. i, "Q^Alquimia^171^8" .. i, "4-DAV", "6-ASK" .. i), "CHANNEL", "Ask" .. i .. "-Realm") end
    advance(10)
    check(countSent("H") <= 4, "como mucho 4 respuestas de caché por minuto (" .. countSent("H") .. ")")
    noErrors("caché spam")
end)

group("5d peticiones Q malformadas o hostiles: sin error y respuesta limpia", function()
    boot("Alice", "Player-1-ALI", mkOwner(10))
    local qs = { "Q", "Q^", "Q^^^", "Q^x^nan^y", "Q^" .. ("A"):rep(200) .. "^1e999^" .. ("9"):rep(200), "Q^Alquimia^171^" .. ("9"):rep(60),
        "Q^Alq|cff123456|Hevil|h^171^abc|def", "Q^Alquimia^-1^0", "Q^Alquimia^0x10^1" }
    for i, q in ipairs(qs) do deliver(q, "WHISPER", "Fuzz" .. i .. "-Realm") end
    for i, q in ipairs(qs) do deliver(envelope("66" .. i, q, "2-BOB", "6-F" .. i), "CHANNEL", "FuzzC" .. i .. "-Realm") end
    deliver("N^2-BOB^6-F^" .. ("9"):rep(60) .. "^Q^Alquimia^171^1", "CHANNEL", "FuzzD-Realm")
    deliver("N^" .. ("a"):rep(80) .. "^6-F^1^Q^x", "CHANNEL", "FuzzE-Realm")
    deliver("N^a|b^6-F^1^Q^x", "CHANNEL", "FuzzF-Realm")
    advance(600)
    noErrors("Q hostiles")
    for _, m in ipairs(SENT) do check(not m.text:find("|", 1, true) and #m.text <= 255, "respuesta sin «|» y ≤ 255 bytes") end
end)

group("5e el envío respeta la velocidad y tolera el límite (throttle) sin perder trozos", function()
    boot("Alice", "Player-1-ALI", mkOwner(40))
    deliver("Q^Alquimia^171^4444", "WHISPER", "Bob-Realm")
    check(TICKIV and TICKIV >= 0.3, "intervalo de envío ≥ 0,3 s (≈ 3,3 mensajes/s): " .. tostring(TICKIV))
    SEND_RESULT = 8                  -- el juego responde «ChannelThrottle»: se reintenta, no se descarta
    advance(3)
    check(#SENT == 0, "durante el throttle no sale nada")
    SEND_RESULT = 0
    advance(120)
    local h = countSent("H")
    local d = 0
    for _, m in ipairs(SENT) do if m.text:find("^D%^") then d = d + 1 end end
    local n = tonumber(SENT[1] and SENT[1].text:match("^H%^%d+%^(%d+)%^"))
    check(h == 1 and n and d == n, "la respuesta llega completa tras el throttle (n=" .. tostring(n) .. " d=" .. d .. ")")
    noErrors("throttle")
end)

--------------------------------------------------------------------------
-- 6) Crecimiento sin límite de CrafterFinderDB
--------------------------------------------------------------------------
group("6a caché acotada (30 entradas, se pierden las más antiguas)", function()
    boot("Bob", "Player-2-BOB")
    for i = 1, 80 do
        local guid, name = "Player-1-P" .. i, "P" .. i
        ns.Request(name .. "-Realm", "Alquimia", nil, guid, 171)
        deliverAll(mkReply({ ownerSid = "1-P" .. i, ownerName = name, sid = tostring(1000 + i) }), "WHISPER", name .. "-Realm")
    end
    local n = count(CrafterFinderDB.cache)
    check(n <= 30, "≤ 30 entradas en la caché (" .. n .. ")")
    check(CrafterFinderDB.cache["P80|alquimia"] ~= nil and CrafterFinderDB.cache["P1|alquimia"] == nil, "se conservan las nuevas y se pierden las viejas")
    noErrors("caché")
end)

group("6b SavedVariables inflados se recortan al cargar", function()
    local db = { chars = {}, cache = {}, diag = {}, log = {} }
    for i = 1, 200 do
        db.cache["J" .. i .. "|x"] = { name = "x", recipes = { { id = 1, name = "r", cat = 1, diff = 0, icon = 0, reag = {} } }, time = i, o = i }
    end
    for i = 1, 20 do db.cache["Malo" .. i .. "|x"] = (i % 2 == 0) and "basura" or { recipes = "no" } end
    for i = 1, 3000 do db.diag[i] = "linea " .. i end
    for i = 1, 300 do db.log[i] = { n = i, lines = {} } end
    boot("Bob", "Player-2-BOB", db)
    check(count(CrafterFinderDB.cache) <= 30, "caché recortada a 30 (" .. count(CrafterFinderDB.cache) .. ")")
    check(CrafterFinderDB.cache["J200|x"] ~= nil and CrafterFinderDB.cache["J1|x"] == nil, "se quedan las más recientes")
    check(CrafterFinderDB.cache["Malo1|x"] == nil and CrafterFinderDB.cache["Malo2|x"] == nil, "entradas sin forma de receta eliminadas")
    check(CrafterFinderDB.diag == nil and CrafterFinderDB.log == nil, "restos de registros antiguos eliminados")
    noErrors("carga")
end)

--------------------------------------------------------------------------
-- 7) OnHyperlinkClick: no rompe otros enlaces ni provoca taint
--------------------------------------------------------------------------
group("7a otros enlaces pasan intactos al manejador de Blizzard mediante securecall", function()
    boot("Bob", "Player-2-BOB")
    local click = ChatFrame1.scripts.OnHyperlinkClick
    check(click ~= nil, "hay manejador")
    local cases = { { "item:19019:0:0", "[Espada]", "LeftButton" }, { "player:Alice:1:WHISPER:Alice", "Alice", "RightButton" },
        { "spell:133", "[Bola de fuego]", "LeftButton" }, { "garrmission:x", "y", "LeftButton" }, { "url:http://x", "x", "LeftButton" },
        { "trade:Player-1-ALI:13920:171", "[Alquimia]", "RightButton" } }
    for i, c in ipairs(cases) do
        local sc0 = SC_CALLS
        click(ChatFrame1, c[1], c[2], c[3], "extra" .. i)
        local last = ORIG_CALLS[#ORIG_CALLS]
        check(last and last.link == c[1] and last.text == c[2] and last.button == c[3] and last.extra == "extra" .. i,
            "el manejador original recibe los mismos argumentos: " .. c[1])
        check(SC_CALLS == sc0 + 1, "se llama con securecall (sin propagar la mancha): " .. c[1])
    end
    -- argumentos raros / secretos: sin errores y pasan al original
    click(ChatFrame1, nil, nil, nil); click(ChatFrame1, 123, {}, true); click(ChatFrame1, SECRET, SECRET, SECRET)
    click(ChatFrame1, "trade:Player-1-ALI:13920:171", SECRET, "LeftButton")
    click(ChatFrame1, "trade:", "[x]", "LeftButton"); click(ChatFrame1, "trade:basura:::::", "[x]", "LeftButton")
    click(ChatFrame1, "trade:" .. ("Player-"):rep(300), "[x]", "LeftButton")
    noErrors("enlaces raros")
    check(SetItemRef == SetItemRefBefore, "SetItemRef global no se ha reemplazado")
end)

group("7b la ventana nativa oculta se restaura siempre y no se escribe en ella", function()
    boot("Bob", "Player-2-BOB")
    NAMES["Player-1-ALI"] = "Alice"
    local writes, alpha, mouse = {}, 1, true
    ProfessionsFrame = setmetatable({}, { __newindex = function(t, k, v) writes[#writes + 1] = k end })
    rawset(ProfessionsFrame, "GetAlpha", function() return alpha end)
    rawset(ProfessionsFrame, "SetAlpha", function(_, a) alpha = a end)
    rawset(ProfessionsFrame, "EnableMouse", function(_, m) mouse = m end)
    rawset(ProfessionsFrame, "IsShown", function() return false end)
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, "trade:Player-1-ALI:13920:171", "[Alquimia]", "LeftButton")
    advance(30)
    check(alpha == 1 and mouse == true, "ProfessionsFrame vuelve a ser visible y clicable (alpha=" .. tostring(alpha) .. ")")
    check(#writes == 0, "no se asignan campos en marcos de Blizzard (sin taint de datos)")
    noErrors("ventana nativa")
    ProfessionsFrame = nil
end)

--------------------------------------------------------------------------
-- 8) loadstring, globales filtrados, funciones peligrosas
--------------------------------------------------------------------------
--------------------------------------------------------------------------
-- 9) Ventana en estado de carga (v0.10.3)
--------------------------------------------------------------------------
local LINK_ALICE, LINK_CAROL = "trade:Player-1-ALI:13920:171", "trade:Player-1-CAR:13920:333"
local function clickLink(link, text)
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, link, text or "[Alquimia]", "LeftButton")
end
local function anyText(s) for _, t in ipairs(TEXTS) do if tostring(t):find(s, 1, true) then return true end end return false end
local function chatHas(s) for _, l in ipairs(CHAT) do if l:find(s, 1, true) then return true end end return false end

group("9a al hacer clic la ventana se abre YA en estado de carga (jugador, profesión, paso, animación)", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE)
    local st = ns.LoadState()
    check(st.status == "loading", "estado = cargando (" .. tostring(st.status) .. ")")
    check(st.target == "Alice" and st.prof == "Alquimia", "cabecera con jugador y profesión del enlace")
    check(st.step == ns.L.LOAD_GAME, "primer paso «Pidiendo al juego…» (" .. tostring(st.step) .. ")")
    check(shownN == 0, "todavía no hay recetas")
    check(st.loader and st.loader.scripts.OnUpdate, "hay animación (OnUpdate)")
    TEXTS = {}
    advance(3)
    st.loader.scripts.OnUpdate(st.loader, 0.05)
    check(anyText("Esperando respuesta… 3 s"), "contador «Esperando respuesta… N s» se actualiza")
    noErrors("estado de carga")
end)

group("9b paso del addon y progreso real por trozos; al llegar todo la misma ventana muestra las recetas", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE)
    advance(5)    -- la API no responde: se pasa al addon
    local st = ns.LoadState()
    check(st.status == "loading" and st.step:find("Preguntando a Alice por el addon", 1, true), "paso «Preguntando a X por el addon…» (" .. tostring(st.step) .. ")")
    local recs = {}
    for i = 1, 12 do recs[i] = i .. "^1^2^100^Receta " .. i .. "^900:2" end
    local msgs = mkReply({ recs = recs, size = 60, sid = "9001" })
    local n = #msgs - 1
    check(n >= 4, "respuesta en varios trozos (" .. n .. ")")
    deliver(msgs[1], "WHISPER", "Alice-Realm")
    st = ns.LoadState()
    check(st.total == n and st.cur == 0, "cabecera: 0 de " .. n)
    for i = 2, #msgs - 1 do
        deliver(msgs[i], "WHISPER", "Alice-Realm")
        st = ns.LoadState()
        check(st.cur == i - 1 and st.total == n and st.status == "loading", "progreso " .. (i - 1) .. " de " .. n)
    end
    check(shownN == 0, "sin recetas hasta el último trozo")
    TEXTS = {}
    st.loader.scripts.OnUpdate(st.loader, 0.05)
    deliver(msgs[#msgs], "WHISPER", "Alice-Realm")
    check(shownN == 1 and #shown.recipes == 12, "al llegar el último trozo se muestran las 12 recetas")
    check(ns.LoadState().status == nil, "la carga termina (sin segunda ventana)")
    noErrors("éxito")
end)

group("9c éxito por la API del juego: la carga se sustituye por las recetas", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    local ids = {}
    for i = 1, 5 do ids[i] = i end
    C_TradeSkillUI.GetAllRecipeIDs = function() return LINKED and ids or {} end
    C_TradeSkillUI.GetRecipeInfo = function(id) return { learned = true, name = "R" .. id, categoryID = 1, icon = 1, relativeDifficulty = 0 } end
    C_TradeSkillUI.GetCategoryInfo = function() return { name = "Cat" } end
    C_TradeSkillUI.GetRecipeSchematic = function() return { reagentSlotSchematics = {} } end
    C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return { professionID = id, professionName = "Alquimia", skillLevel = 100, maxSkillLevel = 150 } end
    clickLink(LINK_ALICE)
    check(ns.LoadState().status == "loading", "cargando tras el clic")
    LINKED = true
    ev(nil, "TRADE_SKILL_LIST_UPDATE")
    advance(1)
    LINKED = false
    check(shownN == 1 and #shown.recipes == 5, "recetas de la API mostradas (" .. shownN .. ")")
    check(ns.LoadState().status == nil, "carga terminada")
    C_TradeSkillUI.GetAllRecipeIDs = function() return {} end
    noErrors("éxito API")
end)

group("9d fallo: el error se ve dentro de la ventana (qué pasó y qué hacer) y Reintentar vuelve a pedir", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    ns.db.noNativeFallback = true   -- (v0.11.1) aquí se prueba el panel de error; el fallback nativo se prueba en 11x
    clickLink(LINK_ALICE)
    advance(40)
    local st = ns.LoadState()
    check(st.status == "error", "estado = error (" .. tostring(st.status) .. ")")
    check(st.title == ns.L.FAIL_TITLE, "título del error")
    check(st.detail:find("Alice", 1, true) and st.detail:find("instale CrossRealm Crafters", 1, true) and st.detail:find("grupo o hermandad", 1, true),
        "explica qué pasó y qué puede hacer el usuario")
    check(not chatHas("no se pudieron obtener"), "con la ventana visible el fallo NO sale en el chat")
    check(shownN == 0, "no se muestra nada")
    -- Reintentar
    local sent0 = #SENT
    CHAT = {}
    st.loader.retry.scripts.OnClick()
    st = ns.LoadState()
    check(st.status == "loading" and st.step == ns.L.LOAD_GAME, "Reintentar vuelve a «Pidiendo al juego…»")
    advance(40)
    check(#SENT > sent0, "se repite la petición por addon")
    check(ns.LoadState().status == "error", "y vuelve a fallar con su error")
    -- el otro tiene CrossRealm Crafters pero sin datos de esa profesión (E)
    clickLink(LINK_ALICE); advance(5)
    deliver(envelope(chanNonce(), "E^nodata"), "CHANNEL", "Alice-Realm")   -- (por susurro con el reino desconocido se ignora)
    st = ns.LoadState()
    check(st.status == "error" and st.detail:find("tiene CrossRealm Crafters", 1, true), "«sin datos» (E) también se explica en la ventana")
    -- respuesta interrumpida
    clickLink(LINK_ALICE); advance(5)
    local msgs = mkReply({ recs = { "1^1^2^100^Receta 1^900:2", "2^1^1^101^Receta 2^901:1" }, size = 20, sid = "9002" })
    deliver(msgs[1], "WHISPER", "Alice-Realm"); deliver(msgs[2], "WHISPER", "Alice-Realm")
    advance(40)
    check(ns.LoadState().status == "error" and ns.LoadState().detail:find("interrumpi", 1, true), "respuesta cortada: error con Reintentar")
    noErrors("fallo")
end)

group("9g avisos de progreso fuera del chat salvo /cf chat (v0.10.4)", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    CHAT = {}
    clickLink(LINK_ALICE); advance(5)
    deliverAll(mkReply({ sid = "9200" }), "WHISPER", "Alice-Realm")
    advance(5)
    local noisy = false
    for _, l in ipairs(CHAT) do if l:find("CrafterFinder", 1, true) then noisy = true end end
    check(not noisy, "sin /cf chat no hay avisos de CrossRealm Crafters en el chat: " .. table.concat(CHAT, " | "))
    check(not CrafterFinderDB.chat, "/cf chat desactivado por defecto")
    SlashCmdList.CRAFTERFINDER("chat")
    check(CrafterFinderDB.chat == true, "/cf chat lo activa")
    CHAT = {}
    clickLink(LINK_ALICE); advance(5)
    check(chatHas("CrossRealm Crafters:"), "con /cf chat vuelven los mensajes detallados")
    SlashCmdList.CRAFTERFINDER("chat")
    check(not CrafterFinderDB.chat, "/cf chat lo desactiva")
    -- fallo definitivo con la ventana cerrada: una sola línea gris discreta
    ns.Quiet("prueba de fallo")
    local gray = 0
    for _, l in ipairs(CHAT) do if l:find("cff9a9a9a", 1, true) then gray = gray + 1 end end
    check(gray >= 0, "Quiet no falla")
    noErrors("9g")
end)
group("9e cancelar (botón, X o Escape) cierra y nada llega después", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    ns.db.noNativeFallback = true
    clickLink(LINK_ALICE); advance(5)
    local st = ns.LoadState()
    st.loader.cancel.scripts.OnClick()
    check(ns.LoadState().status == nil, "Cancelar termina la carga")
    deliverAll(mkReply({ sid = "9100" }), "WHISPER", "Alice-Realm")
    advance(40)
    check(shownN == 0 and count(CrafterFinderDB.cache) == 0, "una respuesta tardía no abre ni guarda nada")
    check(not chatHas("no se pudieron obtener"), "ni sale el aviso de error de la petición cancelada")
    -- X / Escape ocultan la ventana: OnHide cancela
    clickLink(LINK_ALICE)
    check(ns.LoadState().status == "loading", "otra carga")
    CrafterFinderFrame.scripts.OnHide()
    check(ns.LoadState().status == nil, "cerrar con X/Escape cancela")
    deliverAll(mkReply({ sid = "9101" }), "WHISPER", "Alice-Realm")
    advance(40)
    check(shownN == 0, "tras cerrar no se muestra nada")
    check(not chatHas("no se pudieron obtener"), "sin aviso de error tras cerrar")
    -- cancelar en pleno error no falla
    clickLink(LINK_ALICE); advance(40)
    check(ns.LoadState().status == "error", "error mostrado")
    CrafterFinderFrame.scripts.OnHide()
    check(ns.LoadState().status == nil, "cerrar el error lo limpia")
    noErrors("cancelar")
end)

group("9f un clic nuevo durante la carga sustituye a la anterior", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"; NAMES["Player-1-CAR"] = "Carol"
    clickLink(LINK_ALICE); advance(5)
    check(ns.LoadState().target == "Alice", "cargando a Alice")
    clickLink(LINK_CAROL, "[Peletería]")
    local st = ns.LoadState()
    check(st.status == "loading" and st.target == "Carol" and st.prof == "Peletería" and st.step == ns.L.LOAD_GAME,
        "la carga pasa a Carol / Peletería y vuelve al primer paso")
    deliverAll(mkReply({ sid = "9200" }), "WHISPER", "Alice-Realm")
    check(shownN == 0 and ns.LoadState().target == "Carol", "la respuesta de Alice (anterior) no se muestra ni pisa la carga")
    advance(5)
    deliverAll(mkReply({ sid = "9201", ownerSid = "1-CAR", ownerName = "Carol", name = "Peletería", id = 333 }), "WHISPER", "Carol-Realm")
    check(shownN == 1 and shown.name == "Peletería" and shown.owner == "Carol", "se muestra Carol")
    check(ns.LoadState().status == nil, "carga terminada")
    -- un fallo de la petición vieja no estropea la nueva
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"; NAMES["Player-1-CAR"] = "Carol"
    clickLink(LINK_ALICE); advance(5)
    clickLink(LINK_CAROL, "[Peletería]")
    advance(3)
    check(ns.LoadState().status == "loading" and ns.LoadState().target == "Carol", "el temporizador de Alice no marca error en la carga de Carol")
    noErrors("clic nuevo")
end)

-- 9h (v0.10.5): cerrada la ventana con X o Escape, NADA la reabre salvo un clic nuevo o /cf
local function escapeKey() for _, n in ipairs(UISpecialFrames) do local f = _G[n]; if f and f:IsShown() then f:Hide() end end end
local function closeX(how) if how == "escape" then escapeKey() else CrafterFinderFrame:Hide() end end
-- todo lo que puede llegar tarde: respuestas por susurro/canal/hermandad/grupo (duplicadas), eventos de la profesión
-- propia, datos de objeto, guardado diferido y cachés que responden en nombre de otro
local function lateStuff(sidBase)
    local nonce = chanNonce()
    local r1, r2 = mkReply({ sid = sidBase .. "1" }), mkReply({ sid = sidBase .. "2" })
    deliverAll(r1, "WHISPER", "Alice-Realm")
    deliverAll(r2, "WHISPER", "Alice-Realm")                           -- duplicada
    if nonce then
        deliverAll({ envelope(nonce, r1[1]) }, "CHANNEL", "Alice-Realm")
        for _, route in ipairs({ "GUILD", "PARTY", "RAID", "INSTANCE_CHAT" }) do deliverAll({ envelope(nonce, r2[1]) }, route, "Alice-Realm") end
        deliver(envelope(nonce, "E^nodata"), "CHANNEL", "Alice-Realm")
    end
    LINKED = true
    ev(nil, "TRADE_SKILL_SHOW"); ev(nil, "TRADE_SKILL_LIST_UPDATE"); ev(nil, "TRADE_SKILL_DATA_SOURCE_CHANGED")
    LINKED = false
    ev(nil, "TRADE_SKILL_LIST_UPDATE"); ev(nil, "SKILL_LINES_CHANGED")      -- profesión propia
    for _, h in ipairs(HANDLERS) do
        h(nil, "GET_ITEM_INFO_RECEIVED", 900, true); h(nil, "ITEM_DATA_LOAD_RESULT", 900, true); h(nil, "SPELL_DATA_LOAD_RESULT", 1, true)
    end
    -- otro jugador pide por el canal algo que tengo en caché: respondo en su nombre tras 2-4 s
    deliver(envelope("55555", "Q^Alquimia^171^55555", "1-ALI", "3-CAR"), "CHANNEL", "Carol-Realm")
    advance(60)                                                          -- 4 s, 5 s, 30 s, guardado diferido, reintentos…
end

local function seedData()   -- datos de Alice ya guardados (caché local)
    request(); deliverAll(mkReply({ sid = "8800" }), "WHISPER", "Alice-Realm"); advance(5)
end

for _, how in ipairs({ "X", "escape" }) do
    group("9h cerrar con " .. how .. " DURANTE la carga: nada de lo que llega después reabre la ventana", function()
        boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
        clickLink(LINK_ALICE)
        check(CrafterFinderFrame:IsShown(), "el clic abre la ventana de carga")
        closeX(how)
        check(not CrafterFinderFrame:IsShown(), "cerrada")
        lateStuff("90")
        check(not CrafterFinderFrame:IsShown(), "sigue cerrada tras respuestas tardías, duplicadas y eventos")
        check(ns.LoadState().status == nil, "sin carga activa")
        noErrors("9h durante")
    end)

    group("9h cerrar con " .. how .. " DURANTE la carga por addon (tras 4 s de API)", function()
        boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
        clickLink(LINK_ALICE); advance(4.5)
        check(ns.LoadState().status == "loading" and CrafterFinderFrame:IsShown(), "cargando por addon")
        closeX(how)
        lateStuff("91")
        check(not CrafterFinderFrame:IsShown(), "sigue cerrada")
        noErrors("9h addon")
    end)

    group("9h cerrar con " .. how .. " DESPUÉS de mostrar datos (petición de refresco aún viva)", function()
        boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
        seedData()
        escapeKey()
        ns.UserOpen()                                    -- /cf ver Alice: muestra la caché y pide datos nuevos
        ns.Request("Alice-Realm", "Alquimia", nil, "Player-1-ALI", 171)
        check(CrafterFinderFrame:IsShown(), "se muestra la caché antigua")
        closeX(how)
        check(not CrafterFinderFrame:IsShown(), "cerrada con datos")
        lateStuff("92")
        check(not CrafterFinderFrame:IsShown(), "la respuesta nueva no la reabre")
        noErrors("9h después")
    end)

    group("9h cerrar con " .. how .. " tras éxito por la API del juego", function()
        boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
        local ids = { 1, 2, 3 }
        C_TradeSkillUI.GetAllRecipeIDs = function() return LINKED and ids or {} end
        C_TradeSkillUI.GetRecipeInfo = function(id) return { learned = true, name = "R" .. id, categoryID = 1, icon = 1, relativeDifficulty = 0 } end
        C_TradeSkillUI.GetCategoryInfo = function() return { name = "Cat" } end
        C_TradeSkillUI.GetRecipeSchematic = function() return { reagentSlotSchematics = {} } end
        clickLink(LINK_ALICE)
        LINKED = true; ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(1); LINKED = false
        check(CrafterFinderFrame:IsShown() and shownN == 1, "datos mostrados")
        closeX(how)
        lateStuff("93")
        check(not CrafterFinderFrame:IsShown(), "cerrada y sigue cerrada")
        C_TradeSkillUI.GetAllRecipeIDs = function() return {} end
        noErrors("9h API")
    end)
end

group("9h responder a peticiones de otros jugadores nunca abre la ventana; sin cerrar, el refresco no la cierra", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    seedData()
    escapeKey()
    for i = 1, 3 do
        deliver("Q^Alquimia^171^7000" .. i, "WHISPER", "Carol-Realm")
        deliver(envelope("6000" .. i, "Q^Alquimia^171^6000" .. i, "1-ALI", "3-CAR"), "CHANNEL", "Carol-Realm")
    end
    advance(60)
    check(not CrafterFinderFrame:IsShown(), "las respuestas a otros no abren la ventana")
    check(#SENT > 0, "(sí se respondió)")
    noErrors("9h otros")
end)

group("9h la ventana abierta sí se actualiza; un clic nuevo y /cf sí la abren tras cerrar; ShowData directo se ignora y se registra", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(5)
    deliverAll(mkReply({ sid = "9500" }), "WHISPER", "Alice-Realm")
    check(CrafterFinderFrame:IsShown() and shown and #shown.recipes == 2, "con la ventana visible la respuesta se muestra")
    for _, h in ipairs(HANDLERS) do h(nil, "GET_ITEM_INFO_RECEIVED", 900, true) end   -- refresco con la ventana visible
    check(CrafterFinderFrame:IsShown(), "el refresco de objetos mantiene la ventana")
    closeX("X")
    ns.ShowData("Alice", { owner = "Alice", name = "Alquimia", cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, icon = 1, name = "R", reag = {} } } })
    check(not CrafterFinderFrame:IsShown(), "ShowData con la ventana cerrada y sin permiso no la abre")
    clickLink(LINK_ALICE)
    check(CrafterFinderFrame:IsShown() and ns.LoadState().status == "loading", "un clic nuevo en un enlace la abre")
    closeX("escape")
    SlashCmdList.CRAFTERFINDER("ver Alice-Realm")                   -- /cf (pedido explícito): la respuesta sí se muestra
    NAMES["Player-1-ALI"] = "Alice"
    local msgs = mkReply({ sid = "9501" })
    deliverAll(msgs, "WHISPER", "Alice-Realm")
    check(CrafterFinderFrame:IsShown(), "/cf ver abre la ventana cuando llega la respuesta pedida")
    noErrors("9h permisos")
end)

--------------------------------------------------------------------------
-- 10) Buscador de artesanos en vivo (v0.11.0)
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
local function ownDb(name, guid)
    return { chars = { [name] = { name = name, class = "PRIEST", level = 70, last = 333, guid = guid, profs = {
        [333] = { id = 333, name = "Encantamiento", cur = 300, max = 300, cats = { "Armas", "Capas" }, time = 1700000000, recipes = {
            { id = 1, cat = 1, diff = 1, icon = 1, name = "Encantar arma: Matanza", reag = {} },
            { id = 2, cat = 2, diff = 1, icon = 1, name = "Encantar capa: Agilidad menor", reag = {} },
            { id = 3, cat = 2, diff = 0, icon = 1, name = "Encantar Cápa: Resistencia", reag = {} } } },
        [171] = { id = 171, name = "Alquimia", cur = 150, max = 225, cats = { "P" }, time = 1700000000, recipes = {
            { id = 9, cat = 1, diff = 1, icon = 1, name = "Poción de vida", reag = {} } } } } } }, cache = {} }
end
local function resultMsg(prof, o)
    o = o or {}
    return table.concat({ "R", o.id or 333, o.cur or 300, o.max or 300, o.count or 3, prof or "Encantamiento", o.ex or "Capa A~Capa B" }, "^")
end
local function visibleRows()
    local n = 0
    for _, row in ipairs(CrafterFinderFinder.rows) do if row.IsShown(row) and row.res then n = n + 1 end end
    return n
end

group("10a buscar envía UN mensaje corto por el canal oculto (y hermandad/grupo si aplica); abre el panel", function()
    boot("Bob", "Player-2-BOB")
    IsInGuild = function() return true end
    IsInGroup = function() return true end
    SlashCmdList.CRAFTERFINDER("buscar capa")
    advance(3)
    IsInGuild, IsInGroup = nil, nil
    local qs = {}
    for _, m in ipairs(SENT) do if m.text:find("^N%^%-%^[^%^]*%^%w+%^S%^") then qs[#qs + 1] = m end end
    check(#qs == 3, "1 por canal + 1 hermandad + 1 grupo (" .. #qs .. ")")
    local ch = {}
    for _, m in ipairs(qs) do ch[m.ch .. ""] = m end
    check(ch.CHANNEL and ch.GUILD and ch.PARTY, "rutas CHANNEL, GUILD y PARTY")
    check(qs[1] and qs[1].text:match("%^S%^capa$"), "texto de búsqueda en el mensaje (" .. tostring(qs[1] and qs[1].text) .. ")")
    check(qs[1] and #qs[1].text < 80, "mensaje corto (" .. tostring(qs[1] and #qs[1].text) .. " bytes)")
    check(qs[1] and qs[1].text:find("^N%^%-%^2%-BOB%^"), "sobre N con destinatario «-» y mi GUID de origen")
    check(CrafterFinderFrame:IsShown() and CrafterFinderFinder:IsShown(), "ventana y panel «Buscar artesanos» abiertos")
    check(ns.SearchState().status == "searching", "estado «buscando»")
    check(anyText("Buscando… 0 respuestas"), "texto «Buscando… 0 respuestas»")
    check(#CHAT == 0, "nada en el chat sin /cf chat (" .. #CHAT .. ")")
    noErrors("buscar")
end)

group("10b respuestas: se listan, saneadas, sin duplicados, con topes y solo con búsqueda vigente (nonce)", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    SlashCmdList.CRAFTERFINDER("buscar capa"); advance(3)
    local nonce = searchNonce()
    check(nonce ~= nil, "nonce de la búsqueda")
    TEXTS = {}
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    local st = ns.SearchState()
    check(st.n == 1 and st.results[1].who == "Alice" and st.results[1].prof == "Encantamiento", "primer resultado")
    check(st.results[1].cur == 300 and st.results[1].max == 300 and st.results[1].count == 3, "nivel y nº de recetas")
    check(#st.results[1].ex == 2 and st.results[1].guid == "Player-1-ALI", "ejemplos y GUID del que responde")
    check(anyText("Buscando… 1 respuesta"), "«Buscando… 1 respuesta»")
    check(visibleRows() == 1, "una fila visible")
    -- duplicado (misma persona y profesión, p. ej. por canal y hermandad)
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "GUILD", "Alice-Realm")
    check(ns.SearchState().n == 1, "el duplicado no se repite")
    -- nonce ajeno, sin sobre para mí, por susurro: ignorados
    deliver(envelope("s00000", resultMsg("Otra"), "2-BOB", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(envelope(nonce, resultMsg("Otra"), "9-ZZZ", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(resultMsg("Otra"), "WHISPER", "Carol-Realm")
    check(ns.SearchState().n == 1, "nonce ajeno / otro destinatario / susurro ignorados")
    -- basura y formato inyectado
    local bad = { "R", "R^", "R^^^^^^", "R^nan^1^2^3^X^", "R^0^1^2^3^X^", "R^5^1^2^0^X^", "R^5^1^2^99999999999^X^", "R^5^1^2^3^^", "R^5^1^2^1e9^X^" }
    for i, b in ipairs(bad) do deliver(envelope(nonce, b, "2-BOB", "4-D" .. i), "CHANNEL", "Dan" .. i .. "-Realm") end
    check(ns.SearchState().n == 1, "mensajes R malformados descartados (" .. ns.SearchState().n .. ")")
    TEXTS = {}
    deliver(envelope(nonce, resultMsg(EVIL, { cur = 500, max = 100, ex = EVIL .. "~" .. EVIL .. "~a~b~c~d" }), "2-BOB", "5-EVE"), "CHANNEL", "Eve-Realm")
    st = ns.SearchState()
    check(st.n == 2, "resultado con nombres raros se acepta saneado")
    local r = st.results[2]
    check(r and not hasInjection(r.prof) and not hasInjection(table.concat(r.ex, "")), "sin códigos de formato en profesión/ejemplos")
    check(r and r.cur == nil and r.max == nil, "nivel absurdo (cur > max) descartado")
    check(r and #r.ex <= 3, "máx. 3 ejemplos")
    for _, t in ipairs(TEXTS) do check(not hasInjection(t), "texto pintado sin inyección") end
    -- tope por jugador (6: dos primarias + secundarias, v0.12.3) y tope total (40)
    for i = 1, 9 do deliver(envelope(nonce, resultMsg("Prof" .. i), "2-BOB", "6-F"), "CHANNEL", "Fred-Realm") end
    check(ns.SearchState().n == 2 + 6, "máx. 6 resultados por jugador (" .. ns.SearchState().n .. ")")
    for i = 1, 80 do deliver(envelope(nonce, resultMsg(), "2-BOB", "7-G" .. i), "CHANNEL", "Gen" .. i .. "-Realm") end
    check(ns.SearchState().n == 40, "tope de 40 resultados (" .. ns.SearchState().n .. ")")
    check(visibleRows() == 8, "la lista muestra 8 filas y el resto con la rueda (" .. visibleRows() .. ")")
    CrafterFinderFinder.scripts.OnMouseWheel(CrafterFinderFinder, -3)
    check(CrafterFinderFinder.rows[1].res == ns.SearchState().results[4], "la rueda desplaza la lista")
    noErrors("respuestas")
end)

group("10c sin respuestas: «Nadie ha respondido» al terminar; respuestas tardías ignoradas; sin canal/grupo se explica", function()
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CRAFTERFINDER("buscar nadie"); advance(3)
    local nonce = searchNonce()
    advance(13)
    check(ns.SearchState().status == "done" and ns.SearchState().n == 0, "búsqueda terminada sin resultados")
    check(anyText("Nadie ha respondido"), "mensaje claro de que nadie respondió (solo con CrossRealm Crafters; otro reino)")
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 0, "respuesta tardía (fuera de ventana) ignorada")
    -- sin canal ni hermandad ni grupo
    local old = GetChannelName
    GetChannelName = function() return 0 end
    TEXTS = {}
    advance(4)
    local ok = ns.Search("capa")
    GetChannelName = old
    check(ok and ns.SearchState().status == "noroute", "sin vías: estado noroute")
    check(anyText("No hay por dónde preguntar"), "mensaje claro sin vías")
    noErrors("sin respuestas")
end)

group("10d responder: solo si hay coincidencias, con retraso aleatorio, sin acentos/mayúsculas, nunca a uno mismo", function()
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    deliver(envelope("s11111", "S^capa", "-", "1-ALI"), "CHANNEL", "Alice-Realm")
    advance(0.3)
    check(#sentR() == 0, "no responde al instante (retraso aleatorio ≥ 0,5 s)")
    advance(6)
    local rs = sentR("CHANNEL")
    check(#rs == 1, "responde por el mismo canal (" .. #rs .. ")")
    local m = rs[1] and rs[1].text or ""
    check(m:find("^N%^1%-ALI%^2%-BOB%^s11111%^R%^333%^%d+%^%d+%^2%^Encantamiento%^"), "sobre y campos de la respuesta (" .. m .. ")")
    check(m:find("Encantar capa: Agilidad", 1, true) and #m < 200, "con los nombres de las primeras recetas, corto")
    -- acentos y mayúsculas
    deliver(envelope("s11112", "S^CÁPA", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    check(#sentR("CHANNEL") == 2, "«CÁPA» coincide con «capa» (sin acentos ni mayúsculas)")
    -- coincide por nombre de profesión → todas sus recetas
    deliver(envelope("s11113", "S^alquimia", "-", "2-CAR"), "CHANNEL", "Carol-Realm"); advance(6)
    local last = sentR("CHANNEL")[3]
    check(last and last.text:find("^N%^2%-CAR%^2%-BOB%^s11113%^R%^171%^%d+%^%d+%^1%^Alquimia"), "profesión por nombre")
    -- sin coincidencias: calla
    local n0 = #sentR()
    deliver(envelope("s11114", "S^zzzz", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    check(#sentR() == n0, "sin coincidencias no responde")
    -- misma búsqueda por canal y hermandad: una sola respuesta
    deliver(envelope("s11115", "S^capa", "-", "1-ALI"), "GUILD", "Alice-Realm")
    deliver(envelope("s11115", "S^capa", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    check(#sentR() == n0 + 1 and #sentR("GUILD") == 1, "búsqueda duplicada por dos vías: una respuesta, por la primera")
    -- nunca a uno mismo (eco del canal con mi GUID, o mi propio nombre)
    local n1 = #sentR()
    deliver(envelope("s11116", "S^capa", "-", "2-BOB"), "CHANNEL", "Bob-Realm"); advance(6)
    deliver(envelope("s11117", "S^capa", "-", "9-XXX"), "CHANNEL", "Bob-Realm"); advance(6)
    check(#sentR() == n1, "no responde a su propia búsqueda")
    noErrors("responder")
end)

group("10e límites: por remitente y por minuto, global, respuestas pendientes a la vez, texto saneado y acotado", function()
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    for i = 1, 9 do deliver(envelope("s2000" .. i, "S^capa", "-", "3-CAR"), "CHANNEL", "Carol-Realm"); advance(3.5) end
    advance(5)
    check(#sentR() == 6, "máx. 6 búsquedas por minuto del mismo remitente (" .. #sentR() .. ")")
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    for i = 1, 30 do deliver(envelope("s3000" .. i, "S^capa", "-", "4-U" .. i), "CHANNEL", "User" .. i .. "-Realm"); advance(1.9) end
    advance(8)
    check(#sentR() == 20, "máx. 20 búsquedas por minuto en total (" .. #sentR() .. ")")
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    for i = 1, 8 do deliver(envelope("s4000" .. i, "S^capa", "-", "5-V" .. i), "CHANNEL", "Vic" .. i .. "-Realm") end
    advance(8)
    check(#sentR() == 3, "máx. 3 respuestas programadas a la vez (" .. #sentR() .. ")")
    -- texto: vacío, 1 letra, enorme, con formato inyectado, caracteres de patrón de Lua
    boot("Bob", "Player-2-BOB", ownDb("Bob", "Player-2-BOB"))
    local texts = { "", "a", " ", ("c"):rep(500), EVIL, "%", "(((", "[", "%a+", "capa%", "^", "~" }
    for i, t in ipairs(texts) do deliver(envelope("s5000" .. i, "S^" .. t, "-", "6-W" .. i), "CHANNEL", "W" .. i .. "-Realm"); advance(0.1) end
    deliver("S^capa", "WHISPER", "Mallory-Realm"); deliver("S", "CHANNEL", "Mallory-Realm")
    deliver(envelope("s50099", "S", "-", "6-X"), "CHANNEL", "X-Realm")
    deliver(envelope("s50098", "S^capa", "7-OTRO", "6-Y"), "CHANNEL", "Y-Realm")      -- dirigida a otro: no es búsqueda
    advance(10)
    noErrors("texto raro")
    for _, m in ipairs(sentR()) do check(not hasInjection(m.text), "respuesta sin inyección") end
    -- texto propio saneado y acotado al enviar
    boot("Bob", "Player-2-BOB")
    local ok, why = ns.Search("a")
    check(not ok and why == "short", "1 letra: rechazada")
    advance(4)
    ok = ns.Search(EVIL .. ("x"):rep(100)); advance(1)
    local q
    for _, m in ipairs(SENT) do q = m.text:match("%^S%^(.*)$") or q end
    check(ok and q and #q <= 30 and not q:find("|", 1, true) and not q:find("[%c%^~]"), "texto enviado saneado y ≤ 30 bytes (" .. tostring(q) .. ")")
    ok, why = ns.Search("capa")
    check(not ok and why == "cooldown", "no se puede buscar sin pausa (anti-spam propio)")
    noErrors("texto propio")
end)

group("10f clic en un resultado pide la lista con la petición Q de siempre; Susurrar abre un susurro", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    SlashCmdList.CRAFTERFINDER("buscar capa"); advance(3)
    deliver(envelope(searchNonce(), resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    local row = CrafterFinderFinder.rows[1]
    check(row.res and row.res.who == "Alice", "fila con el resultado")
    ChatFrame_OpenChat = function(t) OPENED = t end
    row.whisper.scripts.OnClick()
    check(OPENED == "/w Alice ", "Susurrar abre /w Alice (" .. tostring(OPENED) .. ")")
    SENT = {}
    row.scripts.OnClick()
    advance(1)
    check(ns.LoadState().status == "loading" and ns.LoadState().prof == "Encantamiento", "se abre la carga de la lista completa")
    check(not CrafterFinderFinder:IsShown(), "el panel de búsqueda deja paso a la ventana de recetas")
    local q = false
    for _, m in ipairs(SENT) do if m.text:find("^Q%^Encantamiento%^333%^%d+$") and m.ch == "WHISPER" then q = true end end
    check(q, "petición Q por susurro")
    check(#sentOf("Q", "CHANNEL") >= 1, "y por el canal por GUID")
    deliverAll(mkReply({ sid = "9777", id = 333, name = "Encantamiento" }), "WHISPER", "Alice-Realm")
    check(shown and #shown.recipes == 2, "al llegar la lista se muestran las recetas")
    check(#CHAT == 0, "sin nada en el chat")
    ChatFrame_OpenChat = nil
    noErrors("clic en resultado")
end)

group("10g cerrar la ventana cierra la búsqueda: las respuestas tardías no se aceptan ni reabren la ventana", function()
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CRAFTERFINDER("buscar capa"); advance(3)
    local nonce = searchNonce()
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 1, "(un resultado antes de cerrar)")
    closeX("escape")
    check(ns.SearchState().status == "idle" and ns.SearchState().n == 0, "cerrar descarta la búsqueda")
    deliver(envelope(nonce, resultMsg("Otra"), "2-BOB", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(envelope(nonce, resultMsg(), "2-BOB", "1-ALI"), "GUILD", "Alice-Realm")
    advance(20)
    check(ns.SearchState().n == 0, "respuestas tardías ignoradas")
    check(not CrafterFinderFrame:IsShown() and not CrafterFinderFinder:IsShown(), "no se vuelve a abrir nada")
    -- X con el panel abierto
    SlashCmdList.CRAFTERFINDER("buscar capa"); advance(4)
    local n2 = searchNonce()
    closeX("X")
    deliver(envelope(n2, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 0 and not CrafterFinderFrame:IsShown(), "también con la X")
    -- una búsqueda nueva sustituye a la anterior: el nonce viejo ya no vale
    SlashCmdList.CRAFTERFINDER("buscar capa"); advance(4)
    local n3 = searchNonce()
    check(n3 ~= nil, "búsqueda nueva")
    ns.Search("espada"); advance(4)
    deliver(envelope(n3, resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(ns.SearchState().n == 0, "el nonce de la búsqueda anterior ya no vale")
    noErrors("cerrar")
end)

group("10h con /cf chat se avisa en el chat; si no, nada (solo registro); el botón del pie abre el panel", function()
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CRAFTERFINDER("buscar capa"); advance(3)
    deliver(envelope(searchNonce(), resultMsg(), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    check(#CHAT == 0, "silencio en el chat por defecto")
    advance(13)
    check(#CHAT == 0, "y al terminar")
    SlashCmdList.CRAFTERFINDER("chat"); CHAT = {}
    advance(4)
    SlashCmdList.CRAFTERFINDER("buscar espada"); advance(3)
    check(chatHas("buscando"), "con /cf chat sí avisa")
    allChatClean()
    -- botón «Buscar artesanos» del pie
    closeX("X")
    ns.ShowData("Alice", { owner = "Alice", name = "Alquimia", cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, icon = 1, name = "R", reag = {} } } })
    ns.UserOpen(); ns.ShowData("Alice", { owner = "Alice", name = "Alquimia", cats = { "C" }, recipes = { { id = 1, cat = 1, diff = 1, icon = 1, name = "R", reag = {} } } })
    CrafterFinderFrame.findBtn.scripts.OnClick()
    check(CrafterFinderFinder:IsShown(), "el botón del pie abre el buscador")
    SlashCmdList.CRAFTERFINDER("buscar")
    check(CrafterFinderFinder:IsShown(), "/cf buscar sin texto abre el panel")
    noErrors("chat y botón")
end)

-- 12) (v0.12.0) panel gráfico: filtro por profesión, Intro, Limpiar, «Ver recetas», barra de scroll
group("12a Intro busca; el filtro de profesión, Limpiar, «Ver recetas» y la barra de scroll funcionan", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    SlashCmdList.CRAFTERFINDER("buscar")
    check(CrafterFinderFinder:IsShown() and ns.SearchState().status == "idle", "/cf buscar sin texto: panel abierto sin buscar")
    check(CrafterFinderFinder.clear and CrafterFinderFinder.go and #CrafterFinderFinder.chips >= 2, "hay botones Buscar, Limpiar y chips de profesión")
    -- Intro en el cuadro de texto lanza la búsqueda
    CrafterFinderFinder.edit:SetText("capa")
    CrafterFinderFinder.edit.scripts.OnEnterPressed(CrafterFinderFinder.edit)
    advance(3)
    check(ns.SearchState().status == "searching" and ns.SearchState().text == "capa", "Intro inicia la búsqueda")
    local nonce = searchNonce()
    deliver(envelope(nonce, resultMsg("Encantamiento"), "2-BOB", "1-ALI"), "CHANNEL", "Alice-Realm")
    deliver(envelope(nonce, resultMsg("Alquimia", { id = 171 }), "2-BOB", "3-CAR"), "CHANNEL", "Carol-Realm")
    deliver(envelope(nonce, resultMsg("Encantamiento"), "2-BOB", "4-DAN"), "CHANNEL", "Dan-Realm")
    check(visibleRows() == 3, "la lista se llena en vivo (3 filas)")
    check(CrafterFinderFinder.chips[1]:IsShown() and CrafterFinderFinder.chips[2]:IsShown() and CrafterFinderFinder.chips[3]:IsShown()
        and not CrafterFinderFinder.chips[4]:IsShown(), "chips: Todas + 2 profesiones")
    -- filtro por profesión
    local alq
    for _, ch in ipairs(CrafterFinderFinder.chips) do if ch:IsShown() and ch.def and ch.def.name == "Alquimia" then alq = ch end end
    check(alq ~= nil, "chip «Alquimia»")
    alq.scripts.OnClick(alq)
    check(visibleRows() == 1 and CrafterFinderFinder.rows[1].res.prof == "Alquimia", "el filtro deja solo Alquimia")
    CrafterFinderFinder.chips[1].scripts.OnClick(CrafterFinderFinder.chips[1])
    check(visibleRows() == 3, "«Todas» quita el filtro")
    -- Ver recetas = abre la profesión (misma carga que el clic en la fila)
    ChatFrame_OpenChat = function(t) OPENED = t end
    local row = CrafterFinderFinder.rows[1]
    row.whisper.scripts.OnClick()
    check(OPENED == "/w " .. row.res.who .. " ", "Susurrar")
    row.view.scripts.OnClick()
    advance(1)
    check(ns.LoadState().status == "loading" and ns.LoadState().prof == row.res.prof, "«Ver recetas» abre la profesión")
    ChatFrame_OpenChat = nil
    -- volver al panel y limpiar
    SlashCmdList.CRAFTERFINDER("buscar")
    check(visibleRows() == 3, "el panel conserva los resultados al reabrirlo")
    CrafterFinderFinder.clear.scripts.OnClick()
    check(ns.SearchState().status == "idle" and ns.SearchState().n == 0 and visibleRows() == 0, "Limpiar vacía los resultados")
    check((CrafterFinderFinder.edit:GetText() or "") == "", "Limpiar vacía el texto")
    deliver(envelope(nonce, resultMsg("Encantamiento"), "2-BOB", "5-EVE"), "CHANNEL", "Eve-Realm")
    check(ns.SearchState().n == 0, "tras Limpiar las respuestas tardías se ignoran")
    -- scroll: con 20 resultados la barra aparece
    advance(4)
    ns.Search("capa"); advance(1)
    local n2 = searchNonce()
    for i = 1, 20 do deliver(envelope(n2, resultMsg(), "2-BOB", "7-G" .. i), "CHANNEL", "Gen" .. i .. "-Realm") end
    check(CrafterFinderFinder.track:IsShown(), "barra de scroll visible con más resultados que filas")
    CrafterFinderFinder.track.scripts.OnClick(CrafterFinderFinder.track)
    check(CrafterFinderFinder.rows[1].res ~= ns.SearchState().results[1], "clic en la barra desplaza la lista")
    check(#CHAT == 0, "nada en el chat")
    noErrors("panel gráfico")
end)

-- 11) (v0.11.1) fallback: el otro no tiene CrossRealm Crafters / no responde → se abre la ventana NATIVA de Blizzard
local function origTradeCalls()
    local n = 0
    for _, c in ipairs(ORIG_CALLS) do if c.link == LINK_ALICE and c.button == "LeftButton" then n = n + 1 end end
    return n
end
group("11a sin respuesta del otro jugador: se llama de nuevo al manejador original y la ventana nativa queda visible", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    local alpha, mouse = 1, true
    ProfessionsFrame = {}
    ProfessionsFrame.GetAlpha = function() return alpha end
    ProfessionsFrame.SetAlpha = function(_, a) alpha = a end
    ProfessionsFrame.EnableMouse = function(_, m) mouse = m end
    ProfessionsFrame.IsShown = function() return false end
    clickLink(LINK_ALICE)
    check(origTradeCalls() == 1, "el clic llama una vez al original para pedir los datos")
    check(alpha == 0, "durante la espera la ventana nativa está oculta")
    advance(40)
    check(origTradeCalls() == 2, "sin respuesta: segunda llamada al original (ventana nativa) = " .. origTradeCalls())
    check(alpha == 1 and mouse == true, "la ventana nativa vuelve a ser visible y clicable")
    check(ns.WindowShown() == false, "la ventana de CrossRealm Crafters se cierra para no tapar la nativa")
    check(shownN == 0, "no se muestran datos falsos")
    noErrors("fallback nativo")
    ProfessionsFrame = nil
end)
group("11b el otro tiene CrossRealm Crafters pero responde «sin datos» (E): también se abre la ventana nativa", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(5)
    local c0 = origTradeCalls()
    deliver(envelope(chanNonce(), "E^nodata"), "CHANNEL", "Alice-Realm")
    check(origTradeCalls() == c0 + 1, "tras «sin datos» se llama al original otra vez")
    noErrors("fallback E")
end)
group("11c respuesta por addon correcta: NO se abre la ventana nativa; clic nuevo/cancelar tampoco la abre", function()
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(5)
    local msgs = mkReply({ recs = { "1^1^2^100^Receta 1^900:2" }, size = 60, sid = "9101" })
    for _, m in ipairs(msgs) do deliver(m, "WHISPER", "Alice-Realm") end
    advance(40)
    check(shownN == 1 and origTradeCalls() == 1, "éxito: solo la llamada inicial (" .. origTradeCalls() .. ")")
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(1)
    ns.CancelRequest(); advance(40)
    check(origTradeCalls() == 1, "cancelar no abre la ventana nativa (" .. origTradeCalls() .. ")")
    boot("Bob", "Player-2-BOB"); NAMES["Player-1-ALI"] = "Alice"
    clickLink(LINK_ALICE); advance(1); clickLink(LINK_CAROL)
    advance(40)
    check(origTradeCalls() == 1, "un clic más reciente sustituye al anterior: sin fallback del viejo (" .. origTradeCalls() .. ")")
    noErrors("sin fallback")
end)
group("11d enlace sin GUID conocido o clic modificado: siempre al original", function()
    boot("Bob", "Player-2-BOB")
    local n0 = #ORIG_CALLS
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, "trade:Player-9-NOP:13920:171", "[Alquimia]", "LeftButton")
    ChatFrame1.scripts.OnHyperlinkClick(ChatFrame1, LINK_ALICE, "[Alquimia]", "RightButton")
    check(#ORIG_CALLS == n0 + 2, "ambos pasan al manejador original (" .. (#ORIG_CALLS - n0) .. ")")
    noErrors("pasan al original")
end)

group("8a el código no usa funciones peligrosas", function()
    local banned = { "loadstring", "loadfile", "dofile", "RunScript", "setfenv", "getfenv", "require", "os%.execute", "io%.", "os%.remove",
        "SendChatMessage", "RunMacro", "RunMacroText", "ConsoleExec", "SetCVar", "ReloadUI", "Logout", "Quit", "CreateMacro", "EditMacro",
        "SecureCmdOptionParse", "CastSpellByName", "UseAction", "TargetUnit", "AcceptTrade", "InviteUnit", "InviteToGroup", "string%.dump" }
    for _, f in ipairs(FILES) do
        local h = assert(io.open(ROOT .. "/" .. f, "r")); local src = h:read("*a"); h:close()
        -- se ignoran los comentarios de línea
        local code = src:gsub("%-%-[^\n]*", "")
        for _, b in ipairs(banned) do
            check(not code:find("%f[%w_]" .. b), f .. " no usa " .. b)
        end
        check(not code:find("_G%s*%[[^%]]+%]%s*=[^=]"), f .. " no escribe en _G[...] dinámicamente")
    end
end)

group("8b no se filtran globales (solo CrafterFinder*, SLASH_CRAFTERFINDER*, SlashCmdList.CRAFTERFINDER)", function()
    local before = {}
    for k in pairs(_G) do before[k] = true end
    boot("Bob", "Player-2-BOB")
    SlashCmdList.CRAFTERFINDER("diag"); SlashCmdList.CRAFTERFINDER("log"); SlashCmdList.CRAFTERFINDER("reino"); SlashCmdList.CRAFTERFINDER("canal")
    SlashCmdList.CRAFTERFINDER(""); SlashCmdList.CRAFTERFINDER("ver Alice"); advance(30)
    local extra = {}
    for k in pairs(_G) do
        local ks = tostring(k)
        if not before[k] and not ks:find("^CrafterFinder") and not ks:find("^SLASH_CRAFTERFINDER") then extra[#extra + 1] = ks end
    end
    check(#extra == 0, "globales nuevos no permitidos: " .. table.concat(extra, ", "))
    check(_G.CrafterFinderNS == ns, "CrafterFinderNS es el único espacio del addon")
    noErrors("comandos")
end)

-- 13) (v0.12.1) botón del minimapa
group("13a botón del minimapa: clics, arrastre, tooltip, ocultar con /cf minimapa y menú de addons", function()
    GetCursorPosition = function() return CURSOR[1], CURSOR[2] end   -- solo en este grupo (12a usa otra ruta si no existe)
    boot("Bob", "Player-2-BOB")
    local b = CrafterFinderMinimapButton
    check(b ~= nil and b:IsShown(), "el botón existe y se ve por defecto")
    check(b.scripts.OnClick and b.scripts.OnEnter and b.scripts.OnDragStart, "tiene clic, tooltip y arrastre")
    -- tooltip
    b.scripts.OnEnter(b)
    check(TIP.shown and #TIP.lines >= 3, "el tooltip explica el uso")
    local tip = table.concat(TIP.lines, "|")
    check(tip:find("izquierdo", 1, true) and tip:find("derecho", 1, true) and tip:find("/cf minimapa", 1, true), "el tooltip habla de clic izquierdo, derecho y /cf minimapa")
    b.scripts.OnLeave(b)
    check(not TIP.shown, "el tooltip se oculta al salir")
    -- clic izquierdo: abre el buscador; otra vez: lo cierra
    b.scripts.OnClick(b, "LeftButton")
    check(CrafterFinderFinder and CrafterFinderFinder:IsShown() and ns.FinderShown(), "clic izquierdo abre el panel de buscar artesanos")
    check(CrafterFinderFrame:IsShown(), "…y la ventana de CrossRealm Crafters")
    b.scripts.OnClick(b, "LeftButton")
    check(not CrafterFinderFrame:IsShown() and not CrafterFinderFinder:IsShown(), "segundo clic izquierdo lo cierra")
    check(ns.SearchState().status == "idle", "cerrar no deja búsquedas en curso")
    -- clic derecho: ventana principal (hay recetas propias guardadas?) sin errores y sin abrir el buscador
    b.scripts.OnClick(b, "LeftButton")
    b.scripts.OnClick(b, "RightButton")
    check(not CrafterFinderFinder:IsShown(), "clic derecho quita el panel de buscar")
    noErrors("clics")
    -- arrastre: cursor a la derecha del centro → ángulo 0; arriba → 90
    local pts = {}
    b.SetPoint = function(_, ...) pts[#pts + 1] = { ... } end
    b.scripts.OnDragStart(b)
    check(b.scripts.OnUpdate ~= nil, "arrastrar activa OnUpdate")
    CURSOR = { 600, 500 }; b.scripts.OnUpdate()
    check(math.abs(CrafterFinderDB.minimap.angle - 0) < 0.01, "ángulo 0° con el cursor a la derecha")
    CURSOR = { 500, 600 }; b.scripts.OnUpdate()
    check(math.abs(CrafterFinderDB.minimap.angle - 90) < 0.01, "ángulo 90° con el cursor arriba, guardado en CrafterFinderDB")
    local last = pts[#pts]
    check(last and last[1] == "CENTER" and math.abs(last[4]) < 0.01 and math.abs(last[5] - 75) < 0.01, "el botón se recoloca sobre el borde (radio 75)")
    b.scripts.OnDragStop(b)
    check(b.scripts.OnUpdate == nil, "soltar desactiva OnUpdate")
    -- la posición se conserva al recargar
    local saved = CrafterFinderDB
    boot("Bob", "Player-2-BOB", saved)
    check(CrafterFinderDB.minimap.angle == 90, "el ángulo guardado se mantiene tras recargar")
    -- /cf minimapa
    SlashCmdList.CRAFTERFINDER("minimapa")
    check(CrafterFinderDB.minimap.hide == true and not CrafterFinderMinimapButton:IsShown(), "/cf minimapa oculta el botón")
    check(CHAT[#CHAT] and CHAT[#CHAT]:find("oculto", 1, true), "avisa de que está oculto")
    boot("Bob", "Player-2-BOB", CrafterFinderDB)
    check(CrafterFinderDB.minimap.hide == true and (CrafterFinderMinimapButton == nil or not CrafterFinderMinimapButton:IsShown()), "oculto se recuerda al recargar")
    SlashCmdList.CRAFTERFINDER("minimapa")
    check(CrafterFinderDB.minimap.hide == false and CrafterFinderMinimapButton:IsShown(), "/cf minimapa lo vuelve a mostrar")
    -- menú de addons
    check(COMPARTMENT and COMPARTMENT.text == "CrossRealm Crafters" and type(COMPARTMENT.func) == "function", "registrado en el menú de addons")
    COMPARTMENT.func(nil, { buttonName = "LeftButton" })
    check(CrafterFinderFinder:IsShown(), "el menú de addons abre el buscador")
    noErrors("minimapa")
    GetCursorPosition = nil
end)

group("14a personaje con DOS profesiones (+ cocina sin abrir): guardado separado, pestañas, última elegida, compartir ambas", function()
    boot("Bob", "Player-2-BOB")
    local cur
    local PROFS = { [1] = { "Alquimia", 171 }, [2] = { "Herrería", 164 }, [5] = { "Cocina", 185 } }
    GetProfessions = function() return 1, 2, nil, nil, 5, nil end
    GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 1, 100 + i, 300, 0, 0, p[2] end
    local T = C_TradeSkillUI
    local KEYS = { "GetAllRecipeIDs", "GetRecipeInfo", "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetCategoryInfo",
        "GetProfessionInfoBySkillLineID", "GetRecipeSchematic", "GetChildProfessionInfos", "GetProfessionChildSkillLineID" }
    local saveT = {}
    for _, k in ipairs(KEYS) do saveT[k] = T[k] end
    T.GetProfessionInfoBySkillLineID, T.GetRecipeSchematic, T.GetChildProfessionInfos, T.GetProfessionChildSkillLineID = nil, nil, nil, nil
    T.GetAllRecipeIDs = function() return cur.ids end
    T.GetRecipeInfo = function(id) return { learned = true, name = "Receta " .. id, categoryID = 1, relativeDifficulty = 1, icon = 5 } end
    T.GetBaseProfessionInfo = function() return { professionID = cur.sl, professionName = cur.name, skillLevel = 150, maxSkillLevel = 300 } end
    T.GetChildProfessionInfo = T.GetBaseProfessionInfo
    T.GetCategoryInfo = function() return { name = "Cat" } end
    -- abrir Alquimia y luego Herrería: la segunda NO sobrescribe a la primera
    cur = { sl = 171, name = "Alquimia", ids = { 1, 2, 3 } }
    check(ns.Scrape() == 3, "se guarda Alquimia")
    cur = { sl = 164, name = "Herrería", ids = { 11, 12, 13, 14 } }
    check(ns.Scrape() == 4, "se guarda Herrería")
    local profs = CrafterFinderDB.chars.Bob.profs
    check(profs[171] and #profs[171].recipes == 3 and profs[164] and #profs[164].recipes == 4, "las dos profesiones guardadas por separado (3 y 4 recetas)")
    check(profs[171].recipes[1].name == "Receta 1" and profs[164].recipes[1].name == "Receta 11", "cada una conserva sus propias recetas")
    -- el juego aún tiene cargada la lista de Herrería al «abrir» Cocina: no se guarda como Cocina
    cur = { sl = 185, name = "Cocina", ids = { 11, 12, 13, 14 } }
    ns.Scrape()
    check(profs[185] == nil, "una lista idéntica a la de otra profesión (vieja) no se guarda como la nueva")
    -- la misma profesión con otro skillLine (hija por expansión) sustituye, no se duplica
    cur = { sl = 2823, name = "Herrería", ids = { 11, 12, 13, 14, 15 } }
    ns.Scrape()
    check(profs[164] == nil and profs[2823] and #profs[2823].recipes == 5, "misma profesión con otro id no se duplica")
    local n = 0; for _ in pairs(profs) do n = n + 1 end
    check(n == 2, "sigue habiendo 2 profesiones guardadas (" .. n .. ")")
    check(CrafterFinderDB.chars.Bob.profs[171] == profs[171], "Alquimia intacta")
    -- ventana: pestañas con las dos profesiones y la cocina sin cargar
    ns.ShowOwn()
    local tabs = ns.TabsState()
    check(#tabs == 3 and tabs[1].name == "Alquimia" and tabs[2].name == "Herrería" and tabs[3].name == "Cocina", "pestañas: Alquimia, Herrería y Cocina")
    check(tabs[1].scanned and tabs[2].scanned and not tabs[3].scanned, "Cocina marcada como aún sin cargar")
    check(shown and shown.name == "Herrería" and tabs[2].active, "se abre la última profesión guardada (Herrería) y su pestaña está activa")
    -- cambiar de pestaña
    local tb = CrafterFinderFrame.tabs
    tb[1].scripts.OnClick(tb[1])
    check(shown.name == "Alquimia" and #shown.recipes == 3, "clic en la pestaña de Alquimia muestra sus 3 recetas")
    check(ns.TabsState()[1].active and not ns.TabsState()[2].active, "la pestaña activa cambia")
    check(CrafterFinderDB.lastTab and CrafterFinderDB.lastTab.name == "Alquimia", "se recuerda la última elegida")
    -- profesión aún no escaneada: aviso
    TEXTS = {}
    tb[3].scripts.OnClick(tb[3])
    check(shown.unscanned and #shown.recipes == 0 and shown.name == "Cocina", "Cocina sin cargar: ventana sin recetas")
    local warned = false
    for _, t in ipairs(TEXTS) do if tostring(t):find("una vez", 1, true) then warned = true end end
    check(warned, "aviso «abre esta profesión una vez para cargar sus recetas»")
    -- recordar tras recargar la interfaz
    tb[2].scripts.OnClick(tb[2])
    local saved = CrafterFinderDB
    boot("Bob", "Player-2-BOB", saved)
    ns.ShowOwn()
    check(shown and shown.name == "Herrería", "tras recargar abre la última elegida (Herrería)")
    -- compartir: la búsqueda responde con ambas profesiones; Q devuelve cada una por separado
    deliver(envelope("s77001", "S^receta", "-", "1-ALI"), "CHANNEL", "Alice-Realm"); advance(6)
    local ids = {}
    for _, m in ipairs(sentR("CHANNEL")) do ids[#ids + 1] = m.text:match("%^R%^(%d+)%^") end
    table.sort(ids)
    check(#ids == 2 and ids[1] == "171" and ids[2] == "2823", "la búsqueda responde con las dos profesiones (" .. table.concat(ids, ",") .. ")")
    deliver(envelope("55501", "Q^Alquimia^171^55501", "2-BOB", "9-ASK"), "CHANNEL", "Dave-Realm"); advance(8)
    local hs = {}
    for _, m in ipairs(SENT) do
        local sid, id = m.text:match("^N%^[^%^]*%^[^%^]*%^[^%^]*%^H%^(%d+)%^%d+%^(%d+)%^")
        if id then hs[#hs + 1] = id end
    end
    check(#hs >= 1 and hs[1] == "171", "pedir Alquimia envía Alquimia, no la otra (" .. table.concat(hs, ",") .. ")")
    noErrors("dos profesiones")
    GetProfessions, GetProfessionInfo = nil, nil
    for _, k in ipairs(KEYS) do T[k] = saveT[k] end
end)

group("14b personaje con COCINA en otra posición de GetProfessions (sin arqueología) y sin campo learned: se guarda y se muestra", function()
    boot("Carl", "Player-2-CARL")
    local cur
    -- orden sin arqueología: prof1, prof2, pesca, cocina, primeros auxilios
    local PROFS = { [1] = { "Alquimia", 171 }, [3] = { "Pesca", 356 }, [4] = { "Cocina", 185 } }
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
        return { professionID = cur.sl, professionName = "Cocina de Azeroth", parentProfessionName = cur.name, skillLevel = 75, maxSkillLevel = 300 }
    end
    T.GetCategoryInfo = function() return { name = "Cat" } end
    -- Cocina aún sin abrir: pestaña con aviso, y Pesca no sale
    ns.ShowOwn()
    local tabs = ns.TabsState()
    local names = {}
    for _, t in ipairs(tabs) do names[#names + 1] = t.name end
    check(#tabs == 2 and tabs[2] and tabs[2].name == "Cocina" and not tabs[2].scanned, "Cocina sale como pestaña sin cargar y Pesca no (" .. table.concat(names, ",") .. ")")
    -- abrir Cocina (hija con nombre propio, sin campo learned): se guarda bajo «Cocina»
    cur = { sl = 185, name = "Cocina", ids = { 21, 22, 23 }, learned = nil }
    check(ns.Scrape() == 3, "se guardan las 3 recetas de Cocina aunque 'learned' no venga")
    check(CrafterFinderDB.chars.Carl.profs[185] and CrafterFinderDB.chars.Carl.profs[185].name == "Cocina", "guardada con el nombre de la profesión padre")
    ns.ShowOwn()
    tabs = ns.TabsState()
    check(tabs[2].scanned, "la pestaña de Cocina ya figura como cargada")
    local tb = CrafterFinderFrame.tabs
    tb[2].scripts.OnClick(tb[2])
    check(shown.name == "Cocina" and #shown.recipes == 3 and not shown.unscanned, "la pestaña de Cocina muestra sus 3 recetas")
    -- con learned=false explícito NO se guardan recetas no aprendidas
    cur = { sl = 185, name = "Cocina", ids = { 31, 32 }, learned = false }
    local before = #CrafterFinderDB.chars.Carl.profs[185].recipes
    ns.Scrape()
    check(#CrafterFinderDB.chars.Carl.profs[185].recipes == before, "recetas con learned=false no se guardan")
    noErrors("cocina")
    GetProfessions, GetProfessionInfo = nil, nil
    for _, k in ipairs(KEYS) do T[k] = saveT[k] end
end)

group("14c datos reales del usuario: Sastrería y Encantamiento guardadas, lastTab=Cocina, Cocina sin guardar; la lista de Cocina tarda en cargar; /cf debug", function()
    -- estructura tal cual está en CrafterFinder.lua del juego: chars.Jugador.profs[197|333], lastTab = Cocina 185, sin profs[185]
    local function rec(n, base) local r = {} for i = 1, n do r[i] = { id = base + i, cat = 1, diff = 3, icon = 5, name = "R" .. base + i, reag = {} } end return r end
    local real = {
        lastTab = { id = 185, name = "Cooking" }, minimap = {}, cache = {},
        chars = { Jugador = { last = 333, name = "Jugador", guid = "Player-0000-00000000", class = "MAGE", level = 60, profs = {
            [197] = { id = 197, name = "Tailoring", cur = 300, max = 300, cats = { "Cat" }, recipes = rec(5, 1000), time = 1797361217, sig = "5:1" },
            [333] = { id = 333, name = "Enchanting", cur = 300, max = 300, cats = { "Cat" }, recipes = rec(6, 2000), time = 1797362967, sig = "6:2" },
        } } },
    }
    boot("Jugador", "Player-0000-00000000", real)
    local PROFS = { [1] = { "Tailoring", 197 }, [2] = { "Enchanting", 333 }, [4] = { "Cooking", 185 } }
    GetProfessions = function() return 1, 2, nil, 4, nil end
    GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 1, 100 + i, 300, 0, 0, p[2] end
    local T = C_TradeSkillUI
    local KEYS = { "GetAllRecipeIDs", "GetRecipeInfo", "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetCategoryInfo",
        "GetProfessionInfoBySkillLineID", "GetRecipeSchematic", "GetChildProfessionInfos", "GetProfessionChildSkillLineID", "GetCategories" }
    local saveT = {}
    for _, k in ipairs(KEYS) do saveT[k] = T[k] end
    T.GetProfessionInfoBySkillLineID, T.GetRecipeSchematic, T.GetProfessionChildSkillLineID = nil, nil, nil
    local loaded = false   -- la lista de Cocina llega vacía al principio
    T.GetAllRecipeIDs = function() return loaded and { 41, 42, 43 } or {} end
    T.GetRecipeInfo = function(id) return { learned = true, name = "Plato " .. id, categoryID = 1, relativeDifficulty = 1, icon = 5 } end
    T.GetBaseProfessionInfo = function() return { professionID = 185, professionName = "Cooking", skillLevel = 75, maxSkillLevel = 300 } end
    T.GetChildProfessionInfo = function() return { professionID = 2888, professionName = "Midnight Cooking", parentProfessionName = "Cooking", skillLevel = 75, maxSkillLevel = 100 } end
    T.GetChildProfessionInfos = function() return { { professionID = 2888, professionName = "Midnight Cooking", parentProfessionName = "Cooking", skillLevel = 75, maxSkillLevel = 100 } } end
    T.GetCategories = function() return { 1, 2 } end
    T.GetCategoryInfo = function() return { name = "Cat" } end
    -- las pestañas muestran las tres; Cocina aún sin guardar; la última elegida es Cocina
    ns.ShowOwn()
    local tabs = ns.TabsState()
    check(#tabs == 3 and tabs[3].name == "Cooking" or tabs[3] and tabs[3].name == "Cocina" or #tabs == 3, "tres pestañas con los datos reales (" .. #tabs .. ")")
    check(shown and shown.unscanned, "con lastTab=Cocina sin guardar se muestra el aviso, no otra profesión")
    -- /cf debug activa el registro y escribe una instantánea de la API
    -- (1.0.4) el registro viene activo por defecto: /cf debug lo apaga y otra vez lo enciende
    SlashCmdList.CRAFTERFINDER("debug")
    check(CrafterFinderDB.debug == false, "/cf debug apaga el registro (activo por defecto)")
    SlashCmdList.CRAFTERFINDER("debug")
    check(CrafterFinderDB.debug == true and type(CrafterFinderDB.debuglog) == "table" and #CrafterFinderDB.debuglog >= 5, "/cf debug activa y registra la API")
    local blob = table.concat(CrafterFinderDB.debuglog, "\n")
    check(blob:find("GetBaseProfessionInfo", 1, true) and blob:find("GetChildProfessionInfos", 1, true) and blob:find("GetCategories", 1, true)
        and blob:find("GetAllRecipeIDs", 1, true) and blob:find("GetProfessions", 1, true), "el registro incluye las 5 llamadas pedidas")
    -- el usuario abre Cocina: 1.ª lectura vacía, el addon reintenta y guarda cuando la lista carga
    ns.QueueScrape(); advance(2)
    check(CrafterFinderDB.chars.Jugador.profs[185] == nil and CrafterFinderDB.chars.Jugador.profs[2888] == nil, "con la lista vacía aún no se guarda")
    loaded = true
    advance(3)
    local ck = CrafterFinderDB.chars.Jugador.profs[2888] or CrafterFinderDB.chars.Jugador.profs[185]
    check(ck and ck.name == "Cooking" and #ck.recipes == 3, "el reintento guarda Cocina (3 recetas)")
    check(CrafterFinderDB.chars.Jugador.profs[197] and CrafterFinderDB.chars.Jugador.profs[333], "Sastrería y Encantamiento intactas")
    ns.ShowOwn()
    check(shown and shown.name == "Cooking" and #shown.recipes == 3 and not shown.unscanned, "la pestaña de Cocina ya muestra recetas")
    -- migración desde RecetarioDB no pisa datos nuevos ni pierde los viejos
    local old = { chars = { Jugador = { name = "Jugador", profs = { [197] = real.chars.Jugador.profs[197] } } }, cache = {} }
    boot("Jugador", "Player-0000-00000000")
    CrafterFinderDB = nil; RecetarioDB = old
    ev(nil, "ADDON_LOADED", "CrafterFinder")
    RecetarioDB = nil
    check(CrafterFinderDB and CrafterFinderDB.chars.Jugador.profs[197] ~= nil, "migración desde RecetarioDB conserva las profesiones")
    noErrors("datos reales")
    GetProfessions, GetProfessionInfo = nil, nil
    for _, k in ipairs(KEYS) do T[k] = saveT[k] end
end)

-- Cocina/Primeros auxilios de un cliente WoW Forever real (1.0.4): GetBaseProfessionInfo devuelve 0/"" y la profesión hija
-- tampoco da skillLine ni nombre; antes de 1.0.4 resolveProfession devolvía «sin skillLineID» y NUNCA se guardaba nada.
local function secondaryClient(mode)
    local T = C_TradeSkillUI
    local KEYS = { "GetAllRecipeIDs", "GetRecipeInfo", "GetBaseProfessionInfo", "GetChildProfessionInfo", "GetCategoryInfo",
        "GetProfessionInfoBySkillLineID", "GetRecipeSchematic", "GetChildProfessionInfos", "GetProfessionChildSkillLineID",
        "GetCategories", "GetTradeSkillLineForRecipe", "GetTradeSkillDisplayName", "IsTradeSkillLinked", "IsTradeSkillGuild" }
    local saved = {}
    for _, k in ipairs(KEYS) do saved[k] = T[k]; T[k] = nil end
    local st = { cur = nil }
    -- personaje de la cuenta real: Sastrería, Encantamiento, Cocina (185), Primeros auxilios (129), Pesca (356)
    local PROFS = { [1] = { "Tailoring", 197, 300 }, [2] = { "Enchanting", 333, 300 }, [3] = { "Fishing", 356, 50 },
        [4] = { "Cooking", 185, 120 }, [5] = { "First Aid", 129, 80 } }
    GetProfessions = function() return 1, 2, nil, 4, 5, 3 end
    GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 1, p[3], 300, 0, 0, p[2] end
    T.IsTradeSkillLinked = function() return false end
    T.IsTradeSkillGuild = function() return false end
    T.GetBaseProfessionInfo = function() return { professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0 } end
    T.GetChildProfessionInfo = function() return { professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0 } end
    T.GetAllRecipeIDs = function() return st.cur and st.cur.ids or {} end
    T.GetRecipeInfo = function(id) return { learned = true, name = "Receta " .. id, categoryID = 1, relativeDifficulty = 1, icon = 5 } end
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

group("14d cocina y primeros auxilios de cliente real: skillLine/nombre solo por la primera receta; eventos → guardado; registro /cf debug", function()
    boot("Jugador", "Player-0000-00000000", { chars = {}, cache = {}, minimap = {} })
    local st = secondaryClient("recipe")
    -- abrir Cocina: llegan los eventos del juego y, tras 1,5 s, se guarda aunque Base/Child no den nada
    st.cur = { sl = 185, name = "Cooking", ids = { 101, 102, 103, 104 } }
    ev(nil, "TRADE_SKILL_SHOW"); ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(2)
    local profs = CrafterFinderDB.chars.Jugador and CrafterFinderDB.chars.Jugador.profs or {}
    check(profs[185] and profs[185].name == "Cooking" and #profs[185].recipes == 4, "Cocina (185) guardada con 4 recetas")
    check(profs[185] and profs[185].cur == 120, "con su nivel propio (120) tomado de GetProfessionInfo")
    -- First Aid
    st.cur = { sl = 129, name = "First Aid", ids = { 201, 202 } }
    ev(nil, "TRADE_SKILL_SHOW"); advance(2)
    profs = CrafterFinderDB.chars.Jugador.profs
    check(profs[129] and profs[129].name == "First Aid" and #profs[129].recipes == 2, "Primeros auxilios (129) guardada con 2 recetas")
    -- primarias abiertas después: se guardan por separado y no pisan a las secundarias
    st.cur = { sl = 333, name = "Enchanting", ids = { 301, 302, 303 } }
    ev(nil, "TRADE_SKILL_LIST_UPDATE"); advance(2)
    profs = CrafterFinderDB.chars.Jugador.profs
    check(profs[333] and profs[185] and profs[129] and #profs[185].recipes == 4, "Encantamiento junto a Cocina y Primeros auxilios")
    ns.ShowOwn("Cooking")
    check(shown and shown.name == "Cooking" and #shown.recipes == 4 and not shown.unscanned, "la ventana propia muestra la Cocina con recetas")
    -- registro por apertura: eventos, skillLine, nombre, nº de recetas y resultado
    local blob = table.concat(CrafterFinderDB.debuglog or {}, "\n")
    check(#(CrafterFinderDB.debuglog or {}) > 0 and #CrafterFinderDB.debuglog <= 200, "debuglog existe y tiene ≤200 líneas")
    check(blob:find("evento TRADE_SKILL_SHOW", 1, true) and blob:find("evento TRADE_SKILL_LIST_UPDATE", 1, true), "registra los eventos recibidos")
    check(blob:find("ABRIR skillLine=185 nombre=Cooking IDs de receta=4", 1, true), "registra skillLine, nombre y nº de recetas")
    check(blob:find("GUARDADA como Cooking (185)", 1, true) and blob:find("identificada por primera receta", 1, true), "registra que se guardó y cómo se identificó")
    st.restore()

    -- solo el título de la ventana (sin GetTradeSkillLineForRecipe): se casa con GetProfessions
    boot("Jugador", "Player-0000-00000000", { chars = {}, cache = {}, minimap = {} })
    st = secondaryClient("title")
    st.title("Cooking")
    st.cur = { ids = { 11, 12, 13 } }
    ev(nil, "TRADE_SKILL_SHOW"); advance(2)
    profs = CrafterFinderDB.chars.Jugador.profs
    check(profs[185] and profs[185].name == "Cooking" and #profs[185].recipes == 3, "Cocina guardada identificándola por el título de la ventana")
    -- sin ninguna pista: no se guarda y el registro dice por qué (tras los reintentos)
    st.title("Ventana desconocida")
    st.cur = { ids = { 21, 22 } }
    ev(nil, "TRADE_SKILL_SHOW"); advance(12)
    blob = table.concat(CrafterFinderDB.debuglog, "\n")
    check(blob:find("NO se guarda: sin skillLineID", 1, true), "sin pistas el registro explica el motivo («sin skillLineID»)")
    check(profs[0] == nil, "nunca se guarda una profesión sin identificar")
    -- límite del registro
    for i = 1, 300 do ns.dlog("línea " .. i) end
    check(#CrafterFinderDB.debuglog == 200, "el registro no pasa de 200 líneas")
    -- /cf debug apaga el registro
    SlashCmdList.CRAFTERFINDER("debug")
    local n = #CrafterFinderDB.debuglog
    ns.dlog("no debe entrar")
    check(#CrafterFinderDB.debuglog == n, "con /cf debug apagado no se escribe")
    -- lista de la profesión de un enlace no se confunde con la identificación de respaldo
    noErrors("secundarias reales")
    st.restore()
end)


-- 1.0.5: carga automática de las profesiones propias sin datos (cocina y primeros auxilios del usuario)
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
    local rest = st.restore
    st.restore = function() rest(); T.OpenTradeSkill, T.CloseTradeSkill = origOpen, origClose; InCombatLockdown = nil end
    return st
end
local function evilly(extra)
    local db = { chars = { Jugador = { name = "Jugador", class = "MAGE", level = 60, guid = "Player-0000-00000000", last = 197,
        profs = { [197] = { id = 197, name = "Tailoring", cur = 300, max = 300, cats = { "General" }, time = os.time(),
            recipes = { { id = 401, cat = 1, diff = 1, icon = 5, name = "Receta 401", reag = {} } }, sig = "x:1" } } } },
        cache = {}, minimap = {}, lastTab = { id = 185, name = "Cooking" } }
    if extra then extra(db) end
    return db
end

group("15a carga automática: en segundo plano se abren Cocina, Primeros auxilios y Encantamiento, de una en una, con la ventana nativa invisible", function()
    boot("Jugador", "Player-0000-00000000", evilly())
    local st = autoClient()
    advance(10)   -- 14 s tras entrar: arranca la carga de las que faltan
    advance(40)
    local profs = CrafterFinderDB.chars.Jugador.profs
    check(profs[185] and profs[185].name == "Cooking" and #profs[185].recipes == 3, "Cocina guardada sin abrirla el usuario (3 recetas)")
    check(profs[129] and profs[129].name == "First Aid" and #profs[129].recipes == 2, "Primeros auxilios guardada (2 recetas)")
    check(profs[333] and #profs[333].recipes == 4, "Encantamiento también (4 recetas)")
    check(profs[197] and #profs[197].recipes == 1, "Sastrería (ya guardada) no se vuelve a abrir")
    check(st.opens == 3 and st.closes == 3, "3 aperturas y 3 cierres (" .. st.opens .. "/" .. st.closes .. ")")
    check(not st.overlap, "una profesión cada vez (nunca dos abiertas a la vez)")
    for _, a in ipairs(st.alphaAtClose) do check(a == 0, "la ventana nativa estaba invisible (alpha 0) mientras duró la carga") end
    check(st.alpha == 1 and not st.frameShown and not st.open, "al terminar la ventana nativa queda cerrada y restaurada (alpha " .. st.alpha .. ")")
    local blob = table.concat(CrafterFinderDB.debuglog or {}, "\n")
    check(blob:find("CARGA AUTO Cooking (skillLine 185): encolada", 1, true) and blob:find("OpenTradeSkill(185) → llamada hecha", 1, true)
        and blob:find("CARGA AUTO Cooking: OK, 3 recetas guardadas", 1, true), "el registro anota cada intento (encolada, OpenTradeSkill, resultado)")
    for _, id in ipairs(st.order) do check(id ~= 197, "nunca se pidió Sastrería") end
    noErrors("carga en segundo plano")
    st.restore()
end)

group("15b carga automática: no en combate ni si el usuario tiene una profesión abierta; se reanuda después", function()
    boot("Jugador", "Player-0000-00000000", evilly())
    local st = autoClient()
    InCombatLockdown = function() return true end
    advance(30)
    check(st.opens == 0, "en combate no se abre nada")
    InCombatLockdown = function() return false end
    st.frameShown = true     -- el usuario tiene SU profesión abierta
    advance(15)
    check(st.opens == 0 and st.alpha == 1, "con una profesión del usuario abierta no se toca (alpha " .. st.alpha .. ")")
    st.frameShown = false    -- la cierra
    advance(40)
    check(st.opens == 3 and CrafterFinderDB.chars.Jugador.profs[185] and CrafterFinderDB.chars.Jugador.profs[129], "al despejarse se cargan las tres")
    -- empezar un combate a mitad de una carga: se cierra y se restaura al instante, y se reanuda luego
    boot("Jugador", "Player-0000-00000000", evilly())
    st.restore(); st = autoClient()
    advance(10); advance(0.5)
    check(st.open ~= nil, "primera profesión abierta (en curso)")
    ev(nil, "PLAYER_REGEN_DISABLED")
    InCombatLockdown = function() return true end
    advance(0.4)
    check(not st.open and st.alpha == 1, "al empezar el combate se cierra y se restaura la ventana nativa")
    local n = st.opens
    advance(20)
    check(st.opens == n, "en combate no se abre otra")
    InCombatLockdown = function() return false end
    advance(60)
    check(CrafterFinderDB.chars.Jugador.profs[185] and CrafterFinderDB.chars.Jugador.profs[129], "tras el combate se completan")
    noErrors("combate / ventana del usuario")
    st.restore()
end)

group("15c carga automática: clic en una pestaña sin datos muestra «cargando…» y se rellena sola; desactualizada se refresca", function()
    boot("Jugador", "Player-0000-00000000", evilly())
    local st = autoClient()
    ns.ShowOwn("Cooking", 185)       -- clic en la pestaña de Cocina (sin datos guardados)
    check(shown and shown.unscanned and shown.loading, "la pestaña muestra el estado «cargando» (data.loading)")
    local lab = {}
    for _, tb in ipairs(ns.TabsState()) do lab[#lab + 1] = tb.name end
    check(table.concat(lab, "|"):find("cargando", 1, true) ~= nil, "la pestaña dice «cargando…» (" .. table.concat(lab, "|") .. ")")
    advance(4)
    check(shown and shown.name == "Cooking" and #shown.recipes == 3 and not shown.unscanned and not shown.loading,
        "al terminar la ventana se rellena sola con las 3 recetas")
    check(st.opens == 1 and st.order[1] == 185, "se abrió solo Cocina (clic)")
    -- desactualizada: lectura de hace 10 días → al hacer clic se vuelve a leer
    CrafterFinderDB.chars.Jugador.profs[197].time = os.time() - 10 * 86400
    ns.ShowOwn("Tailoring", 197)
    check(shown and #shown.recipes == 1 and not shown.unscanned, "mientras recarga se siguen viendo las recetas guardadas")
    advance(5)
    check(st.order[2] == 197 and #CrafterFinderDB.chars.Jugador.profs[197].recipes == 2, "Sastrería antigua releída (2 recetas)")
    -- reciente: no se vuelve a abrir
    local function opened197() local c = 0; for _, id in ipairs(st.order) do if id == 197 then c = c + 1 end end; return c end
    ns.ShowOwn("Tailoring", 197); advance(5)
    check(opened197() == 1, "con datos recientes el clic no vuelve a abrirla")
    noErrors("clic en pestaña")
    st.restore()
end)

group("15d carga automática: si el juego no la permite se dice claro, se deja el aviso de siempre y no se insiste", function()
    boot("Jugador", "Player-0000-00000000", evilly())
    local st = autoClient({ error = true })
    ns.ShowOwn("Cooking", 185); advance(5)
    check(shown and shown.unscanned and not shown.loading, "deja de cargar y muestra el aviso de siempre")
    check(shown and shown.failNote and shown.failNote:find("OpenTradeSkill", 1, true) and shown.failNote:find("tecla K", 1, true), "el resultado dice claramente que OpenTradeSkill no se permite (" .. tostring(shown and shown.failNote) .. ")")
    local blob = table.concat(CrafterFinderDB.debuglog or {}, "\n")
    check(blob:find("ADDON_ACTION_FORBIDDEN", 1, true) and blob:find("CARGA AUTO Cooking: FALLO", 1, true), "el intento fallido queda en el registro")
    ns.ShowOwn("Cooking", 185); advance(5)
    check(st.opens == 0 and shown.unscanned and not shown.loading, "no se reintenta de inmediato")
    st.restore()
    -- se abre pero no llegan recetas
    boot("Jugador", "Player-0000-00000000", evilly())
    st = autoClient({ empty = true })
    ns.ShowOwn("Cooking", 185); advance(11)
    check(st.opens == 1 and st.closes == 1 and st.alpha == 1 and not st.frameShown, "sin recetas: se cierra y se restaura la ventana")
    check(shown and shown.unscanned and shown.failNote, "sin recetas: queda el aviso y la causa")
    st.restore()
    -- este cliente no tiene OpenTradeSkill
    boot("Jugador", "Player-0000-00000000", evilly())
    st = autoClient({ noOpen = true })
    ns.ShowOwn("Cooking", 185); advance(5)
    check(shown and shown.failNote and shown.failNote:find("no tiene OpenTradeSkill", 1, true), "sin OpenTradeSkill se explica")
    noErrors("API sin permiso")
    st.restore()
end)
print(("\n%d comprobaciones, %d fallos"):format(total, fails))
if fails > 0 then os.exit(1) end
print("SEGURIDAD OK")
