-- Recetario: datos, captura de recetas propias y protocolo por mensajes ocultos de addon.
local ADDON, ns = ...
_G.RecetarioNS = ns

ns.PREFIX = "Recetario"
local PAYLOAD = 225      -- bytes de datos por mensaje (límite 255 incluyendo el prefijo)
local SEND_INTERVAL = 0.25
local REPLY_TIMEOUT = 5
local STALL_TIMEOUT = 15

local es = (GetLocale() or ""):sub(1, 2) == "es"
local L = es and {
    LOADING = "Recetario: recibiendo recetas de %s… (%d/%d)",
    LOADED = "Recetario: recibidas %d recetas de %s.",
    NO_ADDON = "Recetario: %s no responde (¿no tiene el addon?). Se abre la ventana normal del juego.",
    NO_DATA = "Recetario: %s aún no ha abierto su profesión con el addon. Se abre la ventana normal del juego.",
    NO_OWN = "Recetario: abre una de tus profesiones para guardar tus recetas.",
    SAVED = "Recetario: guardadas %d recetas de %s.",
    HELP = "Recetario: /rec (mis recetas) · /rec ver Nombre",
} or {
    LOADING = "Recetario: receiving recipes from %s… (%d/%d)",
    LOADED = "Recetario: received %d recipes from %s.",
    NO_ADDON = "Recetario: %s did not answer (no addon?). Opening the default game window.",
    NO_DATA = "Recetario: %s has not opened their profession with the addon yet. Opening the default game window.",
    NO_OWN = "Recetario: open one of your professions to save your recipes.",
    SAVED = "Recetario: saved %d recipes of %s.",
    HELP = "Recetario: /rec (my recipes) · /rec view Name",
}
ns.L = L

local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffff00" .. msg .. "|r") end
ns.Say = say

local db
local function myKey() return UnitName("player") end

--------------------------------------------------------------------------
-- Captura de recetas propias
--------------------------------------------------------------------------
local function clean(s) return (tostring(s or ""):gsub("[%^~|\n\r]", " ")) end

