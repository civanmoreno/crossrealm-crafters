-- CrossRealm Crafters: data, capture of your own recipes and the hidden addon-message protocol.
local ADDON, ns = ...
_G.CrossRealmCraftersNS = ns

ns.PREFIX = "CRCrafters"
local PAYLOAD = 225      -- data bytes per message (limit is 255 including the prefix)
local SEND_INTERVAL = 0.3   -- ~3.3 messages/s (≈750 B/s): below the ChatThrottleLib limit (800 B/s)
local REPLY_TIMEOUT = 5
local STALL_TIMEOUT = 15
-- Safety limits: everything that arrives over the network is untrusted
local MAX_CHUNKS = 600        -- chunks per reply (600×225 ≈ 135 KB; a real profession uses ~40)
local MAX_RECIPES = 600       -- recipes per reply
local MAX_CATS = 60
local MAX_REAG = 8
local MAX_CACHE = 30          -- entries in db.cache (the oldest are discarded)
local MAX_QUEUE = 600         -- messages in the send queue
local REPLY_WINDOW = 60       -- window (s) for the reply limits
local REPLY_PER_SENDER = 3    -- full replies per sender and window
local REPLY_GLOBAL = 10       -- total full replies per window
local REPLY_CACHE = 4         -- replies served from cache (on behalf of others) per window
local MAX_CACHE_TIMERS = 3    -- cache replies scheduled at the same time

local es = (GetLocale() or ""):sub(1, 2) == "es"
local L = es and {
    LOADING = "CrossRealm Crafters: recibiendo recetas de %s… (%d/%d)",
    LOADED = "CrossRealm Crafters: recibidas %d recetas de %s.",
    LOADED_CACHE = "CrossRealm Crafters: recibidas %d recetas de %s DE CACHÉ (las envió %s; datos del %s, puede que ya no estén al día).",
    NOTICE_CACHE = "Datos guardados, vía %s · %s",
    NOTICE_OLD = "Datos guardados · %s",
    NO_ADDON = "CrossRealm Crafters: no se pudieron obtener las recetas de %s (no está conectado o no tiene CrossRealm Crafters).",
    NO_DATA = "CrossRealm Crafters: %s aún no ha abierto su profesión con el addon. No hay más vías para ver sus recetas.",
    SAVED = "CrossRealm Crafters: guardadas %d recetas de %s.",
    HELP = "CrossRealm Crafters: /cf (buscar artesanos) · /cf buscar texto · /cf trabajar (aparecer o no en la lista de artesanos) · /cf minimapa (botón del minimapa) · /cf ver Nombre · /cf reino [Nombre] · /cf canal (canal oculto) · /cf chat (mensajes detallados) · /cf debug (diagnóstico)",
    LOAD_ADDON = "Preguntando a %s por el addon…",
    LOAD_RECV = "Recibiendo las recetas de %s…",
    FAIL_TITLE = "No se pudieron obtener las recetas",
    FAIL_NOADDON = "%s no respondió por el addon.\n\nEl juego no entrega las profesiones de otros reinos: para verlas, esa persona tiene que estar conectada y tener CrossRealm Crafters.\n\nQué puedes hacer: pídele que instale CrossRealm Crafters (y abra su profesión una vez), o haz grupo o hermandad con %s y pulsa Reintentar.",
    FAIL_NODATA = "%s tiene CrossRealm Crafters, pero aún no ha abierto esa profesión con el addon.\n\nQué puedes hacer: pídele que abra su profesión una vez y pulsa Reintentar.",
    FAIL_STALL = "La respuesta de %s se interrumpió (llegaron %d de %d trozos).\n\nQué puedes hacer: pulsa Reintentar; si se repite, haz grupo o hermandad con esa persona.",
    REALM_WORD = "reino de origen", REALM_WORD_SHORT = "Reino de origen",
    REALM_SAME_SHORT = "igual que el tuyo", REALM_DIFF_SHORT = "distinto del tuyo (%s)",
    REALM_SAME_NOTE = "mismo reino de origen que el tuyo", REALM_DIFF_NOTE = "otro reino de origen (el tuyo es %s)",
    REALM_NOTICE = "CrossRealm Crafters: %s: %s%s.",
    REALM_OWN = "CrossRealm Crafters: tu %s.",
    REALM_NO_OWN = "CrossRealm Crafters: no se pudo leer tu GUID.",
    REALM_HINT = "CrossRealm Crafters: selecciona a un jugador o escribe /cf reino Nombre.",
    REALM_UNKNOWN = "CrossRealm Crafters: no conozco el GUID de %s (necesito verlo en el chat, el grupo, como objetivo o haber abierto su enlace).",
    REALM_SELF = "CrossRealm Crafters: ese eres tú.",
    OWN_K = "CrossRealm Crafters: tus propias recetas se ven en la ventana de profesiones del juego (tecla K).",
    REALM_OTHER = "CrossRealm Crafters: %s: %s — %s",
    REALM_SAME_FULL = "mismo reino de origen: el enlace normal debería abrir",
    REALM_DIFF_FULL = "otro reino de origen: solo funciona si tiene CrossRealm Crafters",
    REALM_TIP = "Reino de origen %s",
    CHAT_FAIL = "No se pudo enviar", CHAT_LOST = "El juego no lo ha confirmado", CHAT_GONE = "No está conectado",
    CHAT_BACK = "%s vuelve a estar disponible. Puedes reintentar el mensaje que no le llegó.", CHAT_AFK = "Ausente: %s", CHAT_DND = "Ocupado: %s",
    SEARCHING = "CrossRealm Crafters: buscando «%s»…",
    WORK_ON = "CrossRealm Crafters: apareces en la lista de artesanos con: %s. Para salir: /cf trabajar",
    WORK_OFF = "CrossRealm Crafters: ya no apareces en la lista de artesanos.",
    WORK_NONE = "CrossRealm Crafters: abre primero tus profesiones (tecla K) una vez, para que el addon sepa qué puedes ofrecer.",
    CHAT_ON = "CrossRealm Crafters: mensajes detallados en el chat ACTIVADOS (/cf chat para quitarlos)",
    CHAT_OFF = "CrossRealm Crafters: mensajes detallados en el chat desactivados (el progreso se ve en la ventana de carga)",
    DEBUG_CLEARED = "CrossRealm Crafters: registro de diagnóstico vaciado.",
    DEBUG_OFF = "CrossRealm Crafters: diagnóstico desactivado (/cf debug lo vuelve a activar).",
    DEBUG_ON = "CrossRealm Crafters: diagnóstico ACTIVADO (eco en el chat). Abre cada profesión (cocina, primeros auxilios…) una vez, espera 5 s y haz /reload; el registro queda en SavedVariables/CrossRealmCrafters.lua, tabla debuglog (máx. 200 líneas). /cf debug lo desactiva; /cf debug clear lo vacía.",
    CHANNEL_INFO = "CrossRealm Crafters: canal oculto %s → número %s (0 = no unido)",
} or {
    LOADING = "CrossRealm Crafters: receiving recipes from %s… (%d/%d)",
    LOADED = "CrossRealm Crafters: received %d recipes from %s.",
    LOADED_CACHE = "CrossRealm Crafters: received %d recipes of %s FROM CACHE (sent by %s; data from %s, may be outdated).",
    NOTICE_CACHE = "Saved data, via %s · %s",
    NOTICE_OLD = "Saved data · %s",
    NO_ADDON = "CrossRealm Crafters: could not get %s's recipes (they are offline or don't run CrossRealm Crafters).",
    NO_DATA = "CrossRealm Crafters: %s has not opened their profession with the addon yet. No other way to see their recipes.",
    SAVED = "CrossRealm Crafters: saved %d recipes of %s.",
    HELP = "CrossRealm Crafters: /cf (find crafters) · /cf search text · /cf work (appear or not in the crafter list) · /cf view Name · /cf minimap (toggle button) · /cf realm [Name] (home realm) · /cf channel (hidden channel) · /cf chat (verbose messages) · /cf debug (diagnostics)",
    LOAD_ADDON = "Asking %s through the addon…",
    LOAD_RECV = "Receiving %s's recipes…",
    FAIL_TITLE = "Could not get the recipes",
    FAIL_NOADDON = "%s did not answer through the addon.\n\nThe game does not hand over professions from other realms: to see them, that player has to be online and have CrossRealm Crafters.\n\nWhat you can do: ask them to install CrossRealm Crafters (and open their profession once), or group up or join a guild with %s and press Retry.",
    FAIL_NODATA = "%s runs CrossRealm Crafters but has not opened that profession with the addon yet.\n\nWhat you can do: ask them to open their profession once and press Retry.",
    FAIL_STALL = "%s's reply was interrupted (%d of %d chunks arrived).\n\nWhat you can do: press Retry; if it keeps happening, group up or join a guild with them.",
    REALM_WORD = "home realm", REALM_WORD_SHORT = "Home realm",
    REALM_SAME_SHORT = "same as yours", REALM_DIFF_SHORT = "different from yours (%s)",
    REALM_SAME_NOTE = "same home realm as yours", REALM_DIFF_NOTE = "other home realm (yours is %s)",
    REALM_NOTICE = "CrossRealm Crafters: %s: %s%s.",
    REALM_OWN = "CrossRealm Crafters: your %s.",
    REALM_NO_OWN = "CrossRealm Crafters: could not read your GUID.",
    REALM_HINT = "CrossRealm Crafters: target a player or type /cf realm Name.",
    REALM_UNKNOWN = "CrossRealm Crafters: I don't know %s's GUID (I need to see them in chat, group, as target, or have opened their link).",
    REALM_SELF = "CrossRealm Crafters: that is you.",
    OWN_K = "CrossRealm Crafters: your own recipes are in the game's professions window (K key).",
    REALM_OTHER = "CrossRealm Crafters: %s: %s — %s",
    REALM_SAME_FULL = "same home realm: the normal link should open",
    REALM_DIFF_FULL = "other home realm: only works if they run CrossRealm Crafters",
    REALM_TIP = "Home realm %s",
    WORK_ON = "CrossRealm Crafters: you are in the crafter list with: %s. To leave it: /cf work",
    WORK_OFF = "CrossRealm Crafters: you are no longer in the crafter list.",
    WORK_NONE = "CrossRealm Crafters: first open your professions (K key) once, so that the addon knows what you can offer.",
    CHAT_FAIL = "Could not be sent", CHAT_LOST = "The game did not confirm it", CHAT_GONE = "Not online",
    CHAT_BACK = "%s is available again. You can retry the message that did not arrive.", CHAT_AFK = "Away: %s", CHAT_DND = "Busy: %s",
    SEARCHING = "CrossRealm Crafters: searching for \"%s\"…",
    CHAT_ON = "CrossRealm Crafters: verbose chat messages ON (/cf chat to turn them off)",
    CHAT_OFF = "CrossRealm Crafters: verbose chat messages off (progress is shown in the loading window)",
    DEBUG_CLEARED = "CrossRealm Crafters: diagnostic log cleared.",
    DEBUG_OFF = "CrossRealm Crafters: diagnostics off (/cf debug turns them back on).",
    DEBUG_ON = "CrossRealm Crafters: diagnostics ON (echoed to chat). Open each profession (cooking, first aid…) once, wait 5 s and /reload; the log is kept in SavedVariables/CrossRealmCrafters.lua, table debuglog (max 200 lines). /cf debug turns it off; /cf debug clear empties it.",
    CHANNEL_INFO = "CrossRealm Crafters: hidden channel %s → number %s (0 = not joined)",
}
ns.L = L


-- Notices may contain names that came over the network: "|" is escaped (so no colors, |H links or |T textures)
-- and control characters are removed. The notice color is applied by this function.
local function say(msg)
    msg = tostring(msg):gsub("%c", " "):gsub("|", "||")
    DEFAULT_CHAT_FRAME:AddMessage("|cffffff00" .. msg .. "|r")
end
ns.Say = say

-- Progress notices: by default they do NOT go to chat (the loading window already shows them); only to the log.
-- With "/cf chat" (db.chat) they are shown in full. A final failure with the window closed leaves one discreet gray line.
local function note(msg)
    if CrossRealmCraftersDB and CrossRealmCraftersDB.chat then say(msg)  end
end
local function quiet(msg)
    if CrossRealmCraftersDB and CrossRealmCraftersDB.chat then say(msg); return end
    msg = tostring(msg):gsub("%c", " "):gsub("|", "||")
    local shown = ns.WindowShown and ns.WindowShown()
    if not shown then DEFAULT_CHAT_FRAME:AddMessage("|cff808080CrossRealm Crafters ›|r |cff9a9a9a" .. msg .. "|r") end
end
ns.Note, ns.Quiet = note, quiet

local db
local function myKey() return UnitName("player") end
local reqSeq = 0      -- current request number
local linkedAt        -- last time the game's window held somebody else's (linked) profession

--------------------------------------------------------------------------
-- Capture of your own recipes
--------------------------------------------------------------------------
local function clean(s) return (tostring(s or ""):gsub("[%^~|\n\r\t]", " ")) end

-- Text received from the network → harmless text: no "|" (colors, links, textures), no control characters,
-- no protocol separators and with a maximum length (without cutting a UTF-8 character in half).
local function plain(s, max)
    s = tostring(s or ""):gsub("[%c|%^~]", " ")
    max = max or 60
    if #s > max then
        s = s:sub(1, max)
        local i = #s
        while i > 0 do   -- drop a multibyte character that was cut at the end
            local b = s:byte(i)
            if b < 128 then break end
            if b >= 192 then s = s:sub(1, i - 1); break end
            i = i - 1
        end
    end
    return (strtrim and strtrim(s) or s:gsub("^%s+", ""):gsub("%s+$", ""))
end
ns.Plain = plain

-- Received number: digits only (optional sign), ≤ 12 characters; clamped to [lo, hi]. Garbage returns def.
-- (tonumber accepts "inf", "nan", "0x10", "1e999"…, which must never get in.)
local function num(s, lo, hi, def)
    if type(s) ~= "string" and type(s) ~= "number" then return def end
    s = tostring(s)
    if #s > 12 or not s:match("^%-?%d+$") then return def end
    local n = tonumber(s)
    if not n or n ~= n then return def end
    return math.max(lo, math.min(hi, n))
end
ns.SafeNum = num


local function pc(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
end

-- Safe number: ignores Midnight secret values and non-numbers.
local function safeNum(v)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v) ~= "number" then return nil end
    return v
end

