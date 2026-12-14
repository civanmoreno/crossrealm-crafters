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
    NO_ADDON = "Recetario: no se pudieron obtener las recetas de %s (el servidor no devolvió datos y no tiene Recetario). Inténtalo de nuevo.",
    API_ASK = "Recetario: pidiendo al juego las recetas de %s…",
    API_OK = "Recetario: el juego devolvió %d recetas de %s (sin necesitar su addon).",
    API_FAIL = "Recetario: el servidor no devolvió datos de la profesión de %s. Probando el respaldo por mensajes de addon (solo funciona si tiene Recetario).",
    NO_DATA = "Recetario: %s aún no ha abierto su profesión con el addon. No hay más vías para ver sus recetas.",
    NO_OWN = "Recetario: abre una de tus profesiones para guardar tus recetas.",
    SAVED = "Recetario: guardadas %d recetas de %s.",
    HELP = "Recetario: /rec (mis recetas) · /rec ver Nombre · /rec log (registro de enlaces) · /rec diag (diagnóstico)",
} or {
    LOADING = "Recetario: receiving recipes from %s… (%d/%d)",
    LOADED = "Recetario: received %d recipes from %s.",
    NO_ADDON = "Recetario: could not get %s's recipes (the server returned no data and they don't run Recetario). Try again.",
    API_ASK = "Recetario: asking the game for %s's recipes…",
    API_OK = "Recetario: the game returned %d recipes of %s (no addon needed).",
    API_FAIL = "Recetario: the server returned no profession data for %s. Trying the addon-message fallback (only works if they run Recetario).",
    NO_DATA = "Recetario: %s has not opened their profession with the addon yet. No other way to see their recipes.",
    NO_OWN = "Recetario: open one of your professions to save your recipes.",
    SAVED = "Recetario: saved %d recipes of %s.",
    HELP = "Recetario: /rec (my recipes) · /rec view Name · /rec diag (diagnostics)",
}
ns.L = L

-- registro detallado (Log.lua, se carga después: se busca en tiempo de ejecución)
local function LG(text) local l = ns.Log; if l then l.Add(text) end end
local function LGEND(result, why) local l = ns.Log; if l then l.End(result, why) end end
local function sf(v) local l = ns.Log; return l and l.safe(v) or tostring(v) end