function ns.Scrape()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
    if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return end
    if T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return end
    local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    if not (base and base.professionID) then return end

    local ids = T.GetAllRecipeIDs() or {}
    local cats, catIndex, recipes = {}, {}, {}
    for _, rid in ipairs(ids) do
        local info = T.GetRecipeInfo(rid)
        if info and info.learned and info.name then
            local cname = "?"
            if info.categoryID and T.GetCategoryInfo then
                local ci = T.GetCategoryInfo(info.categoryID)
                if ci and ci.name then cname = ci.name end
            end
            cname = clean(cname)
            if not catIndex[cname] then
                cats[#cats + 1] = cname
                catIndex[cname] = #cats
            end
            local reag = {}
            local ok, schem = pcall(T.GetRecipeSchematic, rid, false)
            if ok and schem and schem.reagentSlotSchematics then
                for _, slot in ipairs(schem.reagentSlotSchematics) do
                    local basic = not (Enum and Enum.CraftingReagentType) or slot.reagentType == Enum.CraftingReagentType.Basic
                    local r = slot.reagents and slot.reagents[1]
                    if basic and r and r.itemID and #reag < 8 then
                        reag[#reag + 1] = { r.itemID, slot.quantityRequired or 1 }
                    end
                end
            end
            recipes[#recipes + 1] = {
                id = rid, cat = catIndex[cname], diff = info.relativeDifficulty or 0,
                icon = info.icon or 0, name = clean(info.name), reag = reag,
            }
        end
    end
    if #recipes == 0 then return end
    table.sort(recipes, function(a, b)
        if a.cat ~= b.cat then return a.cat < b.cat end
        return a.name < b.name
    end)

    local _, class = UnitClass("player")
    local me = db.chars[myKey()] or { profs = {} }
    db.chars[myKey()] = me
    me.name, me.class, me.level = UnitName("player"), class, UnitLevel("player")
    me.guid = UnitGUID("player")
    me.profs[base.professionID] = {
        id = base.professionID, name = clean(base.professionName or "?"),
        cur = base.skillLevel or 0, max = base.maxSkillLevel or 0,
        cats = cats, recipes = recipes, time = time(),
    }
    me.last = base.professionID
    ns.lastSaved = #recipes
    return #recipes, base.professionName
end

local scrapeQueued
function ns.QueueScrape()
    if scrapeQueued then return end
    scrapeQueued = true
    C_Timer.After(1.5, function()
        scrapeQueued = false
        local n, name = ns.Scrape()
        if n and not ns.announced then
            ns.announced = true
            say(L.SAVED:format(n, name or "?"))
        end
    end)
end

--------------------------------------------------------------------------
-- Serialización
--------------------------------------------------------------------------
local function split(s, sep)
    local out, pos = {}, 1
    while true do
        local i = s:find(sep, pos, true)
        if not i then out[#out + 1] = s:sub(pos); break end
        out[#out + 1] = s:sub(pos, i - 1)
        pos = i + #sep
    end
    return out
end

local function encodeRecipes(p)
    local rec = {}
    for i, r in ipairs(p.recipes) do
        local rg = {}
        for _, x in ipairs(r.reag) do rg[#rg + 1] = x[1] .. ":" .. x[2] end
        rec[i] = table.concat({ r.id, r.cat, r.diff, r.icon, r.name, table.concat(rg, ",") }, "^")
    end
    return table.concat(rec, "~")
end

local function decodeRecipes(str)
    local out = {}
    for _, rs in ipairs(split(str, "~")) do
        local f = split(rs, "^")
        if #f >= 5 then
            local reag = {}
            if f[6] and f[6] ~= "" then
                for _, x in ipairs(split(f[6], ",")) do
                    local item, n = x:match("^(%d+):(%d+)$")
                    if item then reag[#reag + 1] = { tonumber(item), tonumber(n) } end
                end
            end
            out[#out + 1] = {
                id = tonumber(f[1]), cat = tonumber(f[2]) or 1, diff = tonumber(f[3]) or 0,
                icon = tonumber(f[4]) or 0, name = f[5], reag = reag,
            }
        end
    end
    return out
end

--------------------------------------------------------------------------
-- Envío con cola (evita el límite de mensajes de addon)
--------------------------------------------------------------------------
local queue, ticker = {}, nil
local function send(text, target)
    local fn = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    return fn(ns.PREFIX, text, "WHISPER", target)
end

local function pump()
    local item = queue[1]
    if not item then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    local ok, r = pcall(send, item.text, item.target)
    local throttled = (ok and (r == false or r == 3 or r == 8))
    if ok and not throttled then
        table.remove(queue, 1)
    elseif not ok then
        table.remove(queue, 1)
    else
        item.tries = (item.tries or 0) + 1
        if item.tries > 20 then table.remove(queue, 1) end
    end
end

local function enqueue(text, target)
    queue[#queue + 1] = { text = text, target = target }
    if not ticker then ticker = C_Timer.NewTicker(SEND_INTERVAL, pump) end
end

local function pickProfession(me, hint)
    if not me then return end
    if hint and hint ~= "" then
        for _, p in pairs(me.profs) do
            if p.name:lower() == hint:lower() then return p end
        end
    end
    return me.profs[me.last or 0] or next(me.profs) and select(2, next(me.profs))
end

local function sendProfession(target, hint)
    local me = db.chars[myKey()]
    local p = pickProfession(me, hint)
    if not p then enqueue("E^nodata", target); return end
    local data = encodeRecipes(p)
    local n = math.max(1, math.ceil(#data / PAYLOAD))
    local sid = tostring(math.random(1000, 9999))
    enqueue(table.concat({ "H", sid, n, p.id, p.name, p.cur, p.max, me.level or 0, me.class or "",
        #p.recipes, table.concat(p.cats, "~") }, "^"), target)
    for i = 1, n do
        enqueue("D^" .. sid .. "^" .. i .. "^" .. data:sub((i - 1) * PAYLOAD + 1, i * PAYLOAD), target)
    end
end

--------------------------------------------------------------------------
-- Recepción
--------------------------------------------------------------------------
local pending = {}   -- [nombre] = { t = tiempo, got = false }
local sessions = {}  -- [nombre] = { sid, n, parts, count, hdr }

local function shortName(full) return (full or ""):match("^[^-]+") or full end

-- fallback: función que abre el comportamiento normal del juego si no hay datos
function ns.Request(target, hint, fallback)
    if not target or target == "" then return end
    if shortName(target) == UnitName("player") then
        ns.ShowOwn(hint); return
    end
    local key = shortName(target)
    local cached = db.cache[key]
    if cached then ns.ShowData(target, cached) end
    local entry = { t = GetTime(), got = false, fallback = (not cached) and fallback or nil }
    pending[key] = entry
    local ok = pcall(send, "Q^" .. (hint or ""), target)
    C_Timer.After(REPLY_TIMEOUT, function()
        if pending[key] == entry and not entry.got then
            pending[key] = nil
            if not cached then
                say(L.NO_ADDON:format(key))
                if entry.fallback then entry.fallback() end
            end
        end
    end)
    return ok
end

local function finish(sender, s)
    local key = shortName(sender)
    local data = {
        id = s.hdr.id, name = s.hdr.name, cur = s.hdr.cur, max = s.hdr.max, level = s.hdr.level,
        class = s.hdr.class, cats = s.hdr.cats, recipes = decodeRecipes(table.concat(s.parts)),
        time = time(), owner = shortName(sender),
    }
    db.cache[key] = data
    sessions[sender] = nil
    pending[key] = nil
    say(L.LOADED:format(#data.recipes, shortName(sender)))
    ns.ShowData(sender, data)
end

local function onMessage(text, sender)
    local kind = text:sub(1, 1)
    if kind == "Q" then
        sendProfession(sender, text:sub(3))
    elseif kind == "E" then
        local p = pending[shortName(sender)]
        if p then p.got = true end
        pending[shortName(sender)] = nil
        say(L.NO_DATA:format(shortName(sender)))
        if p and p.fallback then p.fallback() end
    elseif kind == "H" then
        local f = split(text, "^")
        local n = tonumber(f[3])
        if not n or n < 1 or n > 2000 then return end
        local p = pending[shortName(sender)]
        if p then p.got = true end
        sessions[sender] = {
            sid = f[2], n = n, parts = {}, count = 0, t = GetTime(),
            hdr = { id = tonumber(f[4]), name = f[5] or "?", cur = tonumber(f[6]) or 0, max = tonumber(f[7]) or 0,
                level = tonumber(f[8]) or 0, class = f[9], total = tonumber(f[10]) or 0, cats = split(f[11] or "", "~") },
        }
        say(L.LOADING:format(shortName(sender), 0, n))
        local sid = f[2]
        C_Timer.After(STALL_TIMEOUT, function()
            local s = sessions[sender]
            if s and s.sid == sid and s.count < s.n and GetTime() - s.t >= STALL_TIMEOUT then sessions[sender] = nil end
        end)
    elseif kind == "D" then
        local sid, i, payload = text:match("^D%^([^%^]*)%^(%d+)%^(.*)$")
        local s = sessions[sender]
        if not (s and s.sid == sid) then return end
        i = tonumber(i)
        if i < 1 or i > s.n or s.parts[i] then return end
        s.parts[i] = payload
        s.count = s.count + 1
        s.t = GetTime()
        if s.count == s.n then
            finish(sender, s)
        elseif s.count % 20 == 0 then
            say(L.LOADING:format(shortName(sender), s.count, s.n))
        end
    end
end

--------------------------------------------------------------------------
-- Clic en un enlace de profesión de otro jugador
--------------------------------------------------------------------------
-- Interceptación segura: en lugar de hooksecurefunc (que no puede cancelar nada) se
-- envuelve el script OnHyperlinkClick de cada ventana de chat. Los enlaces que no son
-- de profesión (o con Mayús/Ctrl/Alt, o clic derecho) pasan intactos al manejador original.
-- Nunca se toca ProfessionsFrame ni se oculta ningún marco de Blizzard.
local function parseTradeLink(link, text)
    local guid
    for part in link:gmatch("[^:]+") do
        if part:find("^Player%-") then guid = part; break end
    end
    if not guid then return end
    local _, _, _, _, _, name, realm = GetPlayerInfoByGUID(guid)
    if not name or name == "" then return end
    local target = (realm and realm ~= "") and (name .. "-" .. realm) or name
    local hint = type(text) == "string" and text:match("%[(.-)%]") or nil
    return target, hint
end

-- true si el clic queda atendido por Recetario (no se llama al original)
local function handleTradeLink(link, text, button, fallback)
    if type(link) ~= "string" or not link:find("^trade:") then return false end
    if button ~= "LeftButton" or (IsModifiedClick and IsModifiedClick()) then return false end
    local target, hint = parseTradeLink(link, text)
    if not target then return false end
    if shortName(target) == UnitName("player") then
        local me = db and db.chars[myKey()]
        if pickProfession(me, hint) then ns.ShowOwn(hint); return true end
        return false -- aún sin datos propios: comportamiento normal del juego
    end
    ns.Request(target, hint, fallback)
    return true
end

local function wrapChatFrame(cf)
    if not cf or cf.recetarioWrapped or not cf.GetScript then return end
    local orig = cf:GetScript("OnHyperlinkClick")
    if not orig then return end
    cf.recetarioWrapped = true
    cf:SetScript("OnHyperlinkClick", function(self, link, text, button, ...)
        local ok, handled = pcall(handleTradeLink, link, text, button, function()
            pcall(orig, self, link, text, button)
        end)
        if ok and handled then return end
        return orig(self, link, text, button, ...)
    end)
end

local function wrapAllChatFrames()
    for i = 1, (NUM_CHAT_FRAMES or 10) + 10 do
        wrapChatFrame(_G["ChatFrame" .. i])
    end
end

--------------------------------------------------------------------------
-- Eventos y comandos
--------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("TRADE_SKILL_SHOW")
f:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
f:RegisterEvent("SKILL_LINES_CHANGED")
f:RegisterEvent("CHAT_MSG_ADDON")
f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
    if event == "ADDON_LOADED" then
        if a1 == ADDON then
            RecetarioDB = RecetarioDB or {}
            db = RecetarioDB
            db.chars = db.chars or {}
            db.cache = db.cache or {}
            ns.db = db
        end
    elseif event == "PLAYER_LOGIN" then
        local reg = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        reg(ns.PREFIX)
        local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
        ns.version = (getMeta and getMeta(ADDON, "Version")) or "?"
        say("Recetario v" .. ns.version .. " cargado")
        C_Timer.After(6, ns.QueueScrape)
        wrapAllChatFrames()
        if hooksecurefunc and FCF_OpenTemporaryWindow then
            hooksecurefunc("FCF_OpenTemporaryWindow", function() C_Timer.After(0, wrapAllChatFrames) end)
        end
        C_Timer.After(3, wrapAllChatFrames)
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "SKILL_LINES_CHANGED" then
        ns.QueueScrape()
    elseif event == "CHAT_MSG_ADDON" then
        if a1 == ns.PREFIX and a3 == "WHISPER" and a2 then
            xpcall(function() onMessage(a2, a4) end, geterrorhandler())
        end
    end
end)

SLASH_RECETARIO1 = "/recetario"
SLASH_RECETARIO2 = "/rec"
SlashCmdList.RECETARIO = function(msg)
    msg = strtrim(msg or "")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower()
    if not cmd then
        ns.ShowOwn()
    elseif (cmd == "ver" or cmd == "view") and rest ~= "" then
        ns.Request(rest)
    else
        say(L.HELP)
    end
end

function ns.ShowOwn(hint)
    local me = db.chars[myKey()]
    local p = pickProfession(me, hint)
    if not p then say(L.NO_OWN); return end
    local data = {
        id = p.id, name = p.name, cur = p.cur, max = p.max, level = me.level, class = me.class,
        cats = p.cats, recipes = p.recipes, owner = me.name,
    }
    ns.ShowData(me.name, data)
end
