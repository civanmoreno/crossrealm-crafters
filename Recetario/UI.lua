-- Recetario: ventana de recetas, estilo minimalista oscuro (fondo opaco) con acentos dorados.
-- Todo dibujado con texturas de color (sin marcos de Blizzard); lista con ScrollBox.
local ADDON, ns = ...
local es = (GetLocale() or ""):sub(1, 2) == "es"
local T = es and {
    SEARCH = "Buscar receta, categoría o reactivo", ALL = "Todas", RECIPES = "%d de %d recetas", REAGENTS = "Reactivos", WHISPER = "Susurrar",
    LEVEL = "Nivel %d", EMPTY = "Sin resultados",
    DIFF = { [0] = "Óptima", "Media", "Fácil", "Trivial" },
} or {
    SEARCH = "Search recipe, category or reagent", ALL = "All", RECIPES = "%d of %d recipes", REAGENTS = "Reagents", WHISPER = "Whisper",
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
local state = { collapsed = {}, selected = nil, data = nil, owner = nil, query = "", diff = nil }

local function itemName(id)
    local n = (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)) or GetItemInfo(id)
    if type(n) == "table" then n = n.itemName end
    return n
end
local function itemIcon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or GetItemIcon(id)
end

--------------------------------------------------------------------------
-- Información del objeto resultante (líneas del tooltip del juego)
--------------------------------------------------------------------------
local infoCache = {}
local scanTip

local function rgb(c, default)
    if type(c) == "table" and c.r then return { c.r, c.g, c.b } end
    return default
end

local function pendingText(s)
    return s == nil or s == "" or (RETRIEVING_ITEM_INFO and s == RETRIEVING_ITEM_INFO)
end