-- YOUR OWN level in a profession (cur, max, source) trying every API: the given skillLine (and its per-expansion
-- children), the open profession (child/base) and, lastly, GetProfessions/GetProfessionInfo (general bar).
-- Keeps the first one with max>0; returns nil if there is none.
function ns.OwnSkill(sl, name)
    local T = C_TradeSkillUI or {}
    local function fromInfo(src, r)
        if type(r) ~= "table" then return end
        -- do not mix professions: if a skillLine is requested, the report must belong to it (or to its profession)
        local pid = safeNum(r.professionID)
        if sl and sl > 0 and pid and pid > 0 and pid ~= sl and safeNum(r.parentProfessionID) ~= sl
            and not (name and r.professionName == name) then return end
        if sl and sl > 0 and (not pid or pid <= 0) and not (name and r.professionName == name) and src ~= "skillLine" then return end
        local c, m = safeNum(r.skillLevel), safeNum(r.maxSkillLevel)
        if c and m and m > 0 then return c, m, src end
    end
    local c, m, s
    if sl and sl > 0 then
        c, m, s = fromInfo("skillLine", pc(T.GetProfessionInfoBySkillLineID, sl))
        if c then return c, m, s end
    end
    c, m, s = fromInfo("child", pc(T.GetChildProfessionInfo))
    if c then return c, m, s end
    -- per-expansion children of the open profession: the one matching the skillLine, or the one with the highest max
    local kids = pc(T.GetChildProfessionInfos)
    if type(kids) == "table" then
        local bestC, bestM
        for _, k in ipairs(kids) do
            local kc, km = safeNum(k.skillLevel), safeNum(k.maxSkillLevel)
            if kc and km and km > 0 then
                if sl and (k.professionID == sl) then return kc, km, "children" end
                if not bestM or km > bestM then bestC, bestM = kc, km end
            end
        end
        if bestM and not sl then return bestC, bestM, "children" end
    end
    c, m, s = fromInfo("base", pc(T.GetBaseProfessionInfo))
    if c then return c, m, s end
    if GetProfessions and GetProfessionInfo then
        local ok, list = pcall(function() return { GetProfessions() } end)
        if ok then
            for _, idx in pairs(list) do
                local ok2, n, _, rank, maxr, _, _, line = pcall(GetProfessionInfo, idx)
                rank, maxr = safeNum(rank), safeNum(maxr)
                if ok2 and n and rank and maxr and maxr > 0 and ((sl and line == sl) or (name and n == name)) then
                    return rank, maxr, "GetProfessionInfo"
                end
            end
        end
    end
end

-- Identifies the open profession: returns skillLineID, name, cur, max (or nil, reason).
local function sv(v)
    if issecretvalue and issecretvalue(v) then return "<secreto>" end
    return tostring(v)
end
local function nonempty(s)
    if issecretvalue and issecretvalue(s) then return nil end
    return type(s) == "string" and s ~= "" and s or nil
end
local function posNum(v)
    local n = safeNum(v)
    return n and n > 0 and n or nil
end

-- The character's professions according to the game: { {name, line, rank, max}, … } (any GetProfessions position).
local function ownProfessionList()
    local out = {}
    if GetProfessions and GetProfessionInfo then
        local ok, list = pcall(function() return { GetProfessions() } end)
        if ok then
            for i = 1, 8 do
                local idx = list[i]
                if idx then
                    local ok2, n, _, rank, maxr, _, _, line = pcall(GetProfessionInfo, idx)
                    if ok2 and nonempty(n) then out[#out + 1] = { name = n, line = posNum(line), rank = safeNum(rank), max = safeNum(maxr) } end
                end
            end
        end
    end
    return out
end

-- Title text of the open profession window (to match it with the name of one of your own professions).
local TITLE_PATHS = { "ProfessionsFrame.TitleContainer.TitleText", "ProfessionsFrame.TitleText", "TradeSkillFrame.TitleContainer.TitleText",
    "TradeSkillFrame.TitleText", "TradeSkillFrameTitleText", "CraftFrameTitleText", "CraftFrame.TitleText" }
local function windowTitles()
    local out = {}
    for _, path in ipairs(TITLE_PATHS) do
        local obj = _G
        for part in path:gmatch("[^.]+") do obj = type(obj) == "table" and obj[part] or nil end
        if type(obj) == "table" and type(obj.GetText) == "function" then
            local ok, s = pcall(obj.GetText, obj)
            if ok and nonempty(s) then out[#out + 1] = s end
        end
    end
    for _, fname in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
        local fr = _G[fname]
        if type(fr) == "table" and type(fr.GetTitleText) == "function" then
            local ok, s = pcall(fr.GetTitleText, fr)
            if ok and type(s) == "table" and s.GetText then ok, s = pcall(s.GetText, s) end
            if ok and nonempty(s) then out[#out + 1] = s end
        end
    end
    return out
end

-- Fallback identification of the open OWN profession when Base/Child/GetProfessionChildSkillLineID give no
-- skillLine or name (secondary professions — cooking, first aid — usually come like this): 1) by the first recipe
-- (GetTradeSkillLineForRecipe → skillLine → name), 2) legacy GetTradeSkillLine, 3) window title.
-- Returns skillLine, name, route (or nil).
local function guessOpenProfession(ids)
    local T = C_TradeSkillUI or {}
    local mine = ownProfessionList()
    local function byLine(l) for _, m in ipairs(mine) do if l and m.line == l then return m end end end
    local function byName(n)
        n = nonempty(n) and n:lower()
        if not n then return end
        for _, m in ipairs(mine) do if m.name:lower() == n then return m end end
    end
    local rid = ids and ids[1]
    if rid and T.GetTradeSkillLineForRecipe then
        local rsl = posNum(pc(T.GetTradeSkillLineForRecipe, rid))
        if rsl then
            local info = pc(T.GetProfessionInfoBySkillLineID, rsl)
            local nm = type(info) == "table" and (nonempty(info.parentProfessionName) or nonempty(info.professionName)) or nil
            local m = byLine(rsl) or byName(nm)
            if m then return m.line or rsl, m.name, "first recipe → skillLine " .. rsl end
            if nm then return rsl, nm, "first recipe → skillLine " .. rsl end
        end
    end
    for _, fn in ipairs({ T.GetTradeSkillLine or false, rawget(_G, "GetTradeSkillLine") or false }) do
        if fn then
            local ok, a, b = pcall(fn)
            if ok then
                local l, n = posNum(a), nonempty(a) or nonempty(b)
                if type(a) == "number" then n = nonempty(b) end
                local m = byLine(l) or byName(n)
                if m then return m.line or l, m.name, "GetTradeSkillLine" end
                if l and n then return l, n, "GetTradeSkillLine" end
            end
        end
    end
    for _, title in ipairs(windowTitles()) do
        local tl = title:lower()
        for _, m in ipairs(mine) do
            if tl:find(m.name:lower(), 1, true) then return m.line, m.name, "title \"" .. title .. "\"" end
        end
    end
end

local function resolveProfession(ids)
    local T = C_TradeSkillUI
    local base = pc(T.GetBaseProfessionInfo)
    local child = pc(T.GetChildProfessionInfo)
    if type(base) ~= "table" then base = {} end
    if type(child) ~= "table" then child = {} end
    local sl = posNum(child.professionID) or posNum(base.professionID) or posNum(pc(T.GetProfessionChildSkillLineID))
    local info = sl and pc(T.GetProfessionInfoBySkillLineID, sl)
    if type(info) ~= "table" then info = {} end
    -- PARENT profession first: a per-expansion child is called "Cooking of X" and would not match the "Cooking" tab
    local name = (sl and nonempty(info.parentProfessionName)) or nonempty(child.parentProfessionName)
        or (sl and nonempty(info.professionName)) or nonempty(child.professionName) or nonempty(base.professionName)
        or (sl and nonempty(pc(T.GetTradeSkillDisplayName, sl)))
    ns.lastHow = nil
    if not sl or not name then
        -- own profession the standard API does not identify (secondary ones): fall back to recipe / title
        local gsl, gname, how = guessOpenProfession(ids)
        if gsl or gname then
            sl, name = sl or gsl, name or gname
            ns.lastHow = how
        end
    end
    if not sl then return nil, "missing skillLineID (base=" .. sv(base.professionID) .. ")" end
    if not name then return nil, "missing profession name (skillLine " .. sl .. ")" end
    local cur = safeNum(info.skillLevel) or safeNum(child.skillLevel) or safeNum(base.skillLevel) or 0
    local max = safeNum(info.maxSkillLevel) or safeNum(child.maxSkillLevel) or safeNum(base.maxSkillLevel) or 0
    if max <= 0 then
        local oc, om, src = ns.OwnSkill(sl, name)
        if oc then cur, max = oc, om end
    end
    return sl, name, cur, max
end

-- Signature of a recipe list (count + hash of all IDs): used to know whether the game
-- keeps returning the previous profession's list instead of the one just opened.
function ns.ListSig(ids)
    ids = ids or {}
    local h = 7
    for _, id in ipairs(ids) do h = (h * 31 + (tonumber(id) or 0)) % 2147483647 end
    return #ids .. ":" .. h
end

