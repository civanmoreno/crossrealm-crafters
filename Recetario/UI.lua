-- Recetario: ventana de recetas con plantillas nativas de Blizzard.
local ADDON, ns = ...
local es = (GetLocale() or ""):sub(1, 2) == "es"
local T = es and {
    SEARCH = "Buscar", RECIPES = "%d recetas", REAGENTS = "Reactivos:", WHISPER = "Susurrar", CLOSE = "Cerrar",
    TITLE = "%s de %s", LEVEL = "Nivel %d", EMPTY = "Sin resultados",
    DIFF = { [0] = "Óptima", "Media", "Fácil", "Trivial" },
} or {
    SEARCH = "Search", RECIPES = "%d recipes", REAGENTS = "Reagents:", WHISPER = "Whisper", CLOSE = "Close",
    TITLE = "%s (%s)", LEVEL = "Level %d", EMPTY = "No results",
    DIFF = { [0] = "Optimal", "Medium", "Easy", "Trivial" },
}
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

-- colores de dificultad (naranja, amarillo, verde, gris)
local DIFF = {
    [0] = { 1, 0.5, 0.25 }, [1] = { 1, 1, 0 }, [2] = { 0.25, 0.75, 0.25 }, [3] = { 0.5, 0.5, 0.5 },
}

local frame, view, provider
local state = { collapsed = {}, selected = nil, data = nil, owner = nil, query = "" }

local function itemName(id)
    local n = (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)) or GetItemInfo(id)
    if type(n) == "table" then n = n.itemName end
    return n
end
local function itemIcon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or GetItemIcon(id)
end