-- Convierte TooltipData (C_TooltipInfo) en líneas {l, r, lc, rc}.
local function linesFromData(data)
    if type(data) ~= "table" then return nil end
    if TooltipUtil and TooltipUtil.SurfaceArgs then pcall(TooltipUtil.SurfaceArgs, data) end
    if type(data.lines) ~= "table" then return nil end
    local out = {}
    for _, ln in ipairs(data.lines) do
        if TooltipUtil and TooltipUtil.SurfaceArgs then pcall(TooltipUtil.SurfaceArgs, ln) end
        out[#out + 1] = { l = ln.leftText, r = ln.rightText, lc = rgb(ln.leftColor), rc = rgb(ln.rightColor) }
    end
    return out
end

-- Respaldo: GameTooltip oculto y lectura de sus líneas.
local function linesFromTooltip(setter)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "RecetarioScanTooltip", UIParent, "GameTooltipTemplate")
    end
    scanTip:SetOwner(UIParent, "ANCHOR_NONE")
    scanTip:ClearLines()
    if not pcall(setter, scanTip) then return nil end
    local out = {}
    for i = 1, scanTip:NumLines() do
        local L, R = _G["RecetarioScanTooltipTextLeft" .. i], _G["RecetarioScanTooltipTextRight" .. i]
        local l = L and L:GetText()
        local r = R and R:GetText()
        if r == "" then r = nil end
        local lr, lg, lb = 1, 1, 1
        if L and L.GetTextColor then lr, lg, lb = L:GetTextColor() end
        local rr, rg, rb = 1, 1, 1
        if R and R.GetTextColor then rr, rg, rb = R:GetTextColor() end
        out[#out + 1] = { l = l, r = r, lc = { lr, lg, lb }, rc = { rr, rg, rb } }
    end
    scanTip:Hide()
    return out
end

local function spellDescription(id)
    local desc
    if C_Spell and C_Spell.GetSpellDescription then desc = C_Spell.GetSpellDescription(id)
    elseif GetSpellDescription then desc = GetSpellDescription(id) end
    return desc
end

-- Devuelve (info, completo). info = { item = bool, link, name, color, lines = {...} }.
-- Solo se guarda en caché cuando está completo; si no, se reintenta al llegar los datos.
local function recipeInfo(r)
    if not r or not r.id then return nil, true end
    local c = infoCache[r.id]
    if c then return c, true end
    local info, complete = { lines = {} }, true
    local itemID, link
    if C_TradeSkillUI then
        if C_TradeSkillUI.GetRecipeOutputItemData then
            local ok, o = pcall(C_TradeSkillUI.GetRecipeOutputItemData, r.id)
            if ok and type(o) == "table" then itemID, link = o.itemID, o.hyperlink end
        end
        if not link and C_TradeSkillUI.GetRecipeItemLink then
            local ok, l = pcall(C_TradeSkillUI.GetRecipeItemLink, r.id)
            if ok and type(l) == "string" and l:find("item:", 1, true) then link = l end
        end
        if not itemID and C_TradeSkillUI.GetRecipeSchematic then
            local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, r.id, false)
            if ok and type(s) == "table" and s.outputItemID and s.outputItemID ~= 0 then itemID = s.outputItemID end
        end
    end
    if not link and itemID then link = "item:" .. itemID end
    if link then
        info.item, info.link, info.itemID = true, link, itemID
        local lines
        if C_TooltipInfo and C_TooltipInfo.GetRecipeResultItem then
            local ok, d = pcall(C_TooltipInfo.GetRecipeResultItem, r.id)
            if ok then lines = linesFromData(d) end
        end
        if (not lines or #lines == 0) and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
            local ok, d = pcall(C_TooltipInfo.GetHyperlink, link)
            if ok then lines = linesFromData(d) end
        end
        if not lines or #lines == 0 then
            lines = linesFromTooltip(function(t) t:SetHyperlink(link) end)
        end
        if lines and #lines > 0 and not pendingText(lines[1].l) then
            info.name = lines[1].l
            info.color = lines[1].lc
            for i = 2, #lines do
                if not pendingText(lines[i].l) or not pendingText(lines[i].r) then info.lines[#info.lines + 1] = lines[i] end
            end
        else
            complete = false
            local id = itemID or tonumber(link:match("item:(%d+)"))
            if id and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        end
    else
        -- encantamiento / receta sin objeto: descripción del hechizo
        local desc = spellDescription(r.id)
        if C_Spell and C_Spell.RequestLoadSpellData then C_Spell.RequestLoadSpellData(r.id) end
        if pendingText(desc) then
            complete = false
        else
            info.lines[1] = { l = desc, lc = { 1, 0.82, 0 } }
        end
    end
    if complete then infoCache[r.id] = info end
    return info, complete
end
ns.RecipeInfo = recipeInfo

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
    local searching = q ~= "" or state.diff ~= nil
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
        if match and state.diff ~= nil and (r.diff or 0) ~= state.diff then match = false end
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
            flat[#flat + 1] = { header = true, cat = ci, name = cname, collapsed = collapsed, n = #g }
            if not collapsed then
                for _, r in ipairs(g) do flat[#flat + 1] = { recipe = r } end
            end
        end
    end
    provider = CreateDataProvider(flat)
    view.scrollBox:SetDataProvider(provider)
    view.empty:SetShown(#flat == 0)
    frame.count:SetText(T.RECIPES:format(shown, #state.data.recipes))
    if frame.search and frame.search.clear then frame.search.clear:SetShown((state.query or "") ~= "") end
end

local INFO_W = 440 -- ancho del texto de información
local retries = 0

local function infoLine(d, i)
    local ln = d.infoLines[i]
    if not ln then
        ln = { l = fs(d.content, 14, TEXT), r = fs(d.content, 14, TEXT, "RIGHT") }
        ln.l:SetWidth(INFO_W)
        ln.l:SetWordWrap(true)
        d.infoLines[i] = ln
    end
    return ln
end

local refreshSoon
local function updateDetail()
    local d = frame.detail
    local r = state.selected
    d:SetShown(r ~= nil)
    if not r then return end
    d.icon:SetIcon((r.icon and r.icon ~= 0) and r.icon or QUESTION)
    local info, complete = recipeInfo(r)
    d.name:SetText((info and info.name) or r.name)
    local nc = info and info.color
    if nc then d.name:SetTextColor(nc[1], nc[2], nc[3]) else d.name:SetTextColor(1, 1, 1) end
    d.icon:SetEdge(nc and nc[1] or GOLD[1], nc and nc[2] or GOLD[2], nc and nc[3] or GOLD[3], nc and 0.8 or 0.30)
    local c = DIFF[r.diff] or DIFF[0]
    d.diff:SetText("● " .. (T.DIFF[r.diff] or T.DIFF[0]))
    d.diff:SetTextColor(c[1], c[2], c[3])
    -- líneas de información
    local y = 0
    local lines = info and info.lines or {}
    for i = 1, math.max(#lines, #d.infoLines) do
        local ln, data = d.infoLines[i], lines[i]
        if data then
            ln = infoLine(d, i)
            local lc = data.lc or TEXT
            ln.l:SetTextColor(lc[1], lc[2], lc[3])
            ln.l:SetWidth(data.r and INFO_W * 0.62 or INFO_W)
            ln.l:SetText(data.l or "")
            ln.l:ClearAllPoints()
            ln.l:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, -y)
            ln.l:Show()
            if data.r then
                local rc = data.rc or TEXT
                ln.r:SetTextColor(rc[1], rc[2], rc[3])
                ln.r:SetText(data.r)
                ln.r:ClearAllPoints()
                ln.r:SetPoint("TOPRIGHT", d.content, "TOPLEFT", INFO_W, -y)
                ln.r:Show()
            else
                ln.r:Hide()
            end
            local h = ln.l:GetStringHeight()
            if type(h) ~= "number" or h < 14 then h = 14 end
            y = y + h + 3
        elseif ln then
            ln.l:Hide(); ln.r:Hide()
        end
    end
    if #lines > 0 then y = y + 14 end
    d.header:ClearAllPoints()
    d.header:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, -y)
    d.header:SetText(#r.reag > 0 and upper(T.REAGENTS) or "")
    local total = y + ((#r.reag > 0) and (14 + 6 + #r.reag * 42) or 0)
    d.content:SetHeight(math.max(1, total))
    if d.shownRecipe ~= r then
        d.shownRecipe = r
        retries = 0
        d.scroll.target = 0
        d.scroll:SetScript("OnUpdate", nil)
        if d.scroll.SetVerticalScroll then d.scroll:SetVerticalScroll(0) end
    end
    if not complete then refreshSoon() end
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

-- Reintento por temporizador (por si el evento de carga no llega): máx. 6 veces.
refreshSoon = function()
    if retries >= 6 or not C_Timer then return end
    retries = retries + 1
    C_Timer.After(0.6, function()
        if frame and frame:IsShown() and state.selected then updateDetail() end
    end)
end

local function select_(r)
    state.selected = r
    updateDetail()
    if view then view.scrollBox:ForEachFrame(function(row) if row.Refresh then row:Refresh() end end) end
end

-- Una sola plantilla de fila para cabeceras y recetas (el ScrollBox reutiliza los frames).
local function buildRow(row)
    row.hl = rect(row, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.09)
    row.hl:SetPoint("TOPLEFT", 0, -1); row.hl:SetPoint("BOTTOMRIGHT", 0, 1)
    row.sel = rect(row, "BACKGROUND", GOLD[1], GOLD[2], GOLD[3], 0.10)
    row.sel:SetPoint("TOPLEFT", 0, -1); row.sel:SetPoint("BOTTOMRIGHT", 0, 1)
    row.selBar = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
    row.selBar:SetPoint("TOPLEFT", 0, -1); row.selBar:SetPoint("BOTTOMLEFT", 0, 1); row.selBar:SetWidth(2)
    -- receta: sangrada bajo su categoría, texto algo más pequeño y aire vertical
    row.icon = makeIcon(row, 22)
    row.icon:SetPoint("LEFT", 16, 0)
    row.text = fs(row, 12, TEXT)
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
    row.text:SetPoint("RIGHT", -24, 0)
    row.text:SetWordWrap(false)
    row.dot = rect(row, "ARTWORK", 1, 1, 1, 1)
    row.dot:SetSize(5, 5)
    row.dot:SetPoint("RIGHT", -12, 0)
    -- separador muy sutil entre recetas
    row.sep = rect(row, "ARTWORK", 1, 1, 1, 0.045)
    row.sep:SetHeight(1)
    row.sep:SetPoint("BOTTOMLEFT", 16, 0)
    row.sep:SetPoint("BOTTOMRIGHT", -8, 0)
    -- cabecera de categoría: pegada abajo, con espacio libre encima para separar grupos
    row.cat = fs(row, 11, GOLD)
    row.cat:SetPoint("BOTTOMLEFT", 8, 9)
    row.line = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.22)
    row.line:SetHeight(1)
    row.line:SetPoint("LEFT", row.cat, "RIGHT", 10, 0)
    row.line:SetPoint("RIGHT", -30, 0)
    row.sign = fs(row, 13, GOLD, "RIGHT")
    row.sign:SetPoint("BOTTOMRIGHT", -12, 8)
    row.hhl = rect(row, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.06)
    row.hhl:SetPoint("BOTTOMLEFT", 0, 2); row.hhl:SetPoint("BOTTOMRIGHT", 0, 2); row.hhl:SetHeight(24)
    function row:Refresh()
        if self.recipe then self.sel:SetShown(self.recipe == state.selected); self.selBar:SetShown(self.recipe == state.selected) end
    end
end

local function initItem(row, d)
    if not row.text then buildRow(row) end
    local isHeader = d.header and true or false
    row.icon:SetShown(not isHeader); row.text:SetShown(not isHeader); row.dot:SetShown(not isHeader)
    row.cat:SetShown(isHeader); row.line:SetShown(isHeader); row.sign:SetShown(isHeader)
    row.sep:SetShown(not isHeader)
    row.hl:SetShown(not isHeader); row.hhl:SetShown(isHeader)
    if isHeader then
        row.recipe = nil
        row.sel:Hide(); row.selBar:Hide()
        row.cat:SetText(upper(d.name) .. "  |cff8c8a82" .. (d.n or 0) .. "|r")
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
        local ci = infoCache[r.id]
        if ci and ci.color then row.icon:SetEdge(ci.color[1], ci.color[2], ci.color[3], 0.75) else row.icon:SetEdge(1, 1, 1, 0.12) end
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
    search:SetTextInsets(32, 28, 0, 0)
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
    local clear = CreateFrame("Button", nil, search)
    clear:SetSize(22, 22)
    clear:SetPoint("RIGHT", -4, 0)
    clear.label = fs(clear, 16, MUTED, "CENTER")
    clear.label:SetPoint("CENTER", 0, 1)
    clear.label:SetText("×")
    clear:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1) end)
    clear:SetScript("OnLeave", function(self) self.label:SetTextColor(MUTED[1], MUTED[2], MUTED[3]) end)
    clear:SetScript("OnClick", function() search:SetText(""); search:ClearFocus() end)
    clear:Hide()
    search.clear = clear

    -- filtros por dificultad (Todas / Óptima / Media / Fácil / Trivial)
    frame.chips = {}
    local function updateChips()
        for _, ch in ipairs(frame.chips) do
            local on = (state.diff == ch.value)
            local c = ch.color
            ch.bg:SetColorTexture(c[1], c[2], c[3], on and 0.20 or 0.05)
            for _, t in pairs(ch.edge) do t:SetColorTexture(c[1], c[2], c[3], on and 0.65 or 0.12) end
            ch.label:SetTextColor(on and 1 or c[1], on and 1 or c[2], on and 1 or c[3])
        end
    end
    frame.updateChips = updateChips
    local defs = { { nil, T.ALL, GOLD, 50 } }
    for i = 0, 3 do defs[#defs + 1] = { i, T.DIFF[i], DIFF[i], 58 } end
    local prev
    for _, df in ipairs(defs) do
        local ch = CreateFrame("Button", nil, frame)
        ch:SetSize(df[4], 22)
        if prev then ch:SetPoint("LEFT", prev, "RIGHT", 4, 0) else ch:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8) end
        ch.value, ch.color = df[1], df[3]
        ch.bg = rect(ch, "BACKGROUND", 1, 1, 1, 0.05); ch.bg:SetAllPoints()
        ch.edge = border(ch, 1, 1, 1, 0.12)
        ch.hl = rect(ch, "HIGHLIGHT", 1, 1, 1, 0.08); ch.hl:SetAllPoints()
        ch.label = fs(ch, 11, df[3], "CENTER"); ch.label:SetPoint("CENTER")
        ch.label:SetText(df[2])
        ch:SetScript("OnClick", function(self)
            state.diff = (state.diff == self.value) and nil or self.value
            updateChips()
            rebuildList()
        end)
        frame.chips[#frame.chips + 1] = ch
        prev = ch
    end
    updateChips()

    -- lista
    local scrollBox = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", 8, -152)
    scrollBox:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 318, 50)
    local scrollBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)
    local lv = CreateScrollBoxListLinearView()
    lv:SetElementExtentCalculator(function(_, d) return d.header and 40 or 34 end)
    lv:SetElementFactory(function(factory) factory("Button", initItem) end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, lv)
    pcall(function() scrollBox:SetPanExtent(64) end)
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
    d.name = fs(d, 22, { 1, 1, 1 })
    d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 16, -6)
    d.name:SetPoint("RIGHT", -28, 0)
    d.name:SetWordWrap(false)
    d.diff = fs(d, 12, TEXT)
    d.diff:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -6)
    -- icono del resultado: tooltip normal del juego
    d.icon:EnableMouse(true)
    d.icon:SetScript("OnEnter", function(self)
        local r = state.selected
        if not r then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local info = recipeInfo(r)
        local ok = false
        if info and info.link then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, info.link) end
        if not ok then pcall(GameTooltip.SetSpellByID, GameTooltip, r.id) end
        GameTooltip:Show()
    end)
    d.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- zona con scroll: información del objeto + reactivos
    d.scroll = CreateFrame("ScrollFrame", nil, d)
    d.scroll:SetPoint("TOPLEFT", d.icon, "BOTTOMLEFT", 0, -22)
    d.scroll:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -20, 12)
    d.content = CreateFrame("Frame", nil, d.scroll)
    d.content:SetSize(INFO_W + 20, 10)
    d.scroll:SetScrollChild(d.content)
    d.scroll:EnableMouseWheel(true)
    d.scroll.target = 0
    d.scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, d.content:GetHeight() - self:GetHeight())
        self.target = math.min(max, math.max(0, (self.target or 0) - delta * 48))
        self:SetScript("OnUpdate", function(sf, el)
            local cur = sf:GetVerticalScroll() or 0
            local nv = cur + (sf.target - cur) * math.min(1, (el or 0.016) * 14)
            if math.abs(sf.target - nv) < 0.5 then nv = sf.target; sf:SetScript("OnUpdate", nil) end
            sf:SetVerticalScroll(nv)
        end)
    end)
    d.infoLines = {}
    d.header = fs(d.content, 12, GOLD)
    d.header:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, 0)
    d.reagents = {}
    for i = 1, 8 do
        local line = CreateFrame("Frame", nil, d.content)
        line:SetHeight(42)
        line:SetPoint("TOPLEFT", d.header, "BOTTOMLEFT", 0, -6 - (i - 1) * 42)
        line:SetWidth(INFO_W)
        line.sep = rect(line, "ARTWORK", 1, 1, 1, 0.08)
        line.sep:SetPoint("BOTTOMLEFT"); line.sep:SetPoint("BOTTOMRIGHT"); line.sep:SetHeight(1)
        line.icon = makeIcon(line, 26)
        line.icon:SetPoint("LEFT", 0, 0)
        line.text = fs(line, 14, TEXT)
        line.text:SetPoint("LEFT", line.icon, "RIGHT", 12, 0)
        line.count = fs(line, 14, MUTED, "RIGHT")
        line.count:SetPoint("RIGHT", 0, 0)
        line.text:SetPoint("RIGHT", line.count, "LEFT", -10, 0)
        line:EnableMouse(true)
        line.hl = rect(line, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.07); line.hl:SetAllPoints()
        line:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then
                GameTooltip:SetItemByID(self.itemID)
            else
                GameTooltip:SetHyperlink("item:" .. self.itemID)
            end
            GameTooltip:Show()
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
    -- aviso de datos de caché / antiguos (naranja, junto al contador)
    frame.notice = fs(frame, 12, { 1, 0.65, 0.2 })
    frame.notice:SetPoint("LEFT", frame.count, "RIGHT", 24, 0)
    frame.notice:SetPoint("RIGHT", whisper, "LEFT", -14, 0)
    frame.notice:SetJustifyH("LEFT")
    frame.notice:SetWordWrap(false)
