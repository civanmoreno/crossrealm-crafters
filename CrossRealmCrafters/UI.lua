-- CrossRealm Crafters: recipe window. Modern minimalist style (variant C of maqueta/index.html): solid near-black
-- background, hairline borders, cyan accent, flat rows/pills, own dark tooltip.
-- Everything is drawn with colored textures (no Blizzard frames); the list uses a ScrollBox.
-- Layout: header (player | profession) · left column (search, filters, list)
-- · right panel (item card, information, reagents) · footer (counter and actions).
local ADDON, ns = ...
local es = (GetLocale() or ""):sub(1, 2) == "es"
local T = es and {
    SEARCH = "Buscar receta, categoría o reactivo", ALL = "Todas", RECIPES = "%d de %d recetas", REAGENTS = "Reactivos", WHISPER = "Susurrar",
    LEVEL = "Nivel %d", EMPTY = "Ninguna receta coincide.\nPrueba con menos letras o quita los filtros.", INFO = "Información", NREAG = "%d reactivos", ONEREAG = "1 reactivo",
    COLLAPSE = "Plegar todo", EXPAND = "Desplegar todo", MAX = "máx.", UNKNOWN = "nivel desconocido",
    DIFF = { [0] = "Óptima", "Media", "Fácil", "Trivial" },
    LOADING = "Cargando recetas", WAITING = "Esperando respuesta… %d s", CHUNKS = "Trozos recibidos: %d de %d",
    CANCEL = "Cancelar", RETRY = "Reintentar", CLOSE = "Cerrar",
    FIND = "Buscar artesanos", FTITLE = "Buscar artesanos",
    FSUB = "Escribe una profesión o un objeto («encantamiento», «capa»). Se pregunta en vivo a los jugadores conectados con CrossRealm Crafters.",
    FPLACE = "Profesión, objeto o receta", FGO = "Buscar", FBACK = "Volver a las recetas",
    FSEARCHING = "Buscando… %d respuestas", FSEARCHING1 = "Buscando… 1 respuesta", FFOUND = "%d artesanos encontrados",
    FFOUND1 = "1 artesano encontrado", FIDLE = "Empieza a escribir (2 letras o más) y los resultados aparecen solos.",
    FSHORT = "Escribe al menos 2 letras.", FCOOL = "Espera unos segundos entre búsquedas.",
    FNOBODY = "Nadie ha respondido todavía.\nSolo responden jugadores conectados con CrossRealm Crafters. Prueba con otra palabra.",
    FWAIT = "Buscando artesanos…\nSuele tardar unos segundos.", FONLINE = "En línea", FNCRAFT = "%d artesanos", FNCRAFT1 = "1 artesano",
    FNOROUTE = "No hay por dónde preguntar.\n\nLa búsqueda usa el canal oculto de CrossRealm Crafters, la hermandad y el grupo, y ahora no hay ninguno disponible. Prueba de nuevo en unos segundos.",
    FRECIPES = "%d recetas", FHINT = "Clic en un resultado o en «Ver recetas» para abrir su profesión · rueda del ratón para ver más",
    FCLEAR = "Limpiar", FVIEW = "Ver recetas", FFOUNDF = "%d de %d artesanos (filtrados por profesión)",
    FNOFILTER = "Ningún artesano de esa profesión.\n\nElige «Todas» para ver el resto de resultados.",
    UTITLE = "%s aún no está cargada", USUB = "Un clic y tus recetas aparecen aquí.", UBTN = "Cargar %s",
    UWAIT = "Cargando %s…", UWAITSUB = "Un momento.",
    UFAIL = "No se pudo cargar %s", UFAILSUB = "El juego no la abrió. Ábrela una vez con la tecla K y se guardará sola.", URETRY = "Reintentar",
} or {
    SEARCH = "Search recipe, category or reagent", ALL = "All", RECIPES = "%d of %d recipes", REAGENTS = "Reagents", WHISPER = "Whisper",
    LEVEL = "Level %d", EMPTY = "No recipes match.\nTry fewer letters or clear the filters.", INFO = "Information", NREAG = "%d reagents", ONEREAG = "1 reagent",
    COLLAPSE = "Collapse all", EXPAND = "Expand all", MAX = "max", UNKNOWN = "unknown level",
    DIFF = { [0] = "Optimal", "Medium", "Easy", "Trivial" },
    LOADING = "Loading recipes", WAITING = "Waiting for a reply… %d s", CHUNKS = "Chunks received: %d of %d",
    CANCEL = "Cancel", RETRY = "Retry", CLOSE = "Close",
    FIND = "Find crafters", FTITLE = "Find crafters",
    FSUB = "Type a profession or an item (\"enchanting\", \"cloak\"). Players online with CrossRealm Crafters are asked live.",
    FPLACE = "Profession, item or recipe", FGO = "Search", FBACK = "Back to recipes",
    FSEARCHING = "Searching… %d replies", FSEARCHING1 = "Searching… 1 reply", FFOUND = "%d crafters found",
    FFOUND1 = "1 crafter found", FIDLE = "Start typing (2 letters or more) and results appear by themselves.",
    FSHORT = "Type at least 2 letters.", FCOOL = "Wait a few seconds between searches.",
    FNOBODY = "Nobody replied yet.\nOnly online players with CrossRealm Crafters answer. Try another word.",
    FWAIT = "Looking for crafters…\nThis usually takes a few seconds.", FONLINE = "Online", FNCRAFT = "%d crafters", FNCRAFT1 = "1 crafter",
    FNOROUTE = "Nowhere to ask.\n\nThe search uses CrossRealm Crafters's hidden channel, your guild and your group, and none is available right now. Try again in a few seconds.",
    FRECIPES = "%d recipes", FHINT = "Click a result or \"View recipes\" to open their profession · mouse wheel for more",
    FCLEAR = "Clear", FVIEW = "View recipes", FFOUNDF = "%d of %d crafters (filtered by profession)",
    FNOFILTER = "No crafters with that profession.\n\nPick \"All\" to see the other results.",
    UTITLE = "%s isn't loaded yet", USUB = "One click and your recipes show up here.", UBTN = "Load %s",
    UWAIT = "Loading %s…", UWAITSUB = "Just a moment.",
    UFAIL = "Couldn't load %s", UFAILSUB = "The game didn't open it. Open it once with the K key and it will be saved by itself.", URETRY = "Try again",
}
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
-- the addon's own icon: same as the minimap button and the .toc IconTexture
local ADDON_ICON = "Interface\\AddOns\\CrossRealmCrafters\\Media\\icon.tga"
-- modern minimalist look (variant C of maqueta/index.html): clean sans-serif font where the client has one
-- (Arial Narrow ships with every Latin/Cyrillic client; Korean/Chinese keep the game's own font)
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local FONT_SCALE = 1
do
    local loc = GetLocale and GetLocale() or ""
    if not (loc == "koKR" or loc == "zhCN" or loc == "zhTW" or loc == "ruRU") then
        FONT = "Fonts\\ARIALN.TTF"
        FONT_SCALE = 1.12   -- Arial Narrow runs smaller than the game's default font
    end
end

-- palette: cyan accent on a near-black solid background, cool grey text
local ACCENT = { 0.30, 0.79, 0.94 }          -- #4cc9f0
local ACCENT_HI = { 0.62, 0.89, 0.98 }
local VIOLET = { 0.48, 0.36, 1.00 }          -- end of the skill-bar gradient (#7b5cff)
local MUTED = { 0.435, 0.478, 0.549 }        -- #6f7a8c
local TEXT = { 0.90, 0.914, 0.937 }          -- #e6e9ef
local CAT_COLOR = { 0.494, 0.541, 0.627 }    -- #7e8aa0 (category headings)
local WIN_BG = { 0.063, 0.071, 0.086 }       -- #101216, solid
-- difficulty: orange, yellow, green, gray
local DIFF = {
    [0] = { 1, 0.54, 0.30 }, [1] = { 0.95, 0.83, 0.29 }, [2] = { 0.37, 0.75, 0.42 }, [3] = { 0.48, 0.48, 0.48 },
}
-- measurements
local W, H = 880, 600
local HEAD_H, FOOT_H = 122, 46   -- 32 px extra header: row of profession tabs
local LEFT_W = 364          -- width of the left column (up to the divider)
local CARD_W = 474          -- width of the card/detail content
local CW = CARD_W - 8       -- width of the scrolling content (leaves room for the indicator)
local PAD = 14              -- inner padding of the information box
local INFO_W = CW - 2 * PAD
local MAX_REAG = 10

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
-- Information of the resulting item (lines of the game's tooltip)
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

-- Converts TooltipData (C_TooltipInfo) into lines {l, r, lc, rc}.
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

-- Fallback: hidden GameTooltip and reading its lines.
local function linesFromTooltip(setter)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "CrossRealmCraftersScanTooltip", UIParent, "GameTooltipTemplate")
    end
    scanTip:SetOwner(UIParent, "ANCHOR_NONE")
    scanTip:ClearLines()
    if not pcall(setter, scanTip) then return nil end
    local out = {}
    for i = 1, scanTip:NumLines() do
        local L, R = _G["CrossRealmCraftersScanTooltipTextLeft" .. i], _G["CrossRealmCraftersScanTooltipTextRight" .. i]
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

-- Returns (info, complete). info = { item = bool, link, name, color, lines = {...} }.
-- It is only cached when complete; otherwise it is retried when the data arrives.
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
        -- enchantment / recipe without an item: spell description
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

-- Quality color of a recipe's result item (for the name in the list). Cheap: it only asks for the item ID
-- and its quality; nil while the game has not loaded the item (the list is refreshed when it arrives).
local qualCache = {}
local function recipeQuality(r)
    if not r or not r.id then return nil end
    local c = qualCache[r.id]
    if c then return c end
    local ci = infoCache[r.id]
    if ci and ci.color then qualCache[r.id] = ci.color; return ci.color end
    local itemID
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeOutputItemData then
        local ok, o = pcall(C_TradeSkillUI.GetRecipeOutputItemData, r.id)
        if ok and type(o) == "table" then itemID = o.itemID end
    end
    if itemID and C_Item and C_Item.GetItemQualityByID and ITEM_QUALITY_COLORS then
        local q = C_Item.GetItemQualityByID(itemID)
        local col = type(q) == "number" and ITEM_QUALITY_COLORS[q]
        if col and type(col.r) == "number" then
            qualCache[r.id] = { col.r, col.g, col.b }
            return qualCache[r.id]
        end
    end
    return nil
end

-- tooltips (defined after the drawing utilities): the addon's own dark tooltip, see "Tooltip" below
local showRecipeTooltip, showReagentTooltip, hideTip, refreshTip

--------------------------------------------------------------------------
-- Drawing utilities
--------------------------------------------------------------------------
local function fs(parent, size, col, justify, layer)
    local f = parent:CreateFontString(nil, layer or "OVERLAY")
    f:SetFont(FONT, size * FONT_SCALE, "")
    if col then f:SetTextColor(col[1], col[2], col[3]) end
    f:SetJustifyH(justify or "LEFT")
    return f
end

local function rect(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

-- Soft gradient. Colors are in reading order (left→right, top→bottom).
-- If the client does not support SetGradient the middle color is used (always over a solid background).
local function grad(t, orient, c1, c2)
    local ok = false
    if t.SetGradient and CreateColor then
        t:SetColorTexture(1, 1, 1, 1)
        local a, b = c1, c2
        if orient == "VERTICAL" then a, b = c2, c1 end -- in vertical the first color is the bottom one
        ok = pcall(t.SetGradient, t, orient,
            CreateColor(a[1], a[2], a[3], a[4] or 1), CreateColor(b[1], b[2], b[3], b[4] or 1))
    end
    if not ok then
        t:SetColorTexture((c1[1] + c2[1]) / 2, (c1[2] + c2[2]) / 2, (c1[3] + c2[3]) / 2, ((c1[4] or 1) + (c2[4] or 1)) / 2)
    end
    return t
end

-- 1 px border with four textures
local function border(parent, r, g, b, a)
    local e = {}
    e.t = rect(parent, "BORDER", r, g, b, a); e.t:SetPoint("TOPLEFT"); e.t:SetPoint("TOPRIGHT"); e.t:SetHeight(1)
    e.b = rect(parent, "BORDER", r, g, b, a); e.b:SetPoint("BOTTOMLEFT"); e.b:SetPoint("BOTTOMRIGHT"); e.b:SetHeight(1)
    e.l = rect(parent, "BORDER", r, g, b, a); e.l:SetPoint("TOPLEFT"); e.l:SetPoint("BOTTOMLEFT"); e.l:SetWidth(1)
    e.r = rect(parent, "BORDER", r, g, b, a); e.r:SetPoint("TOPRIGHT"); e.r:SetPoint("BOTTOMRIGHT"); e.r:SetWidth(1)
    return e
end
local function setBorder(e, r, g, b, a)
    for _, t in pairs(e) do t:SetColorTexture(r, g, b, a) end
end

-- icon with a thin frame (the frame color indicates quality) and a faint outer halo
local function makeIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.bg = rect(f, "BACKGROUND", 0, 0, 0, 0.6)
    f.bg:SetAllPoints()
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.edge = border(f, 1, 1, 1, 0.12)
    -- inner shadow over the icon
    f.shade = grad(f:CreateTexture(nil, "OVERLAY"), "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, 0.22 })
    f.shade:SetPoint("TOPLEFT", 1, -1); f.shade:SetPoint("BOTTOMRIGHT", -1, 1)
    function f:SetIcon(tex) self.tex:SetTexture(tex or QUESTION) end
    function f:SetEdge(r, g, b, a) setBorder(self.edge, r, g, b, a) end
    return f
end

-- flat button: "primary" = cyan tint with cyan text; otherwise "ghost" (transparent, grey border, normal text)
local function makeButton(parent, w, h, label, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    if primary then
        b.bg = rect(b, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.13)
    else
        b.bg = rect(b, "BACKGROUND", 1, 1, 1, 0.0)
    end
    b.bg:SetAllPoints()
    b.edge = border(b, primary and ACCENT[1] or 1, primary and ACCENT[2] or 1, primary and ACCENT[3] or 1, primary and 0.33 or 0.13)
    b.hl = rect(b, "HIGHLIGHT", 1, 1, 1, 0.09)
    b.hl:SetAllPoints()
    b.label = fs(b, 12, primary and ACCENT or TEXT, "CENTER")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(label)
    function b:SetLabel(t) self.label:SetText(t) end
    function b:SetEnabled(on)
        self:EnableMouse(on)
        self:SetAlpha(on and 1 or 0.35)
    end
    return b
end

-- section title: cyan small-caps text with a fading rule
local function makeSection(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(CW, 16)
    s.label = fs(s, 11, ACCENT)
    s.label:SetPoint("LEFT", 0, 0)
    s.line = grad(s:CreateTexture(nil, "ARTWORK"), "HORIZONTAL", { 1, 1, 1, 0.10 }, { 1, 1, 1, 0 })
    s.line:SetHeight(1)
    s.line:SetPoint("LEFT", s.label, "RIGHT", 10, 0)
    s.line:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    return s
end

--------------------------------------------------------------------------
-- Tooltip: own plain frame (dark, thin border) filled with the lines of the item tooltip. It never touches the
-- game's GameTooltip (which is shared with the rest of the UI) and is not protected, so it is fine in combat.
-- If the game gives no lines for the item, the normal GameTooltip is used as a fallback.
--------------------------------------------------------------------------
local TIP_W, TIP_PAD = 290, 10
local ctip
local tipFor   -- { kind = "recipe"|"reagent", owner, r | id } of the tooltip on screen (to redraw it when item data arrives)

local function tipFrame()
    if ctip then return ctip end
    local t = CreateFrame("Frame", "CrossRealmCraftersTip", UIParent)
    t:SetFrameStrata("TOOLTIP")
    t:SetSize(TIP_W, 40)
    t:SetClampedToScreen(true)
    t:EnableMouse(false)
    t.bg = rect(t, "BACKGROUND", 0.086, 0.102, 0.133, 0.98)
    t.bg:SetAllPoints()
    t.edge = border(t, 1, 1, 1, 0.14)
    t.lines = {}
    t:Hide()
    ctip = t
    return t
end

-- lines = { { l = text, r = right text|nil, lc = {r,g,b}, rc = {r,g,b} }, ... }; the first line is the title
local function drawTip(owner, lines)
    local t = tipFrame()
    local y = TIP_PAD
    local inner = TIP_W - 2 * TIP_PAD
    for i, data in ipairs(lines) do
        local ln = t.lines[i]
        if not ln then
            ln = { l = fs(t, i == 1 and 14 or 12, TEXT), r = fs(t, 12, TEXT, "RIGHT") }
            ln.l:SetWordWrap(true)
            t.lines[i] = ln
        end
        local lc = data.lc or TEXT
        ln.l:SetTextColor(lc[1], lc[2], lc[3])
        ln.l:SetWidth(data.r and inner * 0.6 or inner)
        ln.l:SetText(data.l or "")
        ln.l:ClearAllPoints()
        ln.l:SetPoint("TOPLEFT", t, "TOPLEFT", TIP_PAD, -y)
        ln.l:Show()
        if data.r then
            local rc = data.rc or TEXT
            ln.r:SetTextColor(rc[1], rc[2], rc[3])
            ln.r:SetText(data.r)
            ln.r:ClearAllPoints()
            ln.r:SetPoint("TOPRIGHT", t, "TOPLEFT", TIP_W - TIP_PAD, -y)
            ln.r:Show()
        else
            ln.r:Hide()
        end
        local h = ln.l:GetStringHeight()
        if type(h) ~= "number" or h < 14 then h = 14 end
        y = y + h + (i == 1 and 5 or 3)
    end
    for i = #lines + 1, #t.lines do t.lines[i].l:Hide(); t.lines[i].r:Hide() end
    t:SetHeight(y + TIP_PAD - 3)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
    t:Show()
end

hideTip = function()
    tipFor = nil
    if ctip then ctip:Hide() end
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end

-- fallback when the game gives no lines: its own tooltip
local function gameTip(owner, setter)
    if ctip then ctip:Hide() end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if pcall(setter, GameTooltip) then GameTooltip:Show() end
end

showRecipeTooltip = function(owner, r)
    if not r then return end
    tipFor = { kind = "recipe", owner = owner, r = r }
    local info = recipeInfo(r)
    local c = DIFF[r.diff] or DIFF[0]
    local nr = #(r.reag or {})
    local lines = {}
    local name = (info and info.name) or r.name
    if not name or name == "" then
        gameTip(owner, function(g) return pcall(g.SetSpellByID, g, r.id) end)
        return
    end
    lines[1] = { l = name, lc = (info and info.color) or { 1, 1, 1 } }
    lines[2] = { l = T.DIFF[r.diff] or T.DIFF[0], lc = c }
    if info then for _, ln in ipairs(info.lines) do lines[#lines + 1] = ln end end
    lines[#lines + 1] = { l = nr == 1 and T.ONEREAG or T.NREAG:format(nr), lc = MUTED }
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
    drawTip(owner, lines)
end

showReagentTooltip = function(owner, id)
    if not id then return end
    tipFor = { kind = "reagent", owner = owner, id = id }
    local lines
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, d = pcall(C_TooltipInfo.GetItemByID, id)
        if ok then lines = linesFromData(d) end
    end
    if not lines or #lines == 0 then
        lines = linesFromTooltip(function(g) if g.SetItemByID then g:SetItemByID(id) else g:SetHyperlink("item:" .. id) end end)
    end
    if lines and #lines > 0 and not pendingText(lines[1].l) then
        if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
        drawTip(owner, lines)
    else
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        gameTip(owner, function(g) if g.SetItemByID then g:SetItemByID(id) else g:SetHyperlink("item:" .. id) end return true end)
    end
end

-- item data arrived: redraw what is on screen
refreshTip = function()
    local f = tipFor
    if not f or not f.owner then return end
    if f.kind == "recipe" then showRecipeTooltip(f.owner, f.r) else showReagentTooltip(f.owner, f.id) end
end
function ns.TipState()
    return { shown = ctip ~= nil and ctip:IsShown() and true or false, kind = tipFor and tipFor.kind or nil }
end

local UP = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü" }
local function upper(s)
    return (s:upper():gsub("[\195][\128-\191]", function(c) return UP[c:lower()] or c end))
end

--------------------------------------------------------------------------
-- List
--------------------------------------------------------------------------
local function updateCollapseButton()
    if not frame or not frame.collapseBtn or not state.data then return end
    local all = #state.data.cats > 0
    for ci = 1, #state.data.cats do
        if not state.collapsed[ci] then all = false; break end
    end
    state.allCollapsed = all
    frame.collapseBtn:SetLabel(all and T.EXPAND or T.COLLAPSE)
end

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
                for k, r in ipairs(g) do flat[#flat + 1] = { recipe = r, alt = (k % 2 == 0) } end
            end
        end
    end
    provider = CreateDataProvider(flat)
    view.scrollBox:SetDataProvider(provider)
    view.empty:SetText(T.EMPTY)
    view.empty:SetShown(#flat == 0 and not state.data.unscanned)
    frame.count:SetText(T.RECIPES:format(shown, #state.data.recipes))
    if frame.search and frame.search.clear then frame.search.clear:SetShown((state.query or "") ~= "") end
    updateCollapseButton()
end

local retries = 0

local function infoLine(d, i)
    local ln = d.infoLines[i]
    if not ln then
        ln = { l = fs(d.box, 13, TEXT), r = fs(d.box, 13, TEXT, "RIGHT") }
        ln.l:SetWidth(INFO_W)
        ln.l:SetWordWrap(true)
        d.infoLines[i] = ln
    end
    return ln
end

-- detail scroll indicator (thin bar on the right)
local function updateThumb()
    local d = frame and frame.detail
    if not d or not d.thumb then return end
    pcall(function()
        local ch, sh = d.contentH, d.scroll:GetHeight()
        if type(ch) ~= "number" or type(sh) ~= "number" or sh <= 0 or ch <= sh + 1 then d.thumb:Hide(); return end
        local th = math.max(28, sh * sh / ch)
        local sv = d.scroll:GetVerticalScroll()
        if type(sv) ~= "number" then sv = 0 end
        local pos = (sv / (ch - sh)) * (sh - th)
        d.thumb:SetHeight(th)
        d.thumb:ClearAllPoints()
        d.thumb:SetPoint("TOPRIGHT", d.scroll, "TOPRIGHT", 7, -pos)
        d.thumb:Show()
    end)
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
    local er, eg, eb, ea = nc and nc[1] or ACCENT[1], nc and nc[2] or ACCENT[2], nc and nc[3] or ACCENT[3], nc and 0.9 or 0.45
    d.icon:SetEdge(er, eg, eb, ea)
    setBorder(d.halo, er, eg, eb, nc and 0.28 or 0.14)
    -- difficulty as a pill
    local c = DIFF[r.diff] or DIFF[0]
    d.pillLabel:SetText(T.DIFF[r.diff] or T.DIFF[0])
    d.pillLabel:SetTextColor(c[1], c[2], c[3])
    d.pillDot:SetColorTexture(c[1], c[2], c[3], 1)
    d.pillBg:SetColorTexture(c[1], c[2], c[3], 0.14)
    setBorder(d.pillEdge, c[1], c[2], c[3], 0.50)
    local sw = d.pillLabel:GetStringWidth()
    if type(sw) ~= "number" or sw < 20 then sw = 44 end
    d.pill:SetWidth(sw + 34)
    local catName = state.data and state.data.cats and state.data.cats[r.cat]
    d.catText:SetText(catName or "")

    -- "Information" section: box with the tooltip lines
    local lines = info and info.lines or {}
    local y = 0
    local hasInfo = #lines > 0
    d.secInfo:SetShown(hasInfo)
    d.box:SetShown(hasInfo)
    local boxH = 0
    if hasInfo then
        d.secInfo:ClearAllPoints()
        d.secInfo:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, 0)
        d.box:ClearAllPoints()
        d.box:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, -24)
        d.box:SetWidth(CW)
        local ly = 12
        for i = 1, #lines do
            local ln, data = infoLine(d, i), lines[i]
            local lc = data.lc or TEXT
            ln.l:SetTextColor(lc[1], lc[2], lc[3])
            ln.l:SetWidth(data.r and INFO_W * 0.62 or INFO_W)
            ln.l:SetText(data.l or "")
            ln.l:ClearAllPoints()
            ln.l:SetPoint("TOPLEFT", d.box, "TOPLEFT", PAD, -ly)
            ln.l:Show()
            if data.r then
                local rc = data.rc or TEXT
                ln.r:SetTextColor(rc[1], rc[2], rc[3])
                ln.r:SetText(data.r)
                ln.r:ClearAllPoints()
                ln.r:SetPoint("TOPRIGHT", d.box, "TOPLEFT", CW - PAD, -ly)
                ln.r:Show()
            else
                ln.r:Hide()
            end
            local h = ln.l:GetStringHeight()
            if type(h) ~= "number" or h < 14 then h = 14 end
            ly = ly + h + 4
        end
        boxH = ly + 8
        d.box:SetHeight(boxH)
        y = 24 + boxH + 22
    end
    for i = #lines + 1, #d.infoLines do
        d.infoLines[i].l:Hide(); d.infoLines[i].r:Hide()
    end

    -- "Reagents" section: cards with icon, name, quality and quantity
    local nr = math.min(#r.reag, MAX_REAG)
    d.secReag:SetShown(nr > 0)
    if nr > 0 then
        d.secReag:ClearAllPoints()
        d.secReag:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, -y)
        d.secReag.label:SetText(upper(T.REAGENTS) .. "  |cff6f7a8c" .. #r.reag .. "|r")
    end
    local reagTop = y + 26
    local total = nr > 0 and (reagTop + nr * 52 - 6 + 6) or (y > 0 and (y - 22 + 6) or 1)
    d.contentH = total
    d.content:SetHeight(math.max(1, total))
    if d.shownRecipe ~= r then
        d.shownRecipe = r
        retries = 0
        d.scroll.target = 0
        d.scroll:SetScript("OnUpdate", nil)
        if d.scroll.SetVerticalScroll then d.scroll:SetVerticalScroll(0) end
    end
    if not complete then refreshSoon() end
    for i = 1, MAX_REAG do
        local line = d.reagents[i]
        local x = r.reag[i]
        if x and i <= nr then
            line.itemID = x[1]
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, -(reagTop + (i - 1) * 52))
            line.icon:SetIcon(itemIcon(x[1]))
            line.count:SetText(x[2] .. "×")
            local n, q = itemName(x[1]), nil
            if C_Item and C_Item.GetItemQualityByID then q = C_Item.GetItemQualityByID(x[1]) end
            line.text:SetText(n or ("item:" .. x[1]))
            local col = q and q > 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
            if col then
                line.text:SetTextColor(col.r, col.g, col.b)
                line.icon:SetEdge(col.r, col.g, col.b, 0.85)
            else
                line.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
                line.icon:SetEdge(1, 1, 1, 0.14)
            end
            local qn = q and _G["ITEM_QUALITY" .. q .. "_DESC"]
            line.qual:SetText(type(qn) == "string" and qn or "")
            if col then line.qual:SetTextColor(col.r * 0.8, col.g * 0.8, col.b * 0.8) else line.qual:SetTextColor(MUTED[1], MUTED[2], MUTED[3]) end
            line:Show()
        else
            line:Hide()
        end
    end
    updateThumb()
end

-- Retry by timer (in case the load event does not arrive): max 6 times.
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

-- A single row template for headers and recipes (the ScrollBox reuses the frames).
local ROW_W = 338
local function buildRow(row)
    -- ----- recipe -----
    -- hover: flat white 5 %; selected: flat cyan 11 % (rows are inset 8 px on each side, no side bar, no zebra)
    row.hl = rect(row, "HIGHLIGHT", 1, 1, 1, 0.05)
    row.hl:SetPoint("TOPLEFT", 8, -1); row.hl:SetPoint("BOTTOMRIGHT", -8, 1)
    row.sel = rect(row, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.11)
    row.sel:SetPoint("TOPLEFT", 8, -1); row.sel:SetPoint("BOTTOMRIGHT", -8, 1)
    row.icon = makeIcon(row, 28)
    row.icon:SetPoint("LEFT", 20, 0)
    row.text = fs(row, 13, TEXT)
    row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
    row.text:SetWidth(ROW_W - 18 - 28 - 10 - 34)
    row.text:SetWordWrap(false)
    row.sub = fs(row, 10, MUTED)
    row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
    row.sub:SetWidth(ROW_W - 18 - 28 - 10 - 34)
    row.sub:SetWordWrap(false)
    -- difficulty: small colored dot at the right edge (the name carries the item's quality color)
    row.dot = rect(row, "ARTWORK", 1, 1, 1, 1)
    row.dot:SetSize(7, 7)
    row.dot:SetPoint("RIGHT", row, "RIGHT", -20, 0)
    -- the addon's own tooltip of the result item (see "Tooltip")
    row:SetScript("OnEnter", function(self) if self.recipe then showRecipeTooltip(self, self.recipe) end end)
    row:SetScript("OnLeave", function() hideTip() end)
    -- ----- category header: small muted caps, counter on the right, no band -----
    row.band = rect(row, "BACKGROUND", 1, 1, 1, 0)
    row.band:SetPoint("BOTTOMLEFT", 8, 4); row.band:SetPoint("BOTTOMRIGHT", -8, 4); row.band:SetHeight(28)
    row.sign = fs(row, 13, CAT_COLOR, "CENTER")
    row.sign:SetPoint("LEFT", row.band, "LEFT", 10, 0)
    row.sign:SetWidth(14)
    row.cat = fs(row, 11, CAT_COLOR)
    row.cat:SetPoint("LEFT", row.band, "LEFT", 30, 0)
    row.n = fs(row, 11, MUTED, "RIGHT")
    row.n:SetPoint("RIGHT", row.band, "RIGHT", -12, 0)
    row.hhl = rect(row, "HIGHLIGHT", 1, 1, 1, 0.04)
    row.hhl:SetPoint("BOTTOMLEFT", 8, 4); row.hhl:SetPoint("BOTTOMRIGHT", -8, 4); row.hhl:SetHeight(28)
    function row:Refresh()
        if self.recipe then self.sel:SetShown(self.recipe == state.selected) end
    end
end

-- name in the item's quality color, quality-colored icon frame, difficulty dot and subtitle
local function styleRecipeRow(row, r)
    local q = recipeQuality(r)
    if q then
        row.text:SetTextColor(q[1], q[2], q[3])
        row.icon:SetEdge(q[1], q[2], q[3], 0.85)
    else
        row.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
        row.icon:SetEdge(1, 1, 1, 0.12)
    end
    local c = DIFF[r.diff] or DIFF[0]
    row.dot:SetColorTexture(c[1], c[2], c[3], 1)
    local nr = #r.reag
    row.sub:SetText((T.DIFF[r.diff] or T.DIFF[0]) .. "  ·  " .. (nr == 1 and T.ONEREAG or T.NREAG:format(nr)))
end

local function initItem(row, d)
    if not row.text then buildRow(row) end
    local isHeader = d.header and true or false
    row.dot:SetShown(not isHeader)
    row.icon:SetShown(not isHeader); row.text:SetShown(not isHeader); row.sub:SetShown(not isHeader)
    row.band:SetShown(isHeader); row.sign:SetShown(isHeader); row.cat:SetShown(isHeader)
    row.n:SetShown(isHeader)
    row.hl:SetShown(not isHeader); row.hhl:SetShown(isHeader)
    if isHeader then
        row.recipe = nil
        row.sel:Hide()
        row.cat:SetText(upper(d.name))
        row.n:SetText(tostring(d.n or 0))
        row.sign:SetText(d.collapsed and "+" or "–")
        row:SetScript("OnClick", function()
            state.collapsed[d.cat] = not state.collapsed[d.cat]
            rebuildList()
        end)
    else
        local r = d.recipe
        row.recipe = r
        row.text:SetText(r.name)
        row.icon:SetIcon((r.icon and r.icon ~= 0) and r.icon or QUESTION)
        styleRecipeRow(row, r)
        row:SetScript("OnClick", function() select_(r) end)
        row:Refresh()
    end
end

--------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------
local MAX_TABS = 6
local tabsInfo = {}

-- A SecureActionButton that casts the profession's spell (the same action as the spellbook button) is allowed
-- when the player clicks it. Attributes can only change out of combat; the rest is done by the Core.
local combatPending = false
local function secureLoad(btn, spell, need)
    if not btn then combatPending = true; return end
    if InCombatLockdown and InCombatLockdown() then combatPending = true; return end
    -- protected calls: a refused attribute change must never stop the window from being drawn
    local ok, err
    if need and type(spell) == "string" and spell ~= "" then
        ok, err = pcall(function() btn:SetAttribute("type", "spell"); btn:SetAttribute("spell", spell) end)
    else
        ok, err = pcall(function() btn:SetAttribute("type", nil); btn:SetAttribute("spell", nil) end)
    end
    if not ok and ns.dlog then ns.dlog("UI secure attributes refused: " .. tostring(err)) end
end
-- IMPORTANT (combat lock): a protected frame must NEVER be a child of the window, or the window becomes
-- protected too and cannot be hidden (X / Escape / toggle) during combat. The visible buttons are plain frames;
-- the secure part is an invisible overlay parented to UIParent, anchored over the visible button. It is only
-- created / shown / hidden out of combat (deferred to PLAYER_REGEN_ENABLED), so opening and closing never depend on it.
local overlays = {}
local function syncOverlays()
    if InCombatLockdown and InCombatLockdown() then combatPending = true; return end
    local open = frame and frame:IsShown()
    for _, o in ipairs(overlays) do
        local v = o.visual
        pcall(function()
            local a = v:GetAlpha()
            if type(a) ~= "number" then a = 1 end
            if open and v:IsVisible() and a > 0 then
                o:SetFrameLevel((v:GetFrameLevel() or 1) + 10)
                o:Show()
            else
                o:Hide()
            end
        end)
    end
end
local function makeOverlay(visual, pre, post)
    if InCombatLockdown and InCombatLockdown() then combatPending = true; return nil end
    local ok, o = pcall(function()
        local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
        b:SetFrameStrata("HIGH")
        b:SetAllPoints(visual)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:HookScript("OnEnter", function() if visual.LockHighlight then visual:LockHighlight() end end)
        b:HookScript("OnLeave", function() if visual.UnlockHighlight then visual:UnlockHighlight() end end)
        if pre then b:HookScript("PreClick", function(self) pre(visual, self) end) end
        if post then b:HookScript("PostClick", function(self) post(visual, self) end) end
        b:Hide()
        return b
    end)
    if not ok or not o then
        if ns.dlog then ns.dlog("UI secure overlay not created: " .. tostring(o)) end
        return nil
    end
    o.visual = visual
    overlays[#overlays + 1] = o
    return o
end
ns.SyncOverlays = syncOverlays
local ensureOverlays   -- defined once the window exists (creates the missing overlays, out of combat only)
-- profession tabs: only when your own data is shown (data.own); the active one is data's
local function updateTabs(data)
    if not frame or not frame.tabs then return end
    if ensureOverlays then ensureOverlays() end
    tabsInfo = {}
    local tabs = (data and data.own and ns.OwnTabs) and ns.OwnTabs() or {}
    local plain = ns.Plain or function(s) return (tostring(s or ""):gsub("|", "")) end
    -- profession icons by name (the game's own profession icon)
    local icons = {}
    if GetProfessions and GetProfessionInfo then
        pcall(function()
            local list = { GetProfessions() }
            for i = 1, 8 do
                if list[i] then
                    local n, ic = GetProfessionInfo(list[i])
                    if type(n) == "string" and ic and not (issecretvalue and issecretvalue(ic)) then icons[n:lower()] = ic end
                end
            end
        end)
    end
    for i = 1, MAX_TABS do
        local tb, d = frame.tabs[i], tabs[i]
        tb.def = d
        tb:SetShown(d ~= nil)   -- plain frame: safe also in combat
        if d then
            local on = data and ((data.id ~= nil and data.id == d.id) or tostring(data.name or ""):lower() == tostring(d.name):lower()) or false
            local name = plain(d.name, 24)
            tb.label:SetText(name)
            tb:SetWidth(math.max(104, math.min(176, 46 + #name * 7)))
            local r, g, b = MUTED[1], MUTED[2], MUTED[3]
            if not d.scanned and not on then r, g, b = MUTED[1] * 0.75, MUTED[2] * 0.75, MUTED[3] * 0.75 end
            tb.bg:SetColorTexture(1, 1, 1, on and 0.06 or 0)
            tb.label:SetTextColor(on and TEXT[1] or r, on and TEXT[2] or g, on and TEXT[3] or b)
            tb.under:SetShown(on)
            local ic = icons[name:lower()]
            tb.icon:SetShown(ic ~= nil)
            if ic then
                tb.icon:SetTexture(ic)
                if tb.icon.SetDesaturated then tb.icon:SetDesaturated(not d.scanned and not on) end
                tb.icon:SetAlpha(on and 1 or 0.8)
            end
            tabsInfo[#tabsInfo + 1] = { name = name, active = on, scanned = d.scanned, id = d.id, spell = d.spell }
        end
        -- an unloaded profession: the click on its tab casts its spell (secure) and Core reads it hidden
        secureLoad(tb.sec, d and d.spell, d and not d.scanned)
    end
    syncOverlays()
end
function ns.TabsState() return tabsInfo end
-- data the window shows now (so the automatic load knows whether to refresh it) and tab refresh
function ns.CurrentView() return frame and frame:IsShown() and state.data or nil end
function ns.RefreshTabs() if frame and frame:IsShown() and state.data then updateTabs(state.data) end end

local function createFrame()
    frame = CreateFrame("Frame", "CrossRealmCraftersFrame", UIParent)
    frame:SetSize(W, H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    -- remembers where the player left the window (saved with the rest of the data)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        pcall(function()
            local point, _, rel, x, y = self:GetPoint()
            if ns.db and type(point) == "string" and type(x) == "number" and type(y) == "number" then
                ns.db.ui = { point = point, rel = type(rel) == "string" and rel or point, x = x, y = y }
            end
        end)
    end)
    local p = ns.db and ns.db.ui
    if type(p) == "table" and type(p.point) == "string" and type(p.rel) == "string"
        and type(p.x) == "number" and type(p.y) == "number" and p.x == p.x and p.y == p.y
        and math.abs(p.x) < 5000 and math.abs(p.y) < 5000 then
        frame:ClearAllPoints()
        if not pcall(frame.SetPoint, frame, p.point, UIParent, p.rel, p.x, p.y) then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER")   -- a damaged saved position never leaves the window without an anchor
        end
    end
    tinsert(UISpecialFrames, "CrossRealmCraftersFrame")
    pcall(function()
        frame:HookScript("OnHide", syncOverlays)
        frame:HookScript("OnShow", syncOverlays)
    end)

    -- solid background, discreet golden border and a second almost invisible inner rule
    -- soft drop shadow around the window (outside the frame, purely decorative)
    for i, a in ipairs({ 0.22, 0.12, 0.06 }) do
        local sd = rect(frame, "BACKGROUND", 0, 0, 0, a)
        sd:SetPoint("TOPLEFT", -i * 3, i * 3); sd:SetPoint("BOTTOMRIGHT", i * 3, -i * 3)
    end
    -- solid near-black background and a single thin neutral border (no frames, no corners)
    local bg = rect(frame, "BACKGROUND", WIN_BG[1], WIN_BG[2], WIN_BG[3], 1)
    bg:SetAllPoints()
    border(frame, 1, 1, 1, 0.11)

    ---------------- header ----------------
    local head = grad(frame:CreateTexture(nil, "BACKGROUND", nil, 1), "VERTICAL", { 1, 1, 1, 0.025 }, { 1, 1, 1, 0 })
    head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(HEAD_H - 1)
    -- class-colored bar next to the name
    frame.logo = makeIcon(frame, 54)
    frame.logo:SetPoint("TOPLEFT", 18, -18)
    frame.logo:SetIcon(ADDON_ICON)
    frame.logo:SetEdge(1, 1, 1, 0.14)
    frame.accent = rect(frame, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 1)
    frame.accent:SetSize(3, 54)
    frame.accent:SetPoint("TOPLEFT", 84, -18)
    frame.player = fs(frame, 21, { 1, 1, 1 })
    frame.player:SetPoint("TOPLEFT", 98, -17)
    frame.meta = fs(frame, 12, MUTED)
    frame.meta:SetPoint("TOPLEFT", frame.player, "BOTTOMLEFT", 0, -6)
    frame.realm = fs(frame, 11, MUTED)
    frame.realm:SetPoint("TOPLEFT", frame.meta, "BOTTOMLEFT", 0, -4)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -10, -10)
    close.hl = rect(close, "HIGHLIGHT", 1, 1, 1, 0.07)
    close.hl:SetAllPoints()
    close.edge = border(close, 1, 1, 1, 0.13)
    close.lines = {}
    for _, ang in ipairs({ 45, -45 }) do
        local l = rect(close, "ARTWORK", MUTED[1], MUTED[2], MUTED[3], 1)
        l:SetSize(12, 1.5)
        l:SetPoint("CENTER")
        if l.SetRotation then l:SetRotation(math.rad(ang)) end
        close.lines[#close.lines + 1] = l
    end
    close:SetScript("OnEnter", function(self) for _, l in ipairs(self.lines) do l:SetColorTexture(1, 1, 1, 1) end end)
    close:SetScript("OnLeave", function(self) for _, l in ipairs(self.lines) do l:SetColorTexture(MUTED[1], MUTED[2], MUTED[3], 1) end end)
    close:SetScript("OnClick", function() frame:Hide() end)

    -- profession block: name + skill bar (the big corner icon is always the addon's own, see frame.logo)
    local barW = 250
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetSize(barW, 10)
    bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -50, -60)
    bar.bg = rect(bar, "BACKGROUND", 0, 0, 0, 0.55)
    bar.bg:SetAllPoints()
    bar.edge = border(bar, 1, 1, 1, 0.13)
    -- cyan → violet gradient, as in the mock-up
    bar.fill = grad(bar:CreateTexture(nil, "ARTWORK"), "HORIZONTAL", { ACCENT[1], ACCENT[2], ACCENT[3], 1 }, { VIOLET[1], VIOLET[2], VIOLET[3], 1 })
    bar.fill:SetPoint("TOPLEFT", 1, -1); bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    bar.fill:SetWidth(1)
    bar.shine = rect(bar, "OVERLAY", 1, 1, 1, 0.12)
    bar.shine:SetPoint("TOPLEFT", bar.fill, "TOPLEFT", 0, 0)
    bar.shine:SetPoint("TOPRIGHT", bar.fill, "TOPRIGHT", 0, 0)
    bar.shine:SetHeight(2)
    frame.bar = bar
    frame.rankName = fs(frame, 17, { 1, 1, 1 })
    frame.rankName:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 9)
    frame.rank = fs(frame, 12, TEXT, "RIGHT")
    frame.rank:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 9)

    ---------------- profession tabs (only with your own data) ----------------
    frame.tabs = {}
    for i = 1, MAX_TABS do
        local tb = CreateFrame("Button", nil, frame)
        tb:SetSize(100, 26)
        if i == 1 then tb:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -(HEAD_H - 34))
        else tb:SetPoint("LEFT", frame.tabs[i - 1], "RIGHT", 4, 0) end
        -- pill tab: no border; the active one gets a faint white fill and a short cyan underline
        tb.bg = rect(tb, "BACKGROUND", 1, 1, 1, 0); tb.bg:SetAllPoints()
        tb.edge = border(tb, 1, 1, 1, 0)
        tb.hl = rect(tb, "HIGHLIGHT", 1, 1, 1, 0.05); tb.hl:SetAllPoints()
        tb.icon = tb:CreateTexture(nil, "ARTWORK")
        tb.icon:SetSize(18, 18)
        tb.icon:SetPoint("LEFT", 8, 0)
        tb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tb.label = fs(tb, 12, MUTED, "LEFT")
        tb.label:SetPoint("LEFT", 32, 0)
        -- the active tab is underlined in cyan
        tb.under = rect(tb, "OVERLAY", ACCENT[1], ACCENT[2], ACCENT[3], 1)
        tb.under:SetPoint("BOTTOMLEFT", 14, 0); tb.under:SetPoint("BOTTOMRIGHT", -14, 0); tb.under:SetHeight(2)
        tb.under:Hide()
        -- the visible tab always selects the profession (also in combat, when the overlay does not exist or is hidden)
        local function tabShow(self)
            local d = self.def
            if d and ns.ShowOwn then ns.ShowOwn(d.name, d.id) end
        end
        tb:SetScript("OnClick", tabShow)
        tb.tabPre = function(self, sec)
            local d = self.def
            if d and not d.scanned and sec:GetAttribute("type") == "spell" and ns.ClickLoadBegin then ns.ClickLoadBegin(d.id, d.name) end
        end
        tb.tabPost = tabShow
        tb:Hide()
        frame.tabs[i] = tb
    end

    ---------------- column backgrounds and dividers ----------------
    -- (the list and the footer share the window's background: no separate panels, only hairline dividers)
    local top = rect(frame, "ARTWORK", 1, 1, 1, 0.06)
    top:SetPoint("TOPLEFT", 1, -HEAD_H); top:SetPoint("TOPRIGHT", -1, -HEAD_H); top:SetHeight(1)
    local foot = rect(frame, "ARTWORK", 1, 1, 1, 0.06)
    foot:SetPoint("BOTTOMLEFT", 1, FOOT_H); foot:SetPoint("BOTTOMRIGHT", -1, FOOT_H); foot:SetHeight(1)
    local mid = rect(frame, "ARTWORK", 1, 1, 1, 0.06)
    mid:SetPoint("TOPLEFT", LEFT_W, -HEAD_H - 1); mid:SetPoint("BOTTOMLEFT", LEFT_W, FOOT_H + 1); mid:SetWidth(1)

    ---------------- search box ----------------
    local search = CreateFrame("EditBox", "CrossRealmCraftersSearchBox", frame)
    search:SetSize(324, 32)
    search:SetPoint("TOPLEFT", 14, -(HEAD_H + 14))
    search:SetAutoFocus(false)
    search:SetFont(FONT, 13 * FONT_SCALE, "")
    search:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    search:SetTextInsets(34, 30, 0, 0)
    search:SetMaxLetters(60)
    search.bg = rect(search, "BACKGROUND", 1, 1, 1, 0.04)
    search.bg:SetAllPoints()
    search.edge = border(search, 1, 1, 1, 0.09)
    local mag = search:CreateTexture(nil, "ARTWORK")
    mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    mag:SetSize(14, 14)
    mag:SetPoint("LEFT", 12, 0)
    mag:SetVertexColor(MUTED[1], MUTED[2], MUTED[3])
    mag:SetAlpha(0.9)
    search.placeholder = fs(search, 13, MUTED)
    search.placeholder:SetPoint("LEFT", 34, 0)
    search.placeholder:SetText(T.SEARCH)
    local function setEdge(on)
        if on then setBorder(search.edge, ACCENT[1], ACCENT[2], ACCENT[3], 0.70) else setBorder(search.edge, 1, 1, 1, 0.09) end
    end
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
    search:SetScript("OnEditFocusGained", function() setEdge(true) end)
    search:SetScript("OnEditFocusLost", function() setEdge(false) end)
    frame.search = search
    local clear = CreateFrame("Button", nil, search)
    clear:SetSize(22, 22)
    clear:SetPoint("RIGHT", -5, 0)
    clear.label = fs(clear, 17, MUTED, "CENTER")
    clear.label:SetPoint("CENTER", 0, 1)
    clear.label:SetText("×")
    clear:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1) end)
    clear:SetScript("OnLeave", function(self) self.label:SetTextColor(MUTED[1], MUTED[2], MUTED[3]) end)
    clear:SetScript("OnClick", function() search:SetText(""); search:ClearFocus() end)
    clear:Hide()
    search.clear = clear

    ---------------- difficulty chips ----------------
    frame.chips = {}
    local function updateChips()
        for _, ch in ipairs(frame.chips) do
            local on = (state.diff == ch.value)
            -- inactive: grey outline and muted text (the dot keeps the difficulty color); active: cyan
            ch.bg:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], on and 0.10 or 0)
            setBorder(ch.edge, on and ACCENT[1] or 1, on and ACCENT[2] or 1, on and ACCENT[3] or 1, on and 0.75 or 0.10)
            ch.label:SetTextColor(on and ACCENT[1] or MUTED[1], on and ACCENT[2] or MUTED[2], on and ACCENT[3] or MUTED[3])
            ch.dot:SetShown(ch.value ~= nil)
        end
    end
    frame.updateChips = updateChips
    local defs = { { nil, T.ALL, ACCENT, 52 } }
    for i = 0, 3 do defs[#defs + 1] = { i, T.DIFF[i], DIFF[i], 64 } end
    local prev
    for _, df in ipairs(defs) do
        local ch = CreateFrame("Button", nil, frame)
        ch:SetSize(df[4], 24)
        if prev then ch:SetPoint("LEFT", prev, "RIGHT", 4, 0) else ch:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8) end
        ch.value, ch.color = df[1], df[3]
        ch.bg = rect(ch, "BACKGROUND", 1, 1, 1, 0); ch.bg:SetAllPoints()
        ch.edge = border(ch, 1, 1, 1, 0.10)
        ch.hl = rect(ch, "HIGHLIGHT", 1, 1, 1, 0.06); ch.hl:SetAllPoints()
        ch.dot = rect(ch, "ARTWORK", df[3][1], df[3][2], df[3][3], 1)
        ch.dot:SetSize(5, 5)
        ch.dot:SetPoint("LEFT", 8, 0)
        ch.label = fs(ch, 11, MUTED, "CENTER")
        if df[1] == nil then ch.label:SetPoint("CENTER") else ch.label:SetPoint("CENTER", 4, 0) end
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
    local chipLine = rect(frame, "ARTWORK", 1, 1, 1, 0.05)
    chipLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -(HEAD_H + 14 + 32 + 8 + 24 + 9))
    chipLine:SetSize(LEFT_W - 1, 1)

    ---------------- list ----------------
    local listTop = HEAD_H + 14 + 32 + 8 + 24 + 9 + 4
    local scrollBox = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", 6, -listTop)
    scrollBox:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 6 + ROW_W, FOOT_H + 6)
    local scrollBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 3, -2)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 3, 2)
    local lv = CreateScrollBoxListLinearView()
    lv:SetElementExtentCalculator(function(_, d) return d.header and 44 or 42 end)
    lv:SetElementFactory(function(factory) factory("Button", initItem) end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, lv)
    pcall(function() scrollBox:SetPanExtent(84) end)
    view = { scrollBox = scrollBox }
    view.empty = fs(frame, 13, MUTED, "CENTER")
    view.empty:SetPoint("CENTER", scrollBox)
    view.empty:SetWidth(280)
    view.empty:SetWordWrap(true)
    if view.empty.SetSpacing then view.empty:SetSpacing(4) end
    view.empty:SetText(T.EMPTY)
    view.empty:Hide()

    ---------------- notice of an unloaded profession (covers the body) ----------------
    local u = CreateFrame("Frame", nil, frame)
    u:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -HEAD_H - 1)
    u:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, FOOT_H + 1)
    u:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
    u:Hide()
    -- a failure while building this notice must never keep the window from opening: the notice is simply left out
    local okU, errU = pcall(function()
        u:EnableMouse(true)
        u.bg = rect(u, "BACKGROUND", WIN_BG[1], WIN_BG[2], WIN_BG[3], 1)
        u.bg:SetAllPoints()
        u.glow = grad(u:CreateTexture(nil, "BACKGROUND", nil, 1), "VERTICAL", { ACCENT[1], ACCENT[2], ACCENT[3], 0.05 }, { ACCENT[1], ACCENT[2], ACCENT[3], 0 })
        u.glow:SetPoint("TOPLEFT"); u.glow:SetPoint("TOPRIGHT"); u.glow:SetHeight(200)
        u.icon = makeIcon(u, 56)
        u.icon:SetPoint("CENTER", u, "CENTER", 0, 60)
        u.icon:SetEdge(1, 1, 1, 0.14)
        u.title = fs(u, 20, { 1, 1, 1 }, "CENTER")
        u.title:SetPoint("TOP", u.icon, "BOTTOM", 0, -18)
        u.sub = fs(u, 13, MUTED, "CENTER")
        u.sub:SetPoint("TOP", u.title, "BOTTOM", 0, -10)
        u.sub:SetWidth(380)
        u.sub:SetWordWrap(true)
        u.btn = CreateFrame("Button", nil, u)
        u.btn:SetSize(220, 34)
        u.btn:SetPoint("TOP", u.sub, "BOTTOM", 0, -26)
        u.btn.bg = rect(u.btn, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.13); u.btn.bg:SetAllPoints()
        u.btn.edge = border(u.btn, ACCENT[1], ACCENT[2], ACCENT[3], 0.40)
        u.btn.hl = rect(u.btn, "HIGHLIGHT", 1, 1, 1, 0.08); u.btn.hl:SetAllPoints()
        u.btn.label = fs(u.btn, 13, ACCENT, "CENTER")
        u.btn.label:SetPoint("CENTER")
        u.btn.tabPre = function(_, sec)
            local d = state.data
            if d and d.unscanned and sec:GetAttribute("type") == "spell" and ns.ClickLoadBegin then ns.ClickLoadBegin(d.id, d.name) end
        end
        u.btn.tabPost = function()
            local d = state.data
            if d and d.unscanned and ns.ShowOwn then ns.ShowOwn(d.name, d.id) end
        end
        u.btn:SetScript("OnClick", u.btn.tabPost)
    end)
    if okU then
        frame.unl = u
    else
        u:Hide(); u:EnableMouse(false)
        if ns.dlog then ns.dlog("UI the notice of an unloaded profession could not be built: " .. tostring(errU), true) end
    end

    ---------------- detail ----------------
    local d = CreateFrame("Frame", nil, frame)
    d:SetPoint("TOPLEFT", LEFT_W + 1, -HEAD_H - 1)
    d:SetPoint("BOTTOMRIGHT", -1, FOOT_H + 1)
    -- the detail panel is the window's background with a 2.4 % white wash (stays opaque on top of the solid window)
    d.bg = rect(d, "BACKGROUND", 1, 1, 1, 0.024)
    d.bg:SetAllPoints()

    -- header of the resulting item: icon, name, difficulty (no card, just a hairline underneath)
    local card = CreateFrame("Frame", nil, d)
    card:SetPoint("TOPLEFT", 20, -20)
    card:SetSize(CARD_W, 104)
    card.bg = rect(card, "BACKGROUND", 1, 1, 1, 0.035)
    card.bg:SetAllPoints()
    d.card = card
    -- halo + large icon with quality frame
    local haloF = CreateFrame("Frame", nil, card)
    haloF:SetSize(74, 74)
    haloF:SetPoint("LEFT", 14, -1)
    d.halo = border(haloF, ACCENT[1], ACCENT[2], ACCENT[3], 0.14)
    d.icon = makeIcon(card, 64)
    d.icon:SetPoint("CENTER", haloF, "CENTER", 0, 0)
    d.icon:SetEdge(ACCENT[1], ACCENT[2], ACCENT[3], 0.45)
    d.name = fs(card, 20, { 1, 1, 1 })
    d.name:SetPoint("TOPLEFT", haloF, "TOPRIGHT", 16, -8)
    d.name:SetWidth(CARD_W - 74 - 14 - 16 - 16)
    d.name:SetWordWrap(false)
    -- difficulty pill
    local pill = CreateFrame("Frame", nil, card)
    pill:SetSize(80, 22)
    pill:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -10)
    d.pill = pill
    d.pillBg = rect(pill, "BACKGROUND", 1, 1, 1, 0.14); d.pillBg:SetAllPoints()
    d.pillEdge = border(pill, 1, 1, 1, 0.5)
    d.pillDot = rect(pill, "ARTWORK", 1, 1, 1, 1)
    d.pillDot:SetSize(6, 6); d.pillDot:SetPoint("LEFT", 10, 0)
    d.pillLabel = fs(pill, 12, TEXT)
    d.pillLabel:SetPoint("LEFT", 22, 0)
    d.catText = fs(card, 12, MUTED)
    d.catText:SetPoint("LEFT", pill, "RIGHT", 12, 0)
    d.catText:SetWidth(180)
    d.catText:SetWordWrap(false)
    -- result icon: the game's normal tooltip
    d.icon:EnableMouse(true)
    d.icon:SetScript("OnEnter", function(self) showRecipeTooltip(self, state.selected) end)
    d.icon:SetScript("OnLeave", function() hideTip() end)

    -- scrolling area: item information + reagents
    d.scroll = CreateFrame("ScrollFrame", nil, d)
    d.scroll:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -22)
    d.scroll:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -28, 14)
    d.content = CreateFrame("Frame", nil, d.scroll)
    d.content:SetSize(CW, 10)
    d.scroll:SetScrollChild(d.content)
    d.scroll:EnableMouseWheel(true)
    d.scroll.target = 0
    d.scroll:SetScript("OnMouseWheel", function(self, delta)
        local ch, sh = d.contentH, self:GetHeight()
        local max = (type(ch) == "number" and type(sh) == "number") and math.max(0, ch - sh) or 0
        self.target = math.min(max, math.max(0, (self.target or 0) - delta * 56))
        self:SetScript("OnUpdate", function(sf, el)
            local cur = sf:GetVerticalScroll() or 0
            local nv = cur + (sf.target - cur) * math.min(1, (el or 0.016) * 14)
            if math.abs(sf.target - nv) < 0.5 then nv = sf.target; sf:SetScript("OnUpdate", nil) end
            sf:SetVerticalScroll(nv)
        end)
    end)
    d.scroll:SetScript("OnVerticalScroll", function() updateThumb() end)
    d.scroll:SetScript("OnSizeChanged", function() updateThumb() end)
    -- scroll indicator
    d.thumb = rect(d.scroll, "OVERLAY", 1, 1, 1, 0.18)
    d.thumb:SetWidth(3)
    d.thumb:Hide()

    -- information: section title + box
    d.secInfo = makeSection(d.content)
    d.secInfo.label:SetText(upper(T.INFO))
    d.box = CreateFrame("Frame", nil, d.content)
    d.box:SetSize(CW, 40)
    d.box.bg = rect(d.box, "BACKGROUND", 0, 0, 0, 0.22)
    d.box.bg:SetAllPoints()
    d.box.edge = border(d.box, 1, 1, 1, 0.06)
    d.box.accent = rect(d.box, "BORDER", ACCENT[1], ACCENT[2], ACCENT[3], 0.45)
    d.box.accent:SetPoint("TOPLEFT", 0, 0); d.box.accent:SetPoint("BOTTOMLEFT", 0, 0); d.box.accent:SetWidth(2)
    d.infoLines = {}

    -- reagents: cards
    d.secReag = makeSection(d.content)
    d.secReag.label:SetText(upper(T.REAGENTS))
    d.reagents = {}
    for i = 1, MAX_REAG do
        local line = CreateFrame("Frame", nil, d.content)
        line:SetSize(CW, 46)
        line.bg = rect(line, "BACKGROUND", 1, 1, 1, 0.035)
        line.bg:SetAllPoints()
        line.edge = border(line, 1, 1, 1, 0.06)
        line.icon = makeIcon(line, 32)
        line.icon:SetPoint("LEFT", 8, 0)
        line.text = fs(line, 14, TEXT)
        line.text:SetPoint("TOPLEFT", line.icon, "TOPRIGHT", 12, -1)
        line.text:SetWidth(CW - 8 - 32 - 12 - 74)
        line.text:SetWordWrap(false)
        line.qual = fs(line, 10, MUTED)
        line.qual:SetPoint("BOTTOMLEFT", line.icon, "BOTTOMRIGHT", 12, 1)
        -- quantity on a small plate
        line.cbg = rect(line, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.12)
        line.cbg:SetSize(48, 26)
        line.cbg:SetPoint("RIGHT", -10, 0)
        line.count = fs(line, 14, ACCENT, "CENTER")
        line.count:SetPoint("CENTER", line.cbg, "CENTER", 0, 0)
        line:EnableMouse(true)
        line.hl = rect(line, "HIGHLIGHT", 1, 1, 1, 0.05); line.hl:SetAllPoints()
        line:SetScript("OnEnter", function(self) showReagentTooltip(self, self.itemID) end)
        line:SetScript("OnLeave", function() hideTip() end)
        d.reagents[i] = line
    end
    frame.detail = d

    ---------------- footer ----------------
    frame.count = fs(frame, 12, TEXT)
    frame.count:SetPoint("BOTTOMLEFT", 22, 16)
    local whisper = makeButton(frame, 100, 28, T.WHISPER, true)
    whisper:SetPoint("BOTTOMRIGHT", -16, 9)
    whisper:SetScript("OnClick", function()
        -- only a player name (no spaces, slashes or codes): a command is never built from foreign text
        local who = state.owner and tostring(state.owner):gsub("[%c%s|/]", "")
        if who and who ~= "" then ChatFrame_OpenChat("/w " .. who .. " ") end
    end)
    frame.whisper = whisper
    local collapse = makeButton(frame, 112, 28, T.COLLAPSE, false)
    collapse:SetPoint("RIGHT", whisper, "LEFT", -8, 0)
    collapse:SetScript("OnClick", function()
        if not state.data then return end
        local collapseAll = not state.allCollapsed
        state.collapsed = {}
        if collapseAll then
            for ci = 1, #state.data.cats do state.collapsed[ci] = true end
        end
        rebuildList()
    end)
    frame.collapseBtn = collapse
    local findBtn = makeButton(frame, 132, 28, T.FIND, false)
    findBtn:SetPoint("RIGHT", collapse, "LEFT", -8, 0)
    findBtn:SetScript("OnClick", function() ns.OpenFinder("") end)
    frame.findBtn = findBtn
    -- notice for cached / old data (orange, between the counter and the buttons)
    frame.notice = fs(frame, 12, { 1, 0.65, 0.2 })
    frame.notice:SetPoint("LEFT", frame.count, "RIGHT", 24, 0)
    frame.notice:SetPoint("RIGHT", findBtn, "LEFT", -14, 0)
    frame.notice:SetJustifyH("LEFT")
    frame.notice:SetWordWrap(false)
end

--------------------------------------------------------------------------
-- Crafter search: panel that covers the window. Core.lua does the live search
-- (ns.Search / ns.SearchState / ns.OpenCrafter) and calls ns.FinderUpdate every time something changes.
--------------------------------------------------------------------------
local finder
local FROWS, FROW_H = 8, 42          -- FROWS x FROW_H = height of the results area
local FHDR_H, FROW_ITEM_H = 28, 38   -- height of a recipe heading and of a crafter row
local FMAXROWS = 16                  -- row frames reused for the visible items
local FLIST_TOP = HEAD_H + 18 + 34 + 12 + 18 + 24 + 14 + 12
local FROW_W = W - 64 - 16
local GREEN = { 0.40, 0.87, 0.53 }
local FCHIPS = 7
local fOffset = 0
local fProf        -- profession filter (lowercase name) or nil = all

-- results that pass the profession filter
local function filteredResults(st)
    if not fProf then return st.results end
    local out = {}
    for _, r in ipairs(st.results) do
        if tostring(r.prof):lower() == fProf then out[#out + 1] = r end
    end
    return out
end

-- Groups the results by recipe: a heading with the recipe and, under it, each crafter who makes it.
-- A reply carries up to 3 matching recipes; one without any is grouped under its profession.
-- Groups keep the order in which they first appeared (the list does not jump around while replies arrive).
local function buildItems(list)
    local groups, order = {}, {}
    local function add(key, label, r)
        local g = groups[key]
        if not g then g = { label = label, list = {} }; groups[key] = g; order[#order + 1] = g end
        g.list[#g.list + 1] = r
    end
    for _, r in ipairs(list) do
        if #r.ex > 0 then
            for _, e in ipairs(r.ex) do add("r:" .. tostring(e):lower(), tostring(e), r) end
        else
            add("p:" .. tostring(r.prof):lower(), tostring(r.prof), r)
        end
    end
    local items = {}
    for _, g in ipairs(order) do
        items[#items + 1] = { header = true, label = g.label, n = #g.list }
        for _, r in ipairs(g.list) do items[#items + 1] = { res = r } end
    end
    return items
end

local function whisperName(name)
    -- only a player name (no spaces, slashes or codes): a command is never built from foreign text
    local who = tostring(name or ""):gsub("[%c%s|/]", "")
    if who ~= "" then ChatFrame_OpenChat("/w " .. who .. " ") end
end

-- profession chips: "All" + the professions that appeared in the results
local function updateProfChips(st)
    local seen, list = {}, {}
    for _, r in ipairs(st.results) do
        local k = tostring(r.prof):lower()
        if not seen[k] then seen[k] = true; list[#list + 1] = { key = k, name = r.prof } end
    end
    if fProf and not seen[fProf] then fProf = nil end   -- the filtered profession no longer exists (new search)
    table.sort(list, function(a, b) return a.key < b.key end)
    for i = 1, FCHIPS do
        local ch = finder.chips[i]
        local d = (i == 1) and { key = nil, name = T.ALL } or list[i - 1]
        ch.def = d
        ch:SetShown(d ~= nil and (i == 1 or #list > 0))
        if d then
            ch.label:SetText(d.name)
            ch:SetWidth(math.max(52, math.min(120, 24 + #tostring(d.name) * 6)))
            local on = (fProf == d.key)
            ch.bg:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], on and 0.10 or 0)
            setBorder(ch.edge, on and ACCENT[1] or 1, on and ACCENT[2] or 1, on and ACCENT[3] or 1, on and 0.75 or 0.10)
            ch.label:SetTextColor(on and ACCENT[1] or MUTED[1], on and ACCENT[2] or MUTED[2], on and ACCENT[3] or MUTED[3])
        end
    end
end

local function renderFinder(msgOverride)
    if not finder then return end
    local st = ns.SearchState()
    updateProfChips(st)
    local list = filteredResults(st)
    local total = st.n or 0
    local n = #list
    local msg
    if msgOverride then msg = msgOverride
    elseif st.status == "searching" then msg = (total == 1) and T.FSEARCHING1 or T.FSEARCHING:format(total)
    elseif st.status == "done" or st.status == "noroute" then
        if fProf and total > 0 then msg = T.FFOUNDF:format(n, total)
        else msg = (n == 1) and T.FFOUND1 or (n > 1 and T.FFOUND:format(n) or "") end
    else msg = T.FIDLE end
    if st.status == "idle" and not msgOverride then msg = "" end   -- the idle hint is shown in the middle instead
    finder.status:SetText(msg)
    if st.status == "searching" then finder.status:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    else finder.status:SetTextColor(MUTED[1], MUTED[2], MUTED[3]) end
    local items = buildItems(list)
    local ni = #items
    local maxOff = math.max(0, ni - FROWS)
    fOffset = math.max(0, math.min(maxOff, fOffset))
    -- scroll bar (only if there are more rows than visible)
    finder.track:SetShown(ni > FROWS)
    if ni > FROWS then
        local th = FROWS * FROW_H
        local h = math.max(24, math.floor(th * FROWS / ni))
        finder.thumb:SetHeight(h)
        finder.thumb:ClearAllPoints()
        finder.thumb:SetPoint("TOP", finder.track, "TOP", 0, -math.floor((th - h) * fOffset / maxOff))
    end
    -- rows are laid out one after another: headings are shorter than crafter rows
    local y, full = 0, false
    for i = 1, FMAXROWS do
        local row, it = finder.rows[i], items[fOffset + i]
        local h = it and (it.header and FHDR_H or FROW_ITEM_H)
        if it and not full and y + h > FROWS * FROW_H + 2 then full = true end
        if not it or full then
            row.res = false
            row:SetShown(false)
        else
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", finder, "TOPLEFT", 32, -(FLIST_TOP + y))
            row:SetHeight(h)
            row:SetShown(true)
            y = y + h + (it.header and 4 or 2)
            local head = it.header and true or false
            row.hname:SetShown(head); row.hn:SetShown(head); row.hband:SetShown(head); row.hline:SetShown(head)
            row.bg:SetShown(not head); row.edge.t:SetShown(not head); row.edge.b:SetShown(not head)
            row.edge.l:SetShown(not head); row.edge.r:SetShown(not head)
            row.hl:SetShown(not head); row.bar:SetShown(not head); row.dot:SetShown(not head)
            row.name:SetShown(not head); row.prof:SetShown(not head); row.info:SetShown(not head)
            row.whisper:SetShown(not head); row.view:SetShown(not head)
            if head then
                row.res = false
                row.hname:SetText(it.label)
                row.hn:SetText(it.n == 1 and T.FNCRAFT1 or T.FNCRAFT:format(it.n))
            else
                local r = it.res
                row.res = r
                row.name:SetText(r.who)
                row.prof:SetText(r.prof)
                -- everyone who answers is online right now; level, recipes and home realm of the crafter
                local parts = { "|cff66dd88" .. T.FONLINE .. "|r" }
                if r.cur and r.max then parts[#parts + 1] = r.cur .. " / " .. r.max end
                parts[#parts + 1] = T.FRECIPES:format(r.count)
                local okr, realm = pcall(function() return ns.HomeRealmShort and r.guid and ns.HomeRealmShort(r.guid, true) end)
                if okr and realm then parts[#parts + 1] = realm end
                row.info:SetText(table.concat(parts, "  ·  "))
            end
        end
    end
    -- friendly states with nothing to list: idle, searching, nobody answered, nowhere to ask, filter without crafters
    local empty = ""
    if total == 0 then
        if st.status == "done" then empty = T.FNOBODY
        elseif st.status == "noroute" then empty = T.FNOROUTE
        elseif st.status == "searching" then empty = T.FWAIT
        else empty = T.FIDLE end
    end
    if total > 0 and n == 0 then empty = T.FNOFILTER end
    finder.empty:SetText(empty or "")
    finder.hint:SetShown(n > 0)
    finder.clear:SetEnabled(total > 0 or st.status ~= "idle" or (finder.edit:GetText() or "") ~= "")
end

local liveToken = 0   -- each keystroke / manual search invalidates the pending "search while typing"

local function runSearch()
    liveToken = liveToken + 1
    fProf = nil
    local ok, why = ns.Search(finder.edit:GetText() or "")
    if not ok then renderFinder(why == "cooldown" and T.FCOOL or T.FSHORT) else fOffset = 0; renderFinder() end
end

-- Search while typing: half a second after the last keystroke the search starts by itself. The game limits how
-- often one can search (cooldown), so while it is active the attempt is repeated every second (up to 5 times).
local LIVE_DELAY = 0.5
local function scheduleLive()
    liveToken = liveToken + 1
    local tok = liveToken
    if not (C_Timer and C_Timer.After and ns.CleanSearch) then return end
    local function attempt(left)
        if tok ~= liveToken or not finder or not finder:IsShown() then return end
        local text = ns.CleanSearch(finder.edit:GetText() or "")
        if #text < 2 then return end
        local st = ns.SearchState()
        if st.status ~= "idle" and st.text == text then return end   -- that very search is already running or done
        local ok, why = ns.Search(text)
        if ok then
            fProf = nil; fOffset = 0
            renderFinder()
        elseif why == "cooldown" and left > 0 then
            C_Timer.After(1, function() attempt(left - 1) end)
        end
    end
    C_Timer.After(LIVE_DELAY, function() attempt(5) end)
end

-- Clear button: empties the text, closes the search in progress and removes filters and results
local function clearSearch()
    liveToken = liveToken + 1
    if ns.SearchCancel then ns.SearchCancel("limpiar") end
    fProf = nil; fOffset = 0
    finder.edit:SetText("")
    renderFinder()
end

local function createFinder()
    if not frame then createFrame() end
    finder = CreateFrame("Frame", "CrossRealmCraftersFinder", frame)
    finder:SetPoint("TOPLEFT", 1, -1)
    finder:SetPoint("BOTTOMRIGHT", -1, 1)
    finder:SetFrameLevel(frame:GetFrameLevel() + 50)
    finder:EnableMouse(true)
    finder:EnableMouseWheel(true)
    local bg = rect(finder, "BACKGROUND", WIN_BG[1], WIN_BG[2], WIN_BG[3], 1)
    bg:SetAllPoints()
    local head = grad(finder:CreateTexture(nil, "BACKGROUND", nil, 1), "VERTICAL", { 1, 1, 1, 0.025 }, { 1, 1, 1, 0 })
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(HEAD_H - 1)
    local accent = rect(finder, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
    finder.logo = makeIcon(finder, 44)
    finder.logo:SetPoint("TOPLEFT", 17, -17)
    finder.logo:SetIcon(ADDON_ICON)
    finder.logo:SetEdge(1, 1, 1, 0.14)
    accent:SetSize(3, 44); accent:SetPoint("TOPLEFT", 73, -17)
    finder.title = fs(finder, 21, { 1, 1, 1 })
    finder.title:SetPoint("TOPLEFT", 87, -16)
    finder.title:SetText(T.FTITLE)
    finder.sub = fs(finder, 12, MUTED)
    finder.sub:SetPoint("TOPLEFT", finder.title, "BOTTOMLEFT", 0, -8)
    finder.sub:SetWidth(W - 260)
    finder.sub:SetWordWrap(false)
    finder.sub:SetText(T.FSUB)
    local top = rect(finder, "ARTWORK", 1, 1, 1, 0.06)
    top:SetPoint("TOPLEFT", 0, -HEAD_H); top:SetPoint("TOPRIGHT", 0, -HEAD_H); top:SetHeight(1)

    local close = makeButton(finder, 28, 28, "×", false)
    close:SetPoint("TOPRIGHT", -10, -10)
    close:SetScript("OnClick", function() frame:Hide() end)
    finder.back = makeButton(finder, 150, 28, T.FBACK, false)
    finder.back:SetPoint("RIGHT", close, "LEFT", -8, 0)
    finder.back:SetScript("OnClick", function() finder:Hide() end)

    -- text field (same style as the recipe search) and Search button
    local edit = CreateFrame("EditBox", "CrossRealmCraftersFinderBox", finder)
    edit:SetSize(W - 64 - 112 - 90 - 20, 34)
    edit:SetPoint("TOPLEFT", 32, -(HEAD_H + 18))
    edit:SetAutoFocus(false)
    edit:SetFont(FONT, 14 * FONT_SCALE, "")
    edit:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    edit:SetTextInsets(14, 14, 0, 0)
    edit:SetMaxLetters(30)
    edit.bg = rect(edit, "BACKGROUND", 1, 1, 1, 0.04)
    edit.bg:SetAllPoints()
    edit.edge = border(edit, 1, 1, 1, 0.09)
    edit.placeholder = fs(edit, 14, MUTED)
    edit.placeholder:SetPoint("LEFT", 14, 0)
    edit.placeholder:SetText(T.FPLACE)
    edit:SetScript("OnTextChanged", function(self, userInput)
        self.placeholder:SetShown((self:GetText() or "") == "")
        if finder and finder.clear and finder.rows then renderFinder() end
        if userInput then scheduleLive() end   -- only what the player types, never a programmatic SetText
    end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus(); runSearch() end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusGained", function(self) setBorder(self.edge, ACCENT[1], ACCENT[2], ACCENT[3], 0.70) end)
    edit:SetScript("OnEditFocusLost", function(self) setBorder(self.edge, 1, 1, 1, 0.09) end)
    finder.edit = edit
    finder.go = makeButton(finder, 112, 34, T.FGO, true)
    finder.go:SetPoint("LEFT", edit, "RIGHT", 10, 0)
    finder.go:SetScript("OnClick", runSearch)
    finder.clear = makeButton(finder, 90, 34, T.FCLEAR, false)
    finder.clear:SetPoint("LEFT", finder.go, "RIGHT", 10, 0)
    finder.clear:SetScript("OnClick", clearSearch)

    finder.status = fs(finder, 13, MUTED)
    finder.status:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 2, -12)

    -- profession filter: "All" + the professions of the results
    finder.chips = {}
    local prev
    for i = 1, FCHIPS do
        local ch = CreateFrame("Button", nil, finder)
        ch:SetSize(60, 24)
        if prev then ch:SetPoint("LEFT", prev, "RIGHT", 4, 0) else ch:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 0, -34) end
        ch.bg = rect(ch, "BACKGROUND", 1, 1, 1, 0); ch.bg:SetAllPoints()
        ch.edge = border(ch, 1, 1, 1, 0.10)
        ch.hl = rect(ch, "HIGHLIGHT", 1, 1, 1, 0.06); ch.hl:SetAllPoints()
        ch.label = fs(ch, 11, MUTED, "CENTER")
        ch.label:SetPoint("CENTER")
        ch:SetScript("OnClick", function(self)
            fProf = self.def and self.def.key or nil
            fOffset = 0
            renderFinder()
        end)
        ch:Hide()
        finder.chips[i] = ch
        prev = ch
    end

    -- results list (filled as they arrive); mouse wheel or bar to see more
    finder.rows = {}
    finder.track = CreateFrame("Button", nil, finder)
    finder.track:SetSize(8, FROWS * FROW_H - 4)
    finder.track:SetPoint("TOPLEFT", 32 + FROW_W + 6, -FLIST_TOP)
    local trackBg = rect(finder.track, "BACKGROUND", 1, 1, 1, 0.04); trackBg:SetAllPoints()
    finder.thumb = CreateFrame("Frame", nil, finder.track)
    finder.thumb:SetSize(8, 40)
    finder.thumb:SetPoint("TOP")
    local thumbBg = rect(finder.thumb, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.45); thumbBg:SetAllPoints()
    -- click on the bar: jumps to that position (if the client gives the cursor); up/down otherwise
    finder.track:SetScript("OnClick", function(self)
        local st = ns.SearchState()
        local n = #buildItems(filteredResults(st))
        if n <= FROWS then return end
        local frac
        if GetCursorPosition and self.GetTop and self.GetEffectiveScale then
            local ok, _, y = pcall(GetCursorPosition)
            local top, sc, h = self:GetTop(), self:GetEffectiveScale(), self:GetHeight()
            if ok and y and top and sc and sc > 0 and h and h > 0 then frac = (top - y / sc) / h end
        end
        if frac then fOffset = math.floor(math.max(0, math.min(1, frac)) * (n - FROWS) + 0.5)
        else fOffset = fOffset + FROWS end
        renderFinder()
    end)
    for i = 1, FMAXROWS do
        local row = CreateFrame("Button", nil, finder)
        row:SetSize(FROW_W, FROW_ITEM_H)
        row:SetPoint("TOPLEFT", 32, -(FLIST_TOP + (i - 1) * FROW_H))
        -- recipe heading: golden title, faint band and crafter counter
        row.hband = rect(row, "BACKGROUND", 1, 1, 1, 0.035)
        row.hband:SetAllPoints()
        row.hline = rect(row, "ARTWORK", 1, 1, 1, 0.08)
        row.hline:SetPoint("BOTTOMLEFT", 0, 0); row.hline:SetPoint("BOTTOMRIGHT", 0, 0); row.hline:SetHeight(1)
        row.hname = fs(row, 14, { 1, 1, 1 })
        row.hname:SetPoint("LEFT", 12, 0)
        row.hn = fs(row, 11, ACCENT, "RIGHT")
        row.hn:SetPoint("RIGHT", -12, 0)
        -- crafter row: no fill and no outline; hover = white 5 %
        row.bg = rect(row, "BACKGROUND", 1, 1, 1, 0); row.bg:SetAllPoints()
        row.edge = border(row, 1, 1, 1, 0)
        row.hl = rect(row, "HIGHLIGHT", 1, 1, 1, 0.05); row.hl:SetAllPoints()
        row.bar = rect(row, "ARTWORK", 1, 1, 1, 0)   -- kept (the render toggles it) but invisible: no side bar in this style
        row.dot = rect(row, "ARTWORK", GREEN[1], GREEN[2], GREEN[3], 1)   -- online
        row.dot:SetSize(7, 7); row.dot:SetPoint("TOPLEFT", 16, -11)
        row.name = fs(row, 14, { 1, 1, 1 })
        row.name:SetPoint("TOPLEFT", 31, -6)
        row.prof = fs(row, 13, TEXT)
        row.prof:SetPoint("LEFT", row.name, "RIGHT", 14, 0)
        row.info = fs(row, 11, MUTED)
        row.info:SetPoint("BOTTOMLEFT", 31, 5)
        row.info:SetWidth(FROW_W - 31 - 230)
        row.info:SetWordWrap(false)
        -- "Whisper" is the cyan button and "View recipes" the grey one, in that order from left to right (as in the mock-up)
        row.view = makeButton(row, 108, 26, T.FVIEW, false)
        row.view:SetPoint("RIGHT", -10, 0)
        row.whisper = makeButton(row, 96, 26, T.WHISPER, true)
        row.whisper:SetPoint("RIGHT", row.view, "LEFT", -8, 0)
        row.whisper:SetScript("OnClick", function() if row.res then whisperName(row.res.who) end end)
        -- opens their profession window (full recipe list)
        row.view:SetScript("OnClick", function() if row.res then ns.OpenCrafter(row.res) end end)
        -- click on the row: full list with the usual request (opens the normal recipe window)
        row:SetScript("OnClick", function() if row.res then ns.OpenCrafter(row.res) end end)
        row:Hide()
        finder.rows[i] = row
    end
    finder.empty = fs(finder, 14, MUTED, "CENTER")
    finder.empty:SetPoint("TOP", finder, "TOP", 0, -(FLIST_TOP + 90))
    finder.empty:SetWidth(520)
    finder.empty:SetWordWrap(true)
    if finder.empty.SetSpacing then finder.empty:SetSpacing(6) end
    finder.hint = fs(finder, 11, MUTED)
    finder.hint:SetPoint("BOTTOMLEFT", 32, 14)
    finder.hint:SetText(T.FHINT)
    finder:SetScript("OnMouseWheel", function(_, delta) fOffset = fOffset - delta; renderFinder() end)
    finder:Hide()
end

function ns.FinderUpdate() if finder and finder:IsShown() then renderFinder() end end
function ns.FinderHide() if finder then finder:Hide() end end
function ns.FinderShown() return finder ~= nil and finder:IsShown() and true or false end

-- /cf search [text] and the "Find crafters" button: opens the panel and, if there is text, searches
function ns.OpenFinder(text)
    ns.UserOpen()
    if not frame then createFrame() end
    ns.InstallHide()
    if not finder then createFinder() end
    -- if a load is in progress, the panel covers it without cancelling it
    finder.back:SetEnabled(state.data ~= nil)
    if (text or "") ~= "" then finder.edit:SetText(ns.CleanSearch and ns.CleanSearch(text) or "") end
    finder:Show()
    frame:Show()
    frame:Raise()
    fOffset = 0
    renderFinder()
    if (text or "") ~= "" then runSearch() end
end

-- minimap button: left click = finder open/closed; right click = main window
function ns.ToggleFinder()
    if frame and frame:IsShown() and finder and finder:IsShown() then frame:Hide() else ns.OpenFinder() end
end
function ns.ToggleMain()
    if frame and frame:IsShown() and not (finder and finder:IsShown()) then frame:Hide(); return end
    if finder then finder:Hide() end
    ns.ShowOwn()
end

--------------------------------------------------------------------------
-- Loading state: the window opens the instant you click, with an animated indicator,
-- the current step, the real chunk progress and, on failure, the error with "Retry".
-- Core.lua only calls ns.LoadStart / LoadStep / LoadProgress / LoadFail; ShowData replaces it
-- with the recipes in the same window.
--------------------------------------------------------------------------
local ld = {}            -- { status = "loading"|"error"|nil, target, prof, step, t0, cur, total, title, detail, onCancel, onRetry }
local loader

-- Rule: if the user closes the window (X or Escape), NOTHING can open it again except a new click
-- on a link or /cf. Late or duplicate replies, retries and timers can only UPDATE an
-- already visible window. An opening permission (ns.UserOpen) is granted by the click, /cf and "Retry"; it is withdrawn on close.
local OPEN_GRACE = 40
local openUntil = 0
function ns.UserOpen() openUntil = GetTime() + OPEN_GRACE end
local function mayShow(what)
    if frame and frame:IsShown() then return true end
    if GetTime() <= openUntil then return true end
    return false
end
ns.MayShow = mayShow

local function stopLoad()
    ld.status = nil
    if loader then loader:Hide() end
end

local function renderLoad()
    if not (loader and ld.status) then return end
    local err = ld.status == "error"
    loader.title:SetText(err and ld.title or T.LOADING)
    if err then loader.title:SetTextColor(1, 0.55, 0.3) else loader.title:SetTextColor(1, 1, 1) end
    loader.step:SetText(err and ld.detail or ld.step or "")
    loader.track:SetShown(not err)
    loader.cancel:SetShown(not err)
    loader.retry:SetShown(err)
    loader.close:SetShown(err)
    loader.sub:SetShown(not err)
    if err then return end
    if ld.total and ld.total > 0 then
        loader.sub:SetText(T.CHUNKS:format(ld.cur or 0, ld.total))
        loader.fill:SetWidth(math.max(1, 298 * math.min(1, (ld.cur or 0) / ld.total)))
    else
        loader.sub:SetText(T.WAITING:format(math.max(0, math.floor(GetTime() - (ld.t0 or GetTime())))))
    end
end

local function loadSweep(_, dt)
    if not (loader and ld.status == "loading") then return end
    if not (ld.total and ld.total > 0) then
        -- moving bar: a segment bouncing from side to side
        local p = (GetTime() * 0.9) % 2
        if p > 1 then p = 2 - p end
        p = p * p * (3 - 2 * p)
        loader.fill:SetWidth(90)
        loader.fill:ClearAllPoints()
        loader.fill:SetPoint("LEFT", loader.track, "LEFT", 1 + p * (298 - 90), 0)
    else
        loader.fill:ClearAllPoints()
        loader.fill:SetPoint("LEFT", loader.track, "LEFT", 1, 0)
    end
    local sec = math.floor(GetTime() - (ld.t0 or GetTime()))
    if sec ~= ld.shownSec then ld.shownSec = sec; renderLoad() end
end

-- X, Escape and "Cancel" end up here (idempotent): cancels the request in progress
function ns.LoadCancel()
    local cancel = (ld.status == "loading") and ld.onCancel or nil
    stopLoad()
    if cancel then pcall(cancel) end
end

-- Closing the window (X or Escape) cancels the request in progress, during the load or with data already shown: its
-- timers and replies are invalidated. It is ALWAYS installed (also if the window was opened without a load,
-- e.g. /cf view with cached data).
function ns.InstallHide()
    if not frame then return end
    frame:SetScript("OnHide", function()
        openUntil = 0
        hideTip()
        -- closing the window closes the finder: replies arriving afterwards are ignored
        if ns.SearchCancel then pcall(ns.SearchCancel, "window closed (X or Escape)") end
        if finder then finder:Hide() end
        local wasLoading = ld.status == "loading"
        ns.LoadCancel()
        if loader then stopLoad() end
        if not wasLoading and ns.CancelRequest then pcall(ns.CancelRequest, "window closed (X or Escape)") end
    end)
end

local function createLoader()
    loader = CreateFrame("Frame", "CrossRealmCraftersLoader", frame)
    loader:SetPoint("TOPLEFT", 1, -HEAD_H - 1)
    loader:SetPoint("BOTTOMRIGHT", -1, 1)
    loader:SetFrameLevel(frame:GetFrameLevel() + 40)
    loader:EnableMouse(true)
    local bg = rect(loader, "BACKGROUND", WIN_BG[1], WIN_BG[2], WIN_BG[3], 1)
    bg:SetAllPoints()
    loader.title = fs(loader, 20, { 1, 1, 1 }, "CENTER")
    loader.title:SetPoint("CENTER", 0, 80)
    loader.step = fs(loader, 14, TEXT, "CENTER")
    loader.step:SetPoint("TOP", loader.title, "BOTTOM", 0, -16)
    loader.step:SetWidth(560)
    loader.step:SetWordWrap(true)
    -- bar track (300 x 6): animated segment or real progress fill
    loader.track = CreateFrame("Frame", nil, loader)
    loader.track:SetSize(300, 6)
    loader.track:SetPoint("CENTER", 0, -10)
    local tbg = rect(loader.track, "BACKGROUND", 0, 0, 0, 0.55)
    tbg:SetAllPoints()
    border(loader.track, 1, 1, 1, 0.13)
    loader.fill = grad(loader.track:CreateTexture(nil, "ARTWORK"), "HORIZONTAL", { ACCENT[1], ACCENT[2], ACCENT[3], 1 }, { VIOLET[1], VIOLET[2], VIOLET[3], 1 })
    loader.fill:SetHeight(4)
    loader.fill:SetWidth(90)
    loader.fill:SetPoint("LEFT", loader.track, "LEFT", 1, 0)
    loader.sub = fs(loader, 12, MUTED, "CENTER")
    loader.sub:SetPoint("TOP", loader.track, "BOTTOM", 0, -12)
    loader.cancel = makeButton(loader, 120, 30, T.CANCEL, false)
    loader.cancel:SetPoint("CENTER", 0, -90)
    loader.cancel:SetScript("OnClick", function() ns.LoadCancel(); frame:Hide() end)
    loader.retry = makeButton(loader, 120, 30, T.RETRY, true)
    loader.retry:SetPoint("CENTER", -68, -60)
    loader.retry:SetScript("OnClick", function()
        local again = ld.onRetry
        if again then pcall(again) end
    end)
    loader.close = makeButton(loader, 120, 30, T.CLOSE, false)
    loader.close:SetPoint("CENTER", 68, -60)
    loader.close:SetScript("OnClick", function() stopLoad(); frame:Hide() end)
    loader:SetScript("OnUpdate", loadSweep)
    loader:Hide()
    -- closing the window (X or Escape) while loading cancels the request
    ns.InstallHide()
end

-- info = { target, prof, guid, skillLine, step, onCancel, onRetry }
function ns.LoadStart(info)
    ns.UserOpen()   -- clicking the link (or "Retry") is an opening requested by the user
    if not frame then createFrame() end
    if not loader then createLoader() end
    local plain = ns.Plain or function(s) return (tostring(s or ""):gsub("|", "")) end
    ld = { status = "loading", target = plain(info.target, 64), prof = plain(info.prof, 60), step = info.step or "",
        t0 = GetTime(), onCancel = info.onCancel, onRetry = info.onRetry }
    state.data = nil
    updateTabs(nil)
    if finder then finder:Hide() end
    local class
    if info.guid and GetPlayerInfoByGUID then
        local okc, _, _, eng = pcall(GetPlayerInfoByGUID, info.guid)
        if okc and type(eng) == "string" then class = eng end
    end
    local color = class and C_ClassColor and C_ClassColor.GetClassColor(class)
    frame.player:SetText(color and color:WrapTextInColorCode(ld.target) or ld.target)
    if color and type(color.r) == "number" then frame.accent:SetColorTexture(color.r, color.g, color.b, 0.9)
    else frame.accent:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9) end
    frame.meta:SetText(ld.prof)
    frame.realm:SetText("")
    local okr, realmTxt = pcall(function() return ns.HomeRealmShort and info.guid and ns.HomeRealmShort(info.guid, true) end)
    if okr and realmTxt then frame.realm:SetText(realmTxt) end
    frame.rankName:SetText(ld.prof)
    frame.rank:SetText("")
    frame.bar.fill:Hide(); frame.bar.shine:Hide()
    frame.notice:SetText("")
    frame.count:SetText("")
    frame.whisper:SetEnabled(false)
    loader:Show()
    frame:Show()
    frame:Raise()
    renderLoad()
end

function ns.LoadStep(text)
    if ld.status ~= "loading" then return end
    ld.step = text
    renderLoad()
end

function ns.LoadProgress(cur, total)
    if ld.status ~= "loading" then return end
    ld.cur, ld.total = cur, total
    renderLoad()
end

function ns.LoadFail(title, detail)
    if ld.status ~= "loading" then return end
    ld.status, ld.title, ld.detail = "error", title, detail
    renderLoad()
end

function ns.LoadActive() return ld.status == "loading" end
-- closes the CrossRealm Crafters window (e.g. before letting Blizzard's native window open)
function ns.HideWindow() if frame and frame:IsShown() then frame:Hide() end end
function ns.WindowShown() return frame ~= nil and frame:IsShown() and true or false end
function ns.LoadState()
    return { status = ld.status, target = ld.target, prof = ld.prof, step = ld.step, cur = ld.cur, total = ld.total,
        title = ld.title, detail = ld.detail, loader = loader }
end

-- short, friendly notice for a profession that is not loaded yet (idle / loading / failed)
local function updateUnloaded(data)
    local u = frame and frame.unl
    if not u then return end
    if ensureOverlays then ensureOverlays() end
    if not (data and data.unscanned) then u:Hide(); syncOverlays(); return end
    local name = (ns.Plain or function(s) return (tostring(s or ""):gsub("|", "")) end)(data.name or "", 40)
    u.icon:SetIcon(ADDON_ICON)
    local canLoad = type(data.spell) == "string" and data.spell ~= ""
    if data.loading then
        u.title:SetText(T.UWAIT:format(name)); u.sub:SetText(T.UWAITSUB); u.btn.label:SetText(T.UWAIT:format(name))
        u.btn:SetAlpha(0.5)
    elseif data.loadFail then
        u.title:SetText(T.UFAIL:format(name)); u.sub:SetText(T.UFAILSUB); u.btn.label:SetText(T.URETRY)
        u.btn:SetAlpha(canLoad and 1 or 0)
    else
        u.title:SetText(T.UTITLE:format(name)); u.sub:SetText(T.USUB); u.btn.label:SetText(T.UBTN:format(name))
        u.btn:SetAlpha(canLoad and 1 or 0)
    end
    secureLoad(u.btn.sec, data.spell, true)
    u:Show()
    syncOverlays()
end

-- creates the secure overlays that are still missing (never in combat: they are protected frames)
ensureOverlays = function()
    if not frame or (InCombatLockdown and InCombatLockdown()) then return end
    local function mk(v)
        if v and not rawget(v, "sec") then v.sec = makeOverlay(v, v.tabPre, v.tabPost) end
    end
    for i = 1, MAX_TABS do mk(frame.tabs and frame.tabs[i]) end
    if frame.unl then mk(frame.unl.btn) end
end
function ns.UnloadedState() return frame and frame.unl and { shown = frame.unl:IsShown() } or nil end

function ns.ShowData(sender, data)
    if not mayShow("ShowData") then return false end
    if not frame then createFrame() end
    ns.InstallHide()
    -- the recipes replace the load in the same window (without closing or reopening it)
    if ld.status then ld.status = nil end
    if loader then loader:Hide() end
    if finder then finder:Hide() end
    -- the player name and the drawn texts never carry "|" (colors, |H links, |T textures)
    local plain = ns.Plain or function(s) return (tostring(s or ""):gsub("|", "")) end
    local owner = plain(data.owner or sender, 64)
    data.name = data.name and plain(data.name, 60) or data.name
    data.notice = data.notice and plain(data.notice, 200) or data.notice
    state.data, state.owner, state.query = data, sender, ""
    state.collapsed = {}
    state.diff = nil
    if frame.updateChips then frame.updateChips() end
    CrossRealmCraftersSearchBox:SetText("")
    state.query = ""
    state.selected = data.recipes[1]
    local color = data.class and C_ClassColor and C_ClassColor.GetClassColor(data.class)
    frame.player:SetText(color and color:WrapTextInColorCode(owner) or owner)
    if color and type(color.r) == "number" then
        frame.accent:SetColorTexture(color.r, color.g, color.b, 0.9)
    else
        frame.accent:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
    end
    local meta = (data.level and data.level > 0) and T.LEVEL:format(data.level) or ""
    if data.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] then
        meta = meta .. (meta ~= "" and " · " or "") .. LOCALIZED_CLASS_NAMES_MALE[data.class]
    end
    frame.meta:SetText(meta)
    -- home realm of the owner (GUID realmID) and whether it matches yours
    local okr, realmTxt = pcall(function() return ns.HomeRealmShort and data.guid and ns.HomeRealmShort(data.guid, true) end)
    frame.realm:SetText((okr and realmTxt) or "")
    -- profession: icon, name and skill bar
    frame.rankName:SetText(data.name or "")
    local barW = 250
    if data.cur and (data.max or 0) > 0 then
        frame.rank:SetText("|cff4cc9f0" .. data.cur .. "|r / " .. (data.max or 0))
        local frac = math.min(1, data.cur / math.max(1, data.max or 1))
        frame.bar.fill:SetWidth(math.max(1, (barW - 2) * frac))
        frame.bar.fill:Show(); frame.bar.shine:Show()
    elseif data.rankName then
        -- someone else's link: only the rank (from the spellID) and its max are known, not the current points
        frame.rank:SetText(data.rankName .. " · " .. T.MAX .. " " .. (data.max or 0))
        frame.bar.fill:Hide(); frame.bar.shine:Hide()
    else
        frame.rank:SetText(T.UNKNOWN)
        frame.bar.fill:Hide(); frame.bar.shine:Hide()
    end
    frame.notice:SetText(data.notice or "")
    frame.whisper:SetEnabled(sender ~= UnitName("player"))
    updateTabs(data)
    frame:Show()
    frame:Raise()
    rebuildList()
    updateDetail()
    updateUnloaded(data)
    syncOverlays()
end

-- reload item names when the client downloads them
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
pcall(ev.RegisterEvent, ev, "ITEM_DATA_LOAD_RESULT")
pcall(ev.RegisterEvent, ev, "SPELL_DATA_LOAD_RESULT")
pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        -- tab attributes could not change in combat: bring them up to date now
        if ensureOverlays then ensureOverlays() end
        if combatPending then
            combatPending = false
            ns.RefreshTabs()
            if frame and frame:IsShown() and state.data then updateUnloaded(state.data) end
        end
        syncOverlays()   -- also hides overlays left over if the window was closed during combat
        return
    end
    if frame and frame:IsShown() and state.selected then updateDetail() end
    if ctip and ctip:IsShown() then pcall(refreshTip) end
    -- item data arrived: names of the list take their quality color
    if frame and frame:IsShown() and view then
        pcall(view.scrollBox.ForEachFrame, view.scrollBox, function(row)
            if row.recipe and row.text then styleRecipeRow(row, row.recipe) end
        end)
    end
end)