--------------------------------------------------------------------------
-- Lista
--------------------------------------------------------------------------
local function rebuildList()
    if not frame or not state.data then return end
    local q = strtrim(state.query):lower()
    local searching = q ~= ""
    local groups = {}
    for _, r in ipairs(state.data.recipes) do
        local match = not searching or r.name:lower():find(q, 1, true)
        if not match then
            local cn = state.data.cats[r.cat]
            if cn and cn:lower():find(q, 1, true) then match = true end
        end
        if not match then
            for _, x in ipairs(r.reag) do
                local n = itemName(x[1])
                if n and n:lower():find(q, 1, true) then match = true; break end
            end
        end
        if match then
            groups[r.cat] = groups[r.cat] or {}
            table.insert(groups[r.cat], r)
        end
    end
    local flat = {}
    for ci, cname in ipairs(state.data.cats) do
        local g = groups[ci]
        if g then
            local collapsed = state.collapsed[ci] and not searching
            flat[#flat + 1] = { header = true, cat = ci, name = cname, collapsed = collapsed }
            if not collapsed then
                for _, r in ipairs(g) do flat[#flat + 1] = { recipe = r } end
            end
        end
    end
    provider = CreateDataProvider(flat)
    view.scrollBox:SetDataProvider(provider)
    view.empty:SetShown(#flat == 0)
end

local function updateDetail()
    local d = frame.detail
    local r = state.selected
    d:SetShown(r ~= nil)
    if not r then return end
    d.icon:SetTexture((r.icon and r.icon ~= 0) and r.icon or QUESTION)
    d.name:SetText(r.name)
    local c = DIFF[r.diff] or DIFF[0]
    d.name:SetTextColor(1, 1, 1)
    d.diff:SetText(T.DIFF[r.diff] or "")
    d.diff:SetTextColor(c[1], c[2], c[3])
    d.header:SetText(#r.reag > 0 and T.REAGENTS or "")
    for i = 1, 8 do
        local line = d.reagents[i]
        local x = r.reag[i]
        if x then
            line.itemID = x[1]
            line.icon:SetTexture(itemIcon(x[1]) or QUESTION)
            line.count:SetText(x[2] > 1 and x[2] or "")
            line.text:SetText(itemName(x[1]) or ("item:" .. x[1]))
            line:Show()
        else
            line:Hide()
        end
    end
end

local function select_(r)
    state.selected = r
    updateDetail()
    if view then view.scrollBox:ForEachFrame(function(row) if row.Refresh then row:Refresh() end end) end
end

local function initHeader(button, d)
    if button.RankBar then button.RankBar:Hide() end
    if button.SetHeaderText then button:SetHeaderText(d.name)
    elseif button.ButtonText then button.ButtonText:SetText(d.name) end
    if button.UpdateCollapsedState then button:UpdateCollapsedState(d.collapsed) end
    button:SetScript("OnClick", function()
        state.collapsed[d.cat] = not state.collapsed[d.cat]
        rebuildList()
    end)
end

local function initRow(row, d)
    if not row.text then
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", 18, 0)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightLeft")
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetPoint("RIGHT", -4, 0)
        row.text:SetWordWrap(false)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.sel = row:CreateTexture(nil, "BACKGROUND")
        row.sel:SetAllPoints()
        row.sel:SetColorTexture(1, 1, 1, 0.15)
        function row:Refresh()
            self.sel:SetShown(self.recipe == state.selected)
        end
    end
    local r = d.recipe
    row.recipe = r
    row.icon:SetTexture((r.icon and r.icon ~= 0) and r.icon or QUESTION)
    row.text:SetText(r.name)
    local c = DIFF[r.diff] or DIFF[0]
    row.text:SetTextColor(c[1], c[2], c[3])
    row:SetScript("OnClick", function() select_(r) end)
    row:Refresh()
end

--------------------------------------------------------------------------
-- Ventana
--------------------------------------------------------------------------
local function createFrame()
    frame = CreateFrame("Frame", "RecetarioFrame", UIParent, "ButtonFrameTemplate")
    frame:SetSize(760, 520)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(frame) end
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(frame) end
    tinsert(UISpecialFrames, "RecetarioFrame")

    local inset = frame.Inset
    inset:ClearAllPoints()
    inset:SetPoint("TOPLEFT", 8, -62)
    inset:SetPoint("BOTTOMRIGHT", -8, 34)

    -- cabecera: jugador y barra de habilidad
    frame.player = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.player:SetPoint("TOPLEFT", 16, -30)
    frame.meta = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.meta:SetPoint("TOPLEFT", frame.player, "BOTTOMLEFT", 0, -3)
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetSize(240, 14)
    bar:SetPoint("TOPRIGHT", -18, -36)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.1, 0.55, 0.15)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.6)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    frame.bar = bar
    frame.rankName = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.rankName:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 3)

    -- panel izquierdo: buscador + lista
    local left = CreateFrame("Frame", nil, inset)
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(340)

    local search = CreateFrame("EditBox", "RecetarioSearchBox", left, "SearchBoxTemplate")
    search:SetPoint("TOPLEFT", 12, -8)
    search:SetPoint("TOPRIGHT", -8, -8)
    search:SetHeight(20)
    if search.Instructions then search.Instructions:SetText(T.SEARCH) end
    search:HookScript("OnTextChanged", function(self)
        state.query = self:GetText() or ""
        rebuildList()
    end)

    local scrollBox = CreateFrame("Frame", nil, left, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", 6, -34)
    scrollBox:SetPoint("BOTTOMRIGHT", -22, 6)
    local scrollBar = CreateFrame("EventFrame", nil, left, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)
    local lv = CreateScrollBoxListLinearView()
    lv:SetElementExtentCalculator(function(_, d) return d.header and 24 or 22 end)
    lv:SetElementFactory(function(factory, d)
        if d.header then
            factory("ProfessionsRecipeListCategoryTemplate", initHeader)
        else
            factory("Button", initRow)
        end
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, lv)
    view = { scrollBox = scrollBox }
    view.empty = left:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    view.empty:SetPoint("CENTER", scrollBox)
    view.empty:SetText(T.EMPTY)
    view.empty:Hide()

    -- panel derecho: detalle
    local d = CreateFrame("Frame", nil, inset)
    d:SetPoint("TOPLEFT", left, "TOPRIGHT", 6, 0)
    d:SetPoint("BOTTOMRIGHT", 0, 0)
    d.icon = d:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(40, 40)
    d.icon:SetPoint("TOPLEFT", 12, -12)
    d.border = d:CreateTexture(nil, "OVERLAY")
    d.border:SetAtlas("Professions-Slot-Frame")
    d.border:SetPoint("TOPLEFT", d.icon, "TOPLEFT")
    d.border:SetPoint("BOTTOMRIGHT", d.icon, "BOTTOMRIGHT", 1, -1)
    d.name = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    d.name:SetPoint("LEFT", d.icon, "RIGHT", 10, 0)
    d.name:SetPoint("RIGHT", -10, 0)
    d.name:SetJustifyH("LEFT")
    d.name:ClearAllPoints()
    d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 10, -2)
    d.name:SetPoint("RIGHT", -10, 0)
    d.diff = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.diff:SetPoint("BOTTOMLEFT", d.icon, "BOTTOMRIGHT", 10, 2)
    d.header = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    d.header:SetPoint("TOPLEFT", d.icon, "BOTTOMLEFT", 0, -18)
    d.reagents = {}
    for i = 1, 8 do
        local line = CreateFrame("Frame", nil, d)
        line:SetSize(260, 26)
        line:SetPoint("TOPLEFT", d.header, "BOTTOMLEFT", 0, -6 - (i - 1) * 28)
        line.icon = line:CreateTexture(nil, "ARTWORK")
        line.icon:SetSize(24, 24)
        line.icon:SetPoint("LEFT")
        line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        line.count = line:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        line.count:SetPoint("BOTTOMRIGHT", line.icon, "BOTTOMRIGHT", -1, 1)
        line.text:SetPoint("LEFT", line.icon, "RIGHT", 8, 0)
        line:EnableMouse(true)
        line:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
        end)
        line:SetScript("OnLeave", GameTooltip_Hide)
        d.reagents[i] = line
    end
    frame.detail = d

    -- botones inferiores
    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(96, 22)
    close:SetPoint("BOTTOMRIGHT", -8, 8)
    close:SetText(T.CLOSE)
    close:SetScript("OnClick", function() frame:Hide() end)
    local whisper = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    whisper:SetSize(96, 22)
    whisper:SetPoint("RIGHT", close, "LEFT", -4, 0)
    whisper:SetText(T.WHISPER)
    whisper:SetScript("OnClick", function()
        if state.owner then ChatFrame_OpenChat("/w " .. state.owner .. " ") end
    end)
    frame.count = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.count:SetPoint("BOTTOMLEFT", 14, 14)
    frame.whisper = whisper
