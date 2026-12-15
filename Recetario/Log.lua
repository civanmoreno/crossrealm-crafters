-- Recetario: registro detallado de cada apertura de enlace de profesión (en SavedVariables: RecetarioDB.log).
-- Solo escribe; nunca cambia el comportamiento del addon. /rec log para activarlo, verlo o borrarlo.
local ADDON, ns = ...
local Log = {}
ns.Log = Log

local MAX_SESSIONS = 50     -- últimas N aperturas
local MAX_LINES = 400       -- líneas por apertura
local WATCHDOG = 30         -- si nadie decide en 30 s, se cierra como fallo
local GRACE = 1.5           -- segundos extra tras la decisión para recoger eventos tardíos

local EVENTS = { "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_DATA_SOURCE_CHANGING", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_DETAILS_UPDATE",
    "TRADE_SKILL_NAME_UPDATE", "TRADE_SKILL_FILTER_UPDATE", "TRADE_SKILL_CRAFTING_REAGENT_BONUS_TEXT_UPDATE",
    "SKILL_LINES_CHANGED", "UPDATE_TRADESKILL_RECAST", "CRAFTING_DETAILS_UPDATE",
    "UI_ERROR_MESSAGE", "UI_INFO_MESSAGE", "CHAT_MSG_SYSTEM", "CHAT_MSG_ADDON_LOGGED",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "LUA_WARNING", "PLAYER_ENTERING_WORLD" }

local cur            -- sesión (apertura) actual o la última
local frame
local registered = {}

local function safe(v)
    local ok, s = pcall(function() return tostring(v) end)
    if not ok then return "<valor protegido>" end
    s = s:gsub("[\r\n]", " ")
    if #s > 400 then s = s:sub(1, 400) .. "…(+" .. (#s - 400) .. ")" end
    return s
end
Log.safe = safe

local function nowDate(fmt)
    local d = date or (os and os.date)
    return d and d(fmt) or "?"
end

local function cfg()
    local db = RecetarioDB
    if not db then return nil end
    db.log = db.log or {}
    return db.log
end

function Log.IsOn()
    local db = RecetarioDB
    return db ~= nil and db.logOn ~= false      -- activado por defecto
end

local function accepting() return cur and (cur.open or cur.grace) end

function Log.Active() return accepting() and true or false end

function Log.Add(text)
    local s = cur
    if not (s and (s.open or s.grace)) then return end
    local n = #s.lines
    if n >= MAX_LINES then
        if n == MAX_LINES then s.lines[n + 1] = "… límite de " .. MAX_LINES .. " líneas alcanzado; el resto no se guarda" end
        return
    end
    local el = (GetTime and (GetTime() - (s.t0 or 0))) or 0
    s.lines[n + 1] = ("+%.2fs %s"):format(el, safe(text))
end

local function addf(fmt, ...)
    local args = { ... }
    for i = 1, select("#", ...) do args[i] = safe(args[i]) end
    Log.Add(fmt:format(unpack(args, 1, select("#", ...))))
end
Log.Addf = addf

local function unregisterAll()
    if frame then pcall(frame.UnregisterAllEvents, frame) end
    registered = {}
end

local function registerAll()
    if not frame then return end
    for _, e in ipairs(EVENTS) do
        if not registered[e] and pcall(frame.RegisterEvent, frame, e) then registered[e] = true end
    end
end

