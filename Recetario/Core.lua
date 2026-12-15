-- Recetario: datos, captura de recetas propias y protocolo por mensajes ocultos de addon.
local ADDON, ns = ...
_G.RecetarioNS = ns

ns.PREFIX = "Recetario"
local PAYLOAD = 225      -- bytes de datos por mensaje (límite 255 incluyendo el prefijo)
local SEND_INTERVAL = 0.3   -- ~3,3 mensajes/s (≈750 B/s): por debajo del límite de ChatThrottleLib (800 B/s)
local REPLY_TIMEOUT = 5
local STALL_TIMEOUT = 15
-- Límites de seguridad: todo lo que llega por la red es no confiable
local MAX_CHUNKS = 600        -- trozos por respuesta (600×225 ≈ 135 KB; una profesión real usa ~40)
local MAX_RECIPES = 600       -- recetas por respuesta
local MAX_CATS = 60
local MAX_REAG = 8
local MAX_CACHE = 30          -- entradas de db.cache (se descartan las más antiguas)
local MAX_QUEUE = 600         -- mensajes en la cola de envío
local MAX_DIAG_LINE = 400
local REPLY_WINDOW = 60       -- ventana (s) de los límites de respuesta
local REPLY_PER_SENDER = 3    -- respuestas completas por remitente y ventana
local REPLY_GLOBAL = 10       -- respuestas completas totales por ventana
local REPLY_CACHE = 4         -- respuestas desde caché (en nombre de otros) por ventana
local MAX_CACHE_TIMERS = 3    -- respuestas de caché programadas a la vez

local es = (GetLocale() or ""):sub(1, 2) == "es"
local L = es and {
    LOADING = "Recetario: recibiendo recetas de %s… (%d/%d)",
    LOADED = "Recetario: recibidas %d recetas de %s.",
    LOADED_CACHE = "Recetario: recibidas %d recetas de %s DE CACHÉ (las envió %s; datos del %s, puede que ya no estén al día).",
    NOTICE_CACHE = "DATOS DE CACHÉ: los envió %s (no el dueño). Guardados el %s; pueden no estar al día.",
    NOTICE_OLD = "DATOS ANTIGUOS: guardados el %s de una consulta anterior; pueden no estar al día.",
    NO_ADDON = "Recetario: no se pudieron obtener las recetas de %s (el servidor no devolvió datos y no tiene Recetario). Inténtalo de nuevo.",
    API_ASK = "Recetario: pidiendo al juego las recetas de %s…",
    API_OK = "Recetario: el juego devolvió %d recetas de %s (sin necesitar su addon).",
    API_FAIL = "Recetario: el servidor no devolvió datos de la profesión de %s. Probando el respaldo por mensajes de addon (solo funciona si tiene Recetario).",
    NO_DATA = "Recetario: %s aún no ha abierto su profesión con el addon. No hay más vías para ver sus recetas.",
    NO_OWN = "Recetario: abre una de tus profesiones para guardar tus recetas.",
    SAVED = "Recetario: guardadas %d recetas de %s.",
    HELP = "Recetario: /rec (mis recetas) · /rec buscar texto (buscar artesanos) · /rec minimapa (botón del minimapa) · /rec ver Nombre · /rec reino [Nombre] · /rec log (registro de enlaces) · /rec canal (canal oculto) · /rec diag (diagnóstico) · /rec chat (mensajes detallados)",
    LOAD_GAME = "Pidiendo al juego…", LOAD_ADDON = "Preguntando a %s por el addon…",
    LOAD_RECV = "Recibiendo las recetas de %s…",
    FAIL_TITLE = "No se pudieron obtener las recetas",
    FAIL_NOADDON = "El servidor no devolvió datos de %s y no respondió por el addon.\n\nQué puedes hacer: pídele que instale Recetario (y abra su profesión una vez), o haz grupo o hermandad con %s y pulsa Reintentar.",
    FAIL_NODATA = "%s tiene Recetario, pero aún no ha abierto esa profesión con el addon.\n\nQué puedes hacer: pídele que abra su profesión una vez y pulsa Reintentar.",
    FAIL_STALL = "La respuesta de %s se interrumpió (llegaron %d de %d trozos).\n\nQué puedes hacer: pulsa Reintentar; si se repite, haz grupo o hermandad con esa persona.",
    REALM_WORD = "reino de origen", REALM_WORD_SHORT = "Reino de origen",
    REALM_SAME_SHORT = "igual que el tuyo", REALM_DIFF_SHORT = "distinto del tuyo (%s)",
    REALM_SAME_NOTE = "mismo reino de origen que el tuyo", REALM_DIFF_NOTE = "otro reino de origen (el tuyo es %s)",
    REALM_NOTICE = "Recetario: %s: %s%s.",
    REALM_OWN = "Recetario: tu %s.",
    REALM_NO_OWN = "Recetario: no se pudo leer tu GUID.",
    REALM_HINT = "Recetario: selecciona a un jugador o escribe /rec reino Nombre.",
    REALM_UNKNOWN = "Recetario: no conozco el GUID de %s (necesito verlo en el chat, el grupo, como objetivo o haber abierto su enlace).",
    REALM_SELF = "Recetario: ese eres tú.",
    REALM_OTHER = "Recetario: %s: %s — %s",
    REALM_SAME_FULL = "mismo reino de origen: el enlace normal debería abrir",
    REALM_DIFF_FULL = "otro reino de origen: solo funciona si tiene Recetario",
    REALM_TIP = "Reino de origen %s",
} or {
    LOADING = "Recetario: receiving recipes from %s… (%d/%d)",
    LOADED = "Recetario: received %d recipes from %s.",
    LOADED_CACHE = "Recetario: received %d recipes of %s FROM CACHE (sent by %s; data from %s, may be outdated).",
    NOTICE_CACHE = "CACHED DATA: sent by %s (not the owner). Saved %s; may be outdated.",
    NOTICE_OLD = "OLD DATA: saved %s from an earlier lookup; may be outdated.",
    NO_ADDON = "Recetario: could not get %s's recipes (the server returned no data and they don't run Recetario). Try again.",
    API_ASK = "Recetario: asking the game for %s's recipes…",
    API_OK = "Recetario: the game returned %d recipes of %s (no addon needed).",
    API_FAIL = "Recetario: the server returned no profession data for %s. Trying the addon-message fallback (only works if they run Recetario).",
    NO_DATA = "Recetario: %s has not opened their profession with the addon yet. No other way to see their recipes.",
    NO_OWN = "Recetario: open one of your professions to save your recipes.",
    SAVED = "Recetario: saved %d recipes of %s.",
    HELP = "Recetario: /rec (my recipes) · /rec search text (find crafters) · /rec view Name · /rec reino [Name] (home realm) · /rec diag (diagnostics) · /rec chat (verbose chat messages)",
    LOAD_GAME = "Asking the game…", LOAD_ADDON = "Asking %s through the addon…",
    LOAD_RECV = "Receiving %s's recipes…",
    FAIL_TITLE = "Could not get the recipes",
    FAIL_NOADDON = "The server returned no data for %s and they did not answer through the addon.\n\nWhat you can do: ask them to install Recetario (and open their profession once), or group up or join a guild with %s and press Retry.",
    FAIL_NODATA = "%s runs Recetario but has not opened that profession with the addon yet.\n\nWhat you can do: ask them to open their profession once and press Retry.",
    FAIL_STALL = "%s's reply was interrupted (%d of %d chunks arrived).\n\nWhat you can do: press Retry; if it keeps happening, group up or join a guild with them.",
    REALM_WORD = "home realm", REALM_WORD_SHORT = "Home realm",
    REALM_SAME_SHORT = "same as yours", REALM_DIFF_SHORT = "different from yours (%s)",
    REALM_SAME_NOTE = "same home realm as yours", REALM_DIFF_NOTE = "other home realm (yours is %s)",
    REALM_NOTICE = "Recetario: %s: %s%s.",
    REALM_OWN = "Recetario: your %s.",
    REALM_NO_OWN = "Recetario: could not read your GUID.",
    REALM_HINT = "Recetario: target a player or type /rec reino Name.",
    REALM_UNKNOWN = "Recetario: I don't know %s's GUID (I need to see them in chat, group, as target, or have opened their link).",
    REALM_SELF = "Recetario: that is you.",
    REALM_OTHER = "Recetario: %s: %s — %s",
    REALM_SAME_FULL = "same home realm: the normal link should open",
    REALM_DIFF_FULL = "other home realm: only works if they run Recetario",
}
ns.L = L

-- registro detallado (Log.lua, se carga después: se busca en tiempo de ejecución)
local function LG(text) local l = ns.Log; if l then l.Add(text) end end
local function LGEND(result, why) local l = ns.Log; if l then l.End(result, why) end end
local function sf(v) local l = ns.Log; return l and l.safe(v) or tostring(v) end

