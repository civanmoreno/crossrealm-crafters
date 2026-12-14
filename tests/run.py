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
  rawset(f, "SetScript", function(self, ev, fn) if ev == "OnEvent" then handlers[#handlers+1] = fn end end)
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
C_TradeSkillUI = {
  GetAllRecipeIDs = function() return recs end,
  GetBaseProfessionInfo = function() return {professionID = 171, professionName = "Alquimia", skillLevel = 412, maxSkillLevel = 450} end,
  GetRecipeInfo = function(id) return {learned = true, name = "Receta " .. id .. " ñ", categoryID = id % 3, icon = 100 + id, relativeDifficulty = id % 4} end,
  GetCategoryInfo = function(c) return {name = "Cat" .. c} end,
  GetRecipeSchematic = function(id) return {reagentSlotSchematics = {{reagentType = 1, quantityRequired = 2, reagents = {{itemID = 900 + id}}}}} end,
}
Enum = {CraftingReagentType = {Basic = 1}}
C_ChatInfo = {RegisterAddonMessagePrefix = function() end,
  SendAddonMessage = function(prefix, text, ch, target) assert(#text + #prefix <= 255, "mensaje largo"); sent[#sent+1] = {text, target}; return 0 end}
SENT = sent

local function load(name)
  local fn = assert(loadfile(ROOT .. "/" .. name))
  fn("Recetario", RecetarioNS or {})
end
RecetarioNS = {}
local ns = RecetarioNS
for _, n in ipairs({"Core.lua", "UI.lua"}) do assert(loadfile(ROOT .. "/" .. n))("Recetario", ns) end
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
for i = #msgs, 2, -1 do msgs[i], msgs[i-1] = msgs[i-1], msgs[i] end -- cabecera al final no sirve: la ponemos primero
table.sort(msgs, function(a, b) return (a:sub(1,1) == "H") and (b:sub(1,1) ~= "H") end)
for _, m in ipairs(msgs) do ev(nil, "CHAT_MSG_ADDON", "Recetario", m, "WHISPER", "Alice-Realm") end
local got = RecetarioDB.cache["Alice"]
assert(got, "sin datos recibidos")
assert(#got.recipes == 40, "recetas recibidas: " .. #got.recipes)
assert(got.recipes[1].name:find("Receta") and got.recipes[1].reag[1][2] == 2, "contenido")
assert(got.cur == 412 and got.max == 450 and #got.cats == 3, "cabecera")
assert(DP and #DP > 40, "lista de la ventana: " .. tostring(DP and #DP))
print("recetas:", #got.recipes, "filas visibles:", #DP)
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
assert(RecetarioDB.cache.Alice and #RecetarioDB.cache.Alice.recipes == 40, "vía API sin addon")
assert(CLOSED, "se cierra la ventana nativa")
assert(#SENT == n0, "con la API no se envían mensajes de addon")
-- la API no devuelve nada: aviso claro y respaldo por mensajes de addon
LINKED = false; ORIG_SET = nil
RecetarioDB.cache = {}
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
drain()
local sawFail, sawQ = false, false
for i = CHAT_N, #CHAT do if CHAT[i] and CHAT[i]:find("no devolvió datos") then sawFail = true end end
for i = n0 + 1, #SENT do if SENT[i][1]:sub(1, 1) == "Q" then sawQ = true end end
assert(sawFail and sawQ, "respaldo por addon tras fallo de la API")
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
LINKED = true; ORIG_SET = function() LINKED = true end
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
ev(nil, "TRADE_SKILL_LIST_UPDATE")
drain()
assert(RecetarioDB.cache.Alice and #RecetarioDB.cache.Alice.recipes == 40, "con diag Recetario se abre igual")
for i = 1, 600 do RecetarioDB.diag[#RecetarioDB.diag + 1] = "x" end
click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alquimia]", "LeftButton")
assert(#RecetarioDB.diag <= 500, "límite de líneas del diag")
SlashCmdList.RECETARIO("diag")
print("interceptación OK")
-- mensaje de "sin datos" y comando
ev(nil, "CHAT_MSG_ADDON", "Recetario", "E^nodata", "WHISPER", "Zed")
SlashCmdList.RECETARIO("ayuda")
print("OK")
''')
