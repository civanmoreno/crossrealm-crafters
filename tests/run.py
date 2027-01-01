"""Test without the game: loads Core.lua and UI.lua with a simulated WoW API and checks
recipe capture, chunking, reassembly and window opening.
Usage: python -I tests/run.py <folder with lupa installed>"""
import sys, os
sys.path.insert(0, sys.argv[1])
from lupa import LuaRuntime

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "CrossRealmCrafters")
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
function GetLocale() return "enUS" end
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
function GetItemInfo(id) return "Item" .. id end
function GetItemIcon(id) return 1 end
function GetPlayerInfoByGUID() return nil end
LOCALIZED_CLASS_NAMES_MALE = {PRIEST = "Sacerdote"}
SLASH = SlashCmdList or {}
SlashCmdList = SLASH
-- simulated profession with 40 recipes
local recs = {}
for i = 1, 40 do recs[i] = i end
local linkA = {}
for i = 101, 140 do linkA[#linkA + 1] = i end
LINKRECS = linkA
C_TradeSkillUI = {
  -- own window: recs; a link's window: LINKRECS (list different from your own, as in the game)
  GetAllRecipeIDs = function() if LINKED then return LINKRECS end return recs end,
  GetBaseProfessionInfo = function() return {professionID = 171, professionName = "Alchemy", skillLevel = 412, maxSkillLevel = 450} end,
  GetRecipeInfo = function(id) return {learned = true, name = "Recipe " .. id .. " ñ", categoryID = id % 3, icon = 100 + id, relativeDifficulty = id % 4} end,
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
  fn("CrossRealmCrafters", CrossRealmCraftersNS or {})
end
CrossRealmCraftersNS = {}
local ns = CrossRealmCraftersNS
date = os.date
for _, n in ipairs({"Core.lua", "UI.lua", "Minimap.lua"}) do assert(loadfile(ROOT .. "/" .. n))("CrossRealmCrafters", ns) end
local ev = handlers[1]
ev(nil, "ADDON_LOADED", "CrossRealmCrafters")
ev(nil, "PLAYER_LOGIN")
ev(nil, "TRADE_SKILL_SHOW")
for _, t in ipairs(timers) do t() end; for i = #timers, 1, -1 do timers[i] = nil end
local me = CrossRealmCraftersDB.chars.Alice
assert(me and me.profs[171] and #me.profs[171].recipes == 40, "captura")

-- Alice answers a request from Bob
ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "Q^Alchemy", "WHISPER", "Bob-Realm")
local guard = 0
while #TIMERS > 0 and guard < 500 do
  guard = guard + 1
  local t = table.remove(TIMERS, 1); t()
  if TICKER then for _ = 1, 100 do if #SENT == 0 then break end break end end
end
for i = 1, 200 do TICKER() end
local msgs = {}
for _, m in ipairs(SENT) do msgs[#msgs+1] = m[1] end
assert(msgs[1]:sub(1,2) == "H^", "header")
print("messages sent:", #msgs)

-- Bob (another player) receives everything, out of order
CURRENT = "Bob"
CrossRealmCraftersDB = {chars = {Nuevo = {profs = {}}}, cache = {}}
ev(nil, "ADDON_LOADED", "CrossRealmCrafters")
assert(CrossRealmCraftersDB.chars.Nuevo, "existing data is kept")
CrossRealmCraftersDB = {chars = {}, cache = {}}
ev(nil, "ADDON_LOADED", "CrossRealmCrafters")
ns.Request("Alice-Realm", "Alchemy")   -- without a current request the reply is discarded
for i = #msgs, 2, -1 do msgs[i], msgs[i-1] = msgs[i-1], msgs[i] end -- header at the end is no use: we put it first
table.sort(msgs, function(a, b) return (a:sub(1,1) == "H") and (b:sub(1,1) ~= "H") end)
for _, m in ipairs(msgs) do ev(nil, "CHAT_MSG_ADDON", "CRCrafters", m, "WHISPER", "Alice-Realm") end
local got = CrossRealmCraftersDB.cache["Alice|alchemy"]
assert(got, "no data received")
assert(#got.recipes == 40, "recipes received:" .. #got.recipes)
assert(got.recipes[1].name:find("Recipe") and got.recipes[1].reag[1][2] == 2, "contenido")
assert(got.cur == 412 and got.max == 450 and #got.cats == 3, "header")
assert(DP and #DP > 40, "window list:" .. tostring(DP and #DP))
print("recipes:", #got.recipes, "visible rows:", #DP)
do -- search box filter (name, category) and difficulty filter
    local sb = CrossRealmCraftersSearchBox
    local function filt(txt)
        sb:SetText(txt)
        local f = sb.scripts and sb.scripts.OnTextChanged or (sb.GetScript and sb:GetScript("OnTextChanged"))
        if f then f(sb) end
        return DP and #DP or -1
    end
    local all = #DP
    local n1 = filt("zzzzqq")
    assert(n1 == 0, "filter without results:" .. n1)
    local n2 = filt(got.recipes[1].name)
    assert(n2 >= 2 and n2 < all, "filter by name:" .. n2 .. "/" .. all)
    local n3 = filt(got.cats[1])
    assert(n3 >= 2, "filter by category:" .. n3)
    filt("")
    assert(#DP == all, "clearing restores the list")
    print("filter OK")
end
for _, m in ipairs(CHAT) do print(m) end

-- interception of profession links in chat
local scripts, origCalls = {}, {}
ChatFrame1 = {GetScript = function(_, n) return scripts[n] end, SetScript = function(_, n, fn) scripts[n] = fn end}
scripts.OnHyperlinkClick = function(_, link) origCalls[#origCalls+1] = link; if ORIG_SET then ORIG_SET() end end
function GetPlayerInfoByGUID(g) return nil, nil, nil, nil, nil, (g == "Player-1-AAA") and "Bob" or "Alice", "" end
ev(nil, "PLAYER_LOGIN")
local click = scripts.OnHyperlinkClick
assert(click ~= nil and ChatFrame1.crossRealmWrapped, "the chat was not wrapped")
local function drain() for i = #TIMERS, 1, -1 do local t = table.remove(TIMERS, i); t() end end
LINKED = false
C_TradeSkillUI.IsTradeSkillLinked = function() return LINKED end
C_TradeSkillUI.CloseTradeSkill = function() CLOSED = true end
-- link that is not a profession link: passes to the original
click(ChatFrame1, "item:123", "[x]", "LeftButton")
assert(origCalls[#origCalls] == "item:123", "normal links intact")
-- (2.0.0) a player of your own realm: the game opens its window; nothing is asked nor shown by the addon
do
  CrossRealmCraftersDB.cache = {}
  local n0, c0 = #SENT, #origCalls
  click(ChatFrame1, "trade:Player-1-BBB:171:1", "[Alchemy]", "LeftButton")
  LINKED = true
  ev(nil, "TRADE_SKILL_LIST_UPDATE"); drain()
  LINKED = false
  assert(#origCalls == c0 + 1 and origCalls[#origCalls] == "trade:Player-1-BBB:171:1", "same realm: the game's handler")
  assert(#SENT == n0 and next(CrossRealmCraftersDB.cache) == nil and not CLOSED, "same realm: no messages, nothing saved, window left alone")
end
local realRecs = C_TradeSkillUI.GetAllRecipeIDs
C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = id == 333 and "Leatherworking" or "Enchanting", skillLevel = 300, maxSkillLevel = 375} end
C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0} end
-- own save with id 0 / no name: discarded; with a real skillLine it is saved separately
ORIG_SET = nil; LINKED = false
CrossRealmCraftersDB.chars[CURRENT] = nil
ns.Scrape()
assert(not (CrossRealmCraftersDB.chars[CURRENT] and CrossRealmCraftersDB.chars[CURRENT].profs[0]), "a profession with id 0 is not saved")
C_TradeSkillUI.GetChildProfessionInfo = function() return {professionID = 333, professionName = "Leatherworking"} end
ns.Scrape()
C_TradeSkillUI.GetChildProfessionInfo = function() return {professionID = 333 + 1, professionName = "Enchanting"} end
-- (v0.12.3) another profession = another recipe list (a list identical to another profession's is discarded as 'stale')
local allRecs = realRecs()
local otherRecs = {}
for i = 1, math.floor(#allRecs / 2) do otherRecs[i] = allRecs[i] end
C_TradeSkillUI.GetAllRecipeIDs = function() return otherRecs end
ns.Scrape()
C_TradeSkillUI.GetAllRecipeIDs = realRecs
local pr = CrossRealmCraftersDB.chars[CURRENT].profs
assert(pr[333] and pr[333].name == "Leatherworking" and pr[334] and pr[334].name == "Enchanting" and not pr[0], "several professions separately")
-- (v0.9.1) own level: C_TradeSkillUI APIs at 0/0 or secret, but GetProfessionInfo has it
do
  local sBase, sInfo, sGP, sGPI, sSecret = C_TradeSkillUI.GetBaseProfessionInfo, C_TradeSkillUI.GetProfessionInfoBySkillLineID, GetProfessions, GetProfessionInfo, issecretvalue
  C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 0, professionName = "", skillLevel = 0, maxSkillLevel = 0} end
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "Enchanting", skillLevel = 0, maxSkillLevel = 0} end
  GetProfessions = function() return 1 end
  GetProfessionInfo = function() return "Enchanting", nil, 87, 100, nil, nil, 333 end
  local c, m = ns.OwnSkill(333, "Enchanting")
  assert(c == 87 and m == 100, "own level from GetProfessionInfo")
  -- secret values: ignored
  issecretvalue = function(v) return v == 87 end
  assert(ns.OwnSkill(333, "Enchanting") == nil, "secret value ignored")
  issecretvalue = sSecret
  -- per-expansion child skillLine with own level
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "Enchanting de Midnight", parentProfessionID = 333, skillLevel = 42, maxSkillLevel = 100} end
  c, m = ns.OwnSkill(2900, "Enchanting")
  assert(c == 42 and m == 100, "skillLine hija")
  -- (v0.9.2) several own professions: each returns ITS level, none another's
  local PR = {{"Blacksmithing", 150, 300, 164}, {"Alchemy", 225, 300, 171}, {"Enchanting", 87, 100, 333}, {"Cooking", 40, 75, 185}}
  C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id) return {professionID = id, professionName = "", skillLevel = 0, maxSkillLevel = 0} end
  GetProfessions = function() return 1, 2, 3, 4 end
  GetProfessionInfo = function(i) local p = PR[i]; return p[1], nil, p[2], p[3], nil, nil, p[4] end
  for _, p in ipairs(PR) do
    local c2, m2 = ns.OwnSkill(p[4], p[1])
    assert(c2 == p[2] and m2 == p[3], "own level of" .. p[1] .. " got " .. tostring(c2) .. "/" .. tostring(m2))
    c2, m2 = ns.OwnSkill(nil, p[1])
    assert(c2 == p[2] and m2 == p[3], "own level by name of" .. p[1])
  end
  C_TradeSkillUI.GetBaseProfessionInfo, C_TradeSkillUI.GetProfessionInfoBySkillLineID, GetProfessions, GetProfessionInfo = sBase, sInfo, sGP, sGPI
  print("own level OK")
end
C_TradeSkillUI.GetChildProfessionInfo = nil
C_TradeSkillUI.GetProfessionInfoBySkillLineID = nil
C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 171, professionName = "Alchemy", skillLevel = 412, maxSkillLevel = 450} end
CrossRealmCraftersDB.cache = {}
assert(SlashCmdList.CROSSREALMCRAFTERS and CrossRealmCraftersDB.diag == nil and CrossRealmCraftersDB.log == nil, "no debug logs")
print("interception OK")
-- the window updates when the event is received
ev(nil, "GET_ITEM_INFO_RECEIVED")
-- (v0.7.0) destination with realm, hidden channel and shared cache
do
  local GUIDS = {Alice = "Player-1-ALI", Bob = "Player-2-BOB", Carol = "Player-3-CAR", Dave = "Player-4-DAV", Erin = "Player-5-ERI"}
  function UnitGUID() return GUIDS[CURRENT] or "Player-1-AAA" end
  function GetTime() return 1000 end
  GetChannelName = function(n) if n == "CrossRealmCraftersNet" then return 5, n end return 0 end
  local DBS = {}
  -- the live API matches Alice's saved data (Alchemy 300/375); your own level is renewed when used
  C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionID = 171, professionName = "Alchemy", skillLevel = 300, maxSkillLevel = 375} end
  local arecs = {}
  for i = 1, 30 do arecs[i] = {id = i, cat = (i % 2) + 1, diff = i % 4, icon = 100 + i, name = "Recipe " .. i, reag = {{900 + i, 2}}} end
  DBS.Alice = {chars = {Alice = {name = "Alice", class = "PRIEST", level = 70, last = 171,
    profs = {[171] = {id = 171, name = "Alchemy", cur = 300, max = 375, cats = {"Cat1", "Cat2"}, recipes = arecs, time = 1700000000}}}}, cache = {}}
  local function become(n) CURRENT = n; DBS[n] = DBS[n] or {chars = {}, cache = {}}; CrossRealmCraftersDB = DBS[n]; ev(nil, "ADDON_LOADED", "CrossRealmCrafters") end
  local function pumpAll() for i = 1, 400 do TICKER() end end
  local function since(n) local out = {}; for i = n + 1, #SENT do out[#out + 1] = SENT[i] end; return out end
  local function deliver(msgs, ch, from) for _, m in ipairs(msgs) do ev(nil, "CHAT_MSG_ADDON", "CRCrafters", m[1], ch, from) end end
  local shown
  local oldShow = ns.ShowData
  ns.ShowData = function(s, d) shown = d; return oldShow(s, d) end
  local function chanOnly(msgs) for _, m in ipairs(msgs) do assert(m[3] == "CHANNEL" and m[2] == 5, "must go over channel no. 5") end end

  -- 1) click on a link from another realm: destination Name-Realm normalized (no spaces) by whisper and request over the channel
  become("Bob")
  GetPlayerInfoByGUID = function(g) return nil, nil, nil, nil, nil, "Alice", "Sanguinaria del Sur" end
  LINKED = false; ORIG_SET = nil
  local b0 = #SENT
  click(ChatFrame1, "trade:Player-1-ALI:13920:171", "[Alchemy]", "LeftButton")
  drain(); drain(); pumpAll()
  local m1 = since(b0)
  local whisperTo, chanQ
  for _, m in ipairs(m1) do
    if m[3] == "WHISPER" and m[1]:sub(1, 1) == "Q" then whisperTo = m[2] end
    if m[3] == "CHANNEL" and m[1]:sub(1, 2) == "N^" then chanQ = m[1] end
  end
  assert(whisperTo == "Alice-SanguinariadelSur", "whisper destination:" .. tostring(whisperTo))
  assert(chanQ and chanQ:find("^N%^1%-ALI%^2%-BOB%^%d+%^Q%^"), "request over the channel addressed to the GUID:" .. tostring(chanQ))

  -- 2) the owner answers over the channel (and the whisper request with the same nonce is ignored)
  become("Bob")
  local b1 = #SENT
  ns.Request("Alice-SanguinariadelSur", "Alchemy", "Player-1-ALI", 171)
  pumpAll()
  local qs = since(b1)
  local nonce
  local chanMsg, whisperQ
  for _, m in ipairs(qs) do
    if m[3] == "CHANNEL" then chanMsg = m; nonce = m[1]:match("^N%^[^%^]*%^[^%^]*%^(%d+)%^") end
    if m[3] == "WHISPER" then whisperQ = m end
  end
  assert(nonce and chanMsg and whisperQ, "double request (whisper + channel)")
  become("Alice")
  local a0 = #SENT
  deliver({chanMsg}, "CHANNEL", "Bob-Realm")
  pumpAll()
  local ans = since(a0)
  assert(#ans >= 3, "the owner answered:" .. #ans)
  chanOnly(ans)
  for _, m in ipairs(ans) do assert(m[1]:find("^N%^2%-BOB%^1%-ALI%^" .. nonce .. "%^"), "reply envelope:" .. m[1]:sub(1, 40)) end
  local a1 = #SENT
  deliver({whisperQ}, "WHISPER", "Bob-Realm")
  pumpAll()
  assert(#since(a1) == 0, "the duplicate whisper request is not answered again")
  -- Bob receives (those not for him are ignored too)
  become("Bob")
  ns.Request("Alice-SanguinariadelSur", "Alchemy", "Player-1-ALI", 171)  -- re-registers the current request
  local qs2 = since(a1)
  -- the new nonce: redone with the current request
  local nonce2
  for _, m in ipairs(qs2) do end
  pumpAll()
  for _, m in ipairs(since(a1)) do if m[3] == "CHANNEL" then nonce2 = m[1]:match("^N%^[^%^]*%^[^%^]*%^(%d+)%^") end end
  assert(nonce2, "nonce of the current request")
  local replies = {}
  for _, m in ipairs(ans) do replies[#replies + 1] = {(m[1]:gsub("%^" .. nonce .. "%^", "^" .. nonce2 .. "^", 1)), m[2], m[3]} end
  shown = nil
  deliver(replies, "CHANNEL", "Alice-SanguinariadelSur")   -- the real sender carries the same realm as the destination
  assert(shown and #shown.recipes == 30 and not shown.fromCache and not shown.notice, "Bob sees the owner's 30 recipes without a cache notice")
  assert(shown.cur == 300 and shown.max == 375 and #shown.cats == 2 and shown.recipes[1].reag[1][2] == 2, "contenido")
  assert(DBS.Bob.cache["Alice|alchemy"] and DBS.Bob.cache["Alice|alchemy"].guid == "Player-1-ALI", "saved in cache with GUID")

  -- 3) Carol has Alice's cache (she received it earlier): answers on her behalf, marked as cache and with the original date
  DBS.Carol = {chars = {}, cache = {["Alice|alchemy"] = DBS.Bob.cache["Alice|alchemy"]}}
  DBS.Carol.cache["Alice|alchemy"].dataTime = 1700000000
  DBS.Erin = {chars = {}, cache = {["Alice|alchemy"] = DBS.Bob.cache["Alice|alchemy"]}}
  become("Dave")
  local d0 = #SENT
  ns.Request("Alice-SanguinariadelSur", "Alchemy", "Player-1-ALI", 171)
  pumpAll()
  local dq
  for _, m in ipairs(since(d0)) do if m[3] == "CHANNEL" then dq = m end end
  local dn = dq[1]:match("^N%^[^%^]*%^[^%^]*%^(%d+)%^")
  become("Carol")
  local c0, tm0 = #SENT, #TIMERS
  deliver({dq}, "CHANNEL", "Dave-Realm")
  assert(#TIMERS > tm0, "Carol schedules a delayed reply")
  assert(#since(c0) == 0, "no responde de inmediato")
  local ct = {}
  for i = tm0 + 1, #TIMERS do ct[#ct + 1] = TIMERS[i] end
  -- Erin sees that Carol already answered and stays silent
  become("Erin")
  local e0, tm1 = #SENT, #TIMERS
  deliver({dq}, "CHANNEL", "Dave-Realm")
  local et = {}
  for i = tm1 + 1, #TIMERS do et[#et + 1] = TIMERS[i] end
  become("Carol")
  for _, t in ipairs(ct) do t() end
  pumpAll()
  local cans = since(c0)
  assert(#cans >= 3, "Carol answered from her cache:" .. #cans)
  chanOnly(cans)
  assert(cans[1][1]:find("^N%^4%-DAV%^3%-CAR%^" .. dn .. "%^H%^"), "header of the cache reply")
  assert(cans[1][1]:find("%^1700000000%^1%^Alice$"), "cache mark and original date in the header:" .. cans[1][1])
  become("Erin")
  e0 = #SENT
  deliver({cans[1]}, "CHANNEL", "Carol-Realm")   -- Erin sees Carol's reply on the channel
  for _, t in ipairs(et) do t() end
  pumpAll()
  assert(#since(e0) == 0, "Erin stays silent because there is already a reply")
  become("Dave")
  shown = nil
  deliver(cans, "CHANNEL", "Carol-Realm")
  assert(shown and #shown.recipes == 30 and shown.fromCache and shown.notice and shown.notice:find("Saved data, via", 1, true)
    and shown.notice:find("Carol", 1, true) and shown.dataTime == 1700000000, "Dave sees the data with a cache notice and date")
  assert(shown.owner == "Alice", "the data is Alice's, not Carol's")

  -- never recipes from another person: those of another GUID were requested
  become("Bob")
  local w0 = #SENT
  ns.Request("Alice-Realm", "Alchemy", "Player-7-XYZ", 171)
  become("Alice")
  local w1 = #SENT
  deliver({{"Q^Alchemy^171^55555"}}, "WHISPER", "Bob-Realm")
  pumpAll()
  local wr = {}
  for _, m in ipairs(since(w1)) do if m[3] == "WHISPER" then wr[#wr + 1] = m end end
  assert(#wr >= 3 and wr[1][3] == "WHISPER" and wr[1][2] == "Bob-Realm", "whisper reply to the sender's exact name:" .. #wr .. " " .. tostring(wr[1] and wr[1][3]) .. " " .. tostring(wr[1] and wr[1][2]) .. " " .. tostring(wr[1] and wr[1][1]))
  become("Bob")
  ns.Request("Alice-Realm", "Alchemy", "Player-7-XYZ", 171)
  shown = nil
  for _, m in ipairs(wr) do if m[3] == "WHISPER" then ev(nil, "CHAT_MSG_ADDON", "CRCrafters", m[1], "WHISPER", "Alice-Realm") end end
  assert(shown == nil, "data from another GUID discarded")

  -- 5) old data (local cache) always with a notice
  shown = nil
  ns.Request("Alice-Realm", "Alchemy")
  assert(shown and shown.notice and shown.notice:find("Saved data ·", 1, true), "local cache with notice")
  -- a foreign channel envelope or one with an odd format breaks nothing
  ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "N^x", "CHANNEL", "Zed-Realm")
  ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "N^9-ZZZ^8-YYY^1^D^1^1^x", "CHANNEL", "Zed-Realm")
  ns.ShowData = oldShow
  become("Bob")
  print("channel and cache OK")

  -- 6) (v0.7.2) GetPlayerInfoByGUID returns an EMPTY realm for other realms too
  become("Bob")   -- Bob: Player-2-BOB (realmID 2)
  GetPlayerInfoByGUID = function(g) return nil, nil, nil, nil, nil, "Alice", "" end
  local function clickAndSince(lnk)
    LINKED = false; ORIG_SET = nil
    local s0 = #SENT
    click(ChatFrame1, lnk, "[Alchemy]", "LeftButton")
    drain(); drain(); pumpAll()
    local w, c
    for _, m in ipairs(since(s0)) do
      if m[3] == "WHISPER" and m[1]:sub(1, 1) == "Q" then w = m[2] end
      if m[3] == "CHANNEL" and m[1]:sub(1, 2) == "N^" then c = m[1] end
    end
    return w, c
  end
  -- 6a) another realmID (1 ≠ 2), no chat message: no whisper (it would go to someone from my realm); channel by GUID yes
  local w6, c6 = clickAndSince("trade:Player-1-ALI:13920:171")
  assert(w6 == "Alice", "unknown realm of another realm: whispered to the name without realm (v0.10.2), and it was" .. tostring(w6))
  assert(c6 and c6:find("^N%^1%-ALI%^2%-BOB%^%d+%^Q%^"), "the channel works without a realm name:" .. tostring(c6))
  -- 6a2) guild and party: the GUID envelope also travels through GUILD and PARTY; reply through the same route
  IsInGuild = function() return true end
  IsInGroup = function() return true end
  IsInRaid = function() return false end
  local s0 = #SENT
  click(ChatFrame1, "trade:Player-1-ALI:13920:171", "[Alchemy]", "LeftButton")
  drain(); drain(); pumpAll()
  local viaG, viaP
  for _, m in ipairs(since(s0)) do
    if m[1]:sub(1, 2) == "N^" and m[3] == "GUILD" then viaG = m[1] end
    if m[1]:sub(1, 2) == "N^" and m[3] == "PARTY" then viaP = m[1] end
  end
  assert(viaG and viaG:find("^N%^1%-ALI%^2%-BOB%^%d+%^Q%^"), "request through guild:" .. tostring(viaG))
  assert(viaP, "request through party")
  IsInGuild, IsInGroup, IsInRaid = nil, nil, nil
  assert(#ns.GroupRoutes() == 0, "no guild or party: no routes")
  -- 6b) a chat message arrives with the full author: now it is whispered to Name-Realm
  ev(nil, "CHAT_MSG_SAY", "look |cffffd000|Htrade:Player-1-ALI:13920:171|h[Alchemy]|h|r", "Alice-Sanguinaria del Sur", "", "", "", "", "", 0, "", "", 77, "Player-1-ALI")
  local w6b, c6b = clickAndSince("trade:Player-1-ALI:13920:171")
  assert(w6b == "Alice-SanguinariadelSur", "destination by chat author:" .. tostring(w6b))
  assert(c6b, "and the channel keeps being sent")
  -- 6c) no sender GUID: the author of the message containing the link is used
  ev(nil, "CHAT_MSG_GUILD", "|Htrade:Player-3-CAR:13920:171|h[Alchemy]|h", "Carol-Zul'jin", "", "", "", "", "", 0, "", "", 78, "")
  local w6c = clickAndSince("trade:Player-3-CAR:13920:171")
  assert(w6c == "Alice-Zuljin","destination by link in the message:" .. tostring(w6c))
  -- 6d) same realmID as me: the game's business, nothing is asked
  local w6d = clickAndSince("trade:Player-2-XYZ:13920:171")
  assert(w6d == nil, "same realm: no request:" .. tostring(w6d))
  -- 6e) realm table available (realmID → name)
  GetRealmInfoByID = function(id) return id, "Valeera Test", "ValeeraTest" end
  local w6e = clickAndSince("trade:Player-6-ZZZ:13920:171")
  assert(w6e == "Alice-ValeeraTest", "destination by realm table:" .. tostring(w6e))
  GetRealmInfoByID = nil
  print("realm of another realm with empty GetPlayerInfoByGUID OK")
end
-- (v0.8.0) home realm: /cf realm, header, notice and tooltip
do
  CURRENT = "Bob"; CrossRealmCraftersDB = {chars = {}, cache = {}}; ev(nil, "ADDON_LOADED", "CrossRealmCrafters")
  GetPlayerInfoByGUID = function(g) return nil, nil, nil, nil, nil, "Alice", "" end
  local say0 = #CHAT
  local function lastChat(n0) local t = {}; for i = n0 + 1, #CHAT do t[#t + 1] = CHAT[i] end; return table.concat(t, "\n") end
  SlashCmdList.CROSSREALMCRAFTERS("realm")
  local o = lastChat(say0)
  assert(o:find("home realm 2", 1, true), "own realm:" .. o)
  assert(o:find("target a player", 1, true), "no target or name: hint")
  -- target on the same realm
  UnitExists = function(u) return u == "target" end
  UnitIsPlayer = function() return true end
  UnitName = function(u) return u == "target" and "Zoe" or CURRENT end
  local realG = UnitGUID
  UnitGUID = function(u) if u == "target" then return "Player-2-ZOE" end return realG(u) end
  local n1 = #CHAT
  SlashCmdList.CROSSREALMCRAFTERS("realm")
  o = lastChat(n1)
  assert(o:find("Zoe: home realm 2", 1, true) and o:find("same home realm: the normal link should open", 1, true), "same realm:" .. o)
  -- target on another realm
  UnitGUID = function(u) if u == "target" then return "Player-6922-ZOE" end return realG(u) end
  local n2 = #CHAT
  SlashCmdList.CROSSREALMCRAFTERS("realm")
  o = lastChat(n2)
  assert(o:find("home realm 6922", 1, true) and o:find("other home realm: only works if they run CrossRealm Crafters", 1, true), "other realm:" .. o)
  -- by name, known from chat, with realm name
  UnitExists = function() return false end
  ev(nil, "CHAT_MSG_SAY", "hola", "Kai-Zul'jin", "", "", "", "", "", 0, "", "", 91, "Player-6934-KAI")
  local n3 = #CHAT
  SlashCmdList.CROSSREALMCRAFTERS("realm Kai")
  o = lastChat(n3)
  assert(o:find("home realm 6934 (Zul'jin)", 1, true) and o:find("other home realm", 1, true), "by name:" .. o)
  -- unknown name
  local n4 = #CHAT
  SlashCmdList.CROSSREALMCRAFTERS("realm Nobody")
  assert(lastChat(n4):find("I don't know Nobody's GUID", 1, true), "unknown")
  -- header and notice
  assert(ns.HomeRealmShort("Player-6934-KAI"):find("Home realm 6934", 1, true), "short text")
  assert(ns.HomeRealmShort("Player-2-ZOE"):find("same as yours", 1, true), "same-realm text")
  assert(ns.HomeRealmShort("Player-6934-KAI"):find("different from yours (2)", 1, true), "other-realm text")
  assert(ns.HomeRealmShort("basura") == nil and ns.HomeRealm(nil) == nil, "invalid GUID")
  -- tooltip
  local added
  GameTooltip = {AddLine = function(_, t) added = t end, Show = function() end}
  assert(TTPOST, "hook de tooltip registrado")
  TTPOST(GameTooltip, {guid = "Player-6934-KAI"})
  assert(added and added:find("6934", 1, true), "line in the tooltip")
  added = nil; TTPOST(GameTooltip, {guid = "Creature-0-1"}); assert(added == nil, "non-players get no line")
  TTPOST({}, {guid = "Player-6934-KAI"}); assert(added == nil, "other tooltips get no line")
  TTPOST(GameTooltip, {}) 
  CURRENT = "Bob"
  print("home realm OK")
end
-- message for "no data" and command
ev(nil, "CHAT_MSG_ADDON", "CRCrafters", "E^nodata", "WHISPER", "Zed")
SlashCmdList.CROSSREALMCRAFTERS("help")
print("OK")
''')