function Log.OnEvent(_, event, ...)
    if not accepting() then return end
    local args = {}
    for i = 1, select("#", ...) do args[#args + 1] = safe((select(i, ...))) end
    Log.Add("EVENTO " .. event .. (#args > 0 and (" (" .. table.concat(args, ", ") .. ")") or ""))
end

-- Estado de la API de profesiones y de los marcos de Blizzard en este instante.
function Log.Snapshot(tag, skillLine)
    if not accepting() then return end
    local T = C_TradeSkillUI
    local parts = { "ESTADO " .. tag }
    local function try(name, fn)
        if not (T and T[name]) then parts[#parts + 1] = name .. "=NO EXISTE"; return end
        local ok, r = pcall(fn)
        parts[#parts + 1] = name .. "=" .. (ok and safe(r) or ("ERROR " .. safe(r)))
    end
    try("IsTradeSkillLinked", function() return T.IsTradeSkillLinked() end)
    try("IsTradeSkillReady", function() return T.IsTradeSkillReady() end)
    try("IsTradeSkillGuild", function() return T.IsTradeSkillGuild() end)
    try("GetTradeSkillDisplayName", function() return T.GetTradeSkillDisplayName(skillLine or 0) end)
    try("GetChildProfessionInfo", function()
        local b = T.GetChildProfessionInfo()
        return b and (safe(b.professionID) .. "/" .. safe(b.professionName)) or "nil"
    end)
    try("GetBaseProfessionInfo", function()
        local b = T.GetBaseProfessionInfo()
        return b and (safe(b.professionID) .. "/" .. safe(b.professionName) .. " " .. safe(b.skillLevel) .. "/" .. safe(b.maxSkillLevel)) or "nil"
    end)
    try("GetAllRecipeIDs", function()
        local ids = T.GetAllRecipeIDs() or {}
        local learned = 0
        for _, id in ipairs(ids) do
            local i = T.GetRecipeInfo and T.GetRecipeInfo(id)
            if i and i.learned then learned = learned + 1 end
        end
        return #ids .. " (aprendidas " .. learned .. ")"
    end)
    for _, n in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
        local fr = _G[n]
        local st = "no existe"
        if fr then
            local ok, shown = pcall(fr.IsShown, fr)
            st = ok and (shown and "visible" or "oculta") or "?"
            local okA, a = pcall(fr.GetAlpha, fr)
            if okA then st = st .. " alpha=" .. safe(a) end
        end
        parts[#parts + 1] = n .. "=" .. st
    end
    Log.Add(table.concat(parts, " | "))
    Log.Levels(tag, skillLine or (cur and cur.skillLine))
end

-- Nivel actual / máximo de la profesión del enlace (según la API en este instante) y de la propia
-- en esa misma profesión (guardada por Recetario y según la API). Sirve para ver si el nivel influye.
function Log.Levels(tag, skillLine)
    if not accepting() then return end
    local T = C_TradeSkillUI
    local sl = tonumber(skillLine)
    local function lv(i) return i and (safe(i.skillLevel) .. "/" .. safe(i.maxSkillLevel)) or "nil" end
    local function get(name, ...)
        if not (T and T[name]) then return nil end
        local ok, r = pcall(T[name], ...)
        return ok and type(r) == "table" and r or nil
    end
    local parts = { "NIVEL " .. tostring(tag) .. " (profesión del enlace, skillLine=" .. safe(sl) .. ")" }
    parts[#parts + 1] = "BySkillLineID=" .. lv(sl and get("GetProfessionInfoBySkillLineID", sl))
    parts[#parts + 1] = "Child=" .. lv(get("GetChildProfessionInfo"))
    parts[#parts + 1] = "Base=" .. lv(get("GetBaseProfessionInfo"))
    local mine = "no guardada"
    local db = RecetarioDB
    local me = UnitName and UnitName("player")
    if db and db.chars and me then
        for k, c in pairs(db.chars) do
            if tostring(k):match("^[^-]+") == me and c.profs then
                for _, p in pairs(c.profs) do
                    if sl and p.id == sl then mine = safe(p.cur) .. "/" .. safe(p.max) .. " (guardada)" end
                end
            end
        end
    end
    parts[#parts + 1] = "MÍA(guardada)=" .. mine
    if GetProfessions and GetProfessionInfo then
        local ok, list = pcall(function() return { GetProfessions() } end)
        if ok then
            for _, idx in pairs(list) do
                local ok2, n, _, rank, maxr, _, _, line = pcall(GetProfessionInfo, idx)
                if ok2 and n and line == sl then parts[#parts + 1] = "MÍA(GetProfessionInfo)=" .. safe(rank) .. "/" .. safe(maxr) end
            end
        end
    end
    Log.Add(table.concat(parts, " | "))
end

-- ¿Parece conectado / del mismo reino? Consulta todas las fuentes que el cliente puede tener.
local function stripRealm(n) return (tostring(n or ""):match("^[^-]+")) end

local function presence(s, name, realm)
    local myRealm, myNorm
    if GetRealmName then local ok, r = pcall(GetRealmName); if ok then myRealm = r end end
    if GetNormalizedRealmName then local ok, r = pcall(GetNormalizedRealmName); if ok then myNorm = r end end
    local same = "desconocido"
    if realm ~= nil then
        if realm == "" then same = "sí (reino vacío = el mío)"
        elseif realm == myRealm or realm == myNorm then same = "sí"
        else same = "no (" .. safe(realm) .. ")" end
    end
    s.mismoReino = same
    addf("REINO: del jugador=%s | mío=%s (normalizado %s) | ¿mismo reino?=%s", realm, myRealm, myNorm, same)
    if not name or name == "" then
        s.conectado = "desconocido (el cliente no conoce el nombre de ese GUID)"
        Log.Add("PRESENCIA: el cliente no tiene al jugador en caché (GetPlayerInfoByGUID sin nombre) → probablemente desconectado o nunca visto en esta sesión")
        return
    end
    local online, known = nil, false
    local function note(src, val, detail)
        known = true
        addf("PRESENCIA %s → %s%s", src, val, detail and (" (" .. detail .. ")") or "")
        if val == true or val == "conectado" then online = true elseif online == nil then online = false end
    end
    local unit = (realm and realm ~= "") and (name .. "-" .. realm) or name
    if UnitExists then
        local ok, ex = pcall(UnitExists, unit)
        if ok and ex then
            local okc, c = pcall(UnitIsConnected, unit)
            note("UnitExists/UnitIsConnected", okc and c and true or false, "unit=" .. unit)
        else
            addf("PRESENCIA UnitExists(%s) → %s (no está en grupo/objetivo/rango)", unit, ex)
        end
    end
    if C_FriendList and C_FriendList.GetFriendInfo then
        local ok, fi = pcall(C_FriendList.GetFriendInfo, name)
        if ok and fi then note("lista de amigos", fi.connected and true or false, "área=" .. safe(fi.area))
        else Log.Add("PRESENCIA lista de amigos → no es amigo") end
    end
    if GetNumGuildMembers and GetGuildRosterInfo and IsInGuild and IsInGuild() then
        local okn, total = pcall(GetNumGuildMembers)
        local found = false
        if okn and total then
            for i = 1, math.min(total, 2000) do
                local ok, gname, _, _, glevel, _, zone, _, _, gonline = pcall(GetGuildRosterInfo, i)
                if ok and gname and stripRealm(gname) == name then
                    found = true
                    note("hermandad", gonline and true or false, "nivel=" .. safe(glevel) .. " zona=" .. safe(zone))
                    break
                end
            end
        end
        if not found then Log.Add("PRESENCIA hermandad → no está en la lista") end
    end
    if UnitInParty and UnitInRaid then
        local ok1, p = pcall(UnitInParty, unit)
        local ok2, r = pcall(UnitInRaid, unit)
        addf("PRESENCIA grupo=%s banda=%s", ok1 and p, ok2 and r)
    end
    if known then s.conectado = online and "sí" or "no"
    else s.conectado = "desconocido (ni grupo, ni amigos, ni hermandad: no se puede saber)" end
    Log.Add("PRESENCIA resumen: ¿parece conectado? = " .. s.conectado)
end

-- Empieza el registro de una apertura. Devuelve true si se está registrando.
function Log.Begin(link, text, button)
    if not Log.IsOn() or type(link) ~= "string" or not link:find("^trade:") then return false end
    local c = cfg()
    if not c then return false end
    if cur and cur.open then Log.End("FALLO", "superado por un clic nuevo antes de decidir") end
    local db = RecetarioDB
    db.logSeq = (db.logSeq or 0) + 1
    local s = {
        n = db.logSeq, fecha = nowDate("%Y-%m-%d %H:%M:%S"), version = ns.version or "?",
        enlace = safe(link), texto = safe(text), boton = safe(button), t0 = GetTime and GetTime() or 0,
        lines = {}, open = true,
    }
    local list = c
    list[#list + 1] = s
    while #list > MAX_SESSIONS do table.remove(list, 1) end
    cur = s
    registerAll()
    local fields = {}
    for part in (link .. ":"):gmatch("(.-):") do fields[#fields + 1] = part end
    s.campos = fields
    addf("APERTURA #%s %s (Recetario v%s) botón=%s", s.n, s.fecha, s.version, button)
    addf("ENLACE CRUDO (hipervínculo): %s", link)
    addf("TEXTO COMPLETO del enlace: %s", text)
    for i, f in ipairs(fields) do addf("  campo %d = %s", i, f) end
    if fields[5] or fields[6] then
        s.nivelEnlace = safe(fields[5]) .. "/" .. safe(fields[6])
        addf("NIVEL/RANGO que trae el enlace (campos 5/6): %s", s.nivelEnlace)
    else
        Log.Add("NIVEL/RANGO: el enlace NO trae nivel ni rango (solo GUID, spellID y skillLineID); se leerá de la API")
    end
    if IsModifiedClick then addf("modificadores: IsModifiedClick=%s", select(2, pcall(IsModifiedClick))) end
    C_Timer.After(WATCHDOG, function()
        if s.open and cur == s then Log.End("FALLO", "sin decisión tras " .. WATCHDOG .. " s (ningún camino llegó a decidir)") end
    end)
    Log.Snapshot("al hacer clic")
    C_Timer.After(1, function() Log.Snapshot("+1s") end)
    C_Timer.After(4, function() Log.Snapshot("+4s") end)
    return true
end

-- Datos del dueño del enlace.
function Log.Player(guid, target, hint, skillLine, spellID)
    local s = cur
    if not (s and s.open) then return end
    s.guid, s.jugador, s.profesion, s.skillLine, s.spellID = guid, target, hint, skillLine, spellID
    addf("DUEÑO: nombre=%s GUID=%s profesión(texto)=%s skillLineID=%s spellID=%s", target, guid, hint, skillLine, spellID)
    Log.Levels("al identificar el enlace", skillLine)
    if not (guid and GetPlayerInfoByGUID) then Log.Add("GetPlayerInfoByGUID no disponible o sin GUID"); return end
    local r = { pcall(GetPlayerInfoByGUID, guid) }
    if not r[1] then addf("GetPlayerInfoByGUID(%s) → ERROR %s", guid, r[2]); return end
    local name, realm = r[7], r[8]
    addf("GetPlayerInfoByGUID(%s) → clase=%s(%s) raza=%s(%s) sexo=%s nombre=%s reino=%s", guid, r[2], r[3], r[4], r[5], r[6], name, realm)
    s.nombre = name
    presence(s, name, realm)
end

-- Decisión final: result = "ÉXITO" | "FALLO" | "IGNORADO".
function Log.End(result, why)
    local s = cur
    if not (s and s.open) then return end
    s.resultado, s.motivo = result, why
    s.duracion = (GetTime and (GetTime() - (s.t0 or 0))) or 0
    Log.Levels("en la decisión", s.skillLine)
    Log.Add(("DECISIÓN FINAL: %s — %s (duración %.2fs)"):format(result, safe(why), s.duracion))
    s.open = false
    s.grace = true
    C_Timer.After(GRACE, function()
        s.grace = false
        if cur == s then unregisterAll() end
    end)
end

--------------------------------------------------------------------------
-- Comando /rec log
--------------------------------------------------------------------------
local function say(m) if ns.Say then ns.Say(m) else DEFAULT_CHAT_FRAME:AddMessage(m) end end
local function chatLine(l) DEFAULT_CHAT_FRAME:AddMessage("|cff99ccff" .. tostring(l):gsub("|", "||") .. "|r") end

local FILE = "WTF/Account/<CUENTA>/SavedVariables/Recetario.lua → tabla [\"log\"]"

local function status()
    local list = RecetarioDB and RecetarioDB.log or {}
    say(("Recetario log: %s · %d aperturas guardadas (máx. %d). Archivo (tras /reload o salir): %s"):format(
        Log.IsOn() and "ACTIVADO" or "DESACTIVADO", #list, MAX_SESSIONS, FILE))
end

function Log.Command(arg)
    arg = (arg or ""):lower()
    local cmd, rest = arg:match("^(%S*)%s*(.-)$")
    local db = RecetarioDB
    if not db then return end
    if cmd == "" or cmd == "toggle" then
        db.logOn = not Log.IsOn()
        say("Recetario log " .. (db.logOn and "ACTIVADO" or "DESACTIVADO"))
        status()
    elseif cmd == "on" or cmd == "activar" then
        db.logOn = true; status()
    elseif cmd == "off" or cmd == "desactivar" then
        db.logOn = false; status()
    elseif cmd == "borrar" or cmd == "clear" then
        db.log = {}; db.logSeq = 0; cur = nil
        say("Recetario log: borrado")
    elseif cmd == "estado" or cmd == "status" then
        status()
    elseif cmd == "ver" or cmd == "view" then
        local list = db.log or {}
        if #list == 0 then say("Recetario log: vacío"); return end
        local n = tonumber(rest)
        local s = list[#list]
        if n then
            s = nil
            for _, x in ipairs(list) do if x.n == n then s = x end end
            if not s then say("Recetario log: no existe la apertura #" .. n); return end
        end
        say(("Recetario log #%s (%s) %s — %s"):format(s.n, s.fecha, safe(s.resultado or "en curso"), safe(s.motivo or "")))
        local first = math.max(1, #s.lines - 39)
        if first > 1 then chatLine("… (" .. (first - 1) .. " líneas anteriores en el archivo)") end
        for i = first, #s.lines do chatLine(s.lines[i]) end
    else
        say("Recetario log: /rec log (activar/desactivar) · on · off · ver [nº] · borrar · estado")
    end
end

-- Los eventos se registran solo mientras hay una apertura en curso.
frame = CreateFrame("Frame")
frame:SetScript("OnEvent", Log.OnEvent)

-- Registro de llamadas del juego que abren el enlace (no cambian nada: son hooks seguros).
local function hookCall(tbl, tname, fname)
    if hooksecurefunc and tbl and type(tbl[fname]) == "function" then
        pcall(hooksecurefunc, tbl, fname, function(...)
            if not accepting() then return end
            local a = {}
            for i = 1, select("#", ...) do a[#a + 1] = safe((select(i, ...))) end
            Log.Add("LLAMADA DEL JUEGO " .. tname .. "." .. fname .. "(" .. table.concat(a, ", ") .. ")")
        end)
    end
end
if C_TradeSkillUI then
    for _, n in ipairs({ "OpenTradeSkill", "CloseTradeSkill", "ViewLinkedProfession", "OpenTradeSkillLink" }) do
        hookCall(C_TradeSkillUI, "C_TradeSkillUI", n)
    end
end
if hooksecurefunc and type(SetItemRef) == "function" then
    pcall(hooksecurefunc, "SetItemRef", function(link)
        if accepting() and type(link) == "string" and link:find("^trade:") then Log.Add("LLAMADA DEL JUEGO SetItemRef(" .. safe(link) .. ")") end
    end)
end