-- Los avisos pueden llevar nombres venidos de la red: se escapa «|» (así no hay colores ni enlaces |H ni texturas |T)
-- y se quitan los caracteres de control. El color del aviso lo pone esta función.
local function say(msg)
    msg = tostring(msg):gsub("%c", " "):gsub("|", "||")
    LG("AVISO EN CHAT: " .. msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffff00" .. msg .. "|r")
end
ns.Say = say

-- (v0.10.4) Avisos de progreso: por defecto NO van al chat (ya se ven en la ventana de carga); solo al registro.
-- Con «/rec chat» (db.chat) se muestran completos. Un fallo definitivo con la ventana cerrada deja una línea gris discreta.
local function note(msg)
    if RecetarioDB and RecetarioDB.chat then say(msg) else LG("(aviso solo en registro) " .. tostring(msg):gsub("%c", " ")) end
end
local function quiet(msg)
    if RecetarioDB and RecetarioDB.chat then say(msg); return end
    msg = tostring(msg):gsub("%c", " "):gsub("|", "||")
    LG("AVISO DISCRETO EN CHAT: " .. msg)
    local shown = ns.WindowShown and ns.WindowShown()
    if not shown then DEFAULT_CHAT_FRAME:AddMessage("|cff808080Rec ›|r |cff9a9a9a" .. msg .. "|r") end
end
ns.Note, ns.Quiet = note, quiet

local db
local function myKey() return UnitName("player") end
local reqSeq, lastLink = 0, nil   -- nº de petición actual; último enlace mostrado {guid, skillLine, sig}
local apiTry          -- intento de enlace en curso: { target, hint, guid, skillLine, link, t, done }

--------------------------------------------------------------------------
-- Captura de recetas propias
--------------------------------------------------------------------------
local function clean(s) return (tostring(s or ""):gsub("[%^~|\n\r\t]", " ")) end

-- Texto recibido de la red → texto inofensivo: sin «|» (colores, enlaces, texturas), sin caracteres de control,
-- sin separadores del protocolo y con longitud máxima (sin cortar un carácter UTF-8 por la mitad).
local function plain(s, max)
    s = tostring(s or ""):gsub("[%c|%^~]", " ")
    max = max or 60
    if #s > max then
        s = s:sub(1, max)
        local i = #s
        while i > 0 do   -- quitar un carácter multibyte cortado al final
            local b = s:byte(i)
            if b < 128 then break end
            if b >= 192 then s = s:sub(1, i - 1); break end
            i = i - 1
        end
    end
    return (strtrim and strtrim(s) or s:gsub("^%s+", ""):gsub("%s+$", ""))
end
ns.Plain = plain

-- Número recibido: solo dígitos (con signo opcional), ≤ 12 caracteres; se acota a [lo, hi]. Si es basura devuelve def.
-- (tonumber acepta "inf", "nan", "0x10", "1e999"…, que no deben entrar nunca.)
local function num(s, lo, hi, def)
    if type(s) ~= "string" and type(s) ~= "number" then return def end
    s = tostring(s)
    if #s > 12 or not s:match("^%-?%d+$") then return def end
    local n = tonumber(s)
    if not n or n ~= n then return def end
    return math.max(lo, math.min(hi, n))
end
ns.SafeNum = num

ns.dlog = function() end   -- se sustituye por dsay más abajo

local function pc(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
end

-- Número seguro: ignora valores secretos de Midnight y no numéricos.
local function safeNum(v)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v) ~= "number" then return nil end
    return v
end

-- Nivel PROPIO en una profesión (cur, max, fuente) probando todas las APIs: skillLine dado (y sus hijas por
-- expansión), profesión abierta (hija/base) y, por último, GetProfessions/GetProfessionInfo (barra general).
-- Se queda con la primera que tenga max>0; si no hay ninguna devuelve nil.
function ns.OwnSkill(sl, name)
    local T = C_TradeSkillUI or {}
    local function fromInfo(src, r)
        if type(r) ~= "table" then return end
        -- no mezclar profesiones: si se pide un skillLine, el informe debe ser de ese (o de su profesión)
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
    c, m, s = fromInfo("hija", pc(T.GetChildProfessionInfo))
    if c then return c, m, s end
    -- hijas por expansión de la profesión abierta: la que coincida con el skillLine o la de mayor máximo
    local kids = pc(T.GetChildProfessionInfos)
    if type(kids) == "table" then
        local bestC, bestM
        for _, k in ipairs(kids) do
            local kc, km = safeNum(k.skillLevel), safeNum(k.maxSkillLevel)
            if kc and km and km > 0 then
                if sl and (k.professionID == sl) then return kc, km, "hijas" end
                if not bestM or km > bestM then bestC, bestM = kc, km end
            end
        end
        if bestM and not sl then return bestC, bestM, "hijas" end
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
    local cur = safeNum(info.skillLevel) or safeNum(child.skillLevel) or safeNum(base.skillLevel) or 0
    local max = safeNum(info.maxSkillLevel) or safeNum(child.maxSkillLevel) or safeNum(base.maxSkillLevel) or 0
    if not expectSkillLine and (max <= 0 or cur <= 0 and max <= 0) then
        local oc, om, src = ns.OwnSkill(sl, name)
        if oc then cur, max = oc, om; LG(("NIVEL propio vía %s → %s/%s"):format(src, cur, max)) end
    end
    return sl, name, cur, max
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
    -- barra de rango de la ventana nativa (aún abierta con el enlace activo)
    for _, path in ipairs({ "ProfessionsFrame.CraftingPage.RankBar", "ProfessionsFrame.CraftingPage.SkillBar",
                            "TradeSkillFrame.RankFrame", "TradeSkillFrame.RankBar" }) do
        local obj = _G
        for part in path:gmatch("[^.]+") do obj = type(obj) == "table" and obj[part] or nil end
        if type(obj) == "table" then
            local okv, lo, hi = pcall(function()
                local a, b = obj:GetMinMaxValues()
                return obj:GetValue(), b
            end)
            local txt
            for _, k in ipairs({ "Text", "Rank", "text", "RankText" }) do
                local t = obj[k]
                if type(t) == "table" and t.GetText then
                    local okt, s = pcall(t.GetText, t)
                    if okt and s then txt = s; break end
                end
            end
            LG(("NIVEL API barra %s → valor=%s máx=%s texto=%s"):format(path, sf(okv and lo or nil), sf(okv and hi or nil), sf(txt)))
            if okv and type(lo) == "number" and type(hi) == "number" then add("barra " .. path, lo, hi) end
            if txt then
                local a, b = tostring(txt):match("(%d+)%s*/%s*(%d+)")
                if a then add("texto barra " .. path, a, b) end
            end
        else
            LG("NIVEL API barra " .. path .. " → no existe")
        end
    end
    local own = ownLevels(sl, name)
    for k, v in pairs(own) do LG(("NIVEL propio (%s) = %s"):format(v, k)) end
    for _, c in ipairs(cands) do
        if c.cur and c.max and c.cur > 0 and c.max > 0 then
            -- Con el enlace activo, GetProfessionInfoBySkillLineID y la barra nativa son del dueño del enlace
            -- (comprobado en WoW Forever: Marroquinería ajena 300/300 sin tenerla); el resto puede ser propio.
            local trusted = c.src:find("^GetProfessionInfoBySkillLineID") or c.src:find("barra ")
            if own[c.cur .. "/" .. c.max] and not trusted then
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
    -- (v0.12.3) cada profesión se guarda por separado: una lista idéntica a la de OTRA profesión ya guardada
    -- es la lista vieja que el juego aún tenía cargada (se descarta); la misma profesión con otro id
    -- (hija por expansión) sustituye a su entrada anterior en vez de duplicarse.
    for oid, op in pairs(me.profs) do
        if oid ~= base.professionID and type(op) == "table" then
            if op.sig and op.sig == prof.sig and (op.name or ""):lower() ~= (prof.name or ""):lower() then
                ns.dlog(("guardado propio descartado: lista idéntica a la ya guardada de %s (%s)"):format(tostring(op.name), tostring(prof.name)))
                return
            end
        end
    end
    for oid, op in pairs(me.profs) do
        if oid ~= base.professionID and type(op) == "table" and (op.name or ""):lower() == (prof.name or ""):lower() then
            me.profs[oid] = nil
        end
    end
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
            note(L.SAVED:format(n, name or "?"))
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

-- Decodifica recetas recibidas (NO confiables): campos validados, textos saneados, cantidades acotadas.
-- ncats = nº de categorías recibidas (una categoría fuera de rango pasa a la 1).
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
-- Envío con cola (evita el límite de mensajes de addon): susurro y canal oculto
--------------------------------------------------------------------------
local RESULT_NAMES = { [0] = "Success", "InvalidPrefix", "InvalidMessage", "AddonMessageThrottle", "InvalidChatType",
    "NotInGroup", "TargetRequired", "InvalidChannel", "ChannelThrottle", "GeneralError", "ChatThrottle", "NotInGuild" }
local function resultName(r)
    if r == true then return "true (aceptado)" end
    if r == false then return "false (rechazado)" end
    if r == nil then return "nil (esta API no devuelve código)" end
    return tostring(r) .. "=" .. (RESULT_NAMES[r] or "?")
end

local function fmtDate(t)
    if date and tonumber(t) and tonumber(t) > 0 then return date("%d/%m/%Y %H:%M", t) end
    return "?"
end

-- canal oculto compartido (respaldo cuando el susurro de addon no llega entre reinos)
local CHANNEL = "RecetarioNet"
local CHAN_PAYLOAD = 180      -- bytes de datos por mensaje de canal (el sobre N^dest^src^nonce^ ocupa ~40)
local CHAN_TIMEOUT = 10       -- espera total si se usa el canal (las cachés responden con retraso)
local CACHE_DELAY = 2         -- los que responden desde caché esperan 2-4 s por si responde el dueño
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

-- oculta los avisos «Te has unido al canal…» del canal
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
    if not join then ns.dlog("canal " .. CHANNEL .. ": no existe JoinTemporaryChannel en este cliente"); return end
    local id = refreshChannel()
    if id == 0 then
        joinTries = joinTries + 1
        local ok, err = pcall(join, CHANNEL)
        ns.dlog(("canal %s: unirse (intento %d) ok=%s %s"):format(CHANNEL, joinTries, tostring(ok), ok and "" or tostring(err)))
        C_Timer.After(2, function()
            local n = refreshChannel()
            hideChannel()
            ns.dlog(("canal %s: número tras unirse = %d (%s)"):format(CHANNEL, n, n > 0 and "unido y oculto en las ventanas de chat" or "NO unido"))
            if n == 0 and joinTries < 4 then C_Timer.After(15, joinChannel) end
        end)
    else
        hideChannel()
        ns.dlog(("canal %s: ya unido, número %d"):format(CHANNEL, id))
    end
end
ns.JoinChannel = joinChannel
ns.HideChannel = hideChannel
ns.ChanFilter = chanFilter
ns.ChannelId = refreshChannel

local function sidOf(guid) return guid and (tostring(guid):gsub("^Player%-", "")) or nil end
local function mySid() return sidOf(UnitGUID("player")) or "?" end
-- sobre de canal: N^destinatario^remitente^nonce^mensaje (los GUID sin «Player-»)
local function envelope(dest, nonce, inner) return table.concat({ "N", dest, mySid(), nonce, inner }, "^") end

local lastWhisper = { t = -100 }
function ns.LastWhisper() return lastWhisper end
local queue, ticker = {}, nil
local function send(text, target, chan)
    local fn = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    local r
    if type(chan) == "string" and chan ~= "CHANNEL" then
        -- (v0.10.2) hermandad / grupo / banda: mismo sobre N^…, no dependen del reino ni del canal
        r = fn(ns.PREFIX, text, chan)
        LG(("ADDON ENVIADO prefijo=%s canal=%s largo=%d inicio=%s → resultado=%s"):format(
            ns.PREFIX, chan, #text, sf(text:sub(1, 60)), resultName(r)))
    elseif chan then
        local id = refreshChannel()
        if id == 0 then
            LG("ADDON CANAL: no se envía, el canal " .. CHANNEL .. " no está unido (GetChannelName=0)")
            return 7
        end
        r = fn(ns.PREFIX, text, "CHANNEL", id)
        LG(("ADDON ENVIADO prefijo=%s canal=CHANNEL(%s nº %d) largo=%d inicio=%s → resultado=%s"):format(
            ns.PREFIX, CHANNEL, id, #text, sf(text:sub(1, 60)), resultName(r)))
    else
        r = fn(ns.PREFIX, text, "WHISPER", target)
        lastWhisper = { t = GetTime(), target = target }
        LG(("ADDON ENVIADO prefijo=%s canal=WHISPER destino=%s largo=%d inicio=%s → resultado=%s"):format(
            ns.PREFIX, sf(target), #text, sf(text:sub(1, 60)), resultName(r)))
    end
    return r
end

local function pump()
    local item = queue[1]
    if not item then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    local ok, r = pcall(send, item.text, item.target, item.chan)
    local throttled = (ok and (r == false or r == 3 or r == 8 or r == 10))
    if ok and not throttled then
        table.remove(queue, 1)
    elseif not ok then
        LG("ADDON ERROR al enviar: " .. sf(r))
        table.remove(queue, 1)
    else
        item.tries = (item.tries or 0) + 1
        if item.tries > 20 then table.remove(queue, 1) end
    end
end

function ns.QueueLength() return #queue end
local function enqueue(text, target, chan)
    if #queue >= MAX_QUEUE then LG("ADDON: cola de envío llena, mensaje descartado"); return end
    queue[#queue + 1] = { text = text, target = target, chan = chan }
    if not ticker then ticker = C_Timer.NewTicker(SEND_INTERVAL, pump) end
end

-- strict=true: si se pide una profesión concreta y no se tiene, devuelve nil (no otra distinta).
local pickProfession0
local function pickProfession(me, hint, skillLine, strict)
    local p = pickProfession0(me, hint, skillLine, strict)
    -- datos propios: renovar el nivel actual/máximo en el momento de usarlos (envío y ventana)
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

-- hermandad / grupo / banda en los que estoy (los sobres por GUID viajan también por ahí)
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

-- ctx (canal): { dest = GUID corto del que debe recibirlo, nonce, dist = GUILD/PARTY/RAID/INSTANCE_CHAT }; sin ctx: susurro a target
local function reply(text, target, ctx)
    if ctx then enqueue(envelope(ctx.dest, ctx.nonce, text), nil, ctx.dist or true) else enqueue(text, target) end
end

-- meta: level, class, ownerSid, dataTime, cached (true = datos de caché, no del dueño), ownerName
local function sendData(p, meta, target, ctx)
    local body = table.concat(p.cats or {}, "~") .. "\t" .. encodeRecipes(p)
    local size = ctx and CHAN_PAYLOAD or PAYLOAD
    local n = math.max(1, math.ceil(#body / size))
    if n > MAX_CHUNKS or #queue + n + 1 > MAX_QUEUE then
        LG(("ADDON: respuesta de %d trozos descartada (límite %d / cola %d)"):format(n, MAX_CHUNKS, #queue))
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
        LG(("ADDON: no tengo guardada la profesión pedida (%s / %s): respondo E"):format(sf(hint), sf(skillLine)))
        reply("E^nodata", target, ctx)
        return
    end
    sendData(p, { level = me.level, class = me.class, ownerSid = mySid(), dataTime = p.time, cached = false,
        ownerName = UnitName("player") }, target, ctx)
end

--------------------------------------------------------------------------
-- Recepción
--------------------------------------------------------------------------
local pending = {}   -- [nombre corto] = petición en curso
local byNonce = {}   -- [nonce] = petición en curso (para respuestas por el canal)
local sessions = {}  -- [remitente|vía] = { sid, n, parts, count, hdr }
local answered = {}  -- [nonce] = ya atendida por mí (evita responder dos veces: susurro + canal)
local seenReply = {} -- [nonce] = alguien ya respondió por el canal (los de caché se callan)

local function shortName(full) return (full or ""):match("^[^-]+") or full end

local function prune(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    if n > 100 then for k in pairs(t) do t[k] = nil end end
end

-- caché de otro jugador (por GUID) que yo recibí antes, para la profesión pedida
local function findCached(sid, hint, sl)
    if not (db and db.cache and sid) then return end
    local best
    for _, d in pairs(db.cache) do
        -- solo se comparten datos obtenidos del juego o del propio dueño: nunca los que yo recibí de caché de otro
        -- (así un dato falso no se propaga de jugador en jugador)
        if type(d) == "table" and not d.fromCache and d.guid and sidOf(d.guid) == sid
            and type(d.recipes) == "table" and #d.recipes > 0 then
            local match = (sl and (d.skillLine == sl or d.id == sl))
                or (hint and hint ~= "" and (d.name or ""):lower() == hint:lower())
            if match and (not best or (d.dataTime or d.time or 0) > (best.dataTime or best.time or 0)) then best = d end
        end
    end
    return best
end

-- Petición Q^profesión^skillLine^nonce. via = "WHISPER" (a mí) o "CHANNEL" (destSid = a quién va dirigida).
-- Límite de respuestas (anti-abuso): ventana deslizante por remitente, total y de caché.
local replyHits = { sender = {}, all = {}, cache = {} }
local cacheTimers = 0
local function hits(list, now)
    while list[1] and now - list[1] >= REPLY_WINDOW do table.remove(list, 1) end
    return list
end
-- true (y lo anota) si se puede responder ahora a este remitente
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
        LG(("ADDON: petición %s de %s ya atendida por la otra vía: se ignora"):format(sf(nonce), sf(sender)))
        return
    end
    local ctx = (via == "CHANNEL") and { dest = srcSid, nonce = nonce or "0", dist = (dist ~= "CHANNEL") and dist or nil } or nil
    if via ~= "CHANNEL" or destSid == mySid() then
        if not allowReply(sender, now) then
            LG(("ADDON: petición de %s ignorada (límite de %d respuestas por %ds o %d en total)"):format(
                sf(sender), REPLY_PER_SENDER, REPLY_WINDOW, REPLY_GLOBAL))
            return
        end
        if nonce and nonce ~= "" then answered[nonce] = now end
        LG(("ADDON: soy el dueño; respondo a %s por %s (destino exacto de la respuesta: %s)"):format(
            sf(sender), via, ctx and ((ctx.dist or CHANNEL) .. " → GUID " .. sf(srcSid)) or sf(sender)))
        sendProfession(sender, hint, sl, ctx)
        -- si la petición llegó por susurro, avisa por el canal para que las cachés no respondan también
        if via ~= "CHANNEL" and nonce and nonce ~= "" and refreshChannel() > 0 then
            enqueue(envelope("-", nonce, "A"), nil, true)
        end
        return
    end
    -- petición por el canal para otro jugador: si tengo su caché, respondo en su nombre (tras esperar al dueño)
    local d = findCached(destSid, hint, sl)
    if not d then return end
    if not allowCacheReply(now) then
        LG("CACHÉ: límite de respuestas de caché alcanzado, se ignora la petición de " .. sf(sender))
        return
    end
    local delay = CACHE_DELAY + math.random() * 2
    LG(("CACHÉ: tengo datos de GUID %s (%s); responderé en %.1fs si el dueño no lo hace"):format(sf(destSid), sf(d.name), delay))
    cacheTimers = cacheTimers + 1
    C_Timer.After(delay, function()
        cacheTimers = math.max(0, cacheTimers - 1)
        if nonce and nonce ~= "" and (seenReply[nonce] or answered[nonce]) then
            LG("CACHÉ: alguien ya respondió, me callo")
            return
        end
        if nonce and nonce ~= "" then answered[nonce] = GetTime() end
        LG(("CACHÉ: respondo por %s con datos guardados el %s"):format(sf(d.owner), fmtDate(d.dataTime or d.time)))
        sendData(d, { level = d.level, class = d.class, ownerSid = destSid, dataTime = d.dataTime or d.time, cached = true,
            ownerName = d.owner }, nil, ctx)
    end)
end

--------------------------------------------------------------------------
-- (v0.11.0) Buscador de artesanos EN VIVO.
-- Protocolo (tipos nuevos que 0.10.x ignora sin error): por el canal oculto / hermandad / grupo, sobre
-- N^-^GUIDorigen^nonce^S^texto  (búsqueda, destinatario «-» = todos) y la respuesta, solo de quien coincide,
-- N^GUIDbuscador^GUIDpropio^nonce^R^skillLine^cur^max^nº^profesión^ej1~ej2~ej3.
-- Cada addon busca SOLO en sus propias profesiones guardadas; responde tras un retraso aleatorio.
--------------------------------------------------------------------------
local SEARCH_MIN, SEARCH_MAXLEN = 2, 30   -- longitud mínima/máxima del texto buscado
local SEARCH_WINDOW = 12                  -- s que se aceptan respuestas
local SEARCH_COOLDOWN = 3                 -- s mínimos entre búsquedas propias
local SEARCH_MAX_RESULTS = 40             -- resultados guardados/mostrados como máximo
local SEARCH_PER_SENDER = 6              -- resultados por jugador (una por profesión)
local SEARCH_IN_SENDER, SEARCH_IN_ALL = 6, 20   -- búsquedas de otros atendidas por minuto (por remitente / total)
local SEARCH_MAX_TIMERS = 3               -- respuestas programadas a la vez
local SEARCH_DELAY_MIN, SEARCH_DELAY_MAX = 0.5, 3
local SEARCH_MAX_PROFS = 6               -- profesiones que responden por búsqueda
local SEARCH_LOG_MAX = 100
local searchIn = { sender = {}, all = {} }
local searchSeen = {}                     -- [nonce] = búsqueda ya vista (llega por canal, hermandad y grupo a la vez)
local searchTimers = 0
local curSearch, lastSearchT = nil, -100

local FOLD = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n" }
-- minúsculas y sin acentos (para comparar «encantamiento» con «Encantamiento», «capa» con «Cápa»)
local function fold(s)
    s = tostring(s or ""):gsub("\195[\128-\191]", function(c) return FOLD[c] end)
    return (s:lower())
end
-- texto de búsqueda saneado y acotado (mismas reglas que todo lo recibido de la red)
local function cleanSearch(s)
    s = plain(s, SEARCH_MAXLEN):gsub("%s+", " ")
    return (strtrim and strtrim(s) or s)
end
ns.CleanSearch = cleanSearch

local function slog(msg)
    msg = tostring(msg):gsub("%c", " ")
    LG("BÚSQUEDA: " .. msg)
    if db then
        db.searchlog = type(db.searchlog) == "table" and db.searchlog or {}
        db.searchlog[#db.searchlog + 1] = (date and date("%H:%M:%S") or "?") .. " " .. sf(msg):sub(1, 200)
        while #db.searchlog > SEARCH_LOG_MAX do table.remove(db.searchlog, 1) end
    end
end

local function searchNotify() if ns.FinderUpdate then pcall(ns.FinderUpdate) end end

-- profesiones PROPIAS que coinciden con el texto q (ya plegado): { id, name, cur, max, count, ex }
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
                local fresh = pickProfession(me, nil, id, true) or p   -- nivel actual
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

-- búsqueda de otro jugador (por canal, hermandad o grupo). Nunca se responde a uno mismo.
local function handleSearch(inner, sender, dist, srcSid, nonce)
    if not db or not srcSid then return end
    if srcSid == mySid() or shortName(sender) == UnitName("player") then return end
    prune(searchSeen)
    if searchSeen[nonce] then return end   -- la misma búsqueda por otra vía: ya atendida
    searchSeen[nonce] = GetTime()
    local q = fold(cleanSearch(split(inner, "^")[2]))
    if #q < SEARCH_MIN then slog("búsqueda de " .. sf(sender) .. " ignorada (texto vacío o demasiado corto)"); return end
    local now = GetTime()
    if not searchAllowed(sender, now) then
        slog(("búsqueda de %s ignorada (límite de %d por minuto por remitente o %d en total)"):format(sf(sender), SEARCH_IN_SENDER, SEARCH_IN_ALL))
        return
    end
    if searchTimers >= SEARCH_MAX_TIMERS then slog("búsqueda de " .. sf(sender) .. " ignorada (demasiadas respuestas pendientes)"); return end
    local res = searchOwn(q)
    slog(("búsqueda «%s» de %s por %s: %d profesiones mías coinciden"):format(sf(q), sf(sender), dist, #res))
    if #res == 0 then return end
    local route = (dist ~= "CHANNEL") and dist or true
    local delay = SEARCH_DELAY_MIN + math.random() * (SEARCH_DELAY_MAX - SEARCH_DELAY_MIN)
    searchTimers = searchTimers + 1
    C_Timer.After(delay, function()
        searchTimers = math.max(0, searchTimers - 1)
        for _, r in ipairs(res) do enqueue(envelope(srcSid, nonce, encodeResult(r)), nil, route) end
        slog(("respuesta enviada a %s tras %.1fs: %d profesiones"):format(sf(sender), delay, #res))
    end)
end

-- respuesta R a MI búsqueda vigente (el nonce identifica la búsqueda; sin búsqueda vigente se ignora)
local function handleSearchResult(text, sender, nonce, srcSid)
    local s = curSearch
    if not (s and s.status == "searching" and nonce == s.nonce) then
        LG("BÚSQUEDA: respuesta de " .. sf(sender) .. " ignorada (no hay búsqueda vigente con ese nonce)")
        return
    end
    if #s.results >= SEARCH_MAX_RESULTS then return end
    if shortName(sender) == UnitName("player") then return end
    local f = split(text, "^")
    -- números estrictos: fuera de rango = mensaje descartado (num() solo acota)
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
    slog(("resultado: %s · %s %s/%s · %d recetas"):format(who, prof, tostring(cur), tostring(max), count))
    searchNotify()
end

-- Lanza una búsqueda. Devuelve true, o false + motivo ("short" / "cooldown")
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
        slog(("búsqueda «%s»: sin canal %s ni hermandad/grupo, no se puede enviar"):format(sf(q), CHANNEL))
        searchNotify()
        return true
    end
    local msg = "S^" .. clean(q)
    if useChan then enqueue(envelope("-", nonce, msg), nil, true) end
    for _, dist in ipairs(routes) do enqueue(envelope("-", nonce, msg), nil, dist) end
    note(("Recetario: buscando «%s»…"):format(q))
    slog(("búsqueda «%s» enviada (nonce %s) por %s%s"):format(sf(q), nonce, useChan and CHANNEL or "-",
        #routes > 0 and (" + " .. table.concat(routes, ", ")) or ""))
    C_Timer.After(SEARCH_WINDOW, function()
        if curSearch == s and s.status == "searching" then
            s.status = "done"
            slog(("búsqueda «%s» terminada: %d resultados"):format(sf(s.text), #s.results))
            searchNotify()
        end
    end)
    searchNotify()
    return true
end

-- Cierra la búsqueda (cerrar la ventana o una nueva): nada llegado después se acepta
function ns.SearchCancel(why)
    local s = curSearch
    curSearch = nil
    if s and s.status == "searching" then slog("búsqueda cancelada: " .. tostring(why)) end
end

function ns.SearchState()
    local s = curSearch
    if not s then return { status = "idle", n = 0, results = {} } end
    return { status = s.status, text = s.text, n = #s.results, results = s.results, elapsed = GetTime() - s.t0 }
end

-- pide la lista completa de un resultado con la petición Q de siempre (abre la ventana normal de recetas)
function ns.OpenCrafter(r)
    if type(r) ~= "table" or type(r.sender) ~= "string" or r.sender == "" then return end
    if ns.UserOpen then ns.UserOpen() end
    if ns.CancelRequest then ns.CancelRequest("se abre la lista de un resultado de búsqueda") end
    slog(("abrir lista de %s (%s)"):format(sf(r.sender), sf(r.prof)))
    if ns.LoadStart then
        pcall(ns.LoadStart, { target = r.sender, prof = r.prof, guid = r.guid, skillLine = r.id,
            step = L.LOAD_ADDON:format(plain(shortName(r.sender), 40)),
            onCancel = function() if ns.CancelRequest then ns.CancelRequest() end end,
            onRetry = function() ns.OpenCrafter(r) end })
    end
    ns.Request(r.sender, r.prof, nil, r.guid, r.id)
end

-- fallback: función que abre el comportamiento normal del juego si no hay datos
-- guid/skillLine (del enlace) permiten pedirlo también por el canal oculto.
function ns.Request(target, hint, fallback, guid, skillLine)
    if not target or target == "" then return end
    if shortName(target) == UnitName("player") then
        ns.ShowOwn(hint); return
    end
    local key = shortName(target)
    local cached = hint and hint ~= "" and db.cache[key .. "|" .. hint:lower()] or nil
    if cached then
        -- datos viejos: siempre con aviso en la ventana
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
    local entry = { t = GetTime(), got = false, fallback = (not cached) and fallback or nil, seq = reqSeq,
        nonce = nonce, destSid = destSid, target = target, key = key, guid = guid, skillLine = skillLine,
        unknownRealm = (guid and ns.UnknownRealm and ns.UnknownRealm(guid)) or nil }
    pending[key] = entry
    byNonce[nonce] = entry
    LG(("RESPALDO POR ADDON: petición Q a %s (hint=%s, GUID=%s, caché previa=%s, canal=%s, espera %ds)"):format(
        sf(target), sf(hint), sf(guid), sf(cached ~= nil), useChan and (CHANNEL .. " nº " .. chanId) or "no disponible", wait))
    local q = "Q^" .. clean(hint or "") .. "^" .. tostring(skillLine or "") .. "^" .. nonce
    local ok, serr = true, nil
    -- (v0.10.2) SIEMPRE se susurra, también a otro reino de nombre desconocido: en WoW Forever el chat da el autor
    -- sin reino («Nombre») y el servidor resuelve el nombre sin reino. Si el susurro cae en un homónimo del propio
    -- reino, su respuesta se descarta (el GUID de la cabecera debe coincidir con el pedido).
    if guid and ns.UnknownRealm and ns.UnknownRealm(guid) then
        LG(("RESPALDO POR ADDON: reino de %s desconocido (otro reino de origen): se susurra al nombre sin reino y además por canal/grupo por GUID"):format(sf(target)))
    end
    ok, serr = pcall(send, q, target)
    LG(("RESPALDO POR ADDON: susurro a %s pcall ok=%s %s"):format(sf(target), sf(ok), ok and "" or sf(serr)))
    if useChan then enqueue(envelope(destSid, nonce, q), nil, true) end
    if #routes > 0 then
        LG("RESPALDO POR ADDON: además por " .. table.concat(routes, ", ") .. " (sobre por GUID)")
        for _, dist in ipairs(routes) do enqueue(envelope(destSid, nonce, q), nil, dist) end
    elseif destSid and not useChan then
        LG("RESPALDO POR ADDON: sin canal RecetarioNet ni hermandad/grupo: solo queda el susurro")
    end
    C_Timer.After(wait, function()
        LG(("TIMEOUT %ds respaldo por addon: respondió=%s, petición vigente=%s"):format(wait, sf(entry.got), sf(pending[key] == entry)))
        if byNonce[nonce] == entry then byNonce[nonce] = nil end
        if pending[key] == entry and not entry.got and entry.seq == reqSeq then
            LGEND(cached and "ÉXITO" or "FALLO", cached and "se mostró la caché antigua (con aviso); el servidor, el addon del otro y el canal no respondieron"
                or "la API no devolvió datos y nadie respondió por addon (ni el dueño por susurro/canal ni una caché): sin Recetario, desconectado, o el susurro no cruza de reino")
        end
        if pending[key] == entry and not entry.got then
            pending[key] = nil
            if not cached then
                quiet(L.NO_ADDON:format(key))
                if entry.seq == reqSeq and ns.LoadFail then
                    local who = plain(key, 40)
                    pcall(ns.LoadFail, L.FAIL_TITLE, L.FAIL_NOADDON:format(who, who))
                end
                if entry.fallback then entry.fallback() end
            end
        end
    end)
    return ok
end

-- ¿el remitente del mensaje es el dueño del enlace pedido? (nombre y, si ambos lo traen, reino)
local function fromOwner(sender, p)
    if not (p and p.target and type(sender) == "string") then return false end
    local a, b = sender, tostring(p.target)
    if shortName(a):lower() ~= shortName(b):lower() then return false end
    local ra, rb = a:match("%-(.+)$"), b:match("%-(.+)$")
    if ra and rb and ra:gsub("[%s%-']", ""):lower() ~= rb:gsub("[%s%-']", ""):lower() then return false end
    return true
end

-- caché local: máximo MAX_CACHE entradas, se descartan las más antiguas y las que no tienen forma de receta
local cacheOrder = 0
local function stampCache(d) cacheOrder = cacheOrder + 1; d.o = cacheOrder end   -- orden de llegada (desempata la hora)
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
    if not p then return end   -- sin petición propia no se acepta nada (respuestas no pedidas)
    local key = p.key
    -- seguridad: las recetas deben ser del jugador pedido (nunca mostrar las de otra persona). Si conocemos su GUID,
    -- la cabecera tiene que traerlo y coincidir (una cabecera sin GUID no vale).
    local want = p.destSid or sidOf(p.guid)
    if want and hdr.ownerSid ~= want then
        LG(("ADDON: respuesta DESCARTADA: son datos del GUID %s y se pidieron los de %s"):format(sf(hdr.ownerSid), sf(want)))
        return
    end
    -- quien no es el dueño del enlace nunca se hace pasar por él: sus datos se marcan siempre como de caché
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
        -- el GUID solo es el que pedimos (verificado arriba); sin GUID propio no se comparte luego en nombre de nadie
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
    -- unos datos de caché (o de alguien que no es el dueño) nunca pisan datos del propio dueño o del juego
    local replace = not old or (not cachedData) or (old.fromCache and (old.dataTime or old.time or 0) <= data.dataTime)
    if replace and #data.recipes > 0 then stampCache(data); db.cache[ckey] = data; trimCache() end
    local entry = p
    if entry then
        if pending[entry.key] == entry then pending[entry.key] = nil end
        if entry.nonce and byNonce[entry.nonce] == entry then byNonce[entry.nonce] = nil end
    end
    LG(("ADDON: recibido todo de %s por %s: %d trozos, %d recetas, profesión=%s nivel=%s/%s caché=%s datos del %s"):format(
        sf(sender), via, s.n, #data.recipes, sf(data.name), sf(data.cur), sf(data.max), sf(hdr.cached), fmtDate(data.dataTime)))
    -- respuesta de una petición ya sustituida por otro enlace: se guarda en caché pero no se muestra
    if not entry or entry.seq ~= reqSeq then
        LG("ADDON: respuesta descartada (no corresponde a la petición actual)")
        return
    end
    if #data.recipes == 0 then
        LG("ADDON: respuesta sin recetas válidas: no se muestra")
        if ns.LoadFail then pcall(ns.LoadFail, L.FAIL_TITLE, L.FAIL_NODATA:format(plain(shortName(sender), 40))) end
        if entry.fallback then entry.fallback() end
        return
    end
    if cachedData then
        note(L.LOADED_CACHE:format(#data.recipes, key, shortName(sender), fmtDate(data.dataTime)))
    else
        note(L.LOADED:format(#data.recipes, shortName(sender)))
    end
    ns.ShowData(entry.target or sender, data)
    LGEND("ÉXITO", ("recetas recibidas por %s: %d (%s)"):format(via == "CHANNEL" and ("el canal " .. CHANNEL) or "susurro de addon",
        #data.recipes, cachedData and ("DE CACHÉ enviada por " .. shortName(sender)) or "el otro jugador SÍ tiene Recetario"))
end

-- via: "WHISPER" o "CHANNEL" (en el canal, nonce identifica mi petición)
local function onMessage(text, sender, via, nonce, srcSid)
    via = via or "WHISPER"
    if type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    local kind = text:sub(1, 1)
    local function pendingFor()
        if via == "CHANNEL" then return nonce and byNonce[nonce] end
        return pending[shortName(sender)]
    end
    if kind == "Q" then
        handleQuery(text, sender, via)
    elseif kind == "R" then
        -- (v0.11.0) respuesta del buscador de artesanos: solo por el canal/hermandad/grupo, nunca por susurro
        if via == "CHANNEL" and nonce then handleSearchResult(text, sender, nonce, srcSid) end
    elseif kind == "E" then
        local p = pendingFor()
        -- sin petición propia no hay nada que contestar; por el canal solo vale el «sin datos» del dueño
        if not p or (via == "CHANNEL" and not fromOwner(sender, p)) then return end
        -- susurro a un nombre sin reino: podría ser un homónimo de mi reino; su «sin datos» no vale
        if via == "WHISPER" and p.unknownRealm then
            LG("ADDON: «sin datos» por susurro de " .. sf(sender) .. " ignorado (el reino del dueño es desconocido: puede ser un homónimo)")
            return
        end
        p.got = true
        if p and p.seq == reqSeq then
            LGEND("FALLO", "el otro jugador tiene Recetario pero respondió «sin datos» (no ha guardado esa profesión) y la API tampoco devolvió nada")
        end
        if p then
            if pending[p.key] == p then pending[p.key] = nil end
            if p.nonce then byNonce[p.nonce] = nil end
        end
        quiet(L.NO_DATA:format(shortName(sender)))
        if p.seq == reqSeq and ns.LoadFail then pcall(ns.LoadFail, L.FAIL_TITLE, L.FAIL_NODATA:format(plain(shortName(sender), 40))) end
        if p and p.fallback then p.fallback() end
    elseif kind == "H" then
        local f = split(text, "^")
        local n = num(f[3], 1, MAX_CHUNKS, nil)   -- «miles de trozos» → rechazado (memoria)
        local raw = tonumber(f[3]) or 0
        if not n or raw < 1 or raw > MAX_CHUNKS then
            LG("ADDON: cabecera con nº de trozos no válido (" .. sf(f[3]) .. "): ignorada")
            return
        end
        local sid = f[2]
        if type(sid) ~= "string" or #sid < 1 or #sid > 12 or not sid:match("^%w+$") then return end
        local p = pendingFor()
        if not p then   -- respuestas no pedidas (susurro o canal sin petición vigente): nunca se aceptan
            LG("ADDON: cabecera sin petición vigente de " .. sf(sender) .. " (" .. via .. "): ignorada")
            return
        end
        p.got = true
        LG(("ADDON: cabecera H de %s por %s: %d trozos, profesión=%s, recetas=%s, caché=%s"):format(sf(sender), via, n, sf(f[5]), sf(f[10]), sf(f[13])))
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

-- mensaje recibido por el canal oculto: N^destinatario^remitente^nonce^mensaje
local function onChannel(text, sender, dist)
    if type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    dist = dist or "CHANNEL"
    local dest, src, nonce, inner = text:match("^N%^([^%^]*)%^([^%^]*)%^([^%^]*)%^(.*)$")
    if not dest then return end
    -- campos del sobre validados (se usan como claves de tablas y se reenvían en las respuestas)
    if #dest > 40 or #src > 40 or not dest:match("^[%w%-]+$") or not src:match("^[%w%-]+$") or not validNonce(nonce) then return end
    if src == mySid() then return end   -- eco de lo que envié yo
    local kind = inner:sub(1, 1)
    if kind == "Q" then
        LG(("CANAL RECIBIDO (%s): petición de %s (GUID %s) para GUID %s nonce=%s"):format(dist, sf(sender), sf(src), sf(dest), sf(nonce)))
        handleQuery(inner, sender, "CHANNEL", dest, src, dist)
    elseif kind == "S" then
        -- (v0.11.0) búsqueda de artesanos (a todos, destinatario «-»)
        if dest == "-" then handleSearch(inner, sender, dist, src, nonce) end
    else
        seenReply[nonce] = GetTime()
        if dest == mySid() and kind ~= "A" then
            LG(("CANAL RECIBIDO (%s): %s de %s para mí (nonce=%s)"):format(dist, kind, sf(sender), sf(nonce)))
            onMessage(inner, sender, "CHANNEL", nonce, src)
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
-- (v0.7.2) GetPlayerInfoByGUID devuelve el reino VACÍO incluso para otros reinos. Se obtiene por otras vías:
-- 1) reino de GetPlayerInfoByGUID si viene, 2) autor «Nombre-Reino» del mensaje de chat donde vino el enlace
-- (CHAT_MSG_*), 3) tabla realmID→nombre (LibRealmInfo / GetRealmInfoByID / C_RealmList si existen).
-- Si el realmID del GUID ≠ el propio, el jugador es de otro reino aunque no se sepa el nombre del reino.
local chatAuthor = {}      -- [GUID] = { author = "Nombre-Reino", how = "remitente"|"enlace" }
local chatCount = 0
local unknownRealm = {}    -- [GUID] = true: otro reino pero sin nombre de reino (solo canal oculto, sin susurro)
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
-- se llama desde el evento CHAT_MSG_*: guarda GUID → autor completo
function ns.NoteChat(text, author, senderGuid)
    local ok = pcall(function()
        if type(author) ~= "string" or author == "" then return end
        if type(senderGuid) ~= "string" or not senderGuid:find("^Player%-") then senderGuid = nil end
        if #author > 80 then return end
        local function set(g, rec)   -- memoria acotada: como mucho 500 jugadores recordados
            if not chatAuthor[g] then
                chatCount = chatCount + 1
                if chatCount > 500 then chatAuthor = {}; chatCount = 1 end
            end
            chatAuthor[g] = rec
        end
        if senderGuid then
            set(senderGuid, { author = author, how = "remitente del mensaje" })
        end
        if type(text) == "string" then
            for g in text:gmatch("|Htrade:(Player%-[%w%-]+):") do
                -- el enlace es del remitente (lo normal); si no hay GUID de remitente, se supone igual
                if not senderGuid or senderGuid == g then
                    if not chatAuthor[g] then set(g, { author = author, how = "autor del mensaje con el enlace" }) end
                end
            end
        end
    end)
    return ok
end
local function realmFromTable(guid)
    local rid = realmIdOf(guid)
    if not rid then return nil, "sin realmID" end
    local tries = {}
    local lib = LibStub and LibStub("LibRealmInfo", true)
    if lib and lib.GetRealmInfoByGUID then
        local ok, _, name, nname = pcall(lib.GetRealmInfoByGUID, lib, guid)
        local r = ok and (nname or name)
        if r and r ~= "" then return normRealm(r), "LibRealmInfo" end
        tries[#tries + 1] = "LibRealmInfo=nada"
    end
    for _, fname in ipairs({ "GetRealmInfoByID", "GetRealmNameByID" }) do
        local fn = _G[fname]
        if fn then
            local r = { pcall(fn, rid) }
            local v = r[1] and (type(r[3]) == "string" and r[3] ~= "" and r[3] or (type(r[2]) == "string" and r[2]))
            if v and v ~= "" then return normRealm(v), fname end
            tries[#tries + 1] = fname .. "=nada"
        end
    end
    if C_RealmList then
        for _, fname in ipairs({ "GetRealmNameByID", "GetRealmInfoByID" }) do
            if C_RealmList[fname] then
                local r = { pcall(C_RealmList[fname], rid) }
                local v = r[1] and (type(r[2]) == "string" and r[2] ~= "" and r[2])
                if v then return normRealm(v), "C_RealmList." .. fname end
                tries[#tries + 1] = "C_RealmList." .. fname .. "=nada"
            end
        end
    end
    return nil, (#tries > 0) and table.concat(tries, ", ") or "ninguna API de tabla de reinos disponible"
end

-- Devuelve nombre, reino normalizado ("" = mismo reino), otroReino(bool), cómo se obtuvo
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
        how = "chat sin reino (mismo reino)"
    end
    if realm == own then realm = "" end
    if not foreign and gId ~= nil then
        if realm and realm ~= "" and not how:find("GetPlayerInfoByGUID", 1, true) then realm = "" end -- realmID propio manda
    end
    local unknown = foreign and (not realm or realm == "")
    LG(("REINO: GUID=%s realmID jugador=%s propio=%s → %s | GetPlayerInfoByGUID reino=%s | chat=%s | tabla: %s | resultado reino=%s (vía %s)")
        :format(sf(guid), sf(gId), sf(myId), foreign and "OTRO REINO" or "mismo reino", sf(apiRealm),
        chat and (chat.author .. " [" .. chat.how .. "]") or "sin mensaje de chat registrado", sf(tinfo or "no consultada"),
        sf(realm or ""), sf(how or (foreign and "NINGUNA: se usará solo el canal oculto" or "mismo reino"))))
    return name, realm or "", foreign, how, unknown
end

function ns.UnknownRealm(guid) return unknownRealm[guid] end

--------------------------------------------------------------------------
-- (v0.8.0) Reino de origen: dato fiable = realmID del GUID (Player-XXXX-...); el nombre es solo un extra.
-- Los enlaces de profesión del juego solo se abren entre personajes con el mismo realmID.
--------------------------------------------------------------------------
local function ownGuid()
    local ok, g = pcall(UnitGUID, "player")
    return ok and type(g) == "string" and g or nil
end
local function homeRealmName(guid, same)
    -- nombre sin ruido: solo extra, nunca se usa para decidir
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
-- Devuelve nil si el GUID no es de jugador; si no, { id, myId, same (true/false/nil), name }
function ns.HomeRealm(guid)
    local id = realmIdOf(guid)
    if not id then return nil end
    local myId = realmIdOf(ownGuid())
    local same = (myId ~= nil) and (myId == id) or nil
    if myId ~= nil and myId ~= id then same = false end
    local name = homeRealmName(guid, same)
    return { id = id, myId = myId, same = same, name = name }
end
-- «reino de origen 6922 (Nombre)»
local function realmLabel(h)
    return L.REALM_WORD .. " " .. h.id .. ((h.name and h.name ~= "") and (" (" .. h.name .. ")") or "")
end
-- texto corto de comparación para la cabecera (con color) y para el chat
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
-- línea de aviso en el chat al pulsar un enlace
function ns.HomeRealmNotice(who, guid)
    local h = ns.HomeRealm(guid)
    if not h then return nil end
    local cmp = (h.same == true) and L.REALM_SAME_NOTE or (h.same == false) and L.REALM_DIFF_NOTE:format(h.myId) or ""
    if cmp ~= "" then cmp = ", " .. cmp end
    return L.REALM_NOTICE:format(who, realmLabel(h), cmp)
end

-- GUID de un jugador por nombre: unidades conocidas, chat visto, datos guardados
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
    -- SendAddonMessage espera «Nombre-Reino» con el reino normalizado (sin espacios ni guiones)
    local target = (nrealm ~= "") and (name .. "-" .. nrealm) or name
    LG(("DESTINO ADDON: GUID=%s nombre=%s reino normalizado=%s reino propio=%s otro reino=%s vía=%s → destino exacto=%s%s"):format(
        sf(guid), sf(name), sf(nrealm), sf(own), sf(foreign), sf(how), sf(target),
        unknown and " (reino desconocido: NO se susurra, solo canal por GUID)" or ""))
    -- el texto del enlace lo escribe quien lo envía: se sanea (sin colores ni enlaces) y se acota
    local hint = type(text) == "string" and text:match("%[(.-)%]") or nil
    if hint then hint = plain(hint, 40); if hint == "" then hint = nil end end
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
        local line = stamp .. " " .. (tostring(msg):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
        if #line > MAX_DIAG_LINE then line = line:sub(1, MAX_DIAG_LINE) .. "…" end
        t[#t + 1] = line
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

-- Llama al manejador original de Blizzard con securecall: como el script del ChatFrame ahora es código del addon
-- (inseguro), llamar a orig directamente lo ejecutaría "manchado" (taint) y podría bloquear acciones protegidas
-- de otros enlaces (menús de jugador, etc.). securecall limpia esa mancha para la llamada.
function ns.SecureCall(fn, ...)
    local sc = securecallfunction or securecall
    if sc then return sc(fn, ...) end
    return fn(...)
end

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

-- Cancela la petición en curso (botón Cancelar, X, Escape o un clic propio): nada de lo que llegue después se muestra.
-- (v0.10.5) Idempotente y válida también con datos ya mostrados: invalida (reqSeq) toda petición, temporizador o
-- respuesta pendiente. Solo cierra la ventana nativa si había un intento de enlace en curso (no la profesión propia).
local function cancelAll(why)
    why = type(why) == "string" and why or "Cancelar, X o Escape"
    local hadApi = apiTry ~= nil and not apiTry.done
    local had = hadApi or next(pending) ~= nil or next(byNonce) ~= nil or next(sessions) ~= nil
    if had then LG("PETICIÓN CANCELADA por el usuario: " .. why) end
    if apiTry and not apiTry.done then apiTry.done = true end
    apiTry = nil
    reqSeq = reqSeq + 1
    for k in pairs(pending) do pending[k] = nil end
    for k in pairs(byNonce) do byNonce[k] = nil end
    for k in pairs(sessions) do sessions[k] = nil end
    if hadApi then closeNative() end
    if had then LGEND("FALLO", "cancelado por el usuario (" .. why .. ")") end
end
ns.CancelRequest = cancelAll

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
        local curv, maxv, lsrc
        -- enlace propio (mi mismo GUID): el nivel es el mío, no se descarta por coincidir con el propio
        local myGuid = UnitGUID and UnitGUID("player")
        local isMine = try.guid and myGuid and not (issecretvalue and (issecretvalue(myGuid) or issecretvalue(try.guid)))
            and try.guid == myGuid
        if isMine then
            local okk, c, m, s = pcall(ns.OwnSkill, try.skillLine, prof.name)
            if okk and c then curv, maxv, lsrc = c, m, "propio (" .. tostring(s) .. ")" end
            LG(("NIVEL enlace PROPIO → %s/%s"):format(sf(curv), sf(maxv)))
        end
        if not curv then curv, maxv, lsrc = ns.LinkedLevel(try.skillLine, prof.name) end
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
        stampCache(data)
        db.cache[key .. "|" .. prof.name:lower()] = data
        trimCache()
        note(L.API_OK:format(#data.recipes, key))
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
    note(L.API_ASK:format(shortName(target)))
    -- la ventana se abre YA, en estado de carga (un clic nuevo sustituye a la carga anterior)
    if ns.LoadStart then
        pcall(ns.LoadStart, { target = target, prof = hint, guid = guid, skillLine = skillLine, step = L.LOAD_GAME,
            onCancel = cancelAll,
            onRetry = function() startApi(link, text, target, hint, guid, skillLine, orig, self) end })
    end
    local okn, rn = pcall(ns.HomeRealmNotice, shortName(target), guid)
    if okn and rn then note(rn) end
    hideNative()
    -- se deja que el juego procese el enlace (así pide los datos al servidor) con la ventana oculta
    if orig then
        local okc, errc = pcall(ns.SecureCall, orig, self, link, text, "LeftButton")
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
        if ns.LoadStep then pcall(ns.LoadStep, L.LOAD_ADDON:format(plain(shortName(target), 40))) end
        -- sin aviso aquí: ns.Request prueba el respaldo por addon y, solo si tampoco responde, dice un único mensaje
        -- (v0.11.1) si el otro no responde / no tiene Recetario, se deja abrir la ventana nativa de Blizzard
        local expectSeq = reqSeq + 1   -- ns.Request numera la petición del respaldo con reqSeq+1
        local function nativeFallback()
            if db and db.noNativeFallback then return end   -- solo para pruebas: dejar visible el panel de error
            if expectSeq ~= reqSeq or not orig then return end   -- un clic nuevo o cancelar la anularon
            LG("FALLBACK: sin datos ni addon en el otro jugador → se abre la ventana nativa de Blizzard")
            pcall(function() if ns.HideWindow then ns.HideWindow() end end)   -- cerrar la ventana de Recetario cancela la petición
            showNative()
            local okc, errc = pcall(ns.SecureCall, orig, self, link, text, "LeftButton")
            LG(("FALLBACK: manejador original llamado → ok=%s %s"):format(sf(okc), okc and "" or ("error=" .. sf(errc))))
        end
        ns.Request(target, hint, nativeFallback, guid, skillLine)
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
            if ns.LoadActive and ns.LoadActive() then cancelAll() end   -- el clic nuevo sustituye a la carga en curso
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
        -- cualquier enlace que no sea un «trade:» en texto normal (también valores secretos de Midnight) pasa
        -- directo al manejador de Blizzard, sin leerlo
        if type(link) ~= "string" or (issecretvalue and (issecretvalue(link) or issecretvalue(text) or issecretvalue(button)))
            or not link:find("^trade:") then
            return ns.SecureCall(orig, self, link, text, button, ...)
        end
        local ok, handled = pcall(handleTradeLink, link, text, button, orig, self)
        if not ok then
            LG("ERROR LUA en el manejador del clic: " .. sf(handled))
            LGEND("FALLO", "error Lua en Recetario: " .. sf(handled))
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
pcall(f.RegisterEvent, f, "CHAT_MSG_SYSTEM")
pcall(f.RegisterEvent, f, "CHAT_MSG_CHANNEL_NOTICE")
for _, e in ipairs(CHAT_EVENTS) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, ...)
    if event:sub(1, 9) == "CHAT_MSG_" and CHAT_EVENTS_SET[event] then
        -- arg1 texto, arg2 autor (Nombre-Reino), arg12 GUID del remitente (8.º tras a4)
        ns.NoteChat(a1, a2, (select(8, ...)))
        return
    end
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
            -- límites de tamaño de lo guardado (SavedVariables): caché, diag y registro
            ns.TrimCache()
            if type(db.diag) == "table" then
                while #db.diag > DIAG_MAX_LINES do table.remove(db.diag, 1) end
            end
            if type(db.searchlog) == "table" then
                while #db.searchlog > SEARCH_LOG_MAX do table.remove(db.searchlog, 1) end
            end
            if type(db.log) == "table" then
                while #db.log > 50 do table.remove(db.log, 1) end
            end
        end
    elseif event == "PLAYER_LOGIN" then
        local reg = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        reg(ns.PREFIX)
        local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
        ns.version = (getMeta and getMeta(ADDON, "Version")) or "?"
        note("Recetario v" .. ns.version .. " cargado")
        C_Timer.After(6, ns.QueueScrape)
        wrapAllChatFrames()
        if hooksecurefunc and FCF_OpenTemporaryWindow then
            hooksecurefunc("FCF_OpenTemporaryWindow", function() C_Timer.After(0, wrapAllChatFrames) end)
        end
        C_Timer.After(3, wrapAllChatFrames)
        -- canal oculto de respaldo (se une tras cargar el chat y se quita de las ventanas)
        if ChatFrame_AddMessageEventFilter then
            for _, e in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL" }) do
                pcall(ChatFrame_AddMessageEventFilter, e, ns.ChanFilter)
            end
        end
        C_Timer.After(8, ns.JoinChannel)
        if ns.MinimapInit then xpcall(ns.MinimapInit, geterrorhandler()) end
    elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
        C_Timer.After(0.5, ns.HideChannel)
    elseif event == "CHAT_MSG_SYSTEM" then
        -- errores de susurro («no está conectado», «no se encuentra»…) justo después de un mensaje de addon
        local okm, hit = pcall(function()
            local t = tostring(a1):lower()
            return (t:find("no está conectado", 1, true) or t:find("no se encuentra", 1, true) or t:find("no player named", 1, true)
                or t:find("currently playing", 1, true) or t:find("not online", 1, true)) and true or false
        end)
        if okm and hit and ns.LastWhisper and GetTime() - ns.LastWhisper().t < 10 then
            LG(("ERROR DE SISTEMA tras el susurro de addon a %s: %s"):format(sf(ns.LastWhisper().target), sf(a1)))
        end
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "SKILL_LINES_CHANGED"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        if apiTry and not apiTry.done then
            if event ~= "SKILL_LINES_CHANGED" then hideNative() end
            ns.OnApiEvent(event)
        else
            ns.QueueScrape()
        end
    elseif event == "CHAT_MSG_ADDON" then
        -- todo lo recibido es no confiable: tipos y tamaño comprobados antes de tocarlo (y sin valores secretos)
        if issecretvalue and (issecretvalue(a1) or issecretvalue(a2) or issecretvalue(a3) or issecretvalue(a4)) then return end
        if a1 ~= ns.PREFIX or type(a2) ~= "string" or type(a3) ~= "string" or type(a4) ~= "string"
            or #a2 > 255 or a4 == "" then return end
        -- (v0.10.2) se registra todo lo recibido con el prefijo (también por el canal, salvo trozos D y mi propio eco)
        if (a3 ~= "CHANNEL" and a3 ~= "GUILD" and a3 ~= "PARTY" and a3 ~= "RAID" and a3 ~= "INSTANCE_CHAT") then
            LG(("ADDON RECIBIDO prefijo=%s canal=%s remitente=%s largo=%d inicio=%s"):format(
                sf(a1), sf(a3), sf(a4), #a2, sf(a2:sub(1, 60))))
        elseif not a2:find("^N%^[^%^]*%^[^%^]*%^[^%^]*%^D") then
            LG(("ADDON RECIBIDO prefijo=%s canal=%s remitente=%s largo=%d inicio=%s"):format(
                sf(a1), sf(a3), sf(a4), #a2, sf(a2:sub(1, 60))))
        end
        if a1 == ns.PREFIX and a3 == "WHISPER" and a2 then
            xpcall(function() onMessage(a2, a4, "WHISPER") end, geterrorhandler())
        elseif a1 == ns.PREFIX and (a3 == "CHANNEL" or a3 == "GUILD" or a3 == "PARTY" or a3 == "RAID" or a3 == "INSTANCE_CHAT") and a2 then
            xpcall(function() onChannel(a2, a4, a3) end, geterrorhandler())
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
    elseif cmd == "chat" then
        if RecetarioDB then RecetarioDB.chat = not RecetarioDB.chat end
        say(RecetarioDB and RecetarioDB.chat and "Recetario: mensajes detallados en el chat ACTIVADOS (/rec chat para quitarlos)"
            or "Recetario: mensajes detallados en el chat desactivados (el progreso se ve en la ventana de carga)")    elseif cmd == "log" or cmd == "registro" then
        if ns.Log then ns.Log.Command(rest) end
    elseif cmd == "canal" or cmd == "channel" then
        ns.JoinChannel()
        C_Timer.After(3, function()
            say(("Recetario: canal oculto %s → número %s (0 = no unido)"):format("RecetarioNet", tostring(ns.ChannelId())))
        end)
    elseif cmd == "reino" or cmd == "realm" then
        local ok, err = pcall(ns.RealmCommand, rest)
        if not ok then say("Recetario: " .. tostring(err)) end
    elseif cmd == "minimapa" or cmd == "minimap" then
        if ns.MinimapToggle then
            local vis = ns.MinimapToggle()
            if vis ~= nil then say(ns.MinimapMessage(vis)) end
        end
    elseif cmd == "buscar" or cmd == "search" then
        if ns.OpenFinder then
            local ok, err = pcall(ns.OpenFinder, rest)
            if not ok then say("Recetario: " .. tostring(err)) end
        end
    elseif (cmd == "ver" or cmd == "view") and rest ~= "" then
        if ns.UserOpen then ns.UserOpen() end
        ns.Request(rest)
    else
        say(L.HELP)
    end
end

-- (v0.12.3) Pestañas de la ventana propia: TODAS las profesiones del personaje (primarias y secundarias con
-- recetas). Las que el juego dice que tienes pero aún no se han abierto salen con scanned=false.
-- Devuelve lista { id, name, scanned, count, cur, max, prof } (primero las del juego en su orden, luego las guardadas sobrantes).
function ns.OwnTabs()
    local me = db and db.chars and db.chars[myKey()]
    local out, seen = {}, {}
    local function add(t)
        local k = (t.name or ""):lower()
        if k == "" or seen[k] then return end
        seen[k] = true
        out[#out + 1] = t
    end
    local function saved(id, name)
        if not (me and type(me.profs) == "table") then return end
        local p = id and me.profs[id]
        if type(p) == "table" and (p.name or "") == (name or "") then return p end
        for _, q in pairs(me.profs) do
            if type(q) == "table" and (q.name or ""):lower() == (name or ""):lower() then return q end
        end
    end
    if GetProfessions and GetProfessionInfo then
        for i = 1, 6 do
            local idx = select(i, GetProfessions())
            -- posiciones 3 y 4 = arqueología y pesca (no tienen recetas)
            if idx and i ~= 3 and i ~= 4 then
                local ok, n, _, rank, maxr, _, _, line = pcall(GetProfessionInfo, idx)
                if ok and type(n) == "string" and n ~= "" then
                    local p = saved(tonumber(line), n)
                    if p then
                        add({ id = p.id, name = p.name, scanned = true, count = #(p.recipes or {}), cur = safeNum(rank), max = safeNum(maxr), prof = p })
                    else
                        add({ id = tonumber(line), name = clean(n), scanned = false, count = 0, cur = safeNum(rank), max = safeNum(maxr) })
                    end
                end
            end
        end
    end
    if me and type(me.profs) == "table" then
        local rest = {}
        for _, p in pairs(me.profs) do
            if type(p) == "table" and type(p.name) == "string" and p.name ~= "" and type(p.recipes) == "table" and #p.recipes > 0 then rest[#rest + 1] = p end
        end
        table.sort(rest, function(a, b) return a.name < b.name end)
        for _, p in ipairs(rest) do add({ id = p.id, name = p.name, scanned = true, count = #p.recipes, cur = p.cur, max = p.max, prof = p }) end
    end
    return out
end

function ns.ShowOwn(hint, skillLine)
    -- abrir lo propio (/rec o clic en el enlace propio) es una acción del usuario: sustituye a cualquier petición
    if ns.CancelRequest then ns.CancelRequest("se abre tu propia profesión") end
    if ns.UserOpen then ns.UserOpen() end
    local me = db.chars[myKey()]
    local tabs = ns.OwnTabs()
    local function lower(s) return tostring(s or ""):lower() end
    local p, tab
    if hint ~= nil or skillLine ~= nil then
        p = pickProfession(me, hint, skillLine, true)
        if not p then
            for _, t in ipairs(tabs) do
                if (skillLine and t.id == tonumber(skillLine)) or (hint and hint ~= "" and lower(t.name) == lower(hint)) then tab = t; break end
            end
        end
    else
        local lt = db.lastTab   -- última pestaña elegida
        if type(lt) == "table" then
            for _, t in ipairs(tabs) do
                if lower(t.name) == lower(lt.name) or (lt.id and t.id == lt.id) then tab = t; break end
            end
        end
        if tab and tab.prof then p, tab = pickProfession(me, nil, tab.id, true) or tab.prof, nil
        elseif not tab then
            p = pickProfession(me, nil, nil, false)
            if not p then tab = tabs[1] end
        end
    end
    local name, id
    if p then name, id = p.name, p.id elseif tab then name, id = tab.name, tab.id end
    if not name then say(L.NO_OWN); return end
    db.lastTab = { id = id, name = name }
    local _, class = UnitClass("player")
    local data = {
        id = id, name = name, level = (me and me.level) or UnitLevel("player"), class = (me and me.class) or class,
        owner = (me and me.name) or UnitName("player"), guid = (me and me.guid) or UnitGUID("player"), own = true,
    }
    if p then
        data.cur, data.max, data.cats, data.recipes = p.cur, p.max, p.cats, p.recipes
    else
        -- profesión que aún no se ha abierto: sin recetas guardadas (la ventana avisa de que hay que abrirla una vez)
        data.cur, data.max, data.cats, data.recipes, data.unscanned = tab.cur, tab.max, {}, {}, true
    end
    ns.ShowData(data.owner, data)
end
--------------------------------------------------------------------------
-- (v0.8.0) Tooltip del jugador: línea pequeña con su reino de origen (todo protegido con pcall)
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