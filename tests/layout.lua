-- Measures where every visible text and control of the window ends up: inside its frame and never over another one.
-- Each view is checked in English and Spanish, with Blizzard's templates (imitated) and without any template.
-- Usage: lua5.1 tests/layout.lua <CrossRealmCrafters folder>
local DIR = arg[1] or "CrossRealmCrafters"
local W, H = 673, 594
local checks = 0

local function newEnv(locale, templates)
    local env, now, timers = setmetatable({}, { __index = _G }), 1000, {}
    env._G = env
    for _, n in ipairs({ "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontHighlight", "GameFontHighlightSmall",
        "GameFontDisable", "GameFontDisableSmall" }) do env[n] = { n = n } end
    local widget
    local function build(w, tpl)
        if tpl == "ProfessionsRecipeListRecipeTemplate" then
            w.SkillUps = widget("Button", nil, w); w.SkillUps:SetSize(26, 15)
            w.SkillUps.Icon = w.SkillUps:CreateTexture(); w.SkillUps.Text = w.SkillUps:CreateFontString()
            w.Label = w:CreateFontString(); w.Label:SetPoint("LEFT", w.SkillUps, "RIGHT", 4, 0)
            w.Count = w:CreateFontString(); w.Count:SetPoint("LEFT", w.Label, "RIGHT")
            w.LockedIcon = widget("Button", nil, w); w.LockedIcon:Hide()
            w.SelectedOverlay = w:CreateTexture()
            w.SetLabelFontColors = function() end
        elseif tpl == "ProfessionsRecipeListCategoryTemplate" then
            w.RankBar = widget("StatusBar", nil, w)
            w.Name = w:CreateFontString(); w.Name:SetPoint("LEFT", 8, 0)
            w.SetHeaderText = function(_, t) w.Name:SetText(t) end
            w.UpdateCollapsedState = function(_, v) assert(type(v) == "boolean") end
        elseif tpl == "ProfessionsRankBarTemplate" then
            w:SetSize(453, 18)
            w.Rank = widget("Frame", nil, w); w.Rank:SetPoint("LEFT", 0, -3); w.Rank:SetPoint("RIGHT", 0, -3); w.Rank:SetHeight(18)
            w.Rank.Text = w.Rank:CreateFontString(); w.Rank.Text:SetPoint("CENTER")
            w.ExpansionDropdownButton = widget("Button", nil, w)
            w.Update = function(_, i) assert(i.profession and i.skillModifier == 0); w.Rank.Text:SetText(("%s %d/%d"):format(i.professionName, i.skillLevel, i.maxSkillLevel)) end
        elseif tpl == "ProfessionsOutputButtonTemplate" or tpl == "ProfessionsButtonTemplate" then
            w.Icon = w:CreateTexture(); w.IconBorder = w:CreateTexture(); w.CountShadow = w:CreateTexture()
        elseif tpl == "WowStyle1FilterDropdownTemplate" then
            w:SetSize(93, 22); w.txt = "Filter"
            w.SetupMenu = function(_, gen)
                local r = { CreateTitle = function() end, CreateRadio = function(_, _, isSel, set, v) assert(type(isSel(v)) == "boolean"); w.pick = set end }
                gen(w, r)
            end
        end
    end
    widget = function(kind, name, parent, tpl)
        local w = { kind = kind, parent = parent, points = {}, kids = {}, shown = true, txt = "", scripts = {} }
        if parent and parent.kids then table.insert(parent.kids, w) end
        local m = {}
        function m:SetScript(e, f) self.scripts[e] = f end
        function m:GetScript(e) return self.scripts[e] end
        function m:HookScript(e, f) self.scripts[e] = f end
        function m:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
        function m:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
        function m:SetShown(v) assert(type(v) == "boolean", "SetShown needs a boolean"); if v then self:Show() else self:Hide() end end
        function m:IsShown() return self.shown end
        function m:SetText(t) self.txt = tostring(t); if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
        function m:GetText() return self.txt end
        function m:SetSize(a, b) self.w, self.h = a, b end
        function m:SetWidth(a) self.w = a end
        function m:SetHeight(a) self.h = a end
        function m:SetWordWrap(v) self.nowrap = not v end
        function m:GetFrameLevel() return 1 end
        function m:SetFontObject(o) self.font = type(o) == "table" and o.n or nil end
        function m:GetFrameStrata() return "MEDIUM" end
        function m:ClearAllPoints() self.points = {} end
        function m:SetAllPoints() self.points = { { "TOPLEFT", self.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", self.parent, "BOTTOMRIGHT", 0, 0 } } end
        function m:SetPoint(p, a, b, x, y)
            if type(a) ~= "table" then a, b, x, y = self.parent, p, a, b end
            for i = #self.points, 1, -1 do if self.points[i][1] == p then table.remove(self.points, i) end end
            table.insert(self.points, { p, a, b or p, x or 0, y or 0 })
        end
        function m:CreateTexture() return widget("Texture", nil, self) end
        function m:CreateFontString() return widget("FontString", nil, self) end
        function m:SetDataProvider(list)
            self.kids = {}
            local y = -5
            for _, d in ipairs(list) do
                local h = env.VIEW.extent(nil, d)
                env.VIEW.factory(function(t, init)
                    if y - h < -self.boxH then return end
                    local r = widget("Button", nil, self, templates and t ~= "Button" and t or nil)
                    r:SetPoint("TOPLEFT", 0, y); r:SetSize(self.boxW - 5, h)
                    init(r, d)
                end, d)
                y = y - h - 1
            end
        end
        function m:AddMessage() end
        function m:Clear() end
        function m:ForEachFrame(f) for _, k in ipairs(self.kids) do f(k) end end
        setmetatable(w, { __index = function(_, k)
            if m[k] then return m[k] end
            if type(k) == "string" and (k:match("^Set%u") or k:match("^Get%u") or k:match("^Enable%u") or k:match("^Register%u") or k:match("^Unregister%u")
                or k == "Raise" or k == "ClearFocus" or k == "StartMoving" or k == "StopMovingOrSizing") and k ~= "SetHeaderText" and k ~= "SetLabelFontColors" and k ~= "SetSlotQuality" then
                return function() end
            end
        end })
        if tpl == "WowScrollBoxList" then w.boxW, w.boxH = 276, 477 end
        if templates then build(w, tpl) end
        if name then env[name] = w end
        return w
    end
    env.CreateFrame = function(kind, name, parent, tpl)
        if tpl and not templates and tpl ~= "WowScrollBoxList" and tpl ~= "MinimalScrollBar" then error("no template") end
        return widget(kind, name, parent, tpl)
    end
    env.UIParent = widget("Frame"); env.UIParent.w, env.UIParent.h = 1920, 1080
    env.UISpecialFrames, env.SlashCmdList, env.tinsert = {}, {}, table.insert
    env.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
    env.GetLocale = function() return locale end
    env.GetTime = function() return now end
    env.time, env.date = os.time, os.date
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
    env.C_Timer = { After = function(_, f) timers[#timers + 1] = f end, NewTicker = function() return { Cancel = function() end } end }
    env.CreateDataProvider = function(t) return t end
    env.CreateScrollBoxListLinearView = function()
        local v = {}
        function v:SetElementExtentCalculator(f) self.extent = f end
        function v:SetElementFactory(f) self.factory = f end
        env.VIEW = v
        return v
    end
    env.ScrollUtil = { InitScrollBoxListWithScrollBar = function() end }
    env.UnitName = function() return "Bob" end
    env.UnitGUID = function() return "Player-2-BOB" end
    env.GetItemInfo = function(id) return "Lesser Magic Essence of the Eternal Night " .. id end
    env.C_Spell = { GetSpellDescription = function() return ("Permanently enchants a cloak to increase all resistances by five. "):rep(3) end }
    env.C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function() return 0 end }
    local ns = {}
    for _, f in ipairs({ "Core.lua", "UI.lua", "Minimap.lua" }) do
        local chunk = assert(loadfile(DIR .. "/" .. f)); setfenv(chunk, env); chunk("CrossRealmCrafters", ns)
    end
    env.CrossRealmCraftersDB = { chars = {}, cache = {} }
    ns.db = env.CrossRealmCraftersDB
    return env, ns, function(t) now = now + t end
end

-- y grows upwards; 0,0 is the bottom left of the window. Texts are measured by letters.
local function rect(w)
    if w.isRoot then return 0, 0, w.w, w.h end
    local l, r, b, t, cx, cy
    for _, p in ipairs(w.points) do
        local L, B, R, T = rect(p[2])
        local x = p[3]:find("LEFT") and L or p[3]:find("RIGHT") and R or (L + R) / 2
        local y = p[3]:find("TOP") and T or p[3]:find("BOTTOM") and B or (B + T) / 2
        x, y = x + p[4], y + p[5]
        if p[1]:find("LEFT") then l = x elseif p[1]:find("RIGHT") then r = x else cx = x end
        if p[1]:find("TOP") then t = y elseif p[1]:find("BOTTOM") then b = y elseif not cy then cy = y end
    end
    local ww, hh = w.w, w.h
    if w.kind == "FontString" then
        local lines, widest = 0, 0
        local room = (l and r and r - l) or ww
        for line in (w.txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n"):gmatch("(.-)\n") do
            -- letters as wide as in the game (measured on screenshots)
            local fo = w.font or ""
            local n = #(line:gsub("[\128-\191]", "")) * (fo:find("Small") and 6.3 or fo:find("Large") and 9.5 or 7.8)
            widest = math.max(widest, n)
            lines = lines + ((room and not w.nowrap) and math.max(1, math.ceil(n / room)) or 1)
        end
        ww, hh = room or widest, hh or 12 * lines
    end
    ww, hh = ww or (l and r and r - l) or 0, hh or (t and b and t - b) or 0
    if not l and not r then l = (cx or 0) - ww / 2 end
    l = l or r - ww; r = r or l + ww
    if not t and not b then t = (cy or 0) + hh / 2 end
    t = t or b + hh; b = b or t - hh
    return l, b, r, t
end

local function measure(env, where)
    local root, found = env.CrossRealmCraftersFrame, {}
    assert(root.shown, where .. ": window not shown")
    root.isRoot, root.h = true, H
    local W = root.w
    local function walk(w)
        for _, k in ipairs(w.kids) do
            if k.shown then
                local leaf = (k.kind == "FontString" and k.txt ~= "") or k.kind == "EditBox" or ((k.kind == "Button" or k.kind == "DropdownButton") and k.txt ~= "")
                if leaf then
                    assert(#k.points > 0, where .. ": without position: " .. k.txt)
                    local l, b, r, t = rect(k)
                    local name = ("%s: %s '%s' %d,%d-%d,%d"):format(where, k.kind, k.txt:sub(1, 50), l, b, r, t)
                    if l < 4 or b < 4 or r > W - 4 or t > H - 20 or r < l then error("FAIL outside the window: " .. name, 0) end
                    found[#found + 1] = { l, b, r, t, name, k }
                end
                if k.kind ~= "EditBox" then walk(k) end
            end
        end
    end
    walk(root)
    for i = 1, #found do for j = i + 1, #found do
        local a, b = found[i], found[j]
        if math.min(a[3], b[3]) - math.max(a[1], b[1]) > 1 and math.min(a[4], b[4]) - math.max(a[2], b[2]) > 1 then
            error("FAIL overlap: " .. a[5] .. "  /  " .. b[5], 0)
        end
        checks = checks + 1
    end end
    return #found
end

for _, locale in ipairs({ "enUS", "esES" }) do for _, templates in ipairs({ true, false }) do
    local env, ns, advance = newEnv(locale, templates)
    local id = locale .. (templates and " templates" or " plain")
    local long = "Enchant Two-Handed Weapon - Greater Impact of the Forgotten"
    local function recipes()
        local t = {}
        for i = 1, 60 do
            local reag = {}
            for k = 1, 8 do reag[k] = { 10000 + k, 20 } end
            t[i] = { id = i, cat = (i % 3) + 1, diff = i % 4, icon = 5, name = (i % 2 == 0 and long or "Rod ") .. i, reag = reag }
        end
        return t
    end
    local state = { status = "idle", n = 0, results = {} }
    ns.SearchState = function() return state end
    -- empty search
    ns.OpenFinder()
    measure(env, id .. " search, empty")
    env.CrossRealmCraftersFinder.msgs.scripts.OnClick(); measure(env, id .. " no messages")
    env.CrossRealmCraftersFinder.tabList.scripts.OnClick()
    -- the list of crafters for hire, with me in it
    for i = 1, 30 do ns.Receive(("N^-^1-A%d^w1^W^A^165:287:300:120:Leatherworking~333:300:300:99:Enchanting"):format(i), "Maximiliana Stormbringer" .. i, "GUILD") end
    ns.MyProfessions = function()
        local t = {}
        for i = 1, 6 do t[i] = { id = i, name = "Blacksmithing and more " .. i, on = i % 2 == 0, count = 5 } end
        return t
    end
    ns.FinderUpdate()
    assert(measure(env, id .. " crafter list") > 40)
    env.CrossRealmCraftersFinder.cards[1].whisper.scripts.OnClick()
    for i = 1, 25 do ns.ChatWith("Maximiliana Stormbringer" .. i).unread = i end
    ns.FinderUpdate()
    measure(env, id .. " conversation")
    local c = ns.Chats()[1]
    for i = 1, 40 do
        local l = { text = ("Hello, can you enchant this weapon for me please? "):rep(i % 4 + 1), out = i % 3 == 0, sys = i % 11 == 0, t = 1000 + i * 60, state = i % 9 == 0 and "failed" or i % 15 == 0 and "sending" or nil, why = "El juego no lo ha confirmado" }
        c.lines[i] = l
        ns.ChatUpdate(c, l)
    end
    ns.OpenChat(c)
    measure(env, id .. " conversation, long")
    for _ = 1, 25 do env.CrossRealmCraftersFinder.chat.scripts.OnMouseWheel(nil, 1); measure(env, id .. " conversation, scrolled") end
    env.CrossRealmCraftersFinder.tabList.scripts.OnClick()
    measure(env, id .. " list, with messages")
    -- search with many results
    local res = {}
    for i = 1, 30 do res[i] = { who = "Maximiliana Stormbringer" .. i, prof = "Profession number " .. (i % 15), ex = { long, "Rod " .. (i % 4) }, count = 120, cur = 300, max = 300, guid = "Player-1-A" .. i } end
    state = { status = "done", n = 30, results = res, text = "rod" }
    ns.FinderUpdate()
    assert(measure(env, id .. " search, results") > 40)
    for off = 1, 12 do
        env.CrossRealmCraftersFinder.scripts.OnMouseWheel(nil, -1)
        measure(env, id .. " search, scrolled " .. off)
    end
    state = { status = "noroute", n = 0, results = {} }
    ns.FinderUpdate(); measure(env, id .. " search, nowhere to ask")
    -- loading and failure (opaque panel: the recipe view under it is not measured)
    state = { status = "done", n = 30, results = res, text = "rod" }
    ns.LoadStart({ target = "Maximiliana Stormbringer", prof = "Leatherworking", skillLine = 165, step = ns.L.LOAD_ADDON:format("Maximiliana Stormbringer") })
    local F = env.CrossRealmCraftersFrame
    local function onlyLoader() F.list:Hide(); F.detail:Hide(); F.back:Hide() end
    onlyLoader(); measure(env, id .. " loading")
    ns.LoadProgress(3, 12); measure(env, id .. " loading, chunks")
    ns.LoadFail("Title", ns.L.FAIL_NOADDON:format("Maximiliana Stormbringer", "Leatherworking")); measure(env, id .. " failed")
    F.list:Show(); F.detail:Show(); F.back:Show()
    -- recipes, live and saved
    local data = { owner = "Maximiliana Stormbringer", name = "Leatherworking", id = 165, cur = 287, max = 300, cats = { "Armor", "Weapons and other long things", "Rods" }, recipes = recipes() }
    ns.ShowData("Maximiliana Stormbringer", data)
    assert(measure(env, id .. " recipes") > 20)
    data.notice = ns.L.NOTICE_CACHE:format("Maximiliana Stormbringer", "31/12/2026 23:59")
    ns.ShowData("Maximiliana Stormbringer", data)
    measure(env, id .. " recipes, saved data")
    ns.SetDifficulty(3); measure(env, id .. " recipes, filtered")
    env.CrossRealmCraftersSearchBox:SetText("zzzz"); measure(env, id .. " recipes, no match")
end end
print(("layout OK (%d pairs compared, 4 variants)"):format(checks))