end

function ns.ShowData(sender, data)
    if not frame then createFrame() end
    local owner = data.owner or sender
    if ns.dlog then ns.dlog(("MUESTRA: jugador=%s GUID=%s profesión=%s id=%s recetas=%d"):format(tostring(owner), tostring(data.guid), tostring(data.name), tostring(data.id), #data.recipes)) end
    state.data, state.owner, state.query = data, sender, ""
    state.collapsed = {}
    state.diff = nil
    if frame.updateChips then frame.updateChips() end
    RecetarioSearchBox:SetText("")
    state.query = ""
    state.selected = data.recipes[1]
    local color = data.class and C_ClassColor and C_ClassColor.GetClassColor(data.class)
    frame.player:SetText(color and color:WrapTextInColorCode(owner) or owner)
    local meta = (data.level and data.level > 0) and T.LEVEL:format(data.level) or ""
    if data.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] then
        meta = meta .. (meta ~= "" and " · " or "") .. LOCALIZED_CLASS_NAMES_MALE[data.class]
    end
    -- reino de origen del dueño (realmID del GUID) y si coincide con el tuyo
    local okr, realmTxt = pcall(function() return ns.HomeRealmShort and data.guid and ns.HomeRealmShort(data.guid, true) end)
    if okr and realmTxt then meta = meta .. (meta ~= "" and "  ·  " or "") .. realmTxt end
    frame.meta:SetText(meta)
    frame.rankName:SetText(data.name or "")
    if data.cur and (data.max or 0) > 0 then
        frame.rank:SetText(data.cur .. " / " .. (data.max or 0))
        local frac = math.min(1, data.cur / math.max(1, data.max or 1))
        frame.bar.fill:SetWidth(math.max(1, 230 * frac))
        frame.bar.fill:Show()
    elseif data.rankName then
        -- enlace ajeno: solo se conoce el rango (por el spellID) y su máximo, no los puntos actuales
        frame.rank:SetText(data.rankName .. " · máx. " .. (data.max or 0))
        frame.bar.fill:Hide()
    else
        frame.rank:SetText("nivel desconocido")
        frame.bar.fill:Hide()
    end
    frame.notice:SetText(data.notice or "")
    frame.whisper:SetEnabled(sender ~= UnitName("player"))
    frame:Show()
    frame:Raise()
    rebuildList()
    updateDetail()
end

-- recargar nombres de objeto cuando el cliente los descargue
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
pcall(ev.RegisterEvent, ev, "ITEM_DATA_LOAD_RESULT")
pcall(ev.RegisterEvent, ev, "SPELL_DATA_LOAD_RESULT")
ev:SetScript("OnEvent", function()
    if frame and frame:IsShown() and state.selected then updateDetail() end
end)