local function say(msg)
    LG("AVISO EN CHAT: " .. msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffff00" .. msg .. "|r")
end
ns.Say = say

local db
local function myKey() return UnitName("player") end
local reqSeq, lastLink = 0, nil   -- nº de petición actual; último enlace mostrado {guid, skillLine, sig}
local apiTry          -- intento de enlace en curso: { target, hint, guid, skillLine, link, t, done }

--------------------------------------------------------------------------
-- Captura de recetas propias
--------------------------------------------------------------------------
local function clean(s) return (tostring(s or ""):gsub("[%^~|\n\r]", " ")) end

ns.dlog = function() end   -- se sustituye por dsay más abajo

local function pc(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
end

-- Identifica la profesión abierta: devuelve skillLineID, nombre, cur, max (o nil, motivo).
-- expectSkillLine: el del enlace (campo 4 de trade:GUID:spell:skillLine) cuando se lee un enlace.
local function resolveProfession(expectSkillLine, hint)
    local T = C_TradeSkillUI
    local base = pc(T.GetBaseProfessionInfo) or {}
    local child = pc(T.GetChildProfessionInfo) or {}
    LG(("API GetBaseProfessionInfo() → id=%s nombre=%s nivel=%s/%s"):format(sf(base.professionID), sf(base.professionName), sf(base.skillLevel), sf(base.maxSkillLevel)))
    LG(("API GetChildProfessionInfo() → id=%s nombre=%s nivel=%s/%s"):format(sf(child.professionID), sf(child.professionName), sf(child.skillLevel), sf(child.maxSkillLevel)))
    local sl = tonumber(expectSkillLine)
    if not sl or sl <= 0 then
        sl = (child.professionID and child.professionID > 0 and child.professionID)
            or (base.professionID and base.professionID > 0 and base.professionID)
            or pc(T.GetProfessionChildSkillLineID)
        if not sl or sl <= 0 then sl = nil end
    end
    local info = sl and pc(T.GetProfessionInfoBySkillLineID, sl) or {}
    LG(("API GetProfessionInfoBySkillLineID(%s) → nombre=%s nivel=%s/%s padre=%s"):format(sf(sl), sf(info.professionName), sf(info.skillLevel), sf(info.maxSkillLevel), sf(info.parentProfessionName)))
    local function nonempty(s) return type(s) == "string" and s ~= "" and s or nil end
    local name = (sl and nonempty(info.professionName)) or nonempty(child.professionName) or nonempty(base.professionName)
        or (sl and nonempty(pc(T.GetTradeSkillDisplayName, sl))) or nonempty(hint)
    if not sl then return nil, "sin skillLineID (base=" .. tostring(base.professionID) .. ")" end
    if not name then return nil, "sin nombre de profesión (skillLine " .. sl .. ")" end
    local cur = info.skillLevel or child.skillLevel or base.skillLevel or 0
    local max = info.maxSkillLevel or child.maxSkillLevel or base.maxSkillLevel or 0
    return sl, name, cur, max
end

-- Rango de la profesión según el spellID del enlace (Apprentice 75, Journeyman 150, Expert 225, Artisan 300).
local RANKS = { { "Apprentice", 75 }, { "Journeyman", 150 }, { "Expert", 225 }, { "Artisan", 300 } }
local RANK_SPELLS = {
    -- Alquimia, Herrería, Encantamiento, Ingeniería, Peletería, Sastrería, Cocina, Primeros auxilios
    [2259] = 1, [3101] = 2, [3464] = 3, [11611] = 4,
    [2018] = 1, [3100] = 2, [3538] = 3, [9785] = 4,
    [7411] = 1, [7412] = 2, [7413] = 3, [13920] = 4,
    [4036] = 1, [4037] = 2, [4038] = 3, [12656] = 4,
    [2108] = 1, [3104] = 2, [3811] = 3, [10662] = 4,
    [3908] = 1, [3909] = 2, [3910] = 3, [12180] = 4,
    [2550] = 1, [3102] = 2, [3413] = 3, [18260] = 4,
    [3273] = 1, [3274] = 2, [7924] = 3, [10846] = 4,
}
-- devuelve nombre del rango y máximo, o nil si el spellID no se conoce
function ns.RankFromSpell(spellID)
    local r = RANK_SPELLS[tonumber(spellID) or 0]
    if r then return RANKS[r][1], RANKS[r][2] end
end

-- Nivel PROPIO en la profesión skillLine/nombre (GetProfessionInfo y lo guardado), para detectar si la API
-- devuelve en realidad nuestros datos. Devuelve lista de "cur/max".
local function ownLevels(sl, name)
    local out = {}
    if GetProfessions and GetProfessionInfo then
        local ok, list = pcall(function() return { GetProfessions() } end)
        if ok then
            for _, idx in pairs(list) do
                local ok2, n, _, rank, maxr, _, _, line = pcall(GetProfessionInfo, idx)
                if ok2 and n and (line == sl or (name and n == name)) then out[(rank or 0) .. "/" .. (maxr or 0)] = "GetProfessionInfo" end
            end
        end
    end
    local me = db and db.chars and db.chars[myKey()]
    if me and me.profs then
        for _, p in pairs(me.profs) do
            if p.id == sl or (name and p.name == name) then out[(p.cur or 0) .. "/" .. (p.max or 0)] = "guardada" end
        end
    end
    return out
end

-- Nivel real de la profesión del enlace según el servidor. Se prueban todas las APIs (y se registran con su
-- valor); se acepta la primera con cur>0 y max>0 cuyo valor NO coincida con el propio en esa profesión.
-- Devuelve cur, max, fuente (o nil, motivo). Sin dato fiable: nil (no se muestra nivel).
function ns.LinkedLevel(sl, name)
    local T = C_TradeSkillUI or {}
    local cands = {}
    local function add(src, cur, max)
        LG(("NIVEL API %s → %s/%s"):format(src, sf(cur), sf(max)))
        ns.dlog(("nivel API %s → %s/%s"):format(src, tostring(cur), tostring(max)))
        cands[#cands + 1] = { src = src, cur = tonumber(cur), max = tonumber(max) }
    end
    local function tbl(src, fn, ...)
        if type(fn) ~= "function" then LG("NIVEL API " .. src .. " → no existe"); return end
        local ok, r = pcall(fn, ...)
        if not ok then LG("NIVEL API " .. src .. " → error " .. sf(r)); return end
        if type(r) == "table" then add(src, r.skillLevel, r.maxSkillLevel) else LG("NIVEL API " .. src .. " → " .. sf(r)) end
    end
    if sl then tbl("GetProfessionInfoBySkillLineID(" .. sl .. ")", T.GetProfessionInfoBySkillLineID, sl) end
    tbl("GetChildProfessionInfo()", T.GetChildProfessionInfo)
    tbl("GetBaseProfessionInfo()", T.GetBaseProfessionInfo)
    for _, nm in ipairs({ "GetTradeSkillLine", "GetTradeSkillLineInfo" }) do
        local fn = T[nm] or _G[nm]
        if type(fn) == "function" then
            local ok, a, b, c = pcall(fn)
            LG(("NIVEL API %s() → %s, %s, %s"):format(nm, sf(a), sf(b), sf(c)))
            if ok and type(b) == "number" and type(c) == "number" then add(nm .. "()", b, c) end
        else
            LG("NIVEL API " .. nm .. " → no existe")
        end
    end
    local own = ownLevels(sl, name)
    for k, v in pairs(own) do LG(("NIVEL propio (%s) = %s"):format(v, k)) end
    for _, c in ipairs(cands) do
        if c.cur and c.max and c.cur > 0 and c.max > 0 then
            if own[c.cur .. "/" .. c.max] then
                LG(("NIVEL descartado %s: %d/%d coincide con el nivel PROPIO"):format(c.src, c.cur, c.max))
            else
                return c.cur, c.max, c.src
            end
        end
    end
    return nil, "ninguna API dio un nivel distinto del propio"
end

-- Firma de una lista de recetas (cantidad + hash de todos los IDs): sirve para saber si el juego
-- sigue devolviendo la lista de antes (propia o de otro enlace) en vez de la del enlace nuevo.
function ns.ListSig(ids)
    ids = ids or {}
    local h = 7
    for _, id in ipairs(ids) do h = (h * 31 + (tonumber(id) or 0)) % 2147483647 end
    return #ids .. ":" .. h
end

-- Lee la profesión abierta en el juego. linked=true: debe ser la de un enlace (IsTradeSkillLinked);
-- opts.skillLine / opts.hint identifican la profesión del enlace. Devuelve prof, isLinked, motivo.
function ns.ReadProfession(linked, opts)
    opts = opts or {}
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return nil, false, "sin API" end
    local isLinked = T.IsTradeSkillLinked and T.IsTradeSkillLinked() and true or false
    LG(("API IsTradeSkillLinked() → %s (se esperaba enlace=%s)"):format(sf(isLinked), sf(linked)))
    if linked and not isLinked then return nil, isLinked, "no es un enlace (datos propios: se ignoran)" end
    if isLinked and not linked then return nil, isLinked, "es un enlace" end
    if not linked and T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return nil, isLinked, "gremio" end
    local sl, name, cur, max = resolveProfession(linked and opts.skillLine or nil, opts.hint)
    if not sl then return nil, isLinked, name end

    local ids = T.GetAllRecipeIDs() or {}
    LG(("API GetAllRecipeIDs() → %d IDs (primero=%s último=%s)"):format(#ids, sf(ids[1]), sf(ids[#ids])))
    -- enlace: las recetas deben pertenecer a la profesión pedida (si el juego aún tiene la del enlace anterior, se rechazan)
    if linked and opts.skillLine and #ids > 0 and T.GetTradeSkillLineForRecipe then
        local rsl = pc(T.GetTradeSkillLineForRecipe, ids[1])
        LG(("API GetTradeSkillLineForRecipe(%s) → %s (esperado %s)"):format(sf(ids[1]), sf(rsl), sf(opts.skillLine)))
        if rsl and rsl > 0 and rsl ~= opts.skillLine then
            local a, b = pc(T.GetProfessionInfoBySkillLineID, rsl), pc(T.GetProfessionInfoBySkillLineID, opts.skillLine)
            local same = a and b and (a.parentProfessionID == opts.skillLine or a.professionID == b.professionID
                or (a.professionName and a.professionName == b.professionName)
                or (a.parentProfessionName and a.parentProfessionName == b.professionName))
            if a and b and not same then
                return nil, isLinked, "recetas de otra profesión (" .. tostring(a.professionName) .. ", linea " .. rsl .. ")"
            end
        end
    end
    ns.lastSig = ns.ListSig(ids)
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
    LG(("API GetRecipeInfo/GetRecipeSchematic: %d de %d recetas aprendidas, %d categorías, profesión=%s (%s) nivel/rango=%s/%s firma=%s"):format(
        #recipes, #ids, #cats, sf(name), sf(sl), sf(cur), sf(max), sf(ns.lastSig)))
    if #recipes == 0 then return nil, isLinked, "0 recetas aprendidas (de " .. #ids .. ")" end
    table.sort(recipes, function(a, b)
        if a.cat ~= b.cat then return a.cat < b.cat end
        return a.name < b.name
    end)
    return {
        id = sl, name = clean(name), cur = cur, max = max,
        cats = cats, recipes = recipes, time = time(), sig = ns.lastSig,
    }, isLinked
end
function ns.Scrape()
    if apiTry and not apiTry.done then return end
    local prof, _, why = ns.ReadProfession(false)
    if not prof then
        ns.dlog("guardado propio descartado: " .. tostring(why))
        return
    end
    local base = { professionID = prof.id, professionName = prof.name }
    local recipes, cats = prof.recipes, prof.cats

    local _, class = UnitClass("player")
    local me = db.chars[myKey()] or { profs = {} }
    db.chars[myKey()] = me
    me.name, me.class, me.level = UnitName("player"), class, UnitLevel("player")
    me.guid = UnitGUID("player")
    me.profs[0] = nil
    me.profs[base.professionID] = prof
    ns.dlog(("guardado propio: GUID=%s profesión=%s id=%s recetas=%d"):format(tostring(me.guid), base.professionName, tostring(base.professionID), #recipes))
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
        -- justo después de mostrar un enlace ajeno el juego aún puede tener su lista cargada: no guardarla como propia
        if lastLink and lastLink.t and GetTime() - lastLink.t < 6 then return end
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
    local r = fn(ns.PREFIX, text, "WHISPER", target)
    LG(("ADDON ENVIADO prefijo=%s canal=WHISPER destino=%s largo=%d inicio=%s → resultado=%s"):format(
        ns.PREFIX, sf(target), #text, sf(text:sub(1, 60)), sf(r)))
    return r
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

-- strict=true: si se pide una profesión concreta y no se tiene, devuelve nil (no otra distinta).
local function pickProfession(me, hint, skillLine, strict)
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
    local cached = hint and hint ~= "" and db.cache[key .. "|" .. hint:lower()] or nil
    if cached then ns.ShowData(target, cached) end
    reqSeq = reqSeq + 1
    local entry = { t = GetTime(), got = false, fallback = (not cached) and fallback or nil, seq = reqSeq }
    pending[key] = entry
    LG(("RESPALDO POR ADDON: petición Q a %s (hint=%s, caché previa=%s, espera %ds)"):format(sf(target), sf(hint), sf(cached ~= nil), REPLY_TIMEOUT))
    local ok, serr = pcall(send, "Q^" .. (hint or ""), target)
    LG(("RESPALDO POR ADDON: SendAddonMessage pcall ok=%s %s"):format(sf(ok), ok and "" or sf(serr)))
    C_Timer.After(REPLY_TIMEOUT, function()
        LG(("TIMEOUT %ds respaldo por addon: respondió=%s, petición vigente=%s"):format(REPLY_TIMEOUT, sf(entry.got), sf(pending[key] == entry)))
        if pending[key] == entry and not entry.got and entry.seq == reqSeq then
            LGEND(cached and "ÉXITO" or "FALLO", cached and "se mostró la caché antigua; el servidor y el addon del otro no respondieron"
                or "la API no devolvió datos y el otro jugador no respondió por addon (sin Recetario, desconectado o fuera de alcance)")
        end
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
    db.cache[key .. "|" .. tostring(data.name or ""):lower()] = data
    sessions[sender] = nil
    local p = pending[key]
    pending[key] = nil
    LG(("ADDON: recibido todo de %s: %d trozos, %d recetas, profesión=%s nivel=%s/%s"):format(sf(sender), s.n, #data.recipes, sf(data.name), sf(data.cur), sf(data.max)))
    -- respuesta de una petición ya sustituida por otro enlace: se guarda en caché pero no se muestra
    if not p or p.seq ~= reqSeq then
        LG("ADDON: respuesta descartada (no corresponde a la petición actual)")
        return
    end
    say(L.LOADED:format(#data.recipes, shortName(sender)))
    ns.ShowData(sender, data)
    LGEND("ÉXITO", ("recetas recibidas por mensajes de addon: %d (el otro jugador SÍ tiene Recetario)"):format(#data.recipes))
end

local function onMessage(text, sender)
    local kind = text:sub(1, 1)
    if kind == "Q" then
        sendProfession(sender, text:sub(3))
    elseif kind == "E" then
        local p = pending[shortName(sender)]
        if p then p.got = true end
        if p and p.seq == reqSeq then
            LGEND("FALLO", "el otro jugador tiene Recetario pero respondió «sin datos» (no ha guardado esa profesión) y la API tampoco devolvió nada")
        end
        pending[shortName(sender)] = nil
        say(L.NO_DATA:format(shortName(sender)))
        if p and p.fallback then p.fallback() end
    elseif kind == "H" then
        local f = split(text, "^")
        local n = tonumber(f[3])
        if not n or n < 1 or n > 2000 then return end
        local p = pending[shortName(sender)]
        if p then p.got = true end
        LG(("ADDON: cabecera H de %s: %d trozos, profesión=%s, recetas=%s"):format(sf(sender), n, sf(f[5]), sf(f[10])))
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
    local fields = {}
    for part in link:gmatch("[^:]+") do fields[#fields + 1] = part end
    -- trade:GUID:spellID:skillLineID
    return target, hint, guid, tonumber(fields[4]), tonumber(fields[3])
end

--------------------------------------------------------------------------
-- Registro de diagnóstico (solo escribe; nunca cambia el comportamiento)
--------------------------------------------------------------------------
local diag = { on = false }
local DIAG_MAX_LINES = 500
local function esc(s) return (tostring(s):gsub("|", "||")) end
-- Escribe en el chat y en RecetarioDB.diag (SavedVariables, con límite de líneas).
local function dlog(msg, quiet)
    if not quiet then DEFAULT_CHAT_FRAME:AddMessage("|cff66ccff[diag]|r " .. msg) end
    if db then
        db.diag = db.diag or {}
        local t = db.diag
        local stamp = date and date("%H:%M:%S") or "?"
        t[#t + 1] = stamp .. " " .. (tostring(msg):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
        while #t > DIAG_MAX_LINES do table.remove(t, 1) end
    end
end
local function dsay(msg) dlog(msg, false) end
-- registro silencioso (solo SavedVariables), siempre activo: qué se captura y qué se muestra
ns.dlog = function(msg)
    dlog("[reg] " .. tostring(msg), true)
    LG("reg: " .. tostring(msg))
end

--------------------------------------------------------------------------
-- Vía 1 (sin addon en el otro jugador): pedir los datos al juego por C_TradeSkillUI
--------------------------------------------------------------------------
local API_TIMEOUT = 4

local hiddenFrames = {}

-- Mientras se espera la respuesta del juego, la ventana nativa (que falla) no se ve.
local function hideNative()
    for _, n in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
        local fr = _G[n]
        if fr and fr.SetAlpha and not hiddenFrames[n] then
            hiddenFrames[n] = fr:GetAlpha()
            fr:SetAlpha(0)
            if fr.EnableMouse then fr:EnableMouse(false) end
        end
    end
end

local function showNative()
    for n, a in pairs(hiddenFrames) do
        local fr = _G[n]
        if fr then fr:SetAlpha(a or 1); if fr.EnableMouse then fr:EnableMouse(true) end end
        hiddenFrames[n] = nil
    end
end

local function closeNative()
    local T = C_TradeSkillUI
    if T and T.CloseTradeSkill then pcall(T.CloseTradeSkill) end
    showNative()
end

-- Lee los datos del enlace. SOLO acepta datos con IsTradeSkillLinked()=true; si el juego
-- aún tiene la profesión propia (o nada), no se muestra nada y se sigue esperando.
local function finishApi(try, reason)
    if try.done then return end
    LG(("LECTURA DE LA API (motivo: %s) para %s skillLine=%s"):format(sf(reason), sf(try.target), sf(try.skillLine)))
    local ok, prof, isLinked, why = pcall(ns.ReadProfession, true, { skillLine = try.skillLine, hint = try.hint })
    if not ok then why = prof; prof = nil end
    LG(("LECTURA DE LA API → ok=%s linked=%s recetas=%s rechazo=%s"):format(sf(ok), sf(isLinked), prof and #prof.recipes or "nil", sf(why)))
    ns.dlog(("lectura de enlace (%s): jugador=%s GUID=%s skillLine=%s linked=%s recetas=%s prof=%s%s"):format(
        tostring(reason), tostring(try.target), tostring(try.guid), tostring(try.skillLine), tostring(isLinked),
        prof and tostring(#prof.recipes) or "nil", prof and esc(prof.name) or "nil", why and (" motivo=" .. tostring(why)) or ""))
    -- la lista no puede ser la que el juego tenía antes del clic, ni una de las recetas guardadas del propio
    -- personaje, ni la del enlace anterior. Única excepción: tras DATA_SOURCE_CHANGED del propio enlace
    -- (dos jugadores con exactamente las mismas recetas).
    -- Al agotarse el tiempo sin que llegue ningún evento, el juego no ha refrescado nada porque la lista es
    -- idéntica a la que ya tenía cargada (otro jugador con las mismas recetas). Si está en modo enlace y es de
    -- la profesión pedida, se acepta; solo se rechaza si coincide con las recetas propias guardadas.
    -- v0.6.2: YA NO se acepta una lista vieja al agotarse el tiempo (el log real mostró que Gata Golda y Mardok
    -- recibían la lista de Papaya Ya: 124 recetas con la misma firma, sin ningún evento del servidor). Si no se
    -- puede asegurar que la lista es nueva para este enlace, se muestra el aviso de error.
    if prof and try.stale[prof.sig] and not (try.changed and reason ~= "evento TRADE_SKILL_DATA_SOURCE_CHANGED") then
        ns.dlog("lectura rechazada: son recetas de antes del clic (" .. tostring(try.stale[prof.sig]) .. ", firma " .. tostring(prof.sig) .. ")")
        return false
    end
    if prof and isLinked and #prof.recipes > 0 then
        try.done = true
        lastLink = { guid = try.guid, skillLine = try.skillLine, sig = prof.sig, t = GetTime() }
        if apiTry == try then apiTry = nil end
        -- el nivel se lee ANTES de cerrar la ventana nativa (con el enlace aún activo)
        local curv, maxv, lsrc = ns.LinkedLevel(try.skillLine, prof.name)
        closeNative()
        local key = shortName(try.target)
        local class
        if try.guid and GetPlayerInfoByGUID then
            local _, _, eng = GetPlayerInfoByGUID(try.guid)
            class = eng
        end
        -- Nivel: solo lo que devuelve el servidor para este enlace (se descarta si coincide con el propio).
        -- Nada de deducirlo del spellID: si no hay dato fiable, no se muestra nivel.
        if not curv then maxv = nil end
        local rankName
        local data = {
            id = prof.id, name = prof.name, cur = curv, max = maxv, rankName = rankName, level = 0, class = class or "",
            cats = prof.cats, recipes = prof.recipes, time = time(), owner = key,
            guid = try.guid, skillLine = try.skillLine,
        }
        db.cache[key .. "|" .. prof.name:lower()] = data
        say(L.API_OK:format(#data.recipes, key))
        ns.ShowData(try.target, data)
        LGEND("ÉXITO", ("la API del juego devolvió %d recetas de %s (%s) nivel=%s/%s (fuente %s), lectura por «%s», %.2fs tras el clic"):format(
            #data.recipes, sf(prof.name), sf(try.target), sf(curv or "sin dato"), sf(maxv or "-"), sf(lsrc or "ninguna"), sf(reason), GetTime() - try.t))
        return true
    end
    return false
end

-- Devuelve true si el clic queda atendido por Recetario.
local function startApi(link, text, target, hint, guid, skillLine, orig, self)
    local try = { target = target, hint = hint, guid = guid, skillLine = skillLine, link = link, t = GetTime() }
    try.spellID = tonumber(tostring(link):match("^trade:[^:]+:(%d+)"))
    -- un clic nuevo anula el intento anterior (sus temporizadores ya no pueden mostrar nada)
    if apiTry and not apiTry.done then apiTry.done = true end
    reqSeq = reqSeq + 1
    try.seq = reqSeq
    -- listas que NO valen para este enlace: la que el juego tiene cargada ahora (propia u otro enlace),
    -- las propias guardadas y la del último enlace mostrado (si era otro jugador/profesión)
    try.stale = {}
    local T = C_TradeSkillUI
    local okp, cur = pcall(T.GetAllRecipeIDs)
    if okp and type(cur) == "table" and #cur > 0 then
        local same = lastLink and lastLink.guid == guid and lastLink.skillLine == skillLine
        local s = ns.ListSig(cur)
        -- reabrir el mismo enlace: la lista cargada es legítima
        if not (same and lastLink.sig == s) then try.stale[s] = "lista cargada al hacer clic" end
    end
    local me = db and db.chars[myKey()]
    if me then
        for _, p in pairs(me.profs) do if p.sig then try.stale[p.sig] = "recetas propias guardadas" end end
    end
    if lastLink and (lastLink.guid ~= guid or lastLink.skillLine ~= skillLine) and lastLink.sig then
        try.stale[lastLink.sig] = "enlace anterior"
    end
    apiTry = try
    ns.dlog(("clic en enlace: jugador=%s GUID=%s skillLine=%s profesión=%s"):format(tostring(target), tostring(guid), tostring(skillLine), tostring(hint)))
    local nstale = 0
    for sig, why in pairs(try.stale) do nstale = nstale + 1; LG(("firma de lista que NO vale: %s = %s"):format(sf(sig), sf(why))) end
    LG(("VÍA 1 (API del juego): se pide el enlace al juego con la ventana nativa oculta; espera máx. %ds; %d firmas excluidas"):format(API_TIMEOUT, nstale))
    say(L.API_ASK:format(shortName(target)))
    hideNative()
    -- se deja que el juego procese el enlace (así pide los datos al servidor) con la ventana oculta
    if orig then
        local okc, errc = pcall(orig, self, link, text, "LeftButton")
        LG(("manejador original OnHyperlinkClick llamado → ok=%s %s"):format(sf(okc), okc and "" or ("error=" .. sf(errc))))
    end
    C_Timer.After(API_TIMEOUT, function()
        if try.done then
            LG("TIMEOUT " .. API_TIMEOUT .. "s de la API: el intento ya estaba terminado")
            return
        end
        LG("TIMEOUT " .. API_TIMEOUT .. "s de la API: no se decidió antes; última lectura")
        if finishApi(try, "timeout") then return end
        try.done = true
        if apiTry == try then apiTry = nil end
        closeNative()
        ns.dlog("sin datos del enlace de " .. tostring(target) .. ": no se muestra nada propio")
        LG("VÍA 1 FALLÓ: el servidor/juego no devolvió una lista válida del enlace; se prueba la vía 2 (mensajes de addon)")
        if try.seq ~= reqSeq then
            LGEND("FALLO", "la API no devolvió datos y había un clic más reciente")
            return
        end
        -- sin aviso aquí: ns.Request prueba el respaldo por addon y, solo si tampoco responde, dice un único mensaje
        ns.Request(target, hint, nil)
    end)
end

-- Se lee EN el propio evento (el juego emite TRADE_SKILL_CLOSE justo después y vuelve a la profesión propia).
function ns.OnApiEvent(event)
    local try = apiTry
    if not try or try.done then return end
    LG("Recetario atiende el evento " .. event .. " del intento en curso")
    if event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        local got = finishApi(try, "evento " .. event)
        if event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then try.changed = true end
        if not got then
            C_Timer.After(0.3, function() finishApi(try, "reintento") end)
        end
    end
end
--------------------------------------------------------------------------
-- Diagnóstico (/rec diag)
--------------------------------------------------------------------------
local DIAG_EVENTS = { "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_DATA_SOURCE_CHANGING", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_DETAILS_UPDATE",
    "TRADE_SKILL_NAME_UPDATE", "TRADE_SKILL_FILTER_UPDATE", "SKILL_LINES_CHANGED", "UPDATE_TRADESKILL_RECAST",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "UI_ERROR_MESSAGE", "LUA_WARNING" }
local diagFrame

local function diagState(tag, skillLine)
    local T = C_TradeSkillUI
    local parts = { tag }
    local function try(name, fn)
        if not (T and T[name]) then parts[#parts + 1] = name .. "=NO EXISTE"; return end
        local ok, r = pcall(fn)
        parts[#parts + 1] = name .. "=" .. (ok and tostring(r) or ("ERROR " .. tostring(r)))
    end
    try("IsTradeSkillLinked", function() return T.IsTradeSkillLinked() end)
    try("IsTradeSkillReady", function() return T.IsTradeSkillReady() end)
    try("GetTradeSkillDisplayName", function() return T.GetTradeSkillDisplayName(skillLine or 0) end)
    try("GetChildProfessionInfo", function()
        local b = T.GetChildProfessionInfo()
        return b and (tostring(b.professionID) .. "/" .. tostring(b.professionName)) or "nil"
    end)
    try("GetBaseProfessionInfo", function()
        local b = T.GetBaseProfessionInfo()
        return b and (tostring(b.professionID) .. "/" .. tostring(b.professionName) .. " " .. tostring(b.skillLevel) .. "/" .. tostring(b.maxSkillLevel)) or "nil"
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
        parts[#parts + 1] = n .. "=" .. (fr and (fr:IsShown() and "visible" or "oculta") or "no existe")
    end
    dsay(table.concat(parts, " | "))
end

local function logLink(link, text, button)
    dsay("ENLACE CRUDO (" .. tostring(button) .. "): " .. esc(link))
    local i = 0
    for part in (link .. ":"):gmatch("(.-):") do
        i = i + 1
        dsay(("  campo %d = %s"):format(i, esc(part)))
    end
    local bits = link:match(":([%w%+/=_%-]+)$")
    if bits and #bits >= 8 then dsay("  último campo (¿recetas codificadas?): " .. #bits .. " caracteres") end
    dsay("  texto = " .. esc(text))
end

function ns.DiagLink(link, text, button, skillLine)
    if not diag.on or type(link) ~= "string" or not link:find("^trade:") then return end
    logLink(link, text, button)
    diagState("estado al hacer clic", skillLine)
    C_Timer.After(1, function() diagState("estado +1s", skillLine) end)
    C_Timer.After(4, function() diagState("estado +4s", skillLine) end)
end

local function diagToggle()
    diag.on = not diag.on
    if diag.on then
        diagFrame = diagFrame or CreateFrame("Frame")
        diag.registered = {}
        for _, e in ipairs(DIAG_EVENTS) do
            if pcall(diagFrame.RegisterEvent, diagFrame, e) then diag.registered[#diag.registered + 1] = e end
        end
        diagFrame:SetScript("OnEvent", function(_, e, ...)
            local args = {}
            for i = 1, select("#", ...) do args[#args + 1] = esc(select(i, ...)) end
            dsay("EVENTO " .. e .. (#args > 0 and (" (" .. table.concat(args, ", ") .. ")") or ""))
        end)
        if not diag.oldHandler and seterrorhandler and geterrorhandler then
            diag.oldHandler = geterrorhandler()
            seterrorhandler(function(err)
                if diag.on then dsay("|cffff4444ERROR LUA:|r " .. esc(err)) end
                return diag.oldHandler(err)
            end)
        end
        if hooksecurefunc and not diag.hooked then
            diag.hooked = true
            hooksecurefunc("SetItemRef", function(link) if diag.on and type(link) == "string" and link:find("^trade:") then dsay("SetItemRef llamado: " .. esc(link)) end end)
        end
        dsay("diagnóstico ACTIVADO (solo registra; Recetario se abre igual). Pulsa un enlace de profesión de otro jugador y haz /reload: el registro queda en RecetarioDB.diag (WTF/Account/*/SavedVariables/Recetario.lua). Eventos vigilados: " .. table.concat(diag.registered, ", "))
        diagState("estado inicial")
        local fns = {}
        for _, n in ipairs({ "OpenTradeSkill", "ViewLinkedProfession", "GetTradeSkillDisplayName", "IsTradeSkillLinked",
            "GetAllRecipeIDs", "GetRecipeInfo", "GetRecipeSchematic", "CloseTradeSkill", "GetLinkedTradeSkill", "OpenTradeSkillLink" }) do
            fns[#fns + 1] = n .. (C_TradeSkillUI and C_TradeSkillUI[n] and "=sí" or "=no")
        end
        dsay("API C_TradeSkillUI: " .. table.concat(fns, " "))
    else
        if diagFrame then diagFrame:UnregisterAllEvents() end
        dsay("diagnóstico DESACTIVADO")
    end
end

-- true si el clic queda atendido por Recetario (no se llama al original)
local function handleTradeLink(link, text, button, orig, self)
    if type(link) ~= "string" or not link:find("^trade:") then return false end
    if ns.Log then ns.Log.Begin(link, text, button) end
    local target, hint, guid, skillLine, spellID = parseTradeLink(link, text)
    if ns.Log then ns.Log.Player(guid, target, hint, skillLine, spellID) end
    if diag.on then ns.DiagLink(link, text, button, skillLine) end -- solo registra; sigue el flujo normal
    if button ~= "LeftButton" or (IsModifiedClick and IsModifiedClick()) then
        LGEND("IGNORADO", "clic con botón " .. sf(button) .. " o con tecla modificadora: se deja al juego")
        return false
    end
    if not target then
        LGEND("FALLO", "el cliente no conoce el GUID del enlace (GetPlayerInfoByGUID sin nombre): se deja pasar al juego")
        return false
    end
    if shortName(target) == UnitName("player") then
        local me = db and db.chars[myKey()]
        if pickProfession(me, hint, skillLine, true) then
            ns.ShowOwn(hint, skillLine)
            LGEND("ÉXITO", "enlace propio: mostrado desde las recetas guardadas")
            return true
        end
        LGEND("IGNORADO", "enlace propio sin datos guardados de esa profesión: comportamiento normal del juego")
        return false -- sin datos propios de esa profesión: comportamiento normal del juego
    end
    startApi(link, text, target, hint, guid, skillLine, orig, self)
    return true
end
local function wrapChatFrame(cf)
    if not cf or cf.recetarioWrapped or not cf.GetScript then return end
    local orig = cf:GetScript("OnHyperlinkClick")
    if not orig then return end
    cf.recetarioWrapped = true
    cf:SetScript("OnHyperlinkClick", function(self, link, text, button, ...)
        local ok, handled = pcall(handleTradeLink, link, text, button, orig, self)
        if not ok then
            LG("ERROR LUA en el manejador del clic: " .. sf(handled))
            LGEND("FALLO", "error Lua en Recetario: " .. sf(handled))
            geterrorhandler()(handled)
        end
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
pcall(f.RegisterEvent, f, "TRADE_SKILL_DATA_SOURCE_CHANGED")
f:RegisterEvent("CHAT_MSG_ADDON")
f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
    if event == "ADDON_LOADED" then
        if a1 == ADDON then
            RecetarioDB = RecetarioDB or {}
            db = RecetarioDB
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
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "SKILL_LINES_CHANGED"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        if apiTry and not apiTry.done then
            if event ~= "SKILL_LINES_CHANGED" then hideNative() end
            ns.OnApiEvent(event)
        else
            ns.QueueScrape()
        end
    elseif event == "CHAT_MSG_ADDON" then
        if a1 == ns.PREFIX then
            LG(("ADDON RECIBIDO prefijo=%s canal=%s remitente=%s largo=%d inicio=%s"):format(
                sf(a1), sf(a3), sf(a4), type(a2) == "string" and #a2 or 0, sf(type(a2) == "string" and a2:sub(1, 60) or a2)))
        end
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
    elseif cmd == "diag" then
        if rest:lower() == "borrar" or rest:lower() == "clear" then
            if db then db.diag = {} end
            say("registro de diagnóstico borrado")
        else
            diagToggle()
        end
    elseif cmd == "log" or cmd == "registro" then
        if ns.Log then ns.Log.Command(rest) end
    elseif (cmd == "ver" or cmd == "view") and rest ~= "" then
        ns.Request(rest)
    else
        say(L.HELP)
    end
end

function ns.ShowOwn(hint, skillLine)
    local me = db.chars[myKey()]
    local p = pickProfession(me, hint, skillLine, hint ~= nil or skillLine ~= nil)
    if not p then say(L.NO_OWN); return end
    local data = {
        id = p.id, name = p.name, cur = p.cur, max = p.max, level = me.level, class = me.class,
        cats = p.cats, recipes = p.recipes, owner = me.name, guid = me.guid,
    }
    ns.ShowData(me.name, data)
end