-- Reads YOUR profession open in the game (never somebody else's: links and guild lists are ignored).
-- Returns prof or nil, reason.
function ns.ReadProfession()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return nil, "missing API" end
    if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return nil, "is a link" end
    if T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return nil, "guild" end
    local ids = T.GetAllRecipeIDs() or {}
    local sl, name, cur, max = resolveProfession(ids)
    ns.lastRead = { sl = sl, name = (sl and name) or nil, ids = #ids, how = ns.lastHow }
    if not sl then
        if #ids == 0 then return nil, "no profession open (no recipes and no skillLine)" end
        return nil, name
    end
    ns.lastSig = ns.ListSig(ids)
    local cats, catIndex, recipes = {}, {}, {}
    -- some (secondary) professions do not fill in "learned": if NO recipe has the field, all of your own are accepted
    -- (your own profession's list only contains learned recipes)
    local anyLearnedField = false
    for _, rid in ipairs(ids) do
        local i0 = T.GetRecipeInfo(rid)
        if i0 and i0.learned ~= nil then anyLearnedField = true; break end
    end
    local acceptAll = not anyLearnedField
    for _, rid in ipairs(ids) do
        local info = T.GetRecipeInfo(rid)
        if info and (info.learned or (acceptAll and info.learned == nil)) and info.name then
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
    if #recipes == 0 then return nil, "0 recipes learned (of " .. #ids .. ")" end
    table.sort(recipes, function(a, b)
        if a.cat ~= b.cat then return a.cat < b.cat end
        return a.name < b.name
    end)
    return {
        id = sl, name = clean(name), cur = cur, max = max,
        cats = cats, recipes = recipes, time = time(), sig = ns.lastSig,
    }
end
-- Diagnostic log (/cf debug): what the API returns when each profession is opened. Saved in
-- CrossRealmCraftersDB.debuglog (max 200 lines) and echoed to chat. Only active with db.debug enabled.
-- Active by default (db.debug == nil); /cf debug turns it off (false) or on (true, with chat echo).
local MAXLOG = 200
local function debugOn() return db and db.debug ~= false end
local function dlog(msg, echo)
    if not debugOn() then return end
    db.debuglog = db.debuglog or {}
    local line = (date and date("%H:%M:%S ") or "") .. msg
    if #line > 400 then line = line:sub(1, 400) end
    db.debuglog[#db.debuglog + 1] = line
    while #db.debuglog > MAXLOG do table.remove(db.debuglog, 1) end
    if echo and db.debug == true and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff999999CF debug:|r " .. line) end
end
ns.dlog = dlog
function ns.DebugSnapshot(tag)
    if not debugOn() then return end
    local T = C_TradeSkillUI or {}
    local function info(r)
        if type(r) ~= "table" then return "nil" end
        return ("id=%s name=%s parent=%s level=%s/%s"):format(sv(r.professionID), sv(r.professionName),
            sv(r.parentProfessionName), sv(r.skillLevel), sv(r.maxSkillLevel))
    end
    dlog("== " .. tostring(tag) .. " ==")
    if GetProfessions and GetProfessionInfo then
        local ok, list = pcall(function() return { GetProfessions() } end)
        local parts = {}
        for i = 1, 6 do
            local idx = ok and list[i]
            if idx then
                local ok2, n, _, rank, maxr, _, _, line = pcall(GetProfessionInfo, idx)
                parts[#parts + 1] = ("[%d]=%s/%s %s/%s"):format(i, ok2 and sv(n) or "error", ok2 and sv(line) or "?", ok2 and sv(rank) or "?", ok2 and sv(maxr) or "?")
            else
                parts[#parts + 1] = ("[%d]=nil"):format(i)
            end
        end
        dlog("GetProfessions: " .. table.concat(parts, " "))
    end
    dlog("GetBaseProfessionInfo: " .. info(pc(T.GetBaseProfessionInfo)))
    dlog("GetChildProfessionInfo: " .. info(pc(T.GetChildProfessionInfo)))
    local kids = pc(T.GetChildProfessionInfos)
    if type(kids) == "table" then
        local parts = {}
        for _, k in ipairs(kids) do parts[#parts + 1] = "{" .. info(k) .. "}" end
        dlog("GetChildProfessionInfos (" .. #kids .. "): " .. table.concat(parts, " "))
    else
        dlog("GetChildProfessionInfos: " .. sv(kids))
    end
    local cats = pc(T.GetCategories)
    if type(cats) == "table" then
        local parts = {}
        for i = 1, math.min(#cats, 8) do parts[#parts + 1] = sv(cats[i]) end
        dlog("GetCategories (" .. #cats .. "): " .. table.concat(parts, ","))
    else
        dlog("GetCategories: " .. sv(cats))
    end
    local ids = pc(T.GetAllRecipeIDs)
    if type(ids) ~= "table" then dlog("GetAllRecipeIDs: " .. sv(ids)); return end
    local yes, no, nul, noName = 0, 0, 0, 0
    for _, rid in ipairs(ids) do
        local ri = pc(T.GetRecipeInfo, rid)
        if type(ri) == "table" then
            if ri.learned == true then yes = yes + 1 elseif ri.learned == false then no = no + 1 else nul = nul + 1 end
            if not ri.name then noName = noName + 1 end
        end
    end
    dlog(("GetAllRecipeIDs: %d recipes; learned=true %d, false %d, nil %d; nameless %d; link=%s guild=%s"):format(
        #ids, yes, no, nul, noName, sv(pc(T.IsTradeSkillLinked)), sv(pc(T.IsTradeSkillGuild))))
end

function ns.Scrape()
    local ok, prof, why = pcall(ns.ReadProfession)
    if not ok then
        dlog("OPEN Lua error while reading the profession: " .. tostring(prof), true)
        return nil, nil, "error: " .. tostring(prof)
    end
    local lr = ns.lastRead or {}
    local ctx = ("skillLine=%s name=%s recipe IDs=%s%s"):format(sv(lr.sl), sv(lr.name), sv(lr.ids),
        lr.how and (" (identified by " .. lr.how .. ")") or "")
    if not prof then
        dlog("OPEN " .. ctx .. " → NOT saved: " .. tostring(why), true)
        return nil, nil, why
    end
    local base = { professionID = prof.id, professionName = prof.name }
    local recipes, cats = prof.recipes, prof.cats

    local _, class = UnitClass("player")
    local me = db.chars[myKey()] or { profs = {} }
    db.chars[myKey()] = me
    me.name, me.class, me.level = UnitName("player"), class, UnitLevel("player")
    me.guid = UnitGUID("player")
    me.profs[0] = nil
    -- each profession is saved separately: a list identical to that of ANOTHER already saved profession
    -- is the stale list the game still had loaded (it is discarded); the same profession with another id
    -- (per-expansion child) replaces its previous entry instead of being duplicated.
    for oid, op in pairs(me.profs) do
        if oid ~= base.professionID and type(op) == "table" then
            if op.sig and op.sig == prof.sig and (op.name or ""):lower() ~= (prof.name or ""):lower() then
                dlog(("OPEN %s → %d recipes, NOT saved: list identical to the saved one of %s"):format(ctx, #prof.recipes, tostring(op.name)), true)
                return nil, nil, "list identical to another profession"
            end
        end
    end
    for oid, op in pairs(me.profs) do
        if oid ~= base.professionID and type(op) == "table" and (op.name or ""):lower() == (prof.name or ""):lower() then
            me.profs[oid] = nil
        end
    end
    me.profs[base.professionID] = prof
    me.last = base.professionID
    ns.lastSaved = #recipes
    dlog(("OPEN %s → %d learned recipes, SAVED as %s (%s)"):format(ctx, #recipes, tostring(base.professionName), tostring(base.professionID)), true)
    return #recipes, base.professionName
end

local scrapeQueued
local scrapeRetries = 0
function ns.QueueScrape(retry)
    if scrapeQueued then return end
    scrapeQueued = true
    C_Timer.After(retry and 2.5 or 1.5, function()
        scrapeQueued = false
        -- right after showing someone else's link the game may still hold their list: do not save it as your own
        if linkedAt and GetTime() - linkedAt < 6 then
            dlog("OPEN not read yet: someone else's link was open less than 6 s ago", true)
            ns.QueueScrape(true)   -- read once that time has passed
            return
        end
        ns.DebugSnapshot(retry and "reintento" or "evento")
        local n, name, why = ns.Scrape()
        if n and not ns.announced then
            ns.announced = true
            note(L.SAVED:format(n, name or "?"))
        end
        if n then
            scrapeRetries = 0
        elseif type(why) == "string" and (why:find("^0 recipes") or why:find("^missing ")) and scrapeRetries < 3 then
            -- a freshly opened profession may take a while to load its list (especially secondary ones): retry
            scrapeRetries = scrapeRetries + 1
            ns.QueueScrape(true)
        else
            scrapeRetries = 0
        end
    end)
end

-- In case the game does not emit the expected events when a secondary profession opens: when the profession window
-- is shown (OnShow) the read is also scheduled. Only HookScript (nothing from Blizzard is touched or replaced).
local hookedWindows = {}
-- The side tabs of the game's window are MY professions, but it marks them by type only: with somebody else's Enchanting
-- open from a link, my Enchanting tab looked selected (or the last one I had open, if I lack that profession). With a link
-- no profession tab is marked. Only the glow texture is touched: nothing is written in the game's own frames.
local tabsCleared
local function fixSideTabs()
    local fr = rawget(_G, "ProfessionsFrame")
    local T = C_TradeSkillUI
    if type(fr) ~= "table" or type(fr.rightProfessionTabs) ~= "table" or not T then return end
    if fr.BookPage and pc(fr.BookPage.IsShown, fr.BookPage) then return end      -- the overview page is mine
    local function mark(tab, on)
        local tex = type(tab) == "table" and tab.SelectedTexture
        if tex then pcall(tex.SetShown, tex, on) end
    end
    if pc(T.IsTradeSkillLinked) then
        tabsCleared = true
        mark(fr.ProfessionsOverviewTab, false)
        for _, tab in ipairs(fr.rightProfessionTabs) do mark(tab, false) end
    elseif tabsCleared then
        -- back to one of mine: the game's own mark again
        tabsCleared = nil
        local id = Professions and pc(Professions.GetEffectiveSkillLineID)
        for _, tab in ipairs(fr.rightProfessionTabs) do mark(tab, id ~= nil and tab.skillLine == id) end
    end
end
-- something changed in the game's profession window: if it is yours, it is saved; if it is somebody else's (a link),
-- it is left alone and noted, so its list is never taken for yours
function ns.OnProfession()
    fixSideTabs()
    local T = C_TradeSkillUI
    if T and pc(T.IsTradeSkillLinked) then linkedAt = GetTime(); return end
    ns.QueueScrape()
end
function ns.HookWindows()
    for _, name in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
        local fr = rawget(_G, name)
        if type(fr) == "table" and not hookedWindows[name] and type(fr.HookScript) == "function" then
            local ok = pcall(fr.HookScript, fr, "OnShow", function()
                dlog("window " .. name .. " shown")
                ns.OnProfession()
            end)
            if ok then
                hookedWindows[name] = true
                if hooksecurefunc and type(fr.RefreshRightTabs) == "function" then
                    pcall(hooksecurefunc, fr, "RefreshRightTabs", fixSideTabs)      -- after the game marks them
                end
            end
        end
    end
end

--------------------------------------------------------------------------
-- Serialization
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

-- Decodes received recipes (UNTRUSTED): validated fields, sanitized texts, clamped quantities.
-- ncats = number of categories received (an out-of-range category becomes 1).
local function decodeRecipes(str, ncats)
    local out = {}
    for _, rs in ipairs(split(str, "~")) do
        if #out >= MAX_RECIPES then break end
        local f = split(rs, "^")
        if #f >= 5 then
            local id = num(f[1], 1, 99999999, nil)
            local name = plain(f[5], 80)
            if id and name ~= "" then
                local reag = {}
                if f[6] and f[6] ~= "" then
                    for _, x in ipairs(split(f[6], ",")) do
                        if #reag >= MAX_REAG then break end
                        local item, n = x:match("^(%d+):(%d+)$")
                        item, n = num(item, 1, 99999999, nil), num(n, 1, 9999, nil)
                        if item and n then reag[#reag + 1] = { item, n } end
                    end
                end
                local cat = num(f[2], 1, MAX_CATS, 1)
                if (ncats or 0) > 0 and cat > ncats then cat = 1 end
                out[#out + 1] = {
                    id = id, cat = cat, diff = num(f[3], 0, 4, 0),
                    icon = num(f[4], 0, 99999999, 0), name = name, reag = reag,
                }
            end
        end
    end
    return out
end

--------------------------------------------------------------------------
-- Queued sending (avoids the addon-message limit): whisper and hidden channel
--------------------------------------------------------------------------
local RESULT_NAMES = { [0] = "Success", "InvalidPrefix", "InvalidMessage", "AddonMessageThrottle", "InvalidChatType",
    "NotInGroup", "TargetRequired", "InvalidChannel", "ChannelThrottle", "GeneralError", "ChatThrottle", "NotInGuild" }
local function resultName(r)
    if r == true then return "true (aceptado)" end
    if r == false then return "false (rechazado)" end
    if r == nil then return "nil (this API returns no code)" end
    return tostring(r) .. "=" .. (RESULT_NAMES[r] or "?")
end

local function fmtDate(t)
    if date and tonumber(t) and tonumber(t) > 0 then return date("%d/%m/%Y %H:%M", t) end
    return "?"
end

-- shared hidden channel (fallback when the addon whisper does not get through between realms)
local CHANNEL = "CrossRealmCraftersNet"
local CHAN_PAYLOAD = 180      -- data bytes per channel message (the N^dest^src^nonce^ envelope takes ~40)
local CHAN_TIMEOUT = 10       -- total wait when the channel is used (caches reply with a delay)
local CACHE_DELAY = 2         -- those answering from cache wait 2-4 s in case the owner answers
local chanId = 0
local joinTries = 0

local function refreshChannel()
    local id = 0
    if GetChannelName then
        local ok, n = pcall(GetChannelName, CHANNEL)
        if ok and type(n) == "number" then id = n end
    end
    chanId = id
    return id
end

local function hideChannel()
    if not ChatFrame_RemoveChannel then return end
    for i = 1, (NUM_CHAT_FRAMES or 10) + 10 do
        local cf = _G["ChatFrame" .. i]
        if cf then pcall(ChatFrame_RemoveChannel, cf, CHANNEL) end
    end
end

-- hides the "You joined the channel…" notices of the channel
local function chanFilter(_, _, ...)
    local args = { ... }
    local ok, hit = pcall(function()
        local cname = args[4]
        return type(cname) == "string" and cname:find(CHANNEL, 1, true) and true or false
    end)
    if ok and hit then return true end
end

local function joinChannel()
    local join = JoinTemporaryChannel or JoinChannelByName
    if not join then return end
    local id = refreshChannel()
    if id == 0 then
        joinTries = joinTries + 1
        local ok, err = pcall(join, CHANNEL)
        C_Timer.After(2, function()
            local n = refreshChannel()
            hideChannel()
            if n == 0 and joinTries < 4 then C_Timer.After(15, joinChannel) end
        end)
    else
        hideChannel()
    end
end
ns.JoinChannel = joinChannel
ns.HideChannel = hideChannel
ns.ChanFilter = chanFilter
ns.ChannelId = refreshChannel

local function sidOf(guid) return guid and (tostring(guid):gsub("^Player%-", "")) or nil end
local function mySid() return sidOf(UnitGUID("player")) or "?" end
-- channel envelope: N^recipient^sender^nonce^message (GUIDs without "Player-")
local function envelope(dest, nonce, inner) return table.concat({ "N", dest, mySid(), nonce, inner }, "^") end

local queue, ticker = {}, nil
local function send(text, target, chan)
    local fn = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    local r
    if type(chan) == "string" and chan ~= "CHANNEL" then
        -- guild / party / raid: same N^… envelope, independent of the realm and the channel
        r = fn(ns.PREFIX, text, chan)
    elseif chan then
        local id = refreshChannel()
        if id == 0 then return 7 end
        r = fn(ns.PREFIX, text, "CHANNEL", id)
    else
        r = fn(ns.PREFIX, text, "WHISPER", target)
    end
    return r
end

-- /cf debug log of the addon's own traffic (only what matters to follow a request: never every chunk)
local function logTraffic(what, text, who)
    local inner = text:match("^N%^[^%^]*%^[^%^]*%^[^%^]*%^(.*)$") or text
    local kind = inner:sub(1, 2)
    if kind == "Q^" or kind == "H^" or kind == "E^" or inner:find("^D%^[^%^]*%^1%^") then
        dlog(("%s %s: %s"):format(what, plain(tostring(who), 60), plain((inner:sub(1, 70):gsub("%^", ";")), 70)))
    end
end

local function pump()
    local item = queue[1]
    if not item then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    local ok, r = pcall(send, item.text, item.target, item.chan)
    if not item.tries then
        logTraffic("ADDON SENT (" .. tostring(r) .. ") to", item.text, item.target or (item.chan == true and "CHANNEL") or item.chan)
    end
    local throttled = (ok and (r == false or r == 3 or r == 8 or r == 10))
    if ok and not throttled then
        table.remove(queue, 1)
    elseif not ok then
        table.remove(queue, 1)
    else
        item.tries = (item.tries or 0) + 1
        if item.tries > 20 then table.remove(queue, 1) end
    end
end

function ns.QueueLength() return #queue end
local function enqueue(text, target, chan)
    if #queue >= MAX_QUEUE then return end
    queue[#queue + 1] = { text = text, target = target, chan = chan }
    if not ticker then ticker = C_Timer.NewTicker(SEND_INTERVAL, pump) end
end

-- strict=true: if a specific profession is requested and not owned, returns nil (not a different one).
local pickProfession0
local function pickProfession(me, hint, skillLine, strict)
    local p = pickProfession0(me, hint, skillLine, strict)
    -- own data: refresh the current/max level at the time of use (sending and window)
    if p and me and db and db.chars and me == db.chars[myKey()] then
        local ok, c, m = pcall(ns.OwnSkill, p.id, p.name)
        if ok and c then p.cur, p.max = c, m end
    end
    return p
end
function pickProfession0(me, hint, skillLine, strict)
    if not me then return end
    if skillLine and me.profs[tonumber(skillLine)] then return me.profs[tonumber(skillLine)] end
    if hint and hint ~= "" then
        for _, p in pairs(me.profs) do
            if (p.name or ""):lower() == hint:lower() then return p end
        end
        if strict then return end
    elseif strict and skillLine then
        return
    end
    return me.profs[me.last or 0] or next(me.profs) and select(2, next(me.profs))
end

-- guild / party / raid I am in (GUID envelopes travel through there too)
function ns.GroupRoutes()
    local r = {}
    local function yes(fn, ...) if not fn then return false end local ok, v = pcall(fn, ...); return ok and v and true or false end
    if yes(IsInGuild) then r[#r + 1] = "GUILD" end
    if yes(IsInRaid) then r[#r + 1] = "RAID"
    elseif yes(IsInGroup) then
        r[#r + 1] = (LE_PARTY_CATEGORY_INSTANCE and yes(IsInGroup, LE_PARTY_CATEGORY_INSTANCE)) and "INSTANCE_CHAT" or "PARTY"
    end
    return r
end

-- ctx (channel): { dest = short GUID of whoever must receive it, nonce, dist = GUILD/PARTY/RAID/INSTANCE_CHAT }; without ctx: whisper to target
local function reply(text, target, ctx)
    if ctx then enqueue(envelope(ctx.dest, ctx.nonce, text), nil, ctx.dist or true) else enqueue(text, target) end
end

-- meta: level, class, ownerSid, dataTime, cached (true = cache data, not from the owner), ownerName
local function sendData(p, meta, target, ctx)
    local body = table.concat(p.cats or {}, "~") .. "\t" .. encodeRecipes(p)
    local size = ctx and CHAN_PAYLOAD or PAYLOAD
    local n = math.max(1, math.ceil(#body / size))
    if n > MAX_CHUNKS or #queue + n + 1 > MAX_QUEUE then
        return
    end
    local sid = tostring(math.random(1000, 9999))
    reply(table.concat({ "H", sid, n, p.id or 0, p.name or "?", p.cur or "", p.max or "", meta.level or 0, meta.class or "",
        #p.recipes, meta.ownerSid or "", meta.dataTime or 0, meta.cached and 1 or 0, meta.ownerName or "" }, "^"), target, ctx)
    for i = 1, n do
        reply("D^" .. sid .. "^" .. i .. "^" .. body:sub((i - 1) * size + 1, i * size), target, ctx)
    end
end

local function sendProfession(target, hint, skillLine, ctx)
    local me = db.chars[myKey()]
    local p = pickProfession(me, hint, skillLine, true)
    if not p then
        reply("E^nodata", target, ctx)
        return
    end
    sendData(p, { level = me.level, class = me.class, ownerSid = mySid(), dataTime = p.time, cached = false,
        ownerName = UnitName("player") }, target, ctx)
end

--------------------------------------------------------------------------
-- Receiving
--------------------------------------------------------------------------
local pending = {}   -- [short name] = request in progress
local byNonce = {}   -- [nonce] = request in progress (for replies over the channel)
local sessions = {}  -- [sender|route] = { sid, n, parts, count, hdr }
local answered = {}  -- [nonce] = already handled by me (avoids answering twice: whisper + channel)
local seenReply = {} -- [nonce] = someone already answered over the channel (cache holders stay quiet)

local function shortName(full) return (full or ""):match("^[^-]+") or full end

-- WoW Forever characters have a first name and a surname, and the game does not always give both: the same player can be
-- "Evilly", "Evilly Easy", "Evilly-Easy" or any of them followed by "-Realm". true if both can be the same player.
-- Two different surnames are never the same player. (Whose recipes they are is always checked apart, by GUID.)
local function samePlayer(a, b)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    local function parts(full)
        local base, rest = full:lower():match("^([^-]+)%-?(.*)$")
        if not base then return end
        local first, sur = base:match("^(%S+)%s+(.+)$")
        return first or base, sur, (rest:gsub("[%s%-']", ""))
    end
    local fa, sa, ra = parts(a)
    local fb, sb, rb = parts(b)
    if not fa or not fb or fa ~= fb then return false end
    if (sa ~= nil) == (sb ~= nil) then
        return sa == sb and (ra == "" or rb == "" or ra == rb)
    end
    if sb then sa, ra, rb = sb, rb, ra end   -- sa/ra: the one with surname; rb: what follows "-" in the other
    return rb == "" or ra == "" or rb == ra or rb == (sa:gsub("[%s%-']", ""))
end
ns.SamePlayer = samePlayer

local function prune(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    if n > 100 then for k in pairs(t) do t[k] = nil end end
end

-- another player's cache (by GUID) that I received earlier, for the requested profession
local function findCached(sid, hint, sl)
    if not (db and db.cache and sid) then return end
    local best
    for _, d in pairs(db.cache) do
        -- only data obtained from the game or from the owner themselves is shared: never what I received from someone else's cache
        -- (so a false datum does not spread from player to player)
        if type(d) == "table" and not d.fromCache and d.guid and sidOf(d.guid) == sid
            and type(d.recipes) == "table" and #d.recipes > 0 then
            local match = (sl and (d.skillLine == sl or d.id == sl))
                or (hint and hint ~= "" and (d.name or ""):lower() == hint:lower())
            if match and (not best or (d.dataTime or d.time or 0) > (best.dataTime or best.time or 0)) then best = d end
        end
    end
    return best
end

-- Request Q^profession^skillLine^nonce. via = "WHISPER" (to me) or "CHANNEL" (destSid = who it is addressed to).
-- Reply limits (anti-abuse): sliding window per sender, global and cache.
local replyHits = { sender = {}, all = {}, cache = {} }
local cacheTimers = 0
local function hits(list, now)
    while list[1] and now - list[1] >= REPLY_WINDOW do table.remove(list, 1) end
    return list
end
-- true (and records it) if this sender can be answered now
local function allowReply(sender, now)
    local per = replyHits.sender
    local n = 0
    for _ in pairs(per) do n = n + 1 end
    if n > 200 then replyHits.sender = {}; per = replyHits.sender end
    local ls = hits(per[sender] or {}, now)
    local la = hits(replyHits.all, now)
    if #ls >= REPLY_PER_SENDER or #la >= REPLY_GLOBAL then return false end
    ls[#ls + 1] = now; la[#la + 1] = now
    per[sender] = ls
    return true
end
local function allowCacheReply(now)
    local lc = hits(replyHits.cache, now)
    if #lc >= REPLY_CACHE or cacheTimers >= MAX_CACHE_TIMERS then return false end
    lc[#lc + 1] = now
    return true
end

local function validNonce(s) return type(s) == "string" and #s >= 1 and #s <= 12 and s:match("^%w+$") and s or nil end

local function handleQuery(text, sender, via, destSid, srcSid, dist)
    local f = split(text, "^")
    local hint, sl, nonce = plain(f[2] or "", 40), num(f[3], 1, 99999999, nil), validNonce(f[4])
    local now = GetTime()
    if via == "CHANNEL" and not srcSid then return end
    prune(answered); prune(seenReply)
    if nonce and nonce ~= "" and answered[nonce] then
        return
    end
    local ctx = (via == "CHANNEL") and { dest = srcSid, nonce = nonce or "0", dist = (dist ~= "CHANNEL") and dist or nil } or nil
    if via ~= "CHANNEL" or destSid == mySid() then
        if not allowReply(sender, now) then
            return
        end
        if nonce and nonce ~= "" then answered[nonce] = now end
        sendProfession(sender, hint, sl, ctx)
        -- if the request arrived by whisper, announce it on the channel so caches do not answer too
        if via ~= "CHANNEL" and nonce and nonce ~= "" and refreshChannel() > 0 then
            enqueue(envelope("-", nonce, "A"), nil, true)
        end
        return
    end
    -- request over the channel for another player: if I have their cache, I answer on their behalf (after waiting for the owner)
    local d = findCached(destSid, hint, sl)
    if not d then return end
    if not allowCacheReply(now) then
        return
    end
    local delay = CACHE_DELAY + math.random() * 2
    cacheTimers = cacheTimers + 1
    C_Timer.After(delay, function()
        cacheTimers = math.max(0, cacheTimers - 1)
        if nonce and nonce ~= "" and (seenReply[nonce] or answered[nonce]) then
            return
        end
        if nonce and nonce ~= "" then answered[nonce] = GetTime() end
        sendData(d, { level = d.level, class = d.class, ownerSid = destSid, dataTime = d.dataTime or d.time, cached = true,
            ownerName = d.owner }, nil, ctx)
    end)
end

--------------------------------------------------------------------------
-- LIVE crafter search.
-- Protocol (new types that 0.10.x ignores without error): over the hidden channel / guild / party, envelope
-- N^-^originGUID^nonce^S^text  (search, recipient "-" = everyone) and the reply, only from whoever matches,
-- N^searcherGUID^ownGUID^nonce^R^skillLine^cur^max^count^profession^ex1~ex2~ex3.
-- Each addon searches ONLY its own saved professions; it answers after a random delay.
--------------------------------------------------------------------------
local SEARCH_MIN, SEARCH_MAXLEN = 2, 30   -- minimum/maximum length of the searched text
local SEARCH_WINDOW = 12                  -- seconds during which replies are accepted
local SEARCH_COOLDOWN = 3                 -- minimum seconds between your own searches
local SEARCH_MAX_RESULTS = 40             -- results kept/shown at most
local SEARCH_PER_SENDER = 6              -- results per player (one per profession)
local SEARCH_IN_SENDER, SEARCH_IN_ALL = 6, 20   -- searches from others answered per minute (per sender / total)
local SEARCH_MAX_TIMERS = 3               -- replies scheduled at the same time
local SEARCH_DELAY_MIN, SEARCH_DELAY_MAX = 0.5, 3
local SEARCH_MAX_PROFS = 6               -- professions that answer per search
local searchIn = { sender = {}, all = {} }
local searchSeen = {}                     -- [nonce] = search already seen (arrives through channel, guild and party at once)
local searchTimers = 0
local curSearch, lastSearchT = nil, -100

local FOLD = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n" }
-- lowercase and without accents (to compare "encantamiento" with "Encantamiento", "capa" with "Cápa")
local function fold(s)
    s = tostring(s or ""):gsub("\195[\128-\191]", function(c) return FOLD[c] end)
    return (s:lower())
end
-- sanitized, clamped search text (same rules as everything received from the network)
local function cleanSearch(s)
    s = plain(s, SEARCH_MAXLEN):gsub("%s+", " ")
    return (strtrim and strtrim(s) or s)
end
ns.CleanSearch = cleanSearch


local function searchNotify() if ns.FinderUpdate then pcall(ns.FinderUpdate) end end

-- OWN professions matching the text q (already folded): { id, name, cur, max, count, ex }
local function searchOwn(q)
    local out = {}
    local me = db and db.chars and db.chars[myKey()]
    if not (me and type(me.profs) == "table") then return out end
    for id, p in pairs(me.profs) do
        if type(p) == "table" and type(p.recipes) == "table" and #p.recipes > 0 and type(p.name) == "string" and p.name ~= "" then
            local count, ex = 0, {}
            if fold(p.name):find(q, 1, true) then
                count = #p.recipes
            else
                for _, r in ipairs(p.recipes) do
                    if type(r) == "table" and fold(r.name):find(q, 1, true) then
                        count = count + 1
                        if #ex < 3 then ex[#ex + 1] = tostring(r.name) end
                    end
                end
            end
            if count > 0 then
                local fresh = pickProfession(me, nil, id, true) or p   -- current level
                out[#out + 1] = { id = tonumber(fresh.id) or tonumber(id) or 0, name = p.name, cur = fresh.cur, max = fresh.max,
                    count = count, ex = ex }
            end
        end
    end
    table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end)
    while #out > SEARCH_MAX_PROFS do table.remove(out) end
    return out
end

local function encodeResult(r)
    local ex = {}
    for _, e in ipairs(r.ex) do ex[#ex + 1] = plain(e, 28) end
    local function msg(examples)
        return table.concat({ "R", r.id, tonumber(r.cur) or "", tonumber(r.max) or "", r.count, clean(plain(r.name, 30)), examples }, "^")
    end
    local m = msg(table.concat(ex, "~"))
    if #m > 150 then m = msg("") end
    return m
end

local function searchAllowed(sender, now)
    local per = searchIn.sender
    local n = 0
    for _ in pairs(per) do n = n + 1 end
    if n > 200 then searchIn.sender = {}; per = searchIn.sender end
    local ls = hits(per[sender] or {}, now)
    local la = hits(searchIn.all, now)
    if #ls >= SEARCH_IN_SENDER or #la >= SEARCH_IN_ALL then return false end
    ls[#ls + 1] = now; la[#la + 1] = now
    per[sender] = ls
    return true
end

-- another player's search (via channel, guild or party). Never answer yourself.
local function handleSearch(inner, sender, dist, srcSid, nonce)
    if not db or not srcSid then return end
    if srcSid == mySid() or shortName(sender) == UnitName("player") then return end
    prune(searchSeen)
    if searchSeen[nonce] then return end   -- the same search through another route: already handled
    searchSeen[nonce] = GetTime()
    local q = fold(cleanSearch(split(inner, "^")[2]))
    if #q < SEARCH_MIN then return end
    local now = GetTime()
    if not searchAllowed(sender, now) then
        return
    end
    if searchTimers >= SEARCH_MAX_TIMERS then return end
    local res = searchOwn(q)
    if #res == 0 then return end
    local route = (dist ~= "CHANNEL") and dist or true
    local delay = SEARCH_DELAY_MIN + math.random() * (SEARCH_DELAY_MAX - SEARCH_DELAY_MIN)
    searchTimers = searchTimers + 1
    C_Timer.After(delay, function()
        searchTimers = math.max(0, searchTimers - 1)
        for _, r in ipairs(res) do enqueue(envelope(srcSid, nonce, encodeResult(r)), nil, route) end
    end)
end

-- reply R to MY current search (the nonce identifies the search; with no current search it is ignored)
local function handleSearchResult(text, sender, nonce, srcSid)
    local s = curSearch
    if not (s and s.status == "searching" and nonce == s.nonce) then
        return
    end
    if #s.results >= SEARCH_MAX_RESULTS then return end
    if shortName(sender) == UnitName("player") then return end
    local f = split(text, "^")
    -- strict numbers: out of range = message discarded (num() only clamps)
    local function strict(v, lo, hi)
        local n = num(v, -1e13, 1e13, nil)
        if n and n >= lo and n <= hi then return n end
    end
    local id = strict(f[2], 1, 99999999)
    local prof = plain(f[6], 30)
    local count = strict(f[5], 1, 9999)
    if not id or prof == "" or not count then return end
    local cur, max = strict(f[3], 0, 100000), strict(f[4], 1, 100000)
    if not max or not cur or cur > max then cur, max = nil, nil end
    local ex = {}
    for _, e in ipairs(split(f[7] or "", "~")) do
        e = plain(e, 28)
        if e ~= "" and #ex < 3 then ex[#ex + 1] = e end
    end
    local who = plain(shortName(sender), 40)
    if who == "" then return end
    local key = sender .. "|" .. prof:lower()
    if s.byKey[key] or (s.perSender[sender] or 0) >= SEARCH_PER_SENDER then return end
    s.byKey[key] = true
    s.perSender[sender] = (s.perSender[sender] or 0) + 1
    local guid = type(srcSid) == "string" and srcSid:match("^%d+%-%w+$") and ("Player-" .. srcSid) or nil
    s.results[#s.results + 1] = { who = who, sender = sender, prof = prof, id = id, cur = cur, max = max, count = count, ex = ex, guid = guid }
    searchNotify()
end

-- Starts a search. Returns true, or false + reason ("short" / "cooldown")
function ns.Search(text)
    local q = cleanSearch(text)
    if #fold(q) < SEARCH_MIN then return false, "short" end
    local now = GetTime()
    if now - lastSearchT < SEARCH_COOLDOWN then return false, "cooldown" end
    lastSearchT = now
    if curSearch then curSearch.status = "cancelled" end
    local nonce = "s" .. tostring(math.random(10000, 99999))
    local s = { nonce = nonce, text = q, t0 = now, results = {}, byKey = {}, perSender = {}, status = "searching" }
    curSearch = s
    local useChan = refreshChannel() > 0
    local routes = ns.GroupRoutes()
    if not useChan and #routes == 0 then
        s.status = "noroute"
        searchNotify()
        return true
    end
    local msg = "S^" .. clean(q)
    if useChan then enqueue(envelope("-", nonce, msg), nil, true) end
    for _, dist in ipairs(routes) do enqueue(envelope("-", nonce, msg), nil, dist) end
    note(L.SEARCHING:format(q))
    C_Timer.After(SEARCH_WINDOW, function()
        if curSearch == s and s.status == "searching" then
            s.status = "done"
            searchNotify()
        end
    end)
    searchNotify()
    return true
end

-- Closes the search (closing the window or a new one): anything arriving later is not accepted
function ns.SearchCancel(why)
    local s = curSearch
    curSearch = nil
end

function ns.SearchState()
    local s = curSearch
    if not s then return { status = "idle", n = 0, results = {} } end
    return { status = s.status, text = s.text, n = #s.results, results = s.results, elapsed = GetTime() - s.t0 }
end

-- asks for a result's full list with the usual Q request (opens the normal recipe window)
function ns.OpenCrafter(r)
    if type(r) ~= "table" or type(r.sender) ~= "string" or r.sender == "" then return end
    if ns.UserOpen then ns.UserOpen() end
    if ns.CancelRequest then ns.CancelRequest("opening the list of a search result") end
    if ns.LoadStart then
        pcall(ns.LoadStart, { target = r.sender, prof = r.prof, guid = r.guid, skillLine = r.id,
            step = L.LOAD_ADDON:format(plain(shortName(r.sender), 40)),
            onCancel = function() if ns.CancelRequest then ns.CancelRequest() end end,
            onRetry = function() ns.OpenCrafter(r) end })
    end
    ns.Request(r.sender, r.prof, r.guid, r.id)
end

--------------------------------------------------------------------------
-- List of crafters for hire. Nobody is in it unless they ask for it (button in the search, or /cf work).
-- Messages to everyone (recipient "-"; 1.x ignores them), over the hidden channel, guild and group:
--   W^A^skillLine:cur:max:recipes:name~...   I am available with these professions (on entering, and every few minutes)
--   W^X                                      I am not any more
--   W^?                                      who is available? (on opening the list)
-- Everybody hears the answers, so each crafter answers at most once every BOARD_QUIET seconds no matter how many ask.
--------------------------------------------------------------------------
-- Between hidden realms messages may arrive in one direction only (seen in the log: the question never reached the
-- crafter, but their messages did arrive). So the list must fill up with the announcements alone, without questions.
-- Whoever logs in waits for the next announcement, so they are frequent while there are few crafters.
local BOARD_TICK = 15
local function boardEvery(n) return n <= 10 and 15 or n <= 30 and 45 or n <= 80 and 90 or 170 end
local BOARD_KEEP = 600                    -- the list is saved: on login, crafters seen in the last 10 minutes are shown
local BOARD_EXPIRE = 400                  -- without news for this long = gone, at most
-- Gone after missing about three announcements, at the pace seen in that crafter (gap): a minute and a half with few of them
local function isGone(c, now, n)
    return now - c.t > math.max(90, math.min(BOARD_EXPIRE, (c.gap or boardEvery(n)) * 3 + 30))
end
local BOARD_QUIET = 30                    -- minimum seconds between answers, and between my own questions
local BOARD_MAX = 300                     -- crafters kept
local BOARD_PROFS = 6                     -- professions per crafter
local board = {}                          -- [sender] = { t, guid, profs = { { id, name, cur, max, count } } }
local lastAnnounce, lastBoardAsk, boardTicker = {}, -100, nil   -- lastAnnounce[route] = time

local function boardRoutes()
    local r = ns.GroupRoutes()
    if refreshChannel() > 0 then table.insert(r, 1, true) end
    return r
end

function ns.Listed()
    local me = db and db.chars and db.chars[myKey()]
    return me ~= nil and me.listed == true
end

-- my saved professions: { id, name, cur, max, count, on = ticked to be offered }. The choice is kept per character (me.offer);
-- without one, all of them are offered.
function ns.MyProfessions()
    local me = db and db.chars and db.chars[myKey()]
    local list = {}
    for id, p in pairs(me and me.profs or {}) do
        if type(p) == "table" and type(p.recipes) == "table" and #p.recipes > 0 and type(p.name) == "string" and p.name ~= "" then
            local fresh = pickProfession(me, nil, id, true) or p
            list[#list + 1] = { id = tonumber(id) or 0, name = (clean(plain(p.name, 24)):gsub(":", " ")), cur = fresh.cur, max = fresh.max,
                count = #p.recipes, on = type(me.offer) ~= "table" or me.offer[id] == true }
        end
    end
    table.sort(list, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
    return list
end

-- what is announced: the message and the names (nil if nothing is offered)
local function myOffer()
    local out, names = "W^A^", {}
    for _, p in ipairs(ns.MyProfessions()) do
        local e = table.concat({ p.id, tonumber(p.cur) or "", tonumber(p.max) or "", p.count, p.name }, ":")
        if p.on and #names < BOARD_PROFS and #out + #e <= 175 then
            out = out .. (#names > 0 and "~" or "") .. e
            names[#names + 1] = p.name
        end
    end
    if #names == 0 then return nil end
    return out, table.concat(names, ", ")
end

local function tell(msg, route) enqueue(envelope("-", "w" .. math.random(10000, 99999), msg), nil, route) end

local function boardSize()
    local n = 0
    for _ in pairs(board) do n = n + 1 end
    return n
end

local leavingAt                           -- logging out: the others are told at once, without waiting for the expiry
local function announce(only)
    local offer = ns.Listed() and myOffer()
    if not offer or (leavingAt and GetTime() - leavingAt < 40) then return end
    for _, route in ipairs(only and { only } or boardRoutes()) do
        if not lastAnnounce[route] then dlog("LIST announcing me over " .. (route == true and "CHANNEL" or route)) end
        lastAnnounce[route] = GetTime()
        tell(offer, route)
    end
end

function ns.Leaving(yes)
    if not ns.Listed() then return end
    leavingAt = yes and GetTime() or nil
    if yes then for _, route in ipairs(boardRoutes()) do tell("W^X", route) end else announce() end
end
-- on login, and on entering the list
function ns.BoardStart()
    if not ns.Listed() then return end
    announce()
    if not boardTicker then boardTicker = C_Timer.NewTicker(BOARD_TICK, function()
            if GetTime() - (lastAnnounce.all or -1000) >= boardEvery(boardSize()) - 1 then
                lastAnnounce.all = GetTime()
                announce()
            end
        end) end
end

-- enters or leaves the list with the professions chosen last time (all, if none was); returns the new state
function ns.SetListed(on)
    local me = db.chars[myKey()]
    if on then
        if not me or #ns.MyProfessions() == 0 then say(L.WORK_NONE); return false end
        me.listed = true
        if not myOffer() then me.offer = nil end      -- the chosen ones are no longer there
        local _, names = myOffer()
        ns.BoardStart()
        say(L.WORK_ON:format(names))
    elseif ns.Listed() then
        me.listed = nil
        if boardTicker then boardTicker:Cancel(); boardTicker = nil end
        for _, route in ipairs(boardRoutes()) do tell("W^X", route) end
        say(L.WORK_OFF)
    end
    searchNotify()
    return ns.Listed()
end

-- ticks or unticks a profession. It does not enter the list (that is SetListed); in it, the others see the change.
local offerToken = 0
function ns.ToggleOffer(id)
    local me = db.chars[myKey()]
    if not me then return end
    local offer, any = {}, false
    for _, p in ipairs(ns.MyProfessions()) do
        local on = p.on
        if p.id == id then on = not on end
        if on then offer[p.id] = true; any = true end
    end
    me.offer = offer
    if not ns.Listed() then return end
    if not any then ns.SetListed(false) return end      -- nothing left to offer
    offerToken = offerToken + 1
    local tok = offerToken
    C_Timer.After(1, function() if tok == offerToken then announce() end end)     -- several changes, one message
    searchNotify()
end

-- asks who is available (on opening the list)
function ns.BoardAsk()
    local now = GetTime()
    if now - lastBoardAsk < BOARD_QUIET then return end
    local routes = boardRoutes()
    dlog("LIST opened: " .. #routes .. " routes, channel=" .. tostring(chanId) .. ", crafters known=" .. boardSize())
    if #routes == 0 then                  -- just logged in: the channel is not ready yet
        C_Timer.After(5, function() if ns.FinderShown and ns.FinderShown() then ns.BoardAsk() end end)
        return
    end
    lastBoardAsk = now
    for _, route in ipairs(routes) do tell("W^?", route) end
end

local function handleBoard(inner, sender, dist, srcSid)
    if shortName(sender) == UnitName("player") then return end
    local op = inner:sub(3, 3)
    local now = GetTime()
    if op == "?" and ns.Listed() or op ~= "?" and not board[sender] then
        dlog(("LIST received %s from %s (%s) over %s"):format(op, plain(sender, 60), srcSid, tostring(dist)))
    end
    if op == "?" then
        local route = (dist == "CHANNEL") and true or dist
        if not ns.Listed() or now - (lastAnnounce[route] or -100) < BOARD_QUIET then return end
        lastAnnounce[route] = now     -- reserved: the next questions are covered by this answer
        C_Timer.After(0.5 + math.random() * 4, function() announce(route) end)
    elseif op == "X" then
        if board[sender] then board[sender] = nil; searchNotify() end
        if db and db.board then db.board[sender] = nil end
    elseif op == "A" then
        local guid = srcSid:match("^%d+%-%w+$") and ("Player-" .. srcSid) or nil
        local profs, seen = {}, {}
        for _, e in ipairs(split(inner:sub(5), "~")) do
            local id, cur, max, count, name = e:match("^(%d+):(%d*):(%d*):(%d+):(.+)$")
            id, count, name = tonumber(id), tonumber(count), plain(name, 30)
            cur, max = tonumber(cur), tonumber(max)
            if not (cur and max and max > 0 and max <= 100000 and cur <= max) then cur, max = nil, nil end
            if id and id >= 1 and id <= 99999999 and count >= 1 and count <= 9999 and name ~= "" and not seen[id] and #profs < BOARD_PROFS then
                seen[id] = true
                profs[#profs + 1] = { id = id, name = name, cur = cur, max = max, count = count }
            end
        end
        if #profs == 0 or plain(shortName(sender), 40) == "" then return end
        if not board[sender] then
            local n = 0
            for k, c in pairs(board) do
                if isGone(c, now, boardSize()) then
                    board[k] = nil
                    if db and db.board then db.board[k] = nil end
                else n = n + 1 end
            end
            if n >= BOARD_MAX then return end
        end
        -- pace: the longer of the last two gaps (an answer to a question comes sooner than usual)
        local was = board[sender]
        local gap = was and not was.old and math.min(170, now - was.t) or nil
        board[sender] = { t = now, guid = guid, profs = profs, last = gap, gap = gap and math.max(gap, was.last or 15) }
        if ns.ChatBack then ns.ChatBack(sender) end
        searchNotify()
        if not db then return end
        db.board = db.board or {}
        db.board[sender] = { t = time(), guid = guid, profs = profs }
    end
end

-- saved list, on loading: recent crafters are shown (marked as old) until they announce themselves again
local function boardLoad()
    local saved, now = type(db.board) == "table" and db.board or {}, time()
    db.board = {}
    for sender, c in pairs(saved) do
        local age = type(c) == "table" and type(c.profs) == "table" and type(c.t) == "number" and now - c.t or -1
        if type(sender) == "string" and age >= 0 and age < BOARD_KEEP then
            db.board[sender] = c
            board[sender] = { t = GetTime(), guid = c.guid, profs = c.profs, old = true }
        end
    end
    -- whoever says nothing in a while is no longer there
    C_Timer.After(120, function()
        for k, c in pairs(board) do if c.old then board[k] = nil end end
        searchNotify()
    end)
end
ns.BoardLoad = boardLoad

-- name of a profession in this client's language, or the one received
local function localProfession(id, name)
    local fn = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
    local ok, info = pcall(fn or function() end, id)
    local n = ok and type(info) == "table" and info.professionName
    return type(n) == "string" and n ~= "" and n or name
end

-- the list, in the same form as search results: one entry per crafter and profession, by profession and level
function ns.Board()
    local out, now, n = {}, GetTime(), boardSize()
    for sender, c in pairs(board) do
        if c.old or not isGone(c, now, n) then
            for _, p in ipairs(c.profs) do
                out[#out + 1] = { who = plain(shortName(sender), 40), sender = sender, guid = c.guid, prof = localProfession(p.id, p.name),
                    id = p.id, cur = p.cur, max = p.max, count = p.count, ex = {}, listed = true, old = c.old }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.prof ~= b.prof then return a.prof < b.prof end
        if (a.cur or 0) ~= (b.cur or 0) then return (a.cur or 0) > (b.cur or 0) end
        return a.sender < b.sender
    end)
    return out
end
function ns.IsListed(sender)
    local c = board[sender]
    return c ~= nil and not isGone(c, GetTime(), boardSize())
end

--------------------------------------------------------------------------
-- Conversations with crafters, shown inside the search window. They are ordinary whispers that start with a visible mark,
-- so a message written from the window and a direct whisper are never confused, even between the same two players:
--   with the mark: only in the window of whoever has the addon (who does not have it just reads it in the chat);
--   without it: a whisper of the game like any other, which the addon neither keeps nor touches.
-- The mark travels in the message itself: an addon message announcing it might not arrive between realms.
-- They are not repeated in the game's chat, so they are saved (on this computer, the last lines, a week at most) and there
-- is always a notice: see ns.ChatUpdate and the number on the minimap button.
--------------------------------------------------------------------------
local MARK = "[CrossRealm] "
local MAX_CHATS, MAX_LINES = 20, 100
local KEEP_LINES, KEEP_CHATS = 40, 7 * 86400
local chatSeq = 0
local function stamp(c) chatSeq = chatSeq + 1; c.t, c.n = time(), chatSeq end
local chats = {}                          -- { who, sender, guid, lines = { { text, out, sys, t, state, why } }, unread, t, away }
                                          -- state of what I send: "sending", "failed" (why), nil = delivered

local function findChat(name)
    for _, c in ipairs(chats) do if samePlayer(name, c.sender) then return c end end
end
function ns.Chats()
    table.sort(chats, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.n > b.n end)
    return chats
end
function ns.Unread()
    local n = 0
    for _, c in ipairs(chats) do n = n + c.unread end
    return n
end
function ns.ChatRead(c)
    c.unread = 0
    if ns.MinimapBadge then ns.MinimapBadge(ns.Unread()) end
end
-- opens (or finds) the conversation with a player
function ns.ChatWith(name, guid)
    local c = findChat(name)
    if not c then
        c = { who = plain(shortName(name), 40), sender = name, guid = guid, lines = {}, unread = 0 }
        if c.who == "" then return nil end
        stamp(c)
        while #ns.Chats() >= MAX_CHATS do table.remove(chats) end
        chats[#chats + 1] = c
    end
    return c
end
local function addLine(c, text, out, sys, notice)
    stamp(c)
    local line = { text = text, out = out, sys = sys, t = time(), notice = notice, state = out == "sending" and out or nil }
    if out then line.out = true end
    c.lines[#c.lines + 1] = line
    if #c.lines > MAX_LINES then table.remove(c.lines, 1) end
    if not out and not sys or notice then c.unread = c.unread + 1 end
    if ns.ChatUpdate then pcall(ns.ChatUpdate, c, line) end
    if ns.MinimapBadge then ns.MinimapBadge(ns.Unread()) end
    return line
end
-- what I sent was delivered (why = nil) or not
local function settle(c, line, why)
    line.state, line.why = why and "failed" or nil, why
    if ns.ChatUpdate then pcall(ns.ChatUpdate, c) end
end
local function pendingLine(c, text, state)
    for _, l in ipairs(c.lines) do if l.state == state and (text == nil or l.text == text) then return l end end
end
-- the player is not online: out of the list until their addon is heard again
local function setAway(c)
    c.away = GetTime()
    for k in pairs(board) do
        if samePlayer(k, c.sender) then
            board[k] = nil
            if db and db.board then db.board[k] = nil end
        end
    end
    searchNotify()
end
-- their addon is heard again. If something was not delivered and they had really been away, there is a notice; the message
-- is never sent by itself.
function ns.ChatBack(name)
    local c = findChat(name)
    if not c or not c.away then return end
    local away = GetTime() - c.away
    c.away = nil
    if away > 40 and pendingLine(c, nil, "failed") then addLine(c, L.CHAT_BACK:format(c.who), false, true, true) end
end
-- on leaving the game or /reload.
local function saveChats()
    if not db then return end
    local out = {}
    for _, c in ipairs(ns.Chats()) do
        if #c.lines > 0 then
            local lines = {}
            for i = math.max(1, #c.lines - KEEP_LINES + 1), #c.lines do
                local l = c.lines[i]
                lines[#lines + 1] = { text = l.text, out = l.out or nil, sys = l.sys or nil, t = l.t,
                    state = l.state and "failed" or nil, why = l.state and (l.why or L.CHAT_LOST) or nil }
            end
            out[#out + 1] = { sender = c.sender, guid = c.guid, unread = c.unread, t = c.t, lines = lines }
        end
    end
    db.talks = type(db.talks) == "table" and db.talks or {}      -- [character]
    db.talks[myKey()] = #out > 0 and out or nil
end
local function loadChats()
    local saved = db and type(db.talks) == "table" and db.talks[myKey()]
    if type(saved) ~= "table" then return end
    for i = #saved, 1, -1 do
        local s = saved[i]
        if type(s) == "table" and type(s.sender) == "string" and type(s.lines) == "table" and type(s.t) == "number" and time() - s.t < KEEP_CHATS then
            local c = ns.ChatWith(s.sender, type(s.guid) == "string" and s.guid or nil)
            if c then
                for _, l in ipairs(s.lines) do
                    if type(l) == "table" and type(l.text) == "string" and type(l.t) == "number"
                        and (l.state == nil or l.state == "failed" and type(l.why) == "string") then c.lines[#c.lines + 1] = l end
                end
                c.t, c.unread = s.t, math.min(#c.lines, tonumber(s.unread) or 0)
            end
        end
    end
    if ns.Unread() == 0 then return end
    if ns.MinimapBadge then ns.MinimapBadge(ns.Unread()) end
    C_Timer.After(5, function()           -- still unread from before
        for _, c in ipairs(ns.Chats()) do
            if c.unread > 0 and ns.ChatUpdate then pcall(ns.ChatUpdate, c, c.lines[#c.lines]) return end
        end
    end)
end
-- With "new tab on whisper" the game opens the tab without asking the filters: it would be an empty one. Only a tab that
-- has just been opened by a marked message is closed; the ones of direct whispers are not touched.
local function closeTab(kind, target, from)
    if kind ~= "WHISPER" or from ~= nil or type(target) ~= "string" or (issecretvalue and issecretvalue(target)) then return end
    local at = GetTime()                  -- the same for everything that happens in this frame
    local function try(left)
        local c = findChat(target)
        if not c or c.markedAt ~= at or (c.directAt or -1) >= at then return end
        if InCombatLockdown and InCombatLockdown() then
            if left > 0 then C_Timer.After(3, function() try(left - 1) end) end
            return
        end
        for _, name in pairs(CHAT_FRAMES or {}) do
            local fr = _G[name]
            if type(fr) == "table" and fr.isTemporary and fr.inUse and fr.chatType == "WHISPER" and fr.chatTarget == target then
                local ok, err = pcall(ns.SecureCall, FCF_Close, fr)
                dlog("TALK tab of the game closed: " .. tostring(ok) .. " " .. tostring(err or ""))
                return
            end
        end
    end
    C_Timer.After(0, function() try(200) end)
end
ns.CloseTab = closeTab
-- sends a whisper (only from a key press or click of the player). It is shown at once as "sending" until the game confirms it;
-- if it does not, the text stays there to retry. again = the failed line that is being retried.
function ns.ChatSend(c, text, again)
    text = tostring(text or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return false end
    local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    c.sentAt = GetTime()
    for i, l in ipairs(c.lines) do if l == again then table.remove(c.lines, i) break end end
    local line = addLine(c, text, "sending")
    C_Timer.After(6, function()           -- the game neither confirmed it nor gave an error
        if line.state == "sending" then settle(c, line, L.CHAT_LOST) end
    end)
    if not (fn and pcall(fn, MARK .. text, "WHISPER", nil, c.sender)) then settle(c, line, L.CHAT_FAIL) end
    return true
end
local function readable(text, author)
    if issecretvalue and (issecretvalue(text) or issecretvalue(author)) then return false end
    return type(text) == "string" and type(author) == "string" and author ~= ""
end
local function marked(text) return text:sub(1, #MARK) == MARK end
-- a whisper of the game, received or sent
local function onWhisper(event, text, author, guid)
    if not readable(text, author) then return end
    local out = event == "CHAT_MSG_WHISPER_INFORM"
    if not marked(text) then
        local c = findChat(author)
        if c then c.directAt = GetTime() end      -- see closeTab
        return
    end
    text = text:sub(#MARK + 1)
    if issecretvalue and issecretvalue(guid) then guid = nil end
    local c = ns.ChatWith(author, not out and type(guid) == "string" and guid or nil)
    if not c or text == "" then return end
    c.markedAt = GetTime()
    dlog("TALK " .. (out and "delivered to " or "received from ") .. plain(author, 60))      -- never the text
    c.away = nil
    -- mine, already on screen: the same text, or the oldest one waiting (the game may change a text); a late one counts too
    local line = out and (pendingLine(c, text, "sending") or pendingLine(c, text, "failed") or pendingLine(c, nil, "sending"))
    if line then line.text = text; settle(c, line) else addLine(c, text, out) end
end
-- the game's answer to something just sent from the window (and not to a direct whisper)
local function justSent(c) return c ~= nil and c.sentAt ~= nil and GetTime() - c.sentAt < 6 end
-- automatic answers of somebody who is away or busy
local function onAway(event, text, author)
    local c = readable(text, author) and findChat(author)
    if not c or not justSent(c) then return end
    local say, last = (event == "CHAT_MSG_AFK" and L.CHAT_AFK or L.CHAT_DND):format(plain(text, 200)), nil
    for _, l in ipairs(c.lines) do if l.sys then last = l.text end end
    if last ~= say then addLine(c, say, false, true) end
end
-- The game's answers to a whisper that could not be delivered. Its own texts (ERR_CHAT_...) say which ones they are.
local chatErrors
local function chatError(text)
    if not chatErrors then
        chatErrors = {}
        for k, v in pairs(_G) do
            if type(k) == "string" and type(v) == "string" and k:sub(1, 9) == "ERR_CHAT_" then
                local p = v:gsub("%%%d?%$?s", "\1"):gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0"):gsub("\1", "(.+)")
                chatErrors[#chatErrors + 1] = { p = "^" .. p .. "$", off = k:find("NOT_FOUND", 1, true) ~= nil }
            end
        end
    end
    for _, e in ipairs(chatErrors) do
        local ok, who = pcall(string.match, text, e.p)
        if ok and who then return e, who end
    end
end
-- conversation that a system message is about, and whether it means "not online"
local function systemChat(text)
    if issecretvalue and issecretvalue(text) or type(text) ~= "string" then return end
    local e, who = chatError(text)
    if not e then return end
    if e.off then
        local c = findChat(who)
        if justSent(c) then return c, true end
        return
    end
    for _, c in ipairs(chats) do if pendingLine(c, nil, "sending") then return c, false end end
end
local function systemFilter(_, _, text) return (systemChat(text)) ~= nil end      -- shown in the conversation instead
ns.SystemFilter = systemFilter
function ns.ChatSystem(text)
    local c, off = systemChat(text)
    if not c then return end
    if off then setAway(c) end
    local line = pendingLine(c, nil, "sending")
    if line then settle(c, line, off and L.CHAT_GONE or plain(text, 60)) elseif ns.ChatUpdate then pcall(ns.ChatUpdate, c) end
end
-- What has the mark is only in the window, open or not
local function whisperFilter(_, event, text, author)
    if not readable(text, author) then return false end
    if event == "CHAT_MSG_AFK" or event == "CHAT_MSG_DND" then return justSent(findChat(author)) end
    return marked(text)
end
ns.WhisperFilter = whisperFilter

-- guid/skillLine (from the link) also allow requesting it over the hidden channel.
local lastAsk   -- last request by whisper: the game's "player not found" about it goes to the log
function ns.Request(target, hint, guid, skillLine)
    if not target or target == "" then return end
    if shortName(target) == UnitName("player") and (not guid or guid == UnitGUID("player")) then
        say(L.OWN_K); return
    end
    local key = shortName(target)
    local cached = hint and hint ~= "" and db.cache[key .. "|" .. hint:lower()] or nil
    if cached then
        -- old data: always with a notice in the window
        local shown = {}
        for k, v in pairs(cached) do shown[k] = v end
        shown.notice = cached.notice or L.NOTICE_OLD:format(fmtDate(cached.dataTime or cached.time))
        ns.ShowData(target, shown)
    end
    reqSeq = reqSeq + 1
    local nonce = tostring(math.random(10000, 99999))
    local destSid = sidOf(guid)
    local useChan = destSid ~= nil and refreshChannel() > 0
    local routes = destSid and ns.GroupRoutes() or {}
    local wait = (useChan or #routes > 0) and CHAN_TIMEOUT or REPLY_TIMEOUT
    local entry = { t = GetTime(), got = false, seq = reqSeq,
        nonce = nonce, destSid = destSid, target = target, key = key, guid = guid, skillLine = skillLine,
        unknownRealm = (guid and ns.UnknownRealm and ns.UnknownRealm(guid)) or nil }
    pending[key] = entry
    byNonce[nonce] = entry
    local q = "Q^" .. clean(hint or "") .. "^" .. tostring(skillLine or "") .. "^" .. nonce
    local ok, serr = true, nil
    -- ALWAYS whisper, also to another realm with an unknown name: on WoW Forever chat gives the author
    -- without realm ("Name") and the server resolves the name without realm. If the whisper lands on a namesake in your own
    -- realm, their reply is discarded (the header GUID must match the requested one).
    ok, serr = pcall(send, q, target)
    lastAsk = { name = shortName(target):lower(), t = GetTime() }
    dlog(("REQUEST to [%s] guid=%s me=%s channel=%s groups=%s"):format(plain(tostring(target), 60), tostring(guid),
        tostring(mySid()), tostring(useChan), table.concat(routes, ",")))
    logTraffic("ADDON SENT (" .. tostring(serr) .. ") to", q, target)
    if useChan then enqueue(envelope(destSid, nonce, q), nil, true) end
    if #routes > 0 then
        for _, dist in ipairs(routes) do enqueue(envelope(destSid, nonce, q), nil, dist) end
    end
    C_Timer.After(wait, function()
        if byNonce[nonce] == entry then byNonce[nonce] = nil end
        if pending[key] == entry and not entry.got then
            pending[key] = nil
            if not cached then
                quiet(L.NO_ADDON:format(key))
                if entry.seq == reqSeq and ns.LoadFail then
                    local who = plain(key, 40)
                    pcall(ns.LoadFail, L.FAIL_TITLE, L.FAIL_NOADDON:format(who, who))
                end
            end
        end
    end)
    return ok
end

-- is the message sender the owner of the requested link? (name and, if both carry it, realm)
local function fromOwner(sender, p)
    if not (p and p.target) then return false end
    return samePlayer(sender, tostring(p.target))
end

-- local cache: at most MAX_CACHE entries; the oldest and those that do not look like a recipe are discarded
local cacheOrder = 0
local function stampCache(d) cacheOrder = cacheOrder + 1; d.o = cacheOrder end   -- arrival order (breaks ties in time)
local function trimCache()
    if not (db and db.cache) then return end
    local list = {}
    for k, d in pairs(db.cache) do
        if type(d) ~= "table" or type(d.recipes) ~= "table" then db.cache[k] = nil
        else list[#list + 1] = { k = k, t = tonumber(d.time) or tonumber(d.dataTime) or 0, o = tonumber(d.o) or 0 } end
    end
    if #list > MAX_CACHE then
        table.sort(list, function(a, b)
            if a.t ~= b.t then return a.t < b.t end
            if a.o ~= b.o then return a.o < b.o end
            return a.k < b.k
        end)
        for i = 1, #list - MAX_CACHE do db.cache[list[i].k] = nil end
    end
end
ns.TrimCache = trimCache

local function finish(sender, s, via, p)
    local hdr = s.hdr
    local body = table.concat(s.parts)
    local catStr, recStr = body:match("^([^\t]*)\t(.*)$")
    if not catStr then catStr, recStr = "", body end
    sessions[sender .. "|" .. via] = nil
    if not p then return end   -- without a request of our own nothing is accepted (unsolicited replies)
    local key = p.key
    -- security: the recipes must belong to the requested player (never show someone else's). If we know their GUID,
    -- the header must carry it and it must match (a header without GUID is not valid).
    local want = p.destSid or sidOf(p.guid)
    if want and hdr.ownerSid ~= want then
        return
    end
    -- whoever is not the link owner never passes as them: their data is always marked as cache
    local cachedData = hdr.cached or not fromOwner(sender, p)
    local cats = {}
    if catStr ~= "" then
        for _, c in ipairs(split(catStr, "~")) do
            if #cats >= MAX_CATS then break end
            cats[#cats + 1] = plain(c, 60)
        end
    end
    local now = time()
    local data = {
        id = hdr.id, name = hdr.name, cur = hdr.cur, max = hdr.max, level = hdr.level,
        class = hdr.class, cats = cats, recipes = decodeRecipes(recStr, #cats),
        time = now, owner = key, providedBy = plain(shortName(sender), 40), via = via,
        -- the GUID is only the one we asked for (verified above); without an own GUID it is not shared later on anyone's behalf
        guid = want and ("Player-" .. want) or nil,
        skillLine = p.skillLine or hdr.id,
        dataTime = (hdr.dataTime > 0 and hdr.dataTime <= now + 86400) and hdr.dataTime or now,
    }
    if cachedData then
        data.fromCache = true
        data.notice = L.NOTICE_CACHE:format(plain(shortName(sender), 40), fmtDate(data.dataTime))
    end
    local ckey = key .. "|" .. tostring(data.name or ""):lower()
    local old = db.cache[ckey]
    -- cache data (or from someone who is not the owner) never overwrites data from the owner or from the game
    local replace = not old or (not cachedData) or (old.fromCache and (old.dataTime or old.time or 0) <= data.dataTime)
    if replace and #data.recipes > 0 then stampCache(data); db.cache[ckey] = data; trimCache() end
    local entry = p
    if entry then
        if pending[entry.key] == entry then pending[entry.key] = nil end
        if entry.nonce and byNonce[entry.nonce] == entry then byNonce[entry.nonce] = nil end
    end
    -- reply to a request already replaced by another link: it is cached but not shown
    if not entry or entry.seq ~= reqSeq then
        return
    end
    if #data.recipes == 0 then
        if ns.LoadFail then pcall(ns.LoadFail, L.FAIL_TITLE, L.FAIL_NODATA:format(plain(shortName(sender), 40))) end
        return
    end
    if cachedData then
        note(L.LOADED_CACHE:format(#data.recipes, key, shortName(sender), fmtDate(data.dataTime)))
    else
        note(L.LOADED:format(#data.recipes, shortName(sender)))
    end
    ns.ShowData(entry.target or sender, data)
end

-- via: "WHISPER" or "CHANNEL" (on the channel, nonce identifies my request)
local function onMessage(text, sender, via, nonce, srcSid)
    via = via or "WHISPER"
    if type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    local kind = text:sub(1, 1)
    local function pendingFor()
        if via == "CHANNEL" then return nonce and byNonce[nonce] end
        local p = pending[shortName(sender)]
        if p then return p end
        -- the game may give the sender with or without the surname (see samePlayer)
        for _, q in pairs(pending) do
            if samePlayer(sender, q.target) then return q end
        end
    end
    if kind == "Q" then
        handleQuery(text, sender, via)
    elseif kind == "R" then
        -- crafter search reply: only through the channel/guild/party, never by whisper
        if via == "CHANNEL" and nonce then handleSearchResult(text, sender, nonce, srcSid) end
    elseif kind == "E" then
        local p = pendingFor()
        -- without a request of our own there is nothing to answer; over the channel only the owner's "no data" counts
        if not p or (via == "CHANNEL" and not fromOwner(sender, p)) then return end
        -- whisper to a name without realm: it could be a namesake from my realm; their "no data" does not count
        if via == "WHISPER" and p.unknownRealm then
            return
        end
        p.got = true
        if p then
            if pending[p.key] == p then pending[p.key] = nil end
            if p.nonce then byNonce[p.nonce] = nil end
        end
        quiet(L.NO_DATA:format(shortName(sender)))
        if p.seq == reqSeq and ns.LoadFail then pcall(ns.LoadFail, L.FAIL_TITLE, L.FAIL_NODATA:format(plain(shortName(sender), 40))) end
        if p and p.fallback then p.fallback() end
    elseif kind == "H" then
        local f = split(text, "^")
        local n = num(f[3], 1, MAX_CHUNKS, nil)   -- "thousands of chunks" → rejected (memory)
        local raw = tonumber(f[3]) or 0
        if not n or raw < 1 or raw > MAX_CHUNKS then
            return
        end
        local sid = f[2]
        if type(sid) ~= "string" or #sid < 1 or #sid > 12 or not sid:match("^%w+$") then return end
        local p = pendingFor()
        if not p then   -- unsolicited replies (whisper or channel without a current request): never accepted
            return
        end
        p.got = true
        prune(sessions)
        local skey = sender .. "|" .. via
        local ownerSid = f[11]
        if type(ownerSid) ~= "string" or #ownerSid > 40 or not ownerSid:match("^%d+%-%w+$") then ownerSid = "" end
        local class = plain(f[9], 20)
        if not class:match("^%u+$") then class = "" end
        local hadSession = sessions[skey] ~= nil
        sessions[skey] = {
            sid = sid, n = n, parts = {}, count = 0, t = GetTime(), p = p,
            hdr = { id = num(f[4], 0, 99999999, 0), name = plain(f[5], 60), cur = num(f[6], 0, 100000, nil),
                max = num(f[7], 0, 100000, nil), level = num(f[8], 0, 999, 0), class = class,
                total = num(f[10], 0, MAX_RECIPES, 0), ownerSid = ownerSid, dataTime = num(f[12], 0, 4102444800, 0),
                cached = f[13] == "1", ownerName = plain(f[14], 40) },
        }
        if sessions[skey].hdr.name == "" then sessions[skey].hdr.name = "?" end
        if not hadSession then note(L.LOADING:format(plain(shortName(sender), 40), 0, n)) end
        if p.seq == reqSeq then
            if ns.LoadStep then pcall(ns.LoadStep, L.LOAD_RECV:format(plain(shortName(sender), 40))) end
            if ns.LoadProgress then pcall(ns.LoadProgress, 0, n) end
        end
        C_Timer.After(STALL_TIMEOUT, function()
            local s = sessions[skey]
            if s and s.sid == sid and s.count < s.n and GetTime() - s.t >= STALL_TIMEOUT then
                sessions[skey] = nil
                if s.p and s.p.seq == reqSeq and ns.LoadFail then
                    pcall(ns.LoadFail, L.FAIL_TITLE, L.FAIL_STALL:format(plain(shortName(sender), 40), s.count, s.n))
                    if s.p.fallback then s.p.fallback() end
                end
            end
        end)
    elseif kind == "D" then
        local sid, i, payload = text:match("^D%^([^%^]*)%^(%d+)%^(.*)$")
        local s = sessions[sender .. "|" .. via]
        if not (s and s.sid == sid) then return end
        i = num(i, 0, 99999999, 0)
        if i < 1 or i > s.n or s.parts[i] or #payload > 255 then return end
        s.parts[i] = payload
        s.count = s.count + 1
        s.t = GetTime()
        if s.p and s.p.seq == reqSeq and ns.LoadProgress then pcall(ns.LoadProgress, s.count, s.n) end
        if s.count == s.n then
            finish(sender, s, via, s.p)
        elseif s.count % 20 == 0 then
            note(L.LOADING:format(shortName(sender), s.count, s.n))
        end
    end
end

function ns.NoteSystem(text)
    ns.ChatSystem(text)
    if not lastAsk or GetTime() - lastAsk.t > 10 then return end
    if issecretvalue and issecretvalue(text) or type(text) ~= "string" then return end
    if text:lower():find(lastAsk.name:match("^%S+") or lastAsk.name, 1, true) then dlog("SYSTEM after the request: " .. plain(text, 150)) end
end

-- message received over the hidden channel: N^recipient^sender^nonce^message
local function onChannel(text, sender, dist)
    if type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    dist = dist or "CHANNEL"
    local dest, src, nonce, inner = text:match("^N%^([^%^]*)%^([^%^]*)%^([^%^]*)%^(.*)$")
    if not dest then return end
    -- envelope fields validated (they are used as table keys and forwarded in replies)
    if #dest > 40 or #src > 40 or not dest:match("^[%w%-]+$") or not src:match("^[%w%-]+$") or not validNonce(nonce) then return end
    if src == mySid() then   -- echo of what I sent (in the log it proves that this client does receive addon messages)
        logTraffic("ADDON ECHO " .. dist .. " from", text, sender)
        return
    end
    if dest == mySid() then logTraffic("ADDON RECEIVED " .. dist .. " from", text, sender) end
    local kind = inner:sub(1, 1)
    if kind == "Q" then
        handleQuery(inner, sender, "CHANNEL", dest, src, dist)
    elseif kind == "S" then
        -- crafter search (to everyone, recipient "-")
        if dest == "-" then handleSearch(inner, sender, dist, src, nonce) end
    elseif kind == "W" then
        -- list of crafters for hire (to everyone)
        if dest == "-" then handleBoard(inner, sender, dist, src) end
    else
        seenReply[nonce] = GetTime()
        if dest == mySid() and kind ~= "A" then
            onMessage(inner, sender, "CHANNEL", nonce, src)
        end
    end
end

ns.Receive = onChannel

--------------------------------------------------------------------------
-- Click on another player's profession link
--------------------------------------------------------------------------
-- Safe interception: instead of hooksecurefunc (which cannot cancel anything) the
-- OnHyperlinkClick script of each chat window is wrapped. Links that are not
-- profession links (or with Shift/Ctrl/Alt, or right click) pass intact to the original handler.
-- ProfessionsFrame is never touched and no Blizzard frame is hidden.
-- GetPlayerInfoByGUID returns an EMPTY realm even for other realms. It is obtained by other means:
-- 1) realm from GetPlayerInfoByGUID if present, 2) author "Name-Realm" of the chat message the link came in
-- (CHAT_MSG_*), 3) realmID→name table (LibRealmInfo / GetRealmInfoByID / C_RealmList if they exist).
-- If the GUID's realmID ≠ your own, the player is from another realm even if the realm name is unknown.
local chatAuthor = {}      -- [GUID] = { author = "Name-Realm", how = "sender"|"link" }
local chatCount = 0
local unknownRealm = {}    -- [GUID] = true: another realm but no realm name (hidden channel only, no whisper)
local CHAT_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL", "CHAT_MSG_BN_WHISPER" }
local CHAT_EVENTS_SET = {}
for _, e in ipairs(CHAT_EVENTS) do CHAT_EVENTS_SET[e] = true end
local function realmIdOf(guid)
    local id = type(guid) == "string" and guid:match("^Player%-(%d+)%-")
    return id and tonumber(id) or nil
end
ns.RealmIdOf = realmIdOf
local function normRealm(r) return (tostring(r or ""):gsub("[%s%-']", "")) end
local function ownRealmName()
    local own = ""
    if GetNormalizedRealmName then local okr, r = pcall(GetNormalizedRealmName); if okr and r and r ~= "" then own = r end end
    if own == "" and GetRealmName then local okr, r = pcall(GetRealmName); if okr and r then own = normRealm(r) end end
    return own
end
-- called from the CHAT_MSG_* event: stores GUID → full author
function ns.NoteChat(text, author, senderGuid)
    local ok = pcall(function()
        if type(author) ~= "string" or author == "" then return end
        if type(senderGuid) ~= "string" or not senderGuid:find("^Player%-") then senderGuid = nil end
        if #author > 80 then return end
        local function set(g, rec)   -- bounded memory: at most 500 remembered players
            if not chatAuthor[g] then
                chatCount = chatCount + 1
                if chatCount > 500 then chatAuthor = {}; chatCount = 1 end
            end
            chatAuthor[g] = rec
        end
        if senderGuid then
            set(senderGuid, { author = author, how = "message sender" })
        end
        if type(text) == "string" then
            for g in text:gmatch("|Htrade:(Player%-[%w%-]+):") do
                -- the link belongs to the sender (the usual case); if there is no sender GUID, it is assumed to
                if not senderGuid or senderGuid == g then
                    if not chatAuthor[g] then set(g, { author = author, how = "author of the message with the link" }) end
                end
            end
        end
    end)
    return ok
end
local function realmFromTable(guid)
    local rid = realmIdOf(guid)
    if not rid then return nil, "no realmID" end
    local tries = {}
    local lib = LibStub and LibStub("LibRealmInfo", true)
    if lib and lib.GetRealmInfoByGUID then
        local ok, _, name, nname = pcall(lib.GetRealmInfoByGUID, lib, guid)
        local r = ok and (nname or name)
        if r and r ~= "" then return normRealm(r), "LibRealmInfo" end
        tries[#tries + 1] = "LibRealmInfo=nothing"
    end
    for _, fname in ipairs({ "GetRealmInfoByID", "GetRealmNameByID" }) do
        local fn = _G[fname]
        if fn then
            local r = { pcall(fn, rid) }
            local v = r[1] and (type(r[3]) == "string" and r[3] ~= "" and r[3] or (type(r[2]) == "string" and r[2]))
            if v and v ~= "" then return normRealm(v), fname end
            tries[#tries + 1] = fname .. "=nothing"
        end
    end
    if C_RealmList then
        for _, fname in ipairs({ "GetRealmNameByID", "GetRealmInfoByID" }) do
            if C_RealmList[fname] then
                local r = { pcall(C_RealmList[fname], rid) }
                local v = r[1] and (type(r[2]) == "string" and r[2] ~= "" and r[2])
                if v then return normRealm(v), "C_RealmList." .. fname end
                tries[#tries + 1] = "C_RealmList." .. fname .. "=nothing"
            end
        end
    end
    return nil, (#tries > 0) and table.concat(tries, ", ") or "no realm table API available"
end

-- Returns name, normalized realm ("" = same realm), otherRealm(bool), how it was obtained
function ns.ResolveRealm(guid)
    local _, _, _, _, _, apiName, apiRealm = GetPlayerInfoByGUID(guid)
    local myId, gId = realmIdOf(UnitGUID("player")), realmIdOf(guid)
    local foreign = (myId ~= nil and gId ~= nil and myId ~= gId)
    local own = ownRealmName()
    local name = (apiName and apiName ~= "") and apiName or nil
    local chat = chatAuthor[guid]
    local chatName, chatRealm
    if chat then chatName, chatRealm = chat.author:match("^([^-]+)%-(.+)$"); chatName = chatName or chat.author end
    name = name or chatName
    local realm, how = nil, nil
    local nApi = normRealm(apiRealm)
    if nApi ~= "" then realm, how = nApi, "GetPlayerInfoByGUID" end
    if not realm and chatRealm then realm, how = normRealm(chatRealm), "chat: " .. chat.how .. " (" .. chat.author .. ")" end
    local tinfo
    if not realm then
        local r, h = realmFromTable(guid)
        if r then realm, how = r, h else tinfo = h end
    end
    if not realm and not foreign and chat and chat.author and not chat.author:find("-", 1, true) and chatName then
        how = "chat without realm (same realm)"
    end
    if realm == own then realm = "" end
    if not foreign and gId ~= nil then
        if realm and realm ~= "" and not how:find("GetPlayerInfoByGUID", 1, true) then realm = "" end -- own realmID rules
    end
    local unknown = foreign and (not realm or realm == "")
    return name, realm or "", foreign, how, unknown
end

function ns.UnknownRealm(guid) return unknownRealm[guid] end

--------------------------------------------------------------------------
-- Home realm: the reliable datum is the GUID's realmID (Player-XXXX-...); the name is only an extra.
-- The game's profession links only open between characters with the same realmID.
--------------------------------------------------------------------------
local function ownGuid()
    local ok, g = pcall(UnitGUID, "player")
    return ok and type(g) == "string" and g or nil
end
local function homeRealmName(guid, same)
    -- name without noise: only an extra, never used to decide
    if same then
        if GetRealmName then local ok, r = pcall(GetRealmName); if ok and type(r) == "string" and r ~= "" then return r end end
        local n = ownRealmName(); return n ~= "" and n or nil
    end
    local ok, _, _, _, _, _, _, apiRealm = pcall(GetPlayerInfoByGUID, guid)
    if ok and type(apiRealm) == "string" and apiRealm ~= "" then return apiRealm end
    local chat = chatAuthor[guid]
    local cr = chat and chat.author:match("^[^-]+%-(.+)$")
    if cr and cr ~= "" then return cr end
    local r = realmFromTable(guid)
    return r
end
-- Returns nil if the GUID is not a player's; otherwise { id, myId, same (true/false/nil), name }
function ns.HomeRealm(guid)
    local id = realmIdOf(guid)
    if not id then return nil end
    local myId = realmIdOf(ownGuid())
    local same = (myId ~= nil) and (myId == id) or nil
    if myId ~= nil and myId ~= id then same = false end
    local name = homeRealmName(guid, same)
    return { id = id, myId = myId, same = same, name = name }
end
-- "home realm 6922 (Name)"
local function realmLabel(h)
    return L.REALM_WORD .. " " .. h.id .. ((h.name and h.name ~= "") and (" (" .. h.name .. ")") or "")
end
-- short comparison text for the header (colored) and for chat
function ns.HomeRealmShort(guid, colored)
    local h = ns.HomeRealm(guid)
    if not h then return nil end
    local txt, col
    if h.same == true then txt, col = L.REALM_SAME_SHORT, "ff66dd88"
    elseif h.same == false then txt, col = L.REALM_DIFF_SHORT:format(h.myId), "ffffa633"
    else txt, col = "", "ffaaaaaa" end
    local s = L.REALM_WORD_SHORT .. " " .. h.id .. ((h.name and h.name ~= "") and (" (" .. h.name .. ")") or "")
    if txt ~= "" then s = s .. " · " .. txt end
    if colored then return "|c" .. col .. s .. "|r" end
    return s
end
-- notice line in chat when a link is clicked
function ns.HomeRealmNotice(who, guid)
    local h = ns.HomeRealm(guid)
    if not h then return nil end
    local cmp = (h.same == true) and L.REALM_SAME_NOTE or (h.same == false) and L.REALM_DIFF_NOTE:format(h.myId) or ""
    if cmp ~= "" then cmp = ", " .. cmp end
    return L.REALM_NOTICE:format(who, realmLabel(h), cmp)
end

-- GUID of a player by name: known units, chat seen, saved data
local function guidByName(name)
    local want = (name:match("^[^-]+") or name):lower()
    for _, u in ipairs({ "target", "mouseover", "focus", "player" }) do
        local okE, ex = pcall(UnitExists, u)
        if okE and ex then
            local okN, n = pcall(UnitName, u)
            local okG, g = pcall(UnitGUID, u)
            if okN and okG and type(n) == "string" and n:lower() == want and type(g) == "string" and g:find("^Player%-") then return g end
        end
    end
    for i = 1, 40 do
        local u = (i <= 4) and ("party" .. i) or ("raid" .. (i - 4))
        local okN, n = pcall(UnitName, u)
        if okN and type(n) == "string" and n:lower() == want then
            local okG, g = pcall(UnitGUID, u)
            if okG and type(g) == "string" and g:find("^Player%-") then return g end
        end
    end
    for g, c in pairs(chatAuthor) do
        local n = c.author:match("^[^-]+") or c.author
        if n:lower() == want then return g end
    end
    if db then
        if db.chars then
            for k, c in pairs(db.chars) do if k:lower() == want and c.guid then return c.guid end end
        end
        if db.cache then
            for _, c in pairs(db.cache) do if c.guid and c.owner and c.owner:lower() == want then return c.guid end end
        end
    end
end

function ns.RealmCommand(arg)
    local mine = ownGuid()
    local h0 = mine and ns.HomeRealm(mine)
    if not h0 then say(L.REALM_NO_OWN); return end
    say(L.REALM_OWN:format(realmLabel(h0)))
    local guid, who
    arg = strtrim(arg or "")
    if arg ~= "" then
        who = arg
        guid = guidByName(arg)
        if not guid then say(L.REALM_UNKNOWN:format(arg)); return end
    else
        local okE, ex = pcall(UnitExists, "target")
        local okP, isP = pcall(UnitIsPlayer, "target")
        if not (okE and ex and okP and isP) then say(L.REALM_HINT); return end
        local okG, g = pcall(UnitGUID, "target")
        local okN, n = pcall(UnitName, "target")
        guid, who = okG and g or nil, okN and n or "?"
        if type(guid) ~= "string" then say(L.REALM_UNKNOWN:format(tostring(who))); return end
    end
    local h = ns.HomeRealm(guid)
    if not h then say(L.REALM_UNKNOWN:format(tostring(who))); return end
    if guid == mine then say(L.REALM_SELF); return end
    local verdict = (h.same == true) and L.REALM_SAME_FULL or (h.same == false) and L.REALM_DIFF_FULL or ""
    say(L.REALM_OTHER:format(who, realmLabel(h), verdict))
end

local function parseTradeLink(link, text)
    local guid
    for part in link:gmatch("[^:]+") do
        if part:find("^Player%-") then guid = part; break end
    end
    if not guid then return end
    local name, nrealm, foreign, how, unknown = ns.ResolveRealm(guid)
    if not name or name == "" then return end
    unknownRealm[guid] = unknown or nil
    local own = ownRealmName()
    -- SendAddonMessage expects "Name-Realm" with the realm normalized (no spaces or hyphens)
    local target = (nrealm ~= "") and (name .. "-" .. nrealm) or name
    -- the link text is written by whoever sends it: it is sanitized (no colors or links) and clamped
    local hint = type(text) == "string" and text:match("%[(.-)%]") or nil
    if hint then hint = plain(hint, 40); if hint == "" then hint = nil end end
    local fields = {}
    for part in link:gmatch("[^:]+") do fields[#fields + 1] = part end
    -- trade:GUID:spellID:skillLineID
    return target, hint, guid, tonumber(fields[4]), tonumber(fields[3])
end

--------------------------------------------------------------------------
-- Profession links
-- Same realm as yours (or unknown): the click goes on to the game, which opens its own window. The addon does nothing.
-- Another realm: the game gives no data for those, so the recipes are requested from the player's addon.
--------------------------------------------------------------------------
-- Calls Blizzard's original handler with securecall: since the ChatFrame script is now addon code
-- (insecure), calling orig directly would run it "tainted" and could block protected actions
-- from other links (player menus, etc.). securecall clears that taint for the call.
function ns.SecureCall(fn, ...)
    local sc = securecallfunction or securecall
    if sc then return sc(fn, ...) end
    return fn(...)
end

-- Cancels the request in progress (Cancel button, X, Escape or a new click): nothing arriving afterwards is shown.
-- Idempotent and also valid with data already shown: invalidates (reqSeq) every pending request, timer or reply.
local function cancelAll()
    reqSeq = reqSeq + 1
    for k in pairs(pending) do pending[k] = nil end
    for k in pairs(byNonce) do byNonce[k] = nil end
    for k in pairs(sessions) do sessions[k] = nil end
end
ns.CancelRequest = cancelAll

-- asks a player of another realm for a profession; the window opens now, in loading state
local openRemote
openRemote = function(target, hint, guid, skillLine)
    cancelAll()
    if ns.LoadStart then
        pcall(ns.LoadStart, { target = target, prof = hint, guid = guid, skillLine = skillLine,
            step = L.LOAD_ADDON:format(plain(shortName(target), 40)), onCancel = cancelAll,
            onRetry = function() openRemote(target, hint, guid, skillLine) end })
    end
    local okn, rn = pcall(ns.HomeRealmNotice, shortName(target), guid)
    if okn and rn then note(rn) end
    ns.Request(target, hint, guid, skillLine)
end

-- true if the click is handled by CrossRealm Crafters (the original is not called)
local function handleTradeLink(link, text, button)
    if button ~= "LeftButton" or (IsModifiedClick and IsModifiedClick()) then return false end
    local home = ns.HomeRealm(link:match("Player%-%d+%-%w+"))
    if not home or home.same ~= false then
        -- the game opens its own window: ours (somebody else's recipes) gives way
        if home and ns.HideWindow and not (ns.FinderShown and ns.FinderShown()) then ns.HideWindow() end
        return false
    end
    local target, hint, guid, skillLine = parseTradeLink(link, text)
    if not target then return false end
    openRemote(target, hint, guid, skillLine)
    return true
end
local function wrapChatFrame(cf)
    if not cf or cf.crossRealmWrapped or not cf.GetScript then return end
    local orig = cf:GetScript("OnHyperlinkClick")
    if not orig then return end
    cf.crossRealmWrapped = true
    cf:SetScript("OnHyperlinkClick", function(self, link, text, button, ...)
        -- any link that is not a "trade:" in plain text (also Midnight secret values) goes
        -- straight to Blizzard's handler, unread
        if type(link) ~= "string" or (issecretvalue and (issecretvalue(link) or issecretvalue(text) or issecretvalue(button)))
            or not link:find("^trade:") then
            return ns.SecureCall(orig, self, link, text, button, ...)
        end
        local ok, handled = pcall(handleTradeLink, link, text, button)
        if not ok then
            geterrorhandler()(handled)
        end
        if ok and handled then return end
        return ns.SecureCall(orig, self, link, text, button, ...)
    end)
end
local function wrapAllChatFrames()
    for i = 1, (NUM_CHAT_FRAMES or 10) + 10 do
        wrapChatFrame(_G["ChatFrame" .. i])
    end
end

--------------------------------------------------------------------------
-- Events and commands
--------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("TRADE_SKILL_SHOW")
f:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
f:RegisterEvent("SKILL_LINES_CHANGED")
pcall(f.RegisterEvent, f, "TRADE_SKILL_DATA_SOURCE_CHANGED")
pcall(f.RegisterEvent, f, "TRADE_SKILL_CLOSE")
-- professions with the "classic" window (Craft): in case a secondary one does not use TRADE_SKILL_*
pcall(f.RegisterEvent, f, "CRAFT_SHOW")
pcall(f.RegisterEvent, f, "CRAFT_UPDATE")
f:RegisterEvent("CHAT_MSG_ADDON")
pcall(f.RegisterEvent, f, "CHAT_MSG_CHANNEL_NOTICE")
pcall(f.RegisterEvent, f, "CHAT_MSG_SYSTEM")
for _, e in ipairs({ "PLAYER_LOGOUT", "PLAYER_CAMPING", "PLAYER_QUITING", "LOGOUT_CANCEL", "CHAT_MSG_AFK", "CHAT_MSG_DND" }) do
    pcall(f.RegisterEvent, f, e)
end
for _, e in ipairs(CHAT_EVENTS) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, ...)
    if event:sub(1, 9) == "CHAT_MSG_" and CHAT_EVENTS_SET[event] then
        -- arg1 text, arg2 author (Name-Realm), arg12 sender GUID (8th after a4)
        if event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_WHISPER_INFORM" then onWhisper(event, a1, a2, (select(8, ...))) end
        ns.NoteChat(a1, a2, (select(8, ...)))
        return
    end
    if event == "CHAT_MSG_SYSTEM" then ns.NoteSystem(a1); return end
    if event == "PLAYER_LOGOUT" then saveChats(); return end
    if event == "CHAT_MSG_AFK" or event == "CHAT_MSG_DND" then onAway(event, a1, a2); return end
    if event == "PLAYER_CAMPING" or event == "PLAYER_QUITING" then ns.Leaving(true); return end
    if event == "LOGOUT_CANCEL" then ns.Leaving(false); return end
    if event == "ADDON_LOADED" then
        if a1 == ADDON then
            CrossRealmCraftersDB = CrossRealmCraftersDB or {}
            db = CrossRealmCraftersDB
            db.chars = db.chars or {}
            db.cache = db.cache or {}
            ns.db = db
            if db.chars then
                for _, c in pairs(db.chars) do
                    if c.profs then
                        c.profs[0] = nil
                        for id, p in pairs(c.profs) do if not p.name or p.name == "" then c.profs[id] = nil end end
                        if c.last and not c.profs[c.last] then c.last = nil end
                    end
                end
            end
            for k in pairs(db.cache) do if not tostring(k):find("|", 1, true) then db.cache[k] = nil end end
            -- size limits of what is saved (SavedVariables)
            ns.TrimCache()
            ns.BoardLoad()
            db.diag, db.searchlog, db.log, db.logOn, db.logSeq = nil, nil, nil, nil, nil   -- leftovers of test versions
            db.debugLog, db.lastTab, db.ui = nil, nil, nil   -- 1.0.3 log; last tab and position of the window before 2.0.0
            ns.HookWindows()
        elseif type(a1) == "string" and a1:find("^Blizzard_") and db then
            ns.HookWindows()
        end
    elseif event == "PLAYER_LOGIN" then
        local reg = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        local okReg, resReg = pcall(reg, ns.PREFIX)
        local isReg = C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered
        local okIs, resIs = pcall(isReg or function() return "?" end, ns.PREFIX)
        dlog(("LOGIN me=%s prefix registered: %s/%s, check: %s/%s"):format(tostring(sidOf(UnitGUID("player"))),
            tostring(okReg), tostring(resReg), tostring(okIs), tostring(resIs)))
        local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
        ns.version = (getMeta and getMeta(ADDON, "Version")) or "?"
        note("CrossRealm Crafters v" .. ns.version .. " cargado")
        C_Timer.After(6, ns.QueueScrape)
        wrapAllChatFrames()
        if hooksecurefunc and FCF_OpenTemporaryWindow then
            hooksecurefunc("FCF_OpenTemporaryWindow", function(...) closeTab(...); C_Timer.After(0, wrapAllChatFrames) end)
        end
        C_Timer.After(3, wrapAllChatFrames)
        -- hidden fallback channel (joined after chat loads and removed from the chat windows)
        local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
        if addFilter then
            pcall(addFilter, "CHAT_MSG_WHISPER", ns.WhisperFilter)
            pcall(addFilter, "CHAT_MSG_WHISPER_INFORM", ns.WhisperFilter)
            pcall(addFilter, "CHAT_MSG_AFK", ns.WhisperFilter)
            pcall(addFilter, "CHAT_MSG_DND", ns.WhisperFilter)
            pcall(addFilter, "CHAT_MSG_SYSTEM", ns.SystemFilter)
            for _, e in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL" }) do
                pcall(addFilter, e, ns.ChanFilter)
            end
        end
        C_Timer.After(8, ns.JoinChannel)
        C_Timer.After(15, function()
            if not ns.Listed() then return end
            ns.BoardStart()
            local _, names = myOffer()
            if names then say(L.WORK_ON:format(names)) end   -- a reminder: others can see you
        end)
        if ns.MinimapInit then xpcall(ns.MinimapInit, geterrorhandler()) end
        loadChats()
    elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
        C_Timer.After(0.5, ns.HideChannel)
    elseif event == "TRADE_SKILL_CLOSE" then
        dlog("event TRADE_SKILL_CLOSE")
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "SKILL_LINES_CHANGED"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" or event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
        if event ~= "SKILL_LINES_CHANGED" then dlog("event " .. event) end
        ns.OnProfession()
    elseif event == "CHAT_MSG_ADDON" then
        -- everything received is untrusted: types and size are checked before touching it (and no secret values)
        if issecretvalue and (issecretvalue(a1) or issecretvalue(a2) or issecretvalue(a3) or issecretvalue(a4)) then
            if not ns.secretLogged then ns.secretLogged = true; dlog("ADDON message dropped: secret values") end
            return
        end
        if a1 ~= ns.PREFIX or type(a2) ~= "string" or type(a3) ~= "string" or type(a4) ~= "string"
            or #a2 > 255 or a4 == "" then return end
        if a1 == ns.PREFIX and a3 == "WHISPER" and a2 then
            logTraffic("ADDON RECEIVED WHISPER from", a2, a4)
            xpcall(function() onMessage(a2, a4, "WHISPER") end, geterrorhandler())
        elseif a1 == ns.PREFIX and (a3 == "CHANNEL" or a3 == "GUILD" or a3 == "PARTY" or a3 == "RAID" or a3 == "INSTANCE_CHAT") and a2 then
            xpcall(function() onChannel(a2, a4, a3) end, geterrorhandler())
        end
    end
end)

SLASH_CROSSREALMCRAFTERS1 = "/crossrealmcrafters"
SLASH_CROSSREALMCRAFTERS2 = "/cf"

SlashCmdList.CROSSREALMCRAFTERS = function(msg)
    msg = strtrim(msg or "")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower()
    if not cmd then
        if ns.ToggleFinder then ns.ToggleFinder() end
    elseif cmd == "chat" then
        if CrossRealmCraftersDB then CrossRealmCraftersDB.chat = not CrossRealmCraftersDB.chat end
        say(CrossRealmCraftersDB and CrossRealmCraftersDB.chat and L.CHAT_ON or L.CHAT_OFF)
    elseif cmd == "debug" then
        if not CrossRealmCraftersDB then return end
        local sub = rest and rest:lower() or ""
        if sub == "borrar" or sub == "clear" then
            CrossRealmCraftersDB.debuglog = {}
            say(L.DEBUG_CLEARED)
        elseif CrossRealmCraftersDB.debug ~= false and sub ~= "on" then
            CrossRealmCraftersDB.debug = false
            say(L.DEBUG_OFF)
        else
            CrossRealmCraftersDB.debug = true
            CrossRealmCraftersDB.debuglog = {}
            say(L.DEBUG_ON)
            ns.DebugSnapshot("on activation")
        end
    elseif cmd == "canal" or cmd == "channel" then
        ns.JoinChannel()
        C_Timer.After(3, function()
            say(L.CHANNEL_INFO:format("CrossRealmCraftersNet", tostring(ns.ChannelId())))
        end)
    elseif cmd == "reino" or cmd == "realm" then
        local ok, err = pcall(ns.RealmCommand, rest)
        if not ok then say("CrossRealm Crafters: " .. tostring(err)) end
    elseif cmd == "minimapa" or cmd == "minimap" then
        if ns.MinimapToggle then
            local vis = ns.MinimapToggle()
            if vis ~= nil then say(ns.MinimapMessage(vis)) end
        end
    elseif cmd == "buscar" or cmd == "search" then
        if ns.OpenFinder then
            local ok, err = pcall(ns.OpenFinder, rest)
            if not ok then say("CrossRealm Crafters: " .. tostring(err)) end
        end
    elseif cmd == "trabajar" or cmd == "work" then
        if CrossRealmCraftersDB then ns.SetListed(not ns.Listed()) end
    elseif (cmd == "ver" or cmd == "view") and rest ~= "" then
        if ns.UserOpen then ns.UserOpen() end
        ns.Request(rest)
    else
        say(L.HELP)
    end
end

--------------------------------------------------------------------------
-- Player tooltip: small line with their home realm (all protected with pcall)
--------------------------------------------------------------------------
local function addRealmToTooltip(tooltip, data)
    if tooltip ~= GameTooltip then return end
    local guid = data and data.guid
    if issecretvalue and issecretvalue(guid) then return end
    if type(guid) ~= "string" or not guid:find("^Player%-") then return end
    local line = ns.HomeRealmShort(guid, true)
    if not line then return end
    tooltip:AddLine(line, 1, 1, 1)
    tooltip:Show()
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tooltip, data)
        pcall(addRealmToTooltip, tooltip, data)
    end)
end