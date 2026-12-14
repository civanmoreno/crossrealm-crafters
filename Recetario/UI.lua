-- Recetario: ventana de recetas, estilo minimalista oscuro (fondo opaco) con acentos dorados.
-- Todo dibujado con texturas de color (sin marcos de Blizzard); lista con ScrollBox.
local ADDON, ns = ...
local es = (GetLocale() or ""):sub(1, 2) == "es"
local T = es and {
    SEARCH = "Buscar", RECIPES = "%d recetas", REAGENTS = "Reactivos", WHISPER = "Susurrar",
    LEVEL = "Nivel %d", EMPTY = "Sin resultados",
    DIFF = { [0] = "Óptima", "Media", "Fácil", "Trivial" },
} or {
    SEARCH = "Search", RECIPES = "%d recipes", REAGENTS = "Reagents", WHISPER = "Whisper",
    LEVEL = "Level %d", EMPTY = "No results",
    DIFF = { [0] = "Optimal", "Medium", "Easy", "Trivial" },
}
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- paleta (igual que maqueta/v3.html)
local GOLD = { 0.83, 0.71, 0.42 }
local MUTED = { 0.55, 0.54, 0.51 }
local TEXT = { 0.91, 0.90, 0.87 }
-- dificultad: naranja, amarillo, verde, gris
local DIFF = {
    [0] = { 1, 0.54, 0.30 }, [1] = { 0.95, 0.83, 0.29 }, [2] = { 0.37, 0.75, 0.42 }, [3] = { 0.48, 0.48, 0.48 },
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
-- Utilidades de dibujo
--------------------------------------------------------------------------
local function fs(parent, size, col, justify, layer)
    local f = parent:CreateFontString(nil, layer or "OVERLAY")
    f:SetFont(FONT, size, "")
    if col then f:SetTextColor(col[1], col[2], col[3]) end
    f:SetJustifyH(justify or "LEFT")
    return f
end

local function rect(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

-- borde de 1 px con cuatro texturas
local function border(parent, r, g, b, a)
    local e = {}
    e.t = rect(parent, "BORDER", r, g, b, a); e.t:SetPoint("TOPLEFT"); e.t:SetPoint("TOPRIGHT"); e.t:SetHeight(1)
    e.b = rect(parent, "BORDER", r, g, b, a); e.b:SetPoint("BOTTOMLEFT"); e.b:SetPoint("BOTTOMRIGHT"); e.b:SetHeight(1)
    e.l = rect(parent, "BORDER", r, g, b, a); e.l:SetPoint("TOPLEFT"); e.l:SetPoint("BOTTOMLEFT"); e.l:SetWidth(1)
    e.r = rect(parent, "BORDER", r, g, b, a); e.r:SetPoint("TOPRIGHT"); e.r:SetPoint("BOTTOMRIGHT"); e.r:SetWidth(1)
    return e
end

-- icono con marco fino
local function makeIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.bg = rect(f, "BACKGROUND", 1, 1, 1, 0.05)
    f.bg:SetAllPoints()
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.edge = border(f, 1, 1, 1, 0.12)
    function f:SetIcon(tex) self.tex:SetTexture(tex or QUESTION) end
    function f:SetEdge(r, g, b, a)
        for _, t in pairs(self.edge) do t:SetColorTexture(r, g, b, a) end
    end
    return f
end

local UP = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü" }
local function upper(s)
    return (s:upper():gsub("[\195][\128-\191]", function(c) return UP[c:lower()] or c end))
end

--------------------------------------------------------------------------
-- Lista
--------------------------------------------------------------------------
local function rebuildList()
    if not frame or not state.data then return end
    local q = strtrim(state.query):lower():gsub("%s+", "")
    local searching = q ~= ""
    local function has(s) return s and s:lower():gsub("%s+", ""):find(q, 1, true) end
    local groups, shown = {}, 0
    for _, r in ipairs(state.data.recipes) do
        local match = not searching or has(r.name)
        if not match then match = has(state.data.cats[r.cat]) end
        if not match then
            for _, x in ipairs(r.reag) do
                if has(itemName(x[1])) then match = true; break end
            end
        end
        if match then
            groups[r.cat] = groups[r.cat] or {}
            table.insert(groups[r.cat], r)
            shown = shown + 1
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
    frame.count:SetText(T.RECIPES:format(shown))
end

local function updateDetail()
    local d = frame.detail
    local r = state.selected
    d:SetShown(r ~= nil)
    if not r then return end
    d.icon:SetIcon((r.icon and r.icon ~= 0) and r.icon or QUESTION)
    d.name:SetText(r.name)
    local c = DIFF[r.diff] or DIFF[0]
    d.diff:SetText("● " .. (T.DIFF[r.diff] or T.DIFF[0]))
    d.diff:SetTextColor(c[1], c[2], c[3])
    d.header:SetText(#r.reag > 0 and upper(T.REAGENTS) or "")
    for i = 1, 8 do
        local line = d.reagents[i]
        local x = r.reag[i]
        if x then
            line.itemID = x[1]
            line.icon:SetIcon(itemIcon(x[1]))
            line.count:SetText(x[2] .. "×")
            local n, q = itemName(x[1]), nil
            if C_Item and C_Item.GetItemQualityByID then q = C_Item.GetItemQualityByID(x[1]) end
            line.text:SetText(n or ("item:" .. x[1]))
            local col = q and q > 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
            if col then line.text:SetTextColor(col.r, col.g, col.b) else line.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3]) end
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

-- Una sola plantilla de fila para cabeceras y recetas (el ScrollBox reutiliza los frames).
local function buildRow(row)
    row.hl = rect(row, "HIGHLIGHT", 1, 1, 1, 0.04)
    row.hl:SetPoint("TOPLEFT", 0, -1); row.hl:SetPoint("BOTTOMRIGHT", 0, 1)
    row.sel = rect(row, "BACKGROUND", GOLD[1], GOLD[2], GOLD[3], 0.10)
    row.sel:SetPoint("TOPLEFT", 0, -1); row.sel:SetPoint("BOTTOMRIGHT", 0, 1)
    row.selBar = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
    row.selBar:SetPoint("TOPLEFT", 0, -1); row.selBar:SetPoint("BOTTOMLEFT", 0, 1); row.selBar:SetWidth(2)
    row.icon = makeIcon(row, 24)
    row.icon:SetPoint("LEFT", 10, 0)
    row.text = fs(row, 13, TEXT)
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
    row.text:SetPoint("RIGHT", -22, 0)
    row.text:SetWordWrap(false)
    row.dot = rect(row, "ARTWORK", 1, 1, 1, 1)
    row.dot:SetSize(6, 6)
    row.dot:SetPoint("RIGHT", -10, 0)
    row.cat = fs(row, 11, GOLD)
    row.cat:SetPoint("LEFT", 6, -2)
    row.line = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.18)
    row.line:SetHeight(1)
    row.line:SetPoint("LEFT", row.cat, "RIGHT", 8, 0)
    row.line:SetPoint("RIGHT", -34, 0)
    row.sign = fs(row, 12, GOLD, "RIGHT")
    row.sign:SetPoint("RIGHT", -10, -2)
    function row:Refresh()
        if self.recipe then self.sel:SetShown(self.recipe == state.selected); self.selBar:SetShown(self.recipe == state.selected) end
    end