end

local function setTitle(text)
    if frame.SetTitle then frame:SetTitle(text)
    elseif frame.TitleContainer and frame.TitleContainer.TitleText then frame.TitleContainer.TitleText:SetText(text)
    elseif frame.TitleText then frame.TitleText:SetText(text) end
end

function ns.ShowData(sender, data)
    if not frame then createFrame() end
    local owner = data.owner or sender
    state.data, state.owner, state.query = data, sender, ""
    state.collapsed = {}
    RecetarioSearchBox:SetText("")
    state.selected = data.recipes[1]
    setTitle(T.TITLE:format(data.name or "?", owner))
    local color = data.class and C_ClassColor and C_ClassColor.GetClassColor(data.class)
    frame.player:SetText(color and color:WrapTextInColorCode(owner) or owner)
    local meta = (data.level and data.level > 0) and T.LEVEL:format(data.level) or ""
    if data.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] then
        meta = meta .. " · " .. LOCALIZED_CLASS_NAMES_MALE[data.class]
    end
    frame.meta:SetText(meta)
    frame:SetClampedToScreen(true)
    frame.rankName:SetText(data.name or "")
    frame.bar:SetMinMaxValues(0, math.max(1, data.max or 1))
    frame.bar:SetValue(data.cur or 0)
    frame.bar.text:SetText((data.cur or 0) .. " / " .. (data.max or 0))
    frame.count:SetText(T.RECIPES:format(#data.recipes))
    frame.whisper:SetEnabled(sender ~= UnitName("player"))
    frame:Show()
    frame:Raise()
    rebuildList()
    updateDetail()
end

-- recargar nombres de objeto cuando el cliente los descargue
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function()
    if frame and frame:IsShown() and state.selected then updateDetail() end
end)
