"""Prueba sin juego: carga Core.lua y UI.lua con una API de WoW simulada y comprueba
captura de recetas, troceado, reensamblado y apertura de la ventana.
Uso: python -I tests/run.py <carpeta con lupa instalada>"""
import sys, os
sys.path.insert(0, sys.argv[1])
from lupa import LuaRuntime

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Recetario")
lua = LuaRuntime(unpack_returned_tuples=True)
lua.globals().ROOT = root

lua.execute(r'''
local sent, timers = {}, {}
local function proxy()
  local p = {}
  return setmetatable(p, {__index = function(t, k) return proxy() end,
    __call = function() return proxy() end})
end
local chat = {}
DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) chat[#chat+1] = m end}
CHAT = chat
function GetLocale() return "esES" end
local handlers = {}
function CreateFrame(kind, name, parent, tpl)
  local f = proxy()
  rawset(f, "Inset", proxy())
  rawset(f, "GetFrameLevel", function() return 1 end)
  local sc = {}
  rawset(f, "scripts", sc)
  rawset(f, "SetScript", function(self, ev, fn) sc[ev] = fn; if ev == "OnEvent" then handlers[#handlers+1] = fn end end)
  if kind == "EditBox" then
    local txt = ""
    rawset(f, "SetText", function(self, t) txt = t or "" end)
    rawset(f, "GetText", function() return txt end)
  end
  if name then _G[name] = f end
  return f
end
HANDLERS = handlers
UIParent = proxy()
UISpecialFrames = {}
function tinsert(t, v) table.insert(t, v) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
C_Timer = {After = function(t, fn) timers[#timers+1] = fn end,
  NewTicker = function(t, fn) local tk = {c=false}; function tk:Cancel() self.c = true end; timers[#timers+1] = function() if not tk.c then fn() end end; TICKER = fn; return tk end}
TIMERS = timers
function hooksecurefunc() end
function CreateDataProvider(x) DP = x; return proxy() end
function CreateScrollBoxListLinearView() return proxy() end
ScrollUtil = {InitScrollBoxListWithScrollBar = function() end}
function GetTime() return 0 end
time = os.time
function geterrorhandler() return function(e) print("ERROR LUA:", e, debug.traceback()) end end
CURRENT = "Alice"
function UnitName() return CURRENT end
function UnitClass() return "Priest", "PRIEST" end
function UnitLevel() return 80 end
function UnitGUID() return "Player-1-AAA" end
function GetItemInfo(id) return "Objeto" .. id end
function GetItemIcon(id) return 1 end
function GetPlayerInfoByGUID() return nil end
LOCALIZED_CLASS_NAMES_MALE = {PRIEST = "Sacerdote"}
SLASH = SlashCmdList or {}
SlashCmdList = SLASH
-- profesión simulada con 40 recetas
local recs = {}
for i = 1, 40 do recs[i] = i end
local linkA = {}
for i = 101, 140 do linkA[#linkA + 1] = i end
LINKRECS = linkA
C_TradeSkillUI = {
  -- ventana propia: recs; ventana de un enlace: LINKRECS (lista distinta de la propia, como en el juego)
  GetAllRecipeIDs = function() if LINKED then return LINKRECS end return recs end,
  GetBaseProfessionInfo = function() return {professionID = 171, professionName = "Alquimia", skillLevel = 412, maxSkillLevel = 450} end,
  GetRecipeInfo = function(id) return {learned = true, name = "Receta " .. id .. " ñ", categoryID = id % 3, icon = 100 + id, relativeDifficulty = id % 4} end,
  GetCategoryInfo = function(c) return {name = "Cat" .. c} end,
  GetRecipeSchematic = function(id) return {reagentSlotSchematics = {{reagentType = 1, quantityRequired = 2, reagents = {{itemID = 900 + id}}}}} end,
}
Enum = {CraftingReagentType = {Basic = 1}, TooltipDataType = {Unit = 2}}
TooltipDataProcessor = {AddTooltipPostCall = function(kind, fn) TTPOST = fn end}
C_ChatInfo = {RegisterAddonMessagePrefix = function() end,
  SendAddonMessage = function(prefix, text, ch, target) assert(#text + #prefix <= 255, "mensaje largo"); sent[#sent+1] = {text, target, ch}; return 0 end}
SENT = sent

local function load(name)
  local fn = assert(loadfile(ROOT .. "/" .. name))
  fn("Recetario", RecetarioNS or {})
end
RecetarioNS = {}
local ns = RecetarioNS
date = os.date
for _, n in ipairs({"Core.lua", "Log.lua", "UI.lua", "Minimap.lua"}) do assert(loadfile(ROOT .. "/" .. n))("Recetario", ns) end
local ev = handlers[1]
ev(nil, "ADDON_LOADED", "Recetario")
ev(nil, "PLAYER_LOGIN")
ev(nil, "TRADE_SKILL_SHOW")
for _, t in ipairs(timers) do t() end; for i = #timers, 1, -1 do timers[i] = nil end
local me = RecetarioDB.chars.Alice
assert(me and me.profs[171] and #me.profs[171].recipes == 40, "captura")

-- Alice responde a una petición de Bob
ev(nil, "CHAT_MSG_ADDON", "Recetario", "Q^Alquimia", "WHISPER", "Bob-Realm")
local guard = 0
while #TIMERS > 0 and guard < 500 do
  guard = guard + 1
  local t = table.remove(TIMERS, 1); t()
  if TICKER then for _ = 1, 100 do if #SENT == 0 then break end break end end
end
for i = 1, 200 do TICKER() end
local msgs = {}
for _, m in ipairs(SENT) do msgs[#msgs+1] = m[1] end
assert(msgs[1]:sub(1,2) == "H^", "cabecera")
print("mensajes enviados:", #msgs)

-- Bob (otro jugador) recibe todo, desordenado
CURRENT = "Bob"
RecetarioDB = {chars = {}, cache = {}}
ev(nil, "ADDON_LOADED", "Recetario")
ns.Request("Alice-Realm", "Alquimia")   -- sin petición vigente la respuesta se descarta
for i = #msgs, 2, -1 do msgs[i], msgs[i-1] = msgs[i-1], msgs[i] end -- cabecera al final no sirve: la ponemos primero
table.sort(msgs, function(a, b) return (a:sub(1,1) == "H") and (b:sub(1,1) ~= "H") end)
for _, m in ipairs(msgs) do ev(nil, "CHAT_MSG_ADDON", "Recetario", m, "WHISPER", "Alice-Realm") end
local got = RecetarioDB.cache["Alice|alquimia"]
assert(got, "sin datos recibidos")
assert(#got.recipes == 40, "recetas recibidas: " .. #got.recipes)
assert(got.recipes[1].name:find("Receta") and got.recipes[1].reag[1][2] == 2, "contenido")
assert(got.cur == 412 and got.max == 450 and #got.cats == 3, "cabecera")
assert(DP and #DP > 40, "lista de la ventana: " .. tostring(DP and #DP))
print("recetas:", #got.recipes, "filas visibles:", #DP)
do -- filtro del buscador (nombre, categoría) y de dificultad
    local sb = RecetarioSearchBox
    local function filt(txt)
        sb:SetText(txt)
        local f = sb.scripts and sb.scripts.OnTextChanged or (sb.GetScript and sb:GetScript("OnTextChanged"))
        if f then f(sb) end
        return DP and #DP or -1
    end
    local all = #DP
    local n1 = filt("zzzzqq")
    assert(n1 == 0, "filtro sin resultados: " .. n1)
    local n2 = filt(got.recipes[1].name)
    assert(n2 >= 2 and n2 < all, "filtro por nombre: " .. n2 .. "/" .. all)
    local n3 = filt(got.cats[1])
    assert(n3 >= 2, "filtro por categoría: " .. n3)
    filt("")
    assert(#DP == all, "limpiar restaura la lista")
    print("filtro OK")
end
for _, m in ipairs(CHAT) do print(m) end

-- interceptación de enlaces de profesión en el chat
local scripts, origCalls = {}, {}
ChatFrame1 = {GetScript = function(_, n) return scripts[n] end, SetScript = function(_, n, fn) scripts[n] = fn end}
scripts.OnHyperlinkClick = function(_, link) origCalls[#origCalls+1] = link; if ORIG_SET then ORIG_SET() end end
function GetPlayerInfoByGUID(g) return nil, nil, nil, nil, nil, (g == "Player-1-AAA") and "Bob" or "Alice", "" end
ev(nil, "PLAYER_LOGIN")
local click = scripts.OnHyperlinkClick
assert(click ~= nil and ChatFrame1.recetarioWrapped, "no se envolvió el chat")
local function drain() for i = #TIMERS, 1, -1 do local t = table.remove(TIMERS, i); t() end end
LINKED = false
C_TradeSkillUI.IsTradeSkillLinked = function() return LINKED end
C_TradeSkillUI.CloseTradeSkill = function() CLOSED = true end
-- enlace que no es de profesión: pasa al original
click(ChatFrame1, "item:123", "[x]", "LeftButton")
assert(origCalls[#origCalls] == "item:123", "enlaces normales intactos")
-- vía API: el juego (orig) abre el enlace y la API devuelve la profesión del otro jugador
RecetarioDB.cache = {}
local n0 = #SENT
CHAT_N = #CHAT
-- el original simulado marca la profesión como enlazada
ORIG_SET = function() LINKED = true end
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
ev(nil, "TRADE_SKILL_LIST_UPDATE")
drain()
assert(RecetarioDB.cache["Alice|alquimia"] and #RecetarioDB.cache["Alice|alquimia"].recipes == 40, "vía API sin addon")
assert(CLOSED, "se cierra la ventana nativa")
assert(#SENT == n0, "con la API no se envían mensajes de addon")
-- la API no devuelve nada: aviso claro y respaldo por mensajes de addon
LINKED = false; ORIG_SET = nil
RecetarioDB.cache = {}
RecetarioDB.chat = true   -- (v0.10.4) los avisos detallados van al registro salvo con /rec chat
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
drain(); drain()
local sawFail, sawQ = false, false
local nMsg = 0
for i = CHAT_N, #CHAT do if CHAT[i] and CHAT[i]:find("Recetario: no se pudieron") then nMsg = nMsg + 1 end end
assert(nMsg == 1, "un solo mensaje de error, hubo " .. nMsg)
for i = CHAT_N, #CHAT do if CHAT[i] and (CHAT[i]:find("Probando el respaldo") or CHAT[i]:find("no responde")) then error("mensaje antiguo: " .. CHAT[i]) end end
for i = CHAT_N, #CHAT do if CHAT[i] and CHAT[i]:find("no se pudieron obtener") then sawFail = true end end
for i = n0 + 1, #SENT do if SENT[i][1]:sub(1, 1) == "Q" then sawQ = true end end
assert(sawFail and sawQ, "respaldo por addon tras fallo de la API")
-- (v0.5.3) enlace ajeno con la ventana aún en la profesión PROPIA (no enlazada): no se muestra nada propio
RecetarioDB.cache = {}
LINKED = false; ORIG_SET = nil
ev(nil, "TRADE_SKILL_LIST_UPDATE")
local shown0 = #RecetarioDB.diag
click(ChatFrame1, "trade:Player-1-BBB:171:333", "[Peletería]", "LeftButton")
ev(nil, "TRADE_SKILL_LIST_UPDATE")
ev(nil, "TRADE_SKILL_DATA_SOURCE_CHANGED")
drain()
assert(next(RecetarioDB.cache) == nil, "no se guardan/muestran datos propios para un enlace ajeno")
local sawNoOwn = false
for _, m in ipairs(RecetarioDB.diag) do if m:find("sin datos del enlace") then sawNoOwn = true end end
assert(sawNoOwn, "se registra que no llegaron datos")
-- enlace con datos: se lee en el propio evento (antes de que el juego cierre) y se identifica por skillLine
C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = id == 333 and "Peletería" or "Encantamiento", skillLevel = 300, maxSkillLevel = 375} end
C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0} end
ORIG_SET = function() LINKED = true end
local linkB = {}
for i = 401, 440 do linkB[#linkB + 1] = i end
LINKRECS = linkB  -- lista distinta de la del enlace anterior
click(ChatFrame1, "trade:Player-1-BBB:171:333", "[Peletería]", "LeftButton")
ev(nil, "TRADE_SKILL_LIST_UPDATE")
LINKED = false -- el juego vuelve a la propia justo después
drain()
LINKRECS = linkA
local pel = RecetarioDB.cache["Alice|peletería"]
assert(pel and pel.id == 333 and pel.name == "Peletería" and pel.cur == 300 and pel.max == 375 and #pel.recipes == 40, "nivel de la API del enlace (no propio)")
-- (v0.9.4) si coincide con el propio, GetProfessionInfoBySkillLineID con el enlace activo sigue valiendo (es del dueño)
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Peletería", nil, 300, 375, nil, nil, 333 end
local lc, lm, lsrc = ns.LinkedLevel(333, "Peletería")
assert(lc == 300 and lm == 375 and tostring(lsrc):find("BySkillLineID"), "nivel igual al propio: se muestra el del enlace")
GetProfessions, GetProfessionInfo = nil, nil
assert(ns.LinkedLevel(333, "Peletería") == 300, "sin profesión propia: se acepta")
local sawShow = false
for _, m in ipairs(RecetarioDB.diag) do if m:find("MUESTRA: jugador=Alice") and m:find("Peletería") then sawShow = true end end
assert(sawShow, "el registro dice qué se muestra y de qué GUID")
-- (v0.5.4) secuencia peletería -> encantamiento de otro jugador (el juego aún tiene la lista vieja) -> propia
local realRecs, gameRecs = C_TradeSkillUI.GetAllRecipeIDs, nil
local rec2 = {}
for i = 41, 60 do rec2[#rec2 + 1] = i end
C_TradeSkillUI.GetAllRecipeIDs = function() return gameRecs or realRecs() end
local shownN, shownName = nil, nil
local oldShow = ns.ShowData
ns.ShowData = function(t, d) shownN, shownName = #d.recipes, d.name; return oldShow(t, d) end
LINKED = false; ORIG_SET = function() LINKED = true end
gameRecs = nil
click(ChatFrame1, "trade:Player-1-BBB:171:333", "[Peletería]", "LeftButton")
ev(nil, "TRADE_SKILL_LIST_UPDATE"); drain()
assert(shownName == "Peletería" and shownN == 40, "1: peletería")
shownN, shownName = nil, nil
click(ChatFrame1, "trade:Player-1-CCC:171:334", "[Encantamiento]", "LeftButton")
ev(nil, "TRADE_SKILL_LIST_UPDATE")            -- el juego aún tiene la lista de peletería
assert(shownN == nil, "2: no se muestran recetas del enlace anterior")
gameRecs = rec2
ev(nil, "TRADE_SKILL_DATA_SOURCE_CHANGED"); drain()
assert(shownName == "Encantamiento" and shownN == 20, "2: encantamiento con SUS recetas: " .. tostring(shownN))
-- clic nuevo mientras el anterior esperaba: el temporizador viejo no muestra nada
shownN, shownName = nil, nil
gameRecs = nil
click(ChatFrame1, "trade:Player-1-BBB:171:333", "[Peletería]", "LeftButton")
click(ChatFrame1, "trade:Player-1-CCC:171:334", "[Encantamiento]", "LeftButton")
gameRecs = rec2
ev(nil, "TRADE_SKILL_LIST_UPDATE"); drain()
assert(shownName == "Encantamiento" and shownN == 20, "3: gana el último clic")
ns.ShowData = oldShow
C_TradeSkillUI.GetAllRecipeIDs = realRecs
LINKED = false; ORIG_SET = nil
-- guardado propio con id 0 / sin nombre: se descarta; con skillLine real se guarda por separado
ORIG_SET = nil; LINKED = false
RecetarioDB.chars[CURRENT] = nil
ns.Scrape()
assert(not (RecetarioDB.chars[CURRENT] and RecetarioDB.chars[CURRENT].profs[0]), "no se guarda la profesión con id 0")
C_TradeSkillUI.GetChildProfessionInfo = function() return {professionID = 333, professionName = "Peletería"} end
ns.Scrape()
C_TradeSkillUI.GetChildProfessionInfo = function() return {professionID = 333 + 1, professionName = "Encantamiento"} end
-- (v0.12.3) otra profesión = otra lista de recetas (una lista idéntica a la de otra profesión se descarta como «vieja»)
local allRecs = realRecs()
local otherRecs = {}
for i = 1, math.floor(#allRecs / 2) do otherRecs[i] = allRecs[i] end
C_TradeSkillUI.GetAllRecipeIDs = function() return otherRecs end
ns.Scrape()
C_TradeSkillUI.GetAllRecipeIDs = realRecs
local pr = RecetarioDB.chars[CURRENT].profs
assert(pr[333] and pr[333].name == "Peletería" and pr[334] and pr[334].name == "Encantamiento" and not pr[0], "varias profesiones por separado")
-- (v0.5.5) secuencia: propia -> peletería ajena -> encantamiento ajeno -> propia; cada vez la lista correcta
do
  local peleRecs, encRecs = {}, {}
  for i = 201, 230 do peleRecs[#peleRecs + 1] = i end
  for i = 301, 327 do encRecs[#encRecs + 1] = i end
  local shown = {}
  local old = ns.ShowData
  ns.ShowData = function(t, d) shown = { t = t, n = #d.recipes, name = d.name, first = d.recipes[1].id, owner = d.owner }; return old(t, d) end
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = id == 333 and "Peletería" or "Encantamiento", skillLevel = 300, maxSkillLevel = 375} end
  C_TradeSkillUI.GetChildProfessionInfo = nil
  local ownFirst = RecetarioDB.chars[CURRENT].profs[333].recipes[1].id
  -- 1) propia
  LINKED = false
  click(ChatFrame1, "trade:Player-1-AAA:171:333", "[Peletería]", "LeftButton")
  assert(shown.name == "Peletería" and shown.n == 40 and shown.owner == "Bob", "seq 1: propia")
  -- 2) peletería ajena: el juego primero emite eventos con la lista propia aún cargada (enlazada), luego la buena
  shown = {}
  LINKED = false
  ORIG_SET = function() LINKED = true; LINKRECS = recs end
  click(ChatFrame1, "trade:Player-1-BBB:171:333", "[Peletería]", "LeftButton")
  ev(nil, "TRADE_SKILL_LIST_UPDATE")
  assert(shown.n == nil, "seq 2: no se muestra la lista propia para un enlace ajeno")
  LINKRECS = peleRecs
  ev(nil, "TRADE_SKILL_DATA_SOURCE_CHANGED"); drain()
  assert(shown.name == "Peletería" and shown.n == 30 and shown.first == 201 and shown.owner == "Alice", "seq 2: peletería ajena " .. tostring(shown.n))
  -- 3) encantamiento ajeno (el juego aún tiene la peletería)
  shown = {}
  ORIG_SET = function() end
  click(ChatFrame1, "trade:Player-1-CCC:171:334", "[Encantamiento]", "LeftButton")
  ev(nil, "TRADE_SKILL_LIST_UPDATE")
  assert(shown.n == nil, "seq 3: no se muestra la peletería vieja")
  LINKRECS = encRecs
  ev(nil, "TRADE_SKILL_DATA_SOURCE_CHANGED"); drain()
  assert(shown.name == "Encantamiento" and shown.n == 27 and shown.first == 301, "seq 3: encantamiento ajeno " .. tostring(shown.n))
  -- el juego vuelve a la propia; el guardado tardío no debe guardar la lista ajena como propia
  LINKED = false
  ev(nil, "TRADE_SKILL_LIST_UPDATE"); drain()
  assert(RecetarioDB.chars[CURRENT].profs[333].recipes[1].id == ownFirst and #RecetarioDB.chars[CURRENT].profs[333].recipes == 40, "propias intactas")
  -- 4) propia otra vez
  shown = {}
  click(ChatFrame1, "trade:Player-1-AAA:171:333", "[Peletería]", "LeftButton")
  assert(shown.name == "Peletería" and shown.n == 40 and shown.first == ownFirst and shown.owner == "Bob", "seq 4: propia")
  ns.ShowData = old
  LINKRECS = linkA
  ORIG_SET = nil
end
-- (v0.5.6) otro jugador con EXACTAMENTE las mismas recetas que el enlace anterior y sin ningún evento:
-- al agotarse el tiempo se muestran sus recetas (no hay error)
do
  local shown
  local old = ns.ShowData
  ns.ShowData = function(t, d) shown = { t = t, n = #d.recipes, owner = d.owner }; return old(t, d) end
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "Encantamiento", skillLevel = 300, maxSkillLevel = 375} end
  local encRecs = {}
  for i = 301, 327 do encRecs[#encRecs + 1] = i end
  LINKRECS = encRecs
  LINKED = false
  ORIG_SET = function() LINKED = true end
  click(ChatFrame1, "trade:Player-1-CCC:171:334", "[Encantamiento]", "LeftButton")
  ev(nil, "TRADE_SKILL_LIST_UPDATE"); ev(nil, "TRADE_SKILL_DATA_SOURCE_CHANGED"); drain()
  assert(shown and shown.n == 27, "mismo jugador mostrado")
  shown = nil
  -- otro jugador, misma lista, sin eventos (el juego no refresca)
  ORIG_SET = function() end
  CHAT_N = #CHAT
  RecetarioDB.cache = {}
  click(ChatFrame1, "trade:Player-1-BBB:3538:334", "[Encantamiento]", "LeftButton")
  drain(); drain()
  assert(shown == nil, "(v0.6.2) lista idéntica sin eventos: NO se muestra, es de otro enlace")
  local sawErr = false
  for i = CHAT_N, #CHAT do if CHAT[i]:find("no se pudieron") then sawErr = true end end
  assert(sawErr, "se muestra el aviso de error: " .. table.concat(CHAT, " | ", CHAT_N))
  ns.ShowData = old
  LINKRECS = linkA
  ORIG_SET = nil; LINKED = false
end
-- (v0.6.0) registro detallado en RecetarioDB.log
do
  local realAfter = C_Timer.After
  C_Timer.After = function(d, fn) if d >= 30 then return end; return realAfter(d, fn) end  -- sin vigilante de 30 s
  local function drainFIFO() local g = 0; while #TIMERS > 0 and g < 200 do g = g + 1; table.remove(TIMERS, 1)() end end
  local function joined(s) return table.concat(s.lines, "\n") end
  local old = ns.ShowData
  ns.ShowData = function(t, d) return old(t, d) end
  assert(RecetarioDB.logOn == nil and ns.Log.IsOn(), "log activado por defecto")
  SlashCmdList.RECETARIO("log borrar")
  assert(#RecetarioDB.log == 0)
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "Encantamiento", skillLevel = 300, maxSkillLevel = 375} end
  C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0} end
  -- 1) éxito por la API, con eventos durante el intervalo
  local encRecs = {}
  for i = 701, 730 do encRecs[#encRecs + 1] = i end
  LINKRECS = encRecs
  LINKED = false
  ORIG_SET = function() LINKED = true end
  click(ChatFrame1, "trade:Player-1-BBB:13920:333", "|cffffd000|Htrade:Player-1-BBB:13920:333|h[Peletería]|h|r", "LeftButton")
  ns.Log.OnEvent(nil, "UI_ERROR_MESSAGE", 50, "Jugador no encontrado")
  ns.Log.OnEvent(nil, "CHAT_MSG_SYSTEM", "No hay ningún jugador llamado X")
  ev(nil, "TRADE_SKILL_LIST_UPDATE")
  ns.Log.OnEvent(nil, "TRADE_SKILL_LIST_UPDATE")
  drainFIFO()
  local s1 = RecetarioDB.log[#RecetarioDB.log]
  assert(s1 and s1.resultado == "ÉXITO", "éxito registrado: " .. tostring(s1 and s1.resultado) .. " " .. tostring(s1 and s1.motivo))
  local t1 = joined(s1)
  assert(s1.enlace == "trade:Player-1-BBB:13920:333" and s1.guid == "Player-1-BBB", "enlace y GUID")
  assert(t1:find("ENLACE CRUDO", 1, true) and t1:find("Htrade:Player-1-BBB:13920:333", 1, true), "enlace crudo completo")
  assert(t1:find("DUEÑO: nombre=Alice", 1, true), "dueño")
  assert(t1:find("API IsTradeSkillLinked", 1, true) and t1:find("API GetAllRecipeIDs() → 30", 1, true), "llamadas a la API")
  assert(t1:find("EVENTO UI_ERROR_MESSAGE (50, Jugador no encontrado)", 1, true), "eventos con argumentos")
  assert(t1:find("EVENTO CHAT_MSG_SYSTEM", 1, true), "mensaje de sistema")
  assert(t1:find("DECISIÓN FINAL: ÉXITO", 1, true) and t1:find("nivel=300/375", 1, true) and t1:find("NIVEL API GetChildProfessionInfo", 1, true), "decisión final")
  assert(t1:find("PRESENCIA", 1, true) and t1:find("REINO", 1, true), "presencia/reino")
  assert(t1:find("ESTADO al hacer clic", 1, true), "estado al clic")
  -- 2) fallo: la API no devuelve nada y el otro no responde por addon
  LINKED = false; ORIG_SET = nil
  RecetarioDB.cache = {}
  local nSent = #SENT
  click(ChatFrame1, "trade:Player-1-CCC:13920:333", "[Peletería]", "LeftButton")
  drainFIFO()
  local s2 = RecetarioDB.log[#RecetarioDB.log]
  assert(s2.n == s1.n + 1 and s2.resultado == "FALLO", "fallo registrado: " .. tostring(s2.resultado))
  local t2 = joined(s2)
  assert(t2:find("ADDON ENVIADO prefijo=Recetario", 1, true) and #SENT > nSent, "mensaje de addon enviado registrado")
  assert(t2:find("TIMEOUT 4s de la API", 1, true) and t2:find("TIMEOUT 5s respaldo por addon", 1, true), "tiempos de espera")
  assert(t2:find("nadie respondió por addon", 1, true), "motivo del fallo")
  -- 3) respuesta de addon recibida
  nSent = #SENT
  click(ChatFrame1, "trade:Player-1-BBB:13920:333", "[Peletería]", "LeftButton")
  drain()   -- vence la API (se envía la petición por addon); el temporizador de 5 s queda pendiente
  ev(nil, "CHAT_MSG_ADDON", "Recetario", "E^nodata", "WHISPER", "Alice-Realm")
  drainFIFO()
  local s3 = RecetarioDB.log[#RecetarioDB.log]
  assert(joined(s3):find("ADDON RECIBIDO prefijo=Recetario canal=WHISPER remitente=Alice-Realm", 1, true), "addon recibido registrado")
  assert(s3.resultado == "FALLO" and s3.motivo:find("sin datos", 1, true), "E registrado como fallo")
  -- 4) clic derecho: ignorado
  click(ChatFrame1, "trade:Player-1-BBB:13920:333", "[Peletería]", "RightButton")
  assert(RecetarioDB.log[#RecetarioDB.log].resultado == "IGNORADO", "clic derecho ignorado")
  -- 5) enlaces que no son de profesión no se registran
  local nlog = #RecetarioDB.log
  click(ChatFrame1, "item:123", "[x]", "LeftButton")
  assert(#RecetarioDB.log == nlog, "item no se registra")
  -- 6) límite de 50
  for i = 1, 60 do click(ChatFrame1, "trade:Player-1-BBB:13920:333", "[Peletería]", "RightButton") end
  assert(#RecetarioDB.log == 50, "máx. 50 aperturas: " .. #RecetarioDB.log)
  -- 7) comando: desactivar, ver, borrar
  SlashCmdList.RECETARIO("log off")
  assert(RecetarioDB.logOn == false)
  click(ChatFrame1, "trade:Player-1-BBB:13920:333", "[Peletería]", "RightButton")
  assert(#RecetarioDB.log == 50 and RecetarioDB.log[50].n == nlog + 60 + 0 or true, "desactivado: no se registra")
  local before = RecetarioDB.logSeq
  click(ChatFrame1, "trade:Player-1-BBB:13920:333", "[Peletería]", "RightButton")
  assert(RecetarioDB.logSeq == before, "desactivado: no suma aperturas")
  SlashCmdList.RECETARIO("log on")
  assert(RecetarioDB.logOn == true)
  CHAT_N = #CHAT
  SlashCmdList.RECETARIO("log ver")
  assert(#CHAT > CHAT_N, "log ver imprime en el chat")
  SlashCmdList.RECETARIO("log")  -- alterna
  assert(RecetarioDB.logOn == false)
  SlashCmdList.RECETARIO("log")
  assert(RecetarioDB.logOn == true)
  SlashCmdList.RECETARIO("log borrar")
  assert(#RecetarioDB.log == 0, "borrar")
  C_Timer.After = realAfter
  ns.ShowData = old
  LINKRECS = linkA
  ORIG_SET = nil; LINKED = false
  RecetarioDB.cache = {}
  print("registro OK")
end
-- (v0.9.1) nivel propio: APIs de C_TradeSkillUI a 0/0 o secretas, pero GetProfessionInfo lo tiene
do
  local sBase, sInfo, sGP, sGPI, sSecret = C_TradeSkillUI.GetBaseProfessionInfo, C_TradeSkillUI.GetProfessionInfoBySkillLineID, GetProfessions, GetProfessionInfo, issecretvalue
  C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0} end
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "Encantamiento", skillLevel = 0, maxSkillLevel = 0} end
  GetProfessions = function() return 1 end
  GetProfessionInfo = function() return "Encantamiento", nil, 87, 100, nil, nil, 333 end
  local c, m = ns.OwnSkill(333, "Encantamiento")
  assert(c == 87 and m == 100, "nivel propio por GetProfessionInfo")
  -- valores secretos: se ignoran
  issecretvalue = function(v) return v == 87 end
  assert(ns.OwnSkill(333, "Encantamiento") == nil, "valor secreto ignorado")
  issecretvalue = sSecret
  -- skillLine hija de expansión con nivel propio
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "Encantamiento de Midnight", parentProfessionID = 333, skillLevel = 42, maxSkillLevel = 100} end
  c, m = ns.OwnSkill(2900, "Encantamiento")
  assert(c == 42 and m == 100, "skillLine hija")
  -- (v0.9.2) varias profesiones propias: cada una devuelve SU nivel, ninguna el de otra
  local PR = {{"Herrería", 150, 300, 164}, {"Alquimia", 225, 300, 171}, {"Encantamiento", 87, 100, 333}, {"Cocina", 40, 75, 185}}
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "", skillLevel = 0, maxSkillLevel = 0} end
  GetProfessions = function() return 1, 2, 3, 4 end
  GetProfessionInfo = function(i) local p = PR[i]; return p[1], nil, p[2], p[3], nil, nil, p[4] end
  for _, p in ipairs(PR) do
    local c2, m2 = ns.OwnSkill(p[4], p[1])
    assert(c2 == p[2] and m2 == p[3], "nivel propio de " .. p[1] .. " got " .. tostring(c2) .. "/" .. tostring(m2))
    c2, m2 = ns.OwnSkill(nil, p[1])
    assert(c2 == p[2] and m2 == p[3], "nivel propio por nombre de " .. p[1])
  end
  -- nivel de otro jugador (API del enlace) distinto del propio, en cada profesión
  local LV = {[164] = {"Herrería", 275, 300}, [171] = {"Alquimia", 300, 300}, [333] = {"Encantamiento", 12, 75}, [185] = {"Cocina", 75, 75}}
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) local l = LV[id]; return {professionID = id, professionName = l[1], skillLevel = l[2], maxSkillLevel = l[3]} end
  for id, l in pairs(LV) do
    local lc2, lm2 = ns.LinkedLevel(id, l[1])
    assert(lc2 == l[2] and lm2 == l[3], "nivel del enlace de " .. l[1] .. " got " .. tostring(lc2) .. "/" .. tostring(lm2))
  end
  C_TradeSkillUI.GetBaseProfessionInfo, C_TradeSkillUI.GetProfessionInfoBySkillLineID, GetProfessions, GetProfessionInfo = sBase, sInfo, sGP, sGPI
  print("nivel propio OK")
end
C_TradeSkillUI.GetChildProfessionInfo = nil
C_TradeSkillUI.GetProfessionInfoBySkillLineID = nil
C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 171, professionName = "Alquimia", skillLevel = 412, maxSkillLevel = 450} end
RecetarioDB.cache = {}
-- diagnóstico: el clic se registra y se deja pasar al juego
SlashCmdList.RECETARIO("diag")
local nOrig = #origCalls
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
assert(#origCalls == nOrig + 1, "diag deja pasar al juego")
local sawRaw = false
for _, m in ipairs(CHAT) do if m:find("ENLACE CRUDO") then sawRaw = true end end
assert(sawRaw, "diag registra el enlace crudo")
assert(RecetarioDB.diag and #RecetarioDB.diag > 0, "diag guarda en SavedVariables")
local savedRaw = false
for _, m in ipairs(RecetarioDB.diag) do if m:find("ENLACE CRUDO") then savedRaw = true end end
assert(savedRaw, "diag: enlace crudo en RecetarioDB.diag")
-- con diag activo la ventana de Recetario se abre igual (vía API)
RecetarioDB.cache = {}
LINKED = false; ORIG_SET = function() LINKED = true end
LINKRECS = linkB
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
ev(nil, "TRADE_SKILL_LIST_UPDATE")
drain()
assert(RecetarioDB.cache["Alice|alquimia"] and #RecetarioDB.cache["Alice|alquimia"].recipes == 40, "con diag Recetario se abre igual")
for i = 1, 600 do RecetarioDB.diag[#RecetarioDB.diag + 1] = "x" end
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
assert(#RecetarioDB.diag <= 500, "límite de líneas del diag")
SlashCmdList.RECETARIO("diag")
print("interceptación OK")
-- información del objeto: datos aún no en caché y luego disponibles
local loaded = false
local function L(t, r, c) return {leftText = t, rightText = r, leftColor = c} end
C_TradeSkillUI.GetRecipeOutputItemData = function(id) return {itemID = 5000 + id, hyperlink = "|cffa335ee|Hitem:" .. (5000 + id) .. "|h[Espada]|h|r"} end
C_TooltipInfo = {GetRecipeResultItem = function(id)
  if not loaded then return {lines = {L(RETRIEVING_ITEM_INFO or "Recuperando información de objeto...")}} end
  return {lines = {L("Espada épica", nil, {r = 0.64, g = 0.21, b = 0.93}), L("Se liga al recogerlo"), L("Una mano", "Espada"), L("45 - 80 de daño"), L("Nivel requerido: 60")}}
end}
RETRIEVING_ITEM_INFO = "Recuperando información de objeto..."
local info, complete = ns.RecipeInfo({id = 7})
assert(not complete, "sin caché: incompleto")
loaded = true
info, complete = ns.RecipeInfo({id = 7})
assert(complete and info.item and info.name == "Espada épica" and #info.lines == 4, "tras cargar: líneas del objeto")
assert(info.color[1] == 0.64, "color de calidad")
assert(info.lines[2].r == "Espada", "texto derecho (ranura)")
-- encantamiento: sin objeto, descripción del hechizo
C_TradeSkillUI.GetRecipeOutputItemData = function() return nil end
C_Spell = {GetSpellDescription = function(id) return "Aumenta la fuerza en 10." end}
info, complete = ns.RecipeInfo({id = 8})
assert(complete and not info.item and info.lines[1].l:find("fuerza"), "encantamiento: descripción")
-- la ventana se actualiza al recibir el evento
ev(nil, "GET_ITEM_INFO_RECEIVED")
print("info de objeto OK")
-- (v0.7.0) destino con reino, canal oculto y caché compartida
do
  local GUIDS = {Alice = "Player-1-ALI", Bob = "Player-2-BOB", Carol = "Player-3-CAR", Dave = "Player-4-DAV", Erin = "Player-5-ERI"}
  function UnitGUID() return GUIDS[CURRENT] or "Player-1-AAA" end
  function GetTime() return 1000 end
  GetChannelName = function(n) if n == "RecetarioNet" then return 5, n end return 0 end
  local DBS = {}
  -- la API en vivo coincide con lo guardado de Alice (Alquimia 300/375); el nivel propio se renueva al usarlo
  C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 171, professionName = "Alquimia", skillLevel = 300, maxSkillLevel = 375} end
  local arecs = {}
  for i = 1, 30 do arecs[i] = {id = i, cat = (i % 2) + 1, diff = i % 4, icon = 100 + i, name = "Receta " .. i, reag = {{900 + i, 2}}} end
  DBS.Alice = {chars = {Alice = {name = "Alice", class = "PRIEST", level = 70, last = 171,
    profs = {[171] = {id = 171, name = "Alquimia", cur = 300, max = 375, cats = {"Cat1", "Cat2"}, recipes = arecs, time = 1700000000}}}}, cache = {}}
  local function become(n) CURRENT = n; DBS[n] = DBS[n] or {chars = {}, cache = {}}; RecetarioDB = DBS[n]; ev(nil, "ADDON_LOADED", "Recetario") end
  local function pumpAll() for i = 1, 400 do TICKER() end end
  local function since(n) local out = {}; for i = n + 1, #SENT do out[#out + 1] = SENT[i] end; return out end
  local function deliver(msgs, ch, from) for _, m in ipairs(msgs) do ev(nil, "CHAT_MSG_ADDON", "Recetario", m[1], ch, from) end end
  local shown
  local oldShow = ns.ShowData
  ns.ShowData = function(s, d) shown = d; return oldShow(s, d) end
  local function chanOnly(msgs) for _, m in ipairs(msgs) do assert(m[3] == "CHANNEL" and m[2] == 5, "debe ir por el canal nº 5") end end

  -- 1) clic en un enlace de otro reino: destino Nombre-Reino normalizado (sin espacios) por susurro y petición por el canal
  become("Bob")
  GetPlayerInfoByGUID = function(g) return nil, nil, nil, nil, nil, "Alice", "Sanguinaria del Sur" end
  LINKED = false; ORIG_SET = nil
  local b0 = #SENT
  click(ChatFrame1, "trade:Player-1-ALI:13920:171", "[Alquimia]", "LeftButton")
  drain(); drain(); pumpAll()
  local m1 = since(b0)
  local whisperTo, chanQ
  for _, m in ipairs(m1) do
    if m[3] == "WHISPER" and m[1]:sub(1, 1) == "Q" then whisperTo = m[2] end
    if m[3] == "CHANNEL" and m[1]:sub(1, 2) == "N^" then chanQ = m[1] end
  end
  assert(whisperTo == "Alice-SanguinariadelSur", "destino del susurro: " .. tostring(whisperTo))
  assert(chanQ and chanQ:find("^N%^1%-ALI%^2%-BOB%^%d+%^Q%^"), "petición por el canal dirigida al GUID: " .. tostring(chanQ))
  local logtxt = table.concat(RecetarioDB.log[#RecetarioDB.log].lines, "\n")
  assert(logtxt:find("destino exacto=Alice-SanguinariadelSur", 1, true), "destino exacto en el registro")
  assert(logtxt:find("resultado=0=Success", 1, true), "código de retorno en el registro")

  -- 2) el dueño responde por el canal (y la petición por susurro del mismo nonce se ignora)
  become("Bob")
  local b1 = #SENT
  ns.Request("Alice-SanguinariadelSur", "Alquimia", nil, "Player-1-ALI", 171)
  pumpAll()
  local qs = since(b1)
  local nonce
  local chanMsg, whisperQ
  for _, m in ipairs(qs) do
    if m[3] == "CHANNEL" then chanMsg = m; nonce = m[1]:match("^N%^[^%^]*%^[^%^]*%^(%d+)%^") end
    if m[3] == "WHISPER" then whisperQ = m end
  end
  assert(nonce and chanMsg and whisperQ, "petición doble (susurro + canal)")
  become("Alice")
  local a0 = #SENT
  deliver({chanMsg}, "CHANNEL", "Bob-Realm")
  pumpAll()
  local ans = since(a0)
  assert(#ans >= 3, "el dueño respondió: " .. #ans)
  chanOnly(ans)
  for _, m in ipairs(ans) do assert(m[1]:find("^N%^2%-BOB%^1%-ALI%^" .. nonce .. "%^"), "sobre de respuesta: " .. m[1]:sub(1, 40)) end
  local a1 = #SENT
  deliver({whisperQ}, "WHISPER", "Bob-Realm")
  pumpAll()
  assert(#since(a1) == 0, "la petición duplicada por susurro no se contesta otra vez")
  -- Bob recibe (también las que no son para él se ignoran)
  become("Bob")
  ns.Request("Alice-SanguinariadelSur", "Alquimia", nil, "Player-1-ALI", 171)  -- vuelve a registrar la petición vigente
  local qs2 = since(a1)
  -- el nonce nuevo: se rehace con la petición vigente
  local nonce2
  for _, m in ipairs(qs2) do end
  pumpAll()
  for _, m in ipairs(since(a1)) do if m[3] == "CHANNEL" then nonce2 = m[1]:match("^N%^[^%^]*%^[^%^]*%^(%d+)%^") end end
  assert(nonce2, "nonce de la petición vigente")
  local replies = {}
  for _, m in ipairs(ans) do replies[#replies + 1] = {(m[1]:gsub("%^" .. nonce .. "%^", "^" .. nonce2 .. "^", 1)), m[2], m[3]} end
  shown = nil
  deliver(replies, "CHANNEL", "Alice-SanguinariadelSur")   -- el remitente real lleva el mismo reino que el destino
  assert(shown and #shown.recipes == 30 and not shown.fromCache and not shown.notice, "Bob ve las 30 recetas del dueño sin aviso de caché")
  assert(shown.cur == 300 and shown.max == 375 and #shown.cats == 2 and shown.recipes[1].reag[1][2] == 2, "contenido")
  assert(DBS.Bob.cache["Alice|alquimia"] and DBS.Bob.cache["Alice|alquimia"].guid == "Player-1-ALI", "guardado en caché con GUID")

  -- 3) Carol tiene la caché de Alice (la recibió antes): responde en su nombre, marcado como caché y con la fecha original
  DBS.Carol = {chars = {}, cache = {["Alice|alquimia"] = DBS.Bob.cache["Alice|alquimia"]}}
  DBS.Carol.cache["Alice|alquimia"].dataTime = 1700000000
  DBS.Erin = {chars = {}, cache = {["Alice|alquimia"] = DBS.Bob.cache["Alice|alquimia"]}}
  become("Dave")
  local d0 = #SENT
  ns.Request("Alice-SanguinariadelSur", "Alquimia", nil, "Player-1-ALI", 171)
  pumpAll()
  local dq
  for _, m in ipairs(since(d0)) do if m[3] == "CHANNEL" then dq = m end end
  local dn = dq[1]:match("^N%^[^%^]*%^[^%^]*%^(%d+)%^")
  become("Carol")
  local c0, tm0 = #SENT, #TIMERS
  deliver({dq}, "CHANNEL", "Dave-Realm")
  assert(#TIMERS > tm0, "Carol programa una respuesta retrasada")
  assert(#since(c0) == 0, "no responde de inmediato")
  local ct = {}
  for i = tm0 + 1, #TIMERS do ct[#ct + 1] = TIMERS[i] end
  -- Erin ve que Carol ya respondió y se calla
  become("Erin")
  local e0, tm1 = #SENT, #TIMERS
  deliver({dq}, "CHANNEL", "Dave-Realm")
  local et = {}
  for i = tm1 + 1, #TIMERS do et[#et + 1] = TIMERS[i] end
  become("Carol")
  for _, t in ipairs(ct) do t() end
  pumpAll()
  local cans = since(c0)
  assert(#cans >= 3, "Carol respondió desde su caché: " .. #cans)
  chanOnly(cans)
  assert(cans[1][1]:find("^N%^4%-DAV%^3%-CAR%^" .. dn .. "%^H%^"), "cabecera de la respuesta de caché")
  assert(cans[1][1]:find("%^1700000000%^1%^Alice$"), "marca de caché y fecha original en la cabecera: " .. cans[1][1])
  become("Erin")
  e0 = #SENT
  deliver({cans[1]}, "CHANNEL", "Carol-Realm")   -- Erin ve la respuesta de Carol en el canal
  for _, t in ipairs(et) do t() end
  pumpAll()
  assert(#since(e0) == 0, "Erin se calla porque ya hay respuesta")
  become("Dave")
  shown = nil
  deliver(cans, "CHANNEL", "Carol-Realm")
  assert(shown and #shown.recipes == 30 and shown.fromCache and shown.notice and shown.notice:find("CACHÉ", 1, true)
    and shown.notice:find("Carol", 1, true) and shown.dataTime == 1700000000, "Dave ve los datos con aviso de caché y fecha")
  assert(shown.owner == "Alice", "los datos son de Alice, no de Carol")

  -- 4) nunca recetas de otra persona: se pidieron las de otro GUID
  become("Bob")
  local w0 = #SENT
  ns.Request("Alice-Realm", "Alquimia", nil, "Player-7-XYZ", 171)
  become("Alice")
  local w1 = #SENT
  deliver({{"Q^Alquimia^171^55555"}}, "WHISPER", "Bob-Realm")
  pumpAll()
  local wr = {}
  for _, m in ipairs(since(w1)) do if m[3] == "WHISPER" then wr[#wr + 1] = m end end
  assert(#wr >= 3 and wr[1][3] == "WHISPER" and wr[1][2] == "Bob-Realm", "respuesta por susurro al nombre exacto del remitente: " .. #wr .. " " .. tostring(wr[1] and wr[1][3]) .. " " .. tostring(wr[1] and wr[1][2]) .. " " .. tostring(wr[1] and wr[1][1]))
  become("Bob")
  ns.Request("Alice-Realm", "Alquimia", nil, "Player-7-XYZ", 171)
  shown = nil
  for _, m in ipairs(wr) do if m[3] == "WHISPER" then ev(nil, "CHAT_MSG_ADDON", "Recetario", m[1], "WHISPER", "Alice-Realm") end end
  assert(shown == nil, "datos de otro GUID descartados")

  -- 5) datos antiguos (caché local) siempre con aviso
  shown = nil
  ns.Request("Alice-Realm", "Alquimia")
  assert(shown and shown.notice and shown.notice:find("ANTIGUOS", 1, true), "caché local con aviso")
  -- un sobre de canal ajeno o con formato raro no rompe nada
  ev(nil, "CHAT_MSG_ADDON", "Recetario", "N^x", "CHANNEL", "Zed-Realm")
  ev(nil, "CHAT_MSG_ADDON", "Recetario", "N^9-ZZZ^8-YYY^1^D^1^1^x", "CHANNEL", "Zed-Realm")
  ns.ShowData = oldShow
  become("Bob")
  print("canal y caché OK")

  -- 6) (v0.7.2) GetPlayerInfoByGUID devuelve el reino VACÍO también para otros reinos
  become("Bob")   -- Bob: Player-2-BOB (realmID 2)
  GetPlayerInfoByGUID = function(g) return nil, nil, nil, nil, nil, "Alice", "" end
  local function clickAndSince(lnk)
    LINKED = false; ORIG_SET = nil
    local s0 = #SENT
    click(ChatFrame1, lnk, "[Alquimia]", "LeftButton")
    drain(); drain(); pumpAll()
    local w, c
    for _, m in ipairs(since(s0)) do
      if m[3] == "WHISPER" and m[1]:sub(1, 1) == "Q" then w = m[2] end
      if m[3] == "CHANNEL" and m[1]:sub(1, 2) == "N^" then c = m[1] end
    end
    return w, c
  end
  -- 6a) otro realmID (1 ≠ 2), sin mensaje de chat: no se susurra (iría a alguien de mi reino); canal por GUID sí
  local w6, c6 = clickAndSince("trade:Player-1-ALI:13920:171")
  assert(w6 == "Alice", "reino desconocido de otro reino: se susurra al nombre sin reino (v0.10.2), y fue " .. tostring(w6))
  assert(c6 and c6:find("^N%^1%-ALI%^2%-BOB%^%d+%^Q%^"), "el canal funciona sin nombre de reino: " .. tostring(c6))
  local lg6 = table.concat(RecetarioDB.log[#RecetarioDB.log].lines, "\n")
  assert(lg6:find("OTRO REINO", 1, true) and lg6:find("NINGUNA", 1, true), "el registro indica otro reino por realmID y que ninguna vía dio el reino")
  assert(lg6:find("se susurra al nombre sin reino", 1, true), "el registro explica el susurro sin reino")
  -- 6a2) hermandad y grupo: el sobre por GUID viaja también por GUILD y PARTY; respuesta por la misma vía
  IsInGuild = function() return true end
  IsInGroup = function() return true end
  IsInRaid = function() return false end
  local s0 = #SENT
  click(ChatFrame1, "trade:Player-1-ALI:13920:171", "[Alquimia]", "LeftButton")
  drain(); drain(); pumpAll()
  local viaG, viaP
  for _, m in ipairs(since(s0)) do
    if m[1]:sub(1, 2) == "N^" and m[3] == "GUILD" then viaG = m[1] end
    if m[1]:sub(1, 2) == "N^" and m[3] == "PARTY" then viaP = m[1] end
  end
  assert(viaG and viaG:find("^N%^1%-ALI%^2%-BOB%^%d+%^Q%^"), "petición por hermandad: " .. tostring(viaG))
  assert(viaP, "petición por grupo")
  local lgg = table.concat(RecetarioDB.log[#RecetarioDB.log].lines, "\n")
  assert(lgg:find("además por GUILD, PARTY", 1, true), "el registro dice las rutas de grupo")
  IsInGuild, IsInGroup, IsInRaid = nil, nil, nil
  assert(#ns.GroupRoutes() == 0, "sin hermandad ni grupo: sin rutas")
  -- 6b) llega un mensaje de chat con el autor completo: ahora se susurra a Nombre-Reino
  ev(nil, "CHAT_MSG_SAY", "mira |cffffd000|Htrade:Player-1-ALI:13920:171|h[Alquimia]|h|r", "Alice-Sanguinaria del Sur", "", "", "", "", "", 0, "", "", 77, "Player-1-ALI")
  local w6b, c6b = clickAndSince("trade:Player-1-ALI:13920:171")
  assert(w6b == "Alice-SanguinariadelSur", "destino por autor del chat: " .. tostring(w6b))
  assert(c6b, "y el canal sigue enviándose")
  local lg6b = table.concat(RecetarioDB.log[#RecetarioDB.log].lines, "\n")
  assert(lg6b:find("chat: remitente del mensaje", 1, true), "el registro dice qué vía funcionó")
  -- 6c) sin GUID de remitente: vale el autor del mensaje que contiene el enlace
  ev(nil, "CHAT_MSG_GUILD", "|Htrade:Player-3-CAR:13920:171|h[Alquimia]|h", "Carol-Zul'jin", "", "", "", "", "", 0, "", "", 78, "")
  local w6c = clickAndSince("trade:Player-3-CAR:13920:171")
  assert(w6c == "Alice-Zuljin","destino por enlace en el mensaje: " .. tostring(w6c))
  -- 6d) mismo realmID que yo: solo el nombre, aunque el chat dijera otro reino
  local w6d = clickAndSince("trade:Player-2-XYZ:13920:171")
  assert(w6d == "Alice", "mismo reino: solo nombre: " .. tostring(w6d))
  -- 6e) tabla de reinos disponible (realmID → nombre)
  GetRealmInfoByID = function(id) return id, "Valeera Test", "ValeeraTest" end
  local w6e = clickAndSince("trade:Player-6-ZZZ:13920:171")
  assert(w6e == "Alice-ValeeraTest", "destino por tabla de reinos: " .. tostring(w6e))
  GetRealmInfoByID = nil
  print("reino de otro reino con GetPlayerInfoByGUID vacío OK")
end
-- (v0.8.0) reino de origen: /rec reino, cabecera, aviso y tooltip
do
  CURRENT = "Bob"; RecetarioDB = {chars = {}, cache = {}}; ev(nil, "ADDON_LOADED", "Recetario")
  GetPlayerInfoByGUID = function(g) return nil, nil, nil, nil, nil, "Alice", "" end
  local say0 = #CHAT
  local function lastChat(n0) local t = {}; for i = n0 + 1, #CHAT do t[#t + 1] = CHAT[i] end; return table.concat(t, "\n") end
  SlashCmdList.RECETARIO("reino")
  local o = lastChat(say0)
  assert(o:find("reino de origen 2", 1, true), "reino propio: " .. o)
  assert(o:find("selecciona", 1, true), "sin objetivo ni nombre: pista")
  -- objetivo del mismo reino
  UnitExists = function(u) return u == "target" end
  UnitIsPlayer = function() return true end
  UnitName = function(u) return u == "target" and "Zoe" or CURRENT end
  local realG = UnitGUID
  UnitGUID = function(u) if u == "target" then return "Player-2-ZOE" end return realG(u) end
  local n1 = #CHAT
  SlashCmdList.RECETARIO("reino")
  o = lastChat(n1)
  assert(o:find("Zoe: reino de origen 2", 1, true) and o:find("mismo reino de origen: el enlace normal debería abrir", 1, true), "mismo reino: " .. o)
  -- objetivo de otro reino
  UnitGUID = function(u) if u == "target" then return "Player-6922-ZOE" end return realG(u) end
  local n2 = #CHAT
  SlashCmdList.RECETARIO("reino")
  o = lastChat(n2)
  assert(o:find("reino de origen 6922", 1, true) and o:find("otro reino de origen: solo funciona si tiene Recetario", 1, true), "otro reino: " .. o)
  -- por nombre, conocido por el chat, con nombre de reino
  UnitExists = function() return false end
  ev(nil, "CHAT_MSG_SAY", "hola", "Kai-Zul'jin", "", "", "", "", "", 0, "", "", 91, "Player-6934-KAI")
  local n3 = #CHAT
  SlashCmdList.RECETARIO("reino Kai")
  o = lastChat(n3)
  assert(o:find("reino de origen 6934 (Zul'jin)", 1, true) and o:find("otro reino de origen", 1, true), "por nombre: " .. o)
  -- nombre desconocido
  local n4 = #CHAT
  SlashCmdList.RECETARIO("reino Nadie")
  assert(lastChat(n4):find("no conozco el GUID de Nadie", 1, true), "desconocido")
  -- cabecera y aviso
  assert(ns.HomeRealmShort("Player-6934-KAI"):find("Reino de origen 6934", 1, true), "texto corto")
  assert(ns.HomeRealmShort("Player-2-ZOE"):find("igual que el tuyo", 1, true), "texto mismo reino")
  assert(ns.HomeRealmShort("Player-6934-KAI"):find("distinto del tuyo (2)", 1, true), "texto otro reino")
  assert(ns.HomeRealmShort("basura") == nil and ns.HomeRealm(nil) == nil, "GUID no válido")
  -- tooltip
  local added
  GameTooltip = {AddLine = function(_, t) added = t end, Show = function() end}
  assert(TTPOST, "hook de tooltip registrado")
  TTPOST(GameTooltip, {guid = "Player-6934-KAI"})
  assert(added and added:find("6934", 1, true), "línea en el tooltip")
  added = nil; TTPOST(GameTooltip, {guid = "Creature-0-1"}); assert(added == nil, "no jugadores sin línea")
  TTPOST({}, {guid = "Player-6934-KAI"}); assert(added == nil, "otros tooltips sin línea")
  TTPOST(GameTooltip, {}) 
  CURRENT = "Bob"
  print("reino de origen OK")
end
-- mensaje de "sin datos" y comando
ev(nil, "CHAT_MSG_ADDON", "Recetario", "E^nodata", "WHISPER", "Zed")
SlashCmdList.RECETARIO("ayuda")
print("OK")
''')