end

local function initItem(row, d)
    if not row.text then buildRow(row) end
    local isHeader = d.header and true or false
    row.icon:SetShown(not isHeader); row.text:SetShown(not isHeader); row.dot:SetShown(not isHeader)
    row.cat:SetShown(isHeader); row.line:SetShown(isHeader); row.sign:SetShown(isHeader)
    row.hl:SetShown(true)
    if isHeader then
        row.recipe = nil
        row.sel:Hide(); row.selBar:Hide()
        row.cat:SetText(upper(d.name))
        row.sign:SetText(d.collapsed and "+" or "–")
        row:SetScript("OnClick", function()
            state.collapsed[d.cat] = not state.collapsed[d.cat]
            rebuildList()
        end)
    else
        local r = d.recipe
        row.recipe = r
        row.text:SetText(r.name)
        local c = DIFF[r.diff] or DIFF[0]
        row.text:SetTextColor(c[1], c[2], c[3])
        row.dot:SetColorTexture(c[1], c[2], c[3], 1)
        row.icon:SetIcon((r.icon and r.icon ~= 0) and r.icon or QUESTION)
        row:SetScript("OnClick", function() select_(r) end)
        row:Refresh()
    end
end

--------------------------------------------------------------------------
-- Ventana
--------------------------------------------------------------------------
local function createFrame()
    frame = CreateFrame("Frame", "RecetarioFrame", UIParent)
    frame:SetSize(820, 560)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    tinsert(UISpecialFrames, "RecetarioFrame")

    -- fondo sólido y borde dorado muy sutil
    local bg = rect(frame, "BACKGROUND", 0.055, 0.055, 0.067, 1)
    bg:SetAllPoints()
    border(frame, GOLD[1], GOLD[2], GOLD[3], 0.20)

    -- cabecera: jugador a la izquierda; profesión + barra fina a la derecha
    frame.player = fs(frame, 18, { 1, 1, 1 })
    frame.player:SetPoint("TOPLEFT", 22, -18)
    frame.meta = fs(frame, 12, MUTED)
    frame.meta:SetPoint("TOPLEFT", frame.player, "BOTTOMLEFT", 0, -4)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -14, -16)
    close.hl = rect(close, "HIGHLIGHT", 1, 1, 1, 0.07)
    close.hl:SetAllPoints()
    for _, ang in ipairs({ 45, -45 }) do
        local l = rect(close, "ARTWORK", MUTED[1], MUTED[2], MUTED[3], 1)
        l:SetSize(13, 1.5)
        l:SetPoint("CENTER")
        if l.SetRotation then l:SetRotation(math.rad(ang)) end
    end
    close:SetScript("OnClick", function() frame:Hide() end)

    local bar = CreateFrame("Frame", nil, frame)
    bar:SetSize(230, 3)
    bar:SetPoint("TOPRIGHT", close, "TOPLEFT", -16, -21)
    local barBg = rect(bar, "BACKGROUND", 1, 1, 1, 0.08)
    barBg:SetAllPoints()
    bar.fill = rect(bar, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
    bar.fill:SetPoint("TOPLEFT"); bar.fill:SetPoint("BOTTOMLEFT")
    bar.fill:SetWidth(1)
    frame.bar = bar
    frame.rankName = fs(frame, 12, MUTED)
    frame.rankName:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 6)
    frame.rank = fs(frame, 12, GOLD, "RIGHT")
    frame.rank:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 6)

    -- separadores
    local top = rect(frame, "ARTWORK", 1, 1, 1, 0.08)
    top:SetPoint("TOPLEFT", 0, -64); top:SetPoint("TOPRIGHT", 0, -64); top:SetHeight(1)
    local foot = rect(frame, "ARTWORK", 1, 1, 1, 0.08)
    foot:SetPoint("BOTTOMLEFT", 0, 42); foot:SetPoint("BOTTOMRIGHT", 0, 42); foot:SetHeight(1)
    local mid = rect(frame, "ARTWORK", 1, 1, 1, 0.08)
    mid:SetPoint("TOPLEFT", 330, -65); mid:SetPoint("BOTTOMLEFT", 330, 43); mid:SetWidth(1)

    -- buscador discreto
    local search = CreateFrame("EditBox", "RecetarioSearchBox", frame)
    search:SetSize(298, 30)
    search:SetPoint("TOPLEFT", 16, -78)
    search:SetAutoFocus(false)
    search:SetFont(FONT, 13, "")
    search:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    search:SetTextInsets(32, 10, 0, 0)
    search:SetMaxLetters(60)
    search.bg = rect(search, "BACKGROUND", 1, 1, 1, 0.05)
    search.bg:SetAllPoints()
    search.edge = border(search, GOLD[1], GOLD[2], GOLD[3], 0)
    local mag = search:CreateTexture(nil, "ARTWORK")
    mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    mag:SetSize(14, 14)
    mag:SetPoint("LEFT", 10, 0)
    mag:SetVertexColor(0.9, 0.9, 0.9)
    mag:SetAlpha(0.5)
    search.placeholder = fs(search, 13, MUTED)
    search.placeholder:SetPoint("LEFT", 32, 0)
    search.placeholder:SetText(T.SEARCH)
    local function setEdge(a) for _, t in pairs(search.edge) do t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], a) end end
    search:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        self.placeholder:SetShown(text == "")
        if text ~= state.query then
            state.query = text
            rebuildList()
        end
    end)
    search:SetScript("OnEscapePressed", function(self)
        if (self:GetText() or "") ~= "" then self:SetText("") end
        self:ClearFocus()
    end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEditFocusGained", function() setEdge(0.30) end)
    search:SetScript("OnEditFocusLost", function() setEdge(0) end)
    frame.search = search

    -- lista
    local scrollBox = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", 8, -118)
    scrollBox:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 318, 50)
    local scrollBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)
    local lv = CreateScrollBoxListLinearView()
    lv:SetElementExtentCalculator(function(_, d) return d.header and 30 or 32 end)
    lv:SetElementFactory(function(factory) factory("Button", initItem) end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, lv)
    view = { scrollBox = scrollBox }
    view.empty = fs(frame, 13, MUTED, "CENTER")
    view.empty:SetPoint("CENTER", scrollBox)
    view.empty:SetText(T.EMPTY)
    view.empty:Hide()

    -- detalle
    local d = CreateFrame("Frame", nil, frame)
    d:SetPoint("TOPLEFT", 331, -65)
    d:SetPoint("BOTTOMRIGHT", -1, 43)
    -- fondo sólido algo más claro que la lista
    d.bg = rect(d, "BACKGROUND", 0.075, 0.075, 0.09, 1)
    d.bg:SetAllPoints()
    d.icon = makeIcon(d, 56)
    d.icon:SetPoint("TOPLEFT", 28, -24)
    d.icon:SetEdge(GOLD[1], GOLD[2], GOLD[3], 0.30)
    d.name = fs(d, 21, { 1, 1, 1 })
    d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 16, -6)
    d.name:SetPoint("RIGHT", -28, 0)
    d.name:SetWordWrap(false)
    d.diff = fs(d, 12, TEXT)
    d.diff:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -6)
    d.header = fs(d, 11, GOLD)
    d.header:SetPoint("TOPLEFT", d.icon, "BOTTOMLEFT", 0, -30)
    d.reagents = {}
    for i = 1, 8 do
        local line = CreateFrame("Frame", nil, d)
        line:SetHeight(42)
        line:SetPoint("TOPLEFT", d.header, "BOTTOMLEFT", 0, -6 - (i - 1) * 42)
        line:SetPoint("RIGHT", d, "RIGHT", -28, 0)
        line.sep = rect(line, "ARTWORK", 1, 1, 1, 0.08)
        line.sep:SetPoint("BOTTOMLEFT"); line.sep:SetPoint("BOTTOMRIGHT"); line.sep:SetHeight(1)
        line.icon = makeIcon(line, 26)
        line.icon:SetPoint("LEFT", 0, 0)
        line.text = fs(line, 13, TEXT)
        line.text:SetPoint("LEFT", line.icon, "RIGHT", 12, 0)
        line.count = fs(line, 13, MUTED, "RIGHT")
        line.count:SetPoint("RIGHT", 0, 0)
        line.text:SetPoint("RIGHT", line.count, "LEFT", -10, 0)
        line:EnableMouse(true)
        line:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
        end)
        line:SetScript("OnLeave", function() GameTooltip:Hide() end)
        d.reagents[i] = line
    end
    frame.detail = d

    -- pie
    frame.count = fs(frame, 12, MUTED)
    frame.count:SetPoint("BOTTOMLEFT", 22, 15)
    local whisper = CreateFrame("Button", nil, frame)
    whisper:SetSize(96, 26)
    whisper:SetPoint("BOTTOMRIGHT", -18, 8)
    whisper.hl = rect(whisper, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.12)
    whisper.hl:SetAllPoints()
    whisper.edge = border(whisper, GOLD[1], GOLD[2], GOLD[3], 0.30)
    whisper.label = fs(whisper, 12, GOLD, "CENTER")
    whisper.label:SetPoint("CENTER")
    whisper.label:SetText(T.WHISPER)
    whisper:SetScript("OnClick", function()
        if state.owner then ChatFrame_OpenChat("/w " .. state.owner .. " ") end
    end)
    function whisper:SetEnabled(on)
        self:EnableMouse(on)
        self:SetAlpha(on and 1 or 0.35)
    end
    frame.whisper = whisper
end

function ns.ShowData(sender, data)
    if not frame then createFrame() end
    local owner = data.owner or sender
    state.data, state.owner, state.query = data, sender, ""
    state.collapsed = {}
    RecetarioSearchBox:SetText("")
    state.query = ""
    state.selected = data.recipes[1]
    local color = data.class and C_ClassColor and C_ClassColor.GetClassColor(data.class)
    frame.player:SetText(color and color:WrapTextInColorCode(owner) or owner)
    local meta = (data.level and data.level > 0) and T.LEVEL:format(data.level) or ""
    if data.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] then
        meta = meta .. (meta ~= "" and " · " or "") .. LOCALIZED_CLASS_NAMES_MALE[data.class]
    end
    frame.meta:SetText(meta)
    frame.rankName:SetText(data.name or "")
    frame.rank:SetText((data.cur or 0) .. " / " .. (data.max or 0))
    local frac = math.min(1, (data.cur or 0) / math.max(1, data.max or 1))
    frame.bar.fill:SetWidth(math.max(1, 230 * frac))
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
