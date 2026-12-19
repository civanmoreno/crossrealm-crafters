-- CrossRealm Crafters: ventana de recetas. Estilo minimalista oscuro (fondo SÓLIDO) con acentos dorados suaves.
-- Todo dibujado con texturas de color (sin marcos de Blizzard); lista con ScrollBox.
-- Estructura: cabecera (jugador | profesión) · columna izquierda (buscador, filtros, lista)
-- · panel derecho (tarjeta del objeto, información, reactivos) · pie (contador y acciones).
local ADDON, ns = ...
local es = (GetLocale() or ""):sub(1, 2) == "es"
local T = es and {
    SEARCH = "Buscar receta, categoría o reactivo", ALL = "Todas", RECIPES = "%d de %d recetas", REAGENTS = "Reactivos", WHISPER = "Susurrar",
    LEVEL = "Nivel %d", EMPTY = "Sin resultados", INFO = "Información", NREAG = "%d reactivos", ONEREAG = "1 reactivo",
    COLLAPSE = "Plegar todo", EXPAND = "Desplegar todo", MAX = "máx.", UNKNOWN = "nivel desconocido",
    DIFF = { [0] = "Óptima", "Media", "Fácil", "Trivial" },
    LOADING = "Cargando recetas", WAITING = "Esperando respuesta… %d s", CHUNKS = "Trozos recibidos: %d de %d",
    CANCEL = "Cancelar", RETRY = "Reintentar", CLOSE = "Cerrar",
    FIND = "Buscar artesanos", FTITLE = "Buscar artesanos",
    FSUB = "Escribe una profesión o un objeto («encantamiento», «capa»). Se pregunta en vivo a los jugadores conectados con CrossRealm Crafters.",
    FPLACE = "Profesión, objeto o receta", FGO = "Buscar", FBACK = "Volver a las recetas",
    FSEARCHING = "Buscando… %d respuestas", FSEARCHING1 = "Buscando… 1 respuesta", FFOUND = "%d artesanos encontrados",
    FFOUND1 = "1 artesano encontrado", FIDLE = "Escribe al menos 2 letras y pulsa Intro.",
    FSHORT = "Escribe al menos 2 letras.", FCOOL = "Espera unos segundos entre búsquedas.",
    FNOBODY = "Nadie ha respondido.\n\nSolo responden jugadores conectados que tengan CrossRealm Crafters y alguna profesión con coincidencias. Puede que la búsqueda no llegue a jugadores de otro reino de origen.",
    FNOROUTE = "No hay por dónde preguntar.\n\nLa búsqueda usa el canal oculto de CrossRealm Crafters, la hermandad y el grupo, y ahora no hay ninguno disponible. Prueba de nuevo en unos segundos.",
    FRECIPES = "%d recetas", FHINT = "Clic en un resultado o en «Ver recetas» para abrir su profesión · rueda del ratón para ver más",
    FCLEAR = "Limpiar", FVIEW = "Ver recetas", FFOUNDF = "%d de %d artesanos (filtrados por profesión)",
    FNOFILTER = "Ningún artesano de esa profesión.\n\nElige «Todas» para ver el resto de resultados.",
    UNSCANNED = "Esta profesión aún no se ha cargado.\n\nÁbrela una vez en el juego para cargar sus recetas.",
    AUTOLOADING = "Cargando…\n\nSe están leyendo tus recetas de esta profesión; aparecerán solas en unos segundos.",
    TABLOADING = "cargando…",
} or {
    SEARCH = "Search recipe, category or reagent", ALL = "All", RECIPES = "%d of %d recipes", REAGENTS = "Reagents", WHISPER = "Whisper",
    LEVEL = "Level %d", EMPTY = "No results", INFO = "Information", NREAG = "%d reagents", ONEREAG = "1 reagent",
    COLLAPSE = "Collapse all", EXPAND = "Expand all", MAX = "max", UNKNOWN = "unknown level",
    DIFF = { [0] = "Optimal", "Medium", "Easy", "Trivial" },
    LOADING = "Loading recipes", WAITING = "Waiting for a reply… %d s", CHUNKS = "Chunks received: %d of %d",
    CANCEL = "Cancel", RETRY = "Retry", CLOSE = "Close",
    FIND = "Find crafters", FTITLE = "Find crafters",
    FSUB = "Type a profession or an item (\"enchanting\", \"cloak\"). Players online with CrossRealm Crafters are asked live.",
    FPLACE = "Profession, item or recipe", FGO = "Search", FBACK = "Back to recipes",
    FSEARCHING = "Searching… %d replies", FSEARCHING1 = "Searching… 1 reply", FFOUND = "%d crafters found",
    FFOUND1 = "1 crafter found", FIDLE = "Type at least 2 letters and press Enter.",
    FSHORT = "Type at least 2 letters.", FCOOL = "Wait a few seconds between searches.",
    FNOBODY = "Nobody replied.\n\nOnly online players running CrossRealm Crafters with a matching profession answer. The search may not reach players from another home realm.",
    FNOROUTE = "Nowhere to ask.\n\nThe search uses CrossRealm Crafters's hidden channel, your guild and your group, and none is available right now. Try again in a few seconds.",
    FRECIPES = "%d recipes", FHINT = "Click a result or \"View recipes\" to open their profession · mouse wheel for more",
    FCLEAR = "Clear", FVIEW = "View recipes", FFOUNDF = "%d of %d crafters (filtered by profession)",
    FNOFILTER = "No crafters with that profession.\n\nPick \"All\" to see the other results.",
    UNSCANNED = "This profession has not been loaded yet.\n\nOpen it once in the game to load its recipes.",
    AUTOLOADING = "Loading…\n\nYour recipes for this profession are being read; they will appear by themselves in a few seconds.",
    TABLOADING = "loading…",
}
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- paleta (maqueta/v3.html): fondo sólido, oro suave, texto cálido
local GOLD = { 0.83, 0.71, 0.42 }
local GOLD_HI = { 0.95, 0.84, 0.56 }
local MUTED = { 0.55, 0.54, 0.51 }
local TEXT = { 0.91, 0.90, 0.87 }
-- dificultad: naranja, amarillo, verde, gris
local DIFF = {
    [0] = { 1, 0.54, 0.30 }, [1] = { 0.95, 0.83, 0.29 }, [2] = { 0.37, 0.75, 0.42 }, [3] = { 0.48, 0.48, 0.48 },
}
-- medidas
local W, H = 880, 600
local HEAD_H, FOOT_H = 122, 46   -- 32 px más de cabecera: fila de pestañas de profesión
local LEFT_W = 364          -- ancho de la columna izquierda (hasta el divisor)
local CARD_W = 474          -- ancho de la tarjeta/contenido del detalle
local CW = CARD_W - 8       -- ancho del contenido con scroll (deja sitio al indicador)
local PAD = 14              -- relleno interior de la caja de información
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
        scanTip = CreateFrame("GameTooltip", "CrafterFinderScanTooltip", UIParent, "GameTooltipTemplate")
    end
    scanTip:SetOwner(UIParent, "ANCHOR_NONE")
    scanTip:ClearLines()
    if not pcall(setter, scanTip) then return nil end
    local out = {}
    for i = 1, scanTip:NumLines() do
        local L, R = _G["CrafterFinderScanTooltipTextLeft" .. i], _G["CrafterFinderScanTooltipTextRight" .. i]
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

-- Degradado suave. Los colores van en orden de lectura (izquierda→derecha, arriba→abajo).
-- Si el cliente no admite SetGradient se usa el color medio (siempre sobre un fondo sólido).
local function grad(t, orient, c1, c2)
    local ok = false
    if t.SetGradient and CreateColor then
        t:SetColorTexture(1, 1, 1, 1)
        local a, b = c1, c2
        if orient == "VERTICAL" then a, b = c2, c1 end -- en vertical el primer color es el de abajo
        ok = pcall(t.SetGradient, t, orient,
            CreateColor(a[1], a[2], a[3], a[4] or 1), CreateColor(b[1], b[2], b[3], b[4] or 1))
    end
    if not ok then
        t:SetColorTexture((c1[1] + c2[1]) / 2, (c1[2] + c2[2]) / 2, (c1[3] + c2[3]) / 2, ((c1[4] or 1) + (c2[4] or 1)) / 2)
    end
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
local function setBorder(e, r, g, b, a)
    for _, t in pairs(e) do t:SetColorTexture(r, g, b, a) end
end

-- icono con marco fino (el color del marco indica la calidad) y un halo exterior tenue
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
    -- sombra interior sobre el icono
    f.shade = grad(f:CreateTexture(nil, "OVERLAY"), "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, 0.35 })
    f.shade:SetPoint("TOPLEFT", 1, -1); f.shade:SetPoint("BOTTOMRIGHT", -1, 1)
    function f:SetIcon(tex) self.tex:SetTexture(tex or QUESTION) end
    function f:SetEdge(r, g, b, a) setBorder(self.edge, r, g, b, a) end
    return f
end

-- botón plano con borde dorado discreto
local function makeButton(parent, w, h, label, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.bg = grad(b:CreateTexture(nil, "BACKGROUND"), "VERTICAL",
        { GOLD[1], GOLD[2], GOLD[3], primary and 0.16 or 0.07 }, { GOLD[1], GOLD[2], GOLD[3], primary and 0.06 or 0.02 })
    b.bg:SetAllPoints()
    b.edge = border(b, GOLD[1], GOLD[2], GOLD[3], primary and 0.45 or 0.22)
    b.hl = rect(b, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.14)
    b.hl:SetAllPoints()
    b.label = fs(b, 12, primary and GOLD_HI or GOLD, "CENTER")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(label)
    function b:SetLabel(t) self.label:SetText(t) end
    function b:SetEnabled(on)
        self:EnableMouse(on)
        self:SetAlpha(on and 1 or 0.35)
    end
    return b
end

-- título de sección: texto dorado en versalitas con un filete que se desvanece
local function makeSection(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(CW, 16)
    s.label = fs(s, 11, GOLD)
    s.label:SetPoint("LEFT", 0, 0)
    s.line = grad(s:CreateTexture(nil, "ARTWORK"), "HORIZONTAL", { GOLD[1], GOLD[2], GOLD[3], 0.35 }, { GOLD[1], GOLD[2], GOLD[3], 0 })
    s.line:SetHeight(1)
    s.line:SetPoint("LEFT", s.label, "RIGHT", 10, 0)
    s.line:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    return s
end

local UP = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü" }
local function upper(s)
    return (s:upper():gsub("[\195][\128-\191]", function(c) return UP[c:lower()] or c end))
end

-- icono de la profesión (respaldo: icono de la primera receta)
local function professionIcon(data)
    local function ok(v) return (type(v) == "number" and v > 0) or (type(v) == "string" and v ~= "") end
    if C_TradeSkillUI and data.id then
        if type(C_TradeSkillUI.GetProfessionInfoBySkillLineID) == "function" then
            local good, p = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, data.id)
            if good and type(p) == "table" and ok(p.icon) then return p.icon end
        end
        if type(C_TradeSkillUI.GetTradeSkillTexture) == "function" then
            local good, t = pcall(C_TradeSkillUI.GetTradeSkillTexture, data.id)
            if good and ok(t) then return t end
        end
    end
    local r1 = data.recipes and data.recipes[1]
    if r1 and ok(r1.icon) then return r1.icon end
    return QUESTION
end

--------------------------------------------------------------------------
-- Lista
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
                for _, r in ipairs(g) do flat[#flat + 1] = { recipe = r } end
            end
        end
    end
    provider = CreateDataProvider(flat)
    view.scrollBox:SetDataProvider(provider)
    view.empty:SetText(state.data.loading and T.AUTOLOADING or state.data.unscanned and (T.UNSCANNED .. (state.data.failNote and ("\n\n" .. (ns.Plain and ns.Plain(state.data.failNote, 300) or state.data.failNote)) or "")) or T.EMPTY)
    view.empty:SetShown(#flat == 0)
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

-- indicador de scroll del detalle (barra fina a la derecha)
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
    local er, eg, eb, ea = nc and nc[1] or GOLD[1], nc and nc[2] or GOLD[2], nc and nc[3] or GOLD[3], nc and 0.9 or 0.45
    d.icon:SetEdge(er, eg, eb, ea)
    setBorder(d.halo, er, eg, eb, nc and 0.28 or 0.14)
    -- tarjeta: acento de calidad en el borde superior y barra lateral
    d.cardTop:SetColorTexture(er, eg, eb, nc and 0.55 or 0.30)
    -- dificultad como píldora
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

    -- sección «Información»: caja con las líneas del tooltip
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

    -- sección «Reactivos»: tarjetas con icono, nombre, calidad y cantidad
    local nr = math.min(#r.reag, MAX_REAG)
    d.secReag:SetShown(nr > 0)
    if nr > 0 then
        d.secReag:ClearAllPoints()
        d.secReag:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, -y)
        d.secReag.label:SetText(upper(T.REAGENTS) .. "  |cff8c8a82" .. #r.reag .. "|r")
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
local ROW_W = 338
local function buildRow(row)
    -- ----- receta -----
    row.hl = grad(row:CreateTexture(nil, "HIGHLIGHT"), "HORIZONTAL", { GOLD[1], GOLD[2], GOLD[3], 0.10 }, { GOLD[1], GOLD[2], GOLD[3], 0.01 })
    row.hl:SetPoint("TOPLEFT", 6, -1); row.hl:SetPoint("BOTTOMRIGHT", -6, 1)
    row.sel = grad(row:CreateTexture(nil, "BACKGROUND"), "HORIZONTAL", { GOLD[1], GOLD[2], GOLD[3], 0.20 }, { GOLD[1], GOLD[2], GOLD[3], 0.03 })
    row.sel:SetPoint("TOPLEFT", 6, -1); row.sel:SetPoint("BOTTOMRIGHT", -6, 1)
    row.selBar = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
    row.selBar:SetPoint("TOPLEFT", 6, -3); row.selBar:SetPoint("BOTTOMLEFT", 6, 3); row.selBar:SetWidth(3)
    row.icon = makeIcon(row, 28)
    row.icon:SetPoint("LEFT", 18, 0)
    row.text = fs(row, 13, TEXT)
    row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
    row.text:SetWidth(ROW_W - 18 - 28 - 10 - 18)
    row.text:SetWordWrap(false)
    row.sub = fs(row, 10, MUTED)
    row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
    row.sub:SetWidth(ROW_W - 18 - 28 - 10 - 18)
    row.sub:SetWordWrap(false)
    -- separador fino entre recetas
    row.sep = rect(row, "ARTWORK", 1, 1, 1, 0.04)
    row.sep:SetHeight(1)
    row.sep:SetPoint("BOTTOMLEFT", 18, 0)
    row.sep:SetPoint("BOTTOMRIGHT", -10, 0)
    -- ----- cabecera de categoría: banda dorada tenue con contador -----
    row.band = grad(row:CreateTexture(nil, "BACKGROUND"), "HORIZONTAL", { GOLD[1], GOLD[2], GOLD[3], 0.14 }, { GOLD[1], GOLD[2], GOLD[3], 0.02 })
    row.band:SetPoint("BOTTOMLEFT", 6, 4); row.band:SetPoint("BOTTOMRIGHT", -6, 4); row.band:SetHeight(28)
    row.bandBar = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.75)
    row.bandBar:SetPoint("BOTTOMLEFT", 6, 4); row.bandBar:SetSize(2, 28)
    row.sign = fs(row, 14, GOLD, "CENTER")
    row.sign:SetPoint("LEFT", row.band, "LEFT", 8, 0)
    row.sign:SetWidth(14)
    row.cat = fs(row, 11, GOLD)
    row.cat:SetPoint("LEFT", row.band, "LEFT", 28, 0)
    row.pill = rect(row, "ARTWORK", 1, 1, 1, 0.08)
    row.pill:SetSize(30, 16)
    row.pill:SetPoint("RIGHT", row.band, "RIGHT", -8, 0)
    row.n = fs(row, 10, TEXT, "CENTER")
    row.n:SetPoint("CENTER", row.pill, "CENTER", 0, 0)
    row.hhl = rect(row, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.07)
    row.hhl:SetPoint("BOTTOMLEFT", 6, 4); row.hhl:SetPoint("BOTTOMRIGHT", -6, 4); row.hhl:SetHeight(28)
    function row:Refresh()
        if self.recipe then self.sel:SetShown(self.recipe == state.selected); self.selBar:SetShown(self.recipe == state.selected) end
    end
end

local function initItem(row, d)
    if not row.text then buildRow(row) end
    local isHeader = d.header and true or false
    row.icon:SetShown(not isHeader); row.text:SetShown(not isHeader); row.sub:SetShown(not isHeader)
    row.band:SetShown(isHeader); row.bandBar:SetShown(isHeader); row.sign:SetShown(isHeader); row.cat:SetShown(isHeader)
    row.pill:SetShown(isHeader); row.n:SetShown(isHeader)
    row.sep:SetShown(not isHeader)
    row.hl:SetShown(not isHeader); row.hhl:SetShown(isHeader)
    if isHeader then
        row.recipe = nil
        row.sel:Hide(); row.selBar:Hide()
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
        local c = DIFF[r.diff] or DIFF[0]
        row.text:SetTextColor(c[1], c[2], c[3])
        local nr = #r.reag
        row.sub:SetText(nr == 1 and T.ONEREAG or T.NREAG:format(nr))
        row.icon:SetIcon((r.icon and r.icon ~= 0) and r.icon or QUESTION)
        local ci = infoCache[r.id]
        if ci and ci.color then row.icon:SetEdge(ci.color[1], ci.color[2], ci.color[3], 0.85) else row.icon:SetEdge(1, 1, 1, 0.12) end
        row:SetScript("OnClick", function() select_(r) end)
        row:Refresh()
    end
end

--------------------------------------------------------------------------
-- Ventana
--------------------------------------------------------------------------
local MAX_TABS = 6
local tabsInfo = {}
-- pestañas de profesión: solo cuando se ven datos propios (data.own); la activa es la de data
local function updateTabs(data)
    if not frame or not frame.tabs then return end
    tabsInfo = {}
    local tabs = (data and data.own and ns.OwnTabs) and ns.OwnTabs() or {}
    local plain = ns.Plain or function(s) return (tostring(s or ""):gsub("|", "")) end
    for i = 1, MAX_TABS do
        local tb, d = frame.tabs[i], tabs[i]
        tb.def = d
        tb:SetShown(d ~= nil)
        if d then
            local on = data and ((data.id ~= nil and data.id == d.id) or tostring(data.name or ""):lower() == tostring(d.name):lower()) or false
            local name = plain(d.name, 24)
            local loadingNow = ns.IsAutoLoading and ns.IsAutoLoading(d.name)
            tb.label:SetText(loadingNow and (name .. " · " .. T.TABLOADING) or name)
            if loadingNow then name = name .. " · " .. T.TABLOADING end
            tb:SetWidth(math.max(80, math.min(150, 28 + #name * 7)))
            local r, g, b = GOLD[1], GOLD[2], GOLD[3]
            if not d.scanned and not on then r, g, b = MUTED[1], MUTED[2], MUTED[3] end
            tb.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], on and 0.22 or 0.04)
            setBorder(tb.edge, GOLD[1], GOLD[2], GOLD[3], on and 0.70 or 0.14)
            tb.label:SetTextColor(on and 1 or r, on and 1 or g, on and 1 or b)
            tabsInfo[#tabsInfo + 1] = { name = name, active = on, scanned = d.scanned, id = d.id }
        end
    end
end
function ns.TabsState() return tabsInfo end
-- datos que muestra ahora la ventana (para que la carga automática sepa si debe refrescarla) y refresco de pestañas
function ns.CurrentView() return frame and frame:IsShown() and state.data or nil end
function ns.RefreshTabs() if frame and frame:IsShown() and state.data then updateTabs(state.data) end end

local function createFrame()
    frame = CreateFrame("Frame", "CrafterFinderFrame", UIParent)
    frame:SetSize(W, H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    tinsert(UISpecialFrames, "CrafterFinderFrame")

    -- fondo sólido, borde dorado discreto y un segundo filete interior casi invisible
    local bg = rect(frame, "BACKGROUND", 0.055, 0.055, 0.067, 1)
    bg:SetAllPoints()
    border(frame, GOLD[1], GOLD[2], GOLD[3], 0.30)
    local inner = CreateFrame("Frame", nil, frame)
    inner:SetPoint("TOPLEFT", 3, -3); inner:SetPoint("BOTTOMRIGHT", -3, 3)
    border(inner, 1, 1, 1, 0.035)
    -- esquinas doradas (detalle discreto)
    for _, cn in ipairs({ { "TOPLEFT", 1, -1 }, { "TOPRIGHT", -1, -1 }, { "BOTTOMLEFT", 1, 1 }, { "BOTTOMRIGHT", -1, 1 } }) do
        local h = rect(frame, "OVERLAY", GOLD[1], GOLD[2], GOLD[3], 0.75)
        h:SetSize(10, 1); h:SetPoint(cn[1], cn[2], cn[3])
        local v = rect(frame, "OVERLAY", GOLD[1], GOLD[2], GOLD[3], 0.75)
        v:SetSize(1, 10); v:SetPoint(cn[1], cn[2], cn[3])
    end

    ---------------- cabecera ----------------
    local head = grad(frame:CreateTexture(nil, "BACKGROUND", nil, 1), "VERTICAL", { 1, 1, 1, 0.045 }, { 1, 1, 1, 0 })
    head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(HEAD_H - 1)
    -- barra de color de clase junto al nombre
    frame.accent = rect(frame, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
    frame.accent:SetSize(3, 54)
    frame.accent:SetPoint("TOPLEFT", 18, -18)
    frame.player = fs(frame, 21, { 1, 1, 1 })
    frame.player:SetPoint("TOPLEFT", 32, -17)
    frame.meta = fs(frame, 12, MUTED)
    frame.meta:SetPoint("TOPLEFT", frame.player, "BOTTOMLEFT", 0, -6)
    frame.realm = fs(frame, 11, MUTED)
    frame.realm:SetPoint("TOPLEFT", frame.meta, "BOTTOMLEFT", 0, -4)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -10, -10)
    close.hl = rect(close, "HIGHLIGHT", 1, 1, 1, 0.07)
    close.hl:SetAllPoints()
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

    -- bloque de profesión: icono con marco + nombre + barra de habilidad
    frame.profIcon = makeIcon(frame, 50)
    frame.profIcon:SetPoint("TOPRIGHT", -50, -20)
    frame.profIcon:SetEdge(GOLD[1], GOLD[2], GOLD[3], 0.55)
    local barW = 250
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetSize(barW, 10)
    bar:SetPoint("BOTTOMRIGHT", frame.profIcon, "BOTTOMLEFT", -14, 0)
    bar.bg = rect(bar, "BACKGROUND", 0, 0, 0, 0.55)
    bar.bg:SetAllPoints()
    bar.edge = border(bar, GOLD[1], GOLD[2], GOLD[3], 0.30)
    bar.fill = grad(bar:CreateTexture(nil, "ARTWORK"), "VERTICAL", { 0.98, 0.86, 0.55, 1 }, { 0.68, 0.54, 0.24, 1 })
    bar.fill:SetPoint("TOPLEFT", 1, -1); bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    bar.fill:SetWidth(1)
    bar.shine = rect(bar, "OVERLAY", 1, 1, 1, 0.16)
    bar.shine:SetPoint("TOPLEFT", bar.fill, "TOPLEFT", 0, 0)
    bar.shine:SetPoint("TOPRIGHT", bar.fill, "TOPRIGHT", 0, 0)
    bar.shine:SetHeight(3)
    -- marcas cada 25 %
    for i = 1, 3 do
        local tk = rect(bar, "OVERLAY", 0, 0, 0, 0.45)
        tk:SetSize(1, 8)
        tk:SetPoint("LEFT", bar, "LEFT", math.floor(barW * i / 4), 0)
    end
    frame.bar = bar
    frame.rankName = fs(frame, 17, GOLD_HI)
    frame.rankName:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 9)
    frame.rank = fs(frame, 12, TEXT, "RIGHT")
    frame.rank:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 9)

    ---------------- pestañas de profesión (solo con tus propios datos) ----------------
    frame.tabs = {}
    for i = 1, MAX_TABS do
        local tb = CreateFrame("Button", nil, frame)
        tb:SetSize(100, 26)
        if i == 1 then tb:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -(HEAD_H - 34))
        else tb:SetPoint("LEFT", frame.tabs[i - 1], "RIGHT", 4, 0) end
        tb.bg = rect(tb, "BACKGROUND", 1, 1, 1, 0.04); tb.bg:SetAllPoints()
        tb.edge = border(tb, 1, 1, 1, 0.12)
        tb.hl = rect(tb, "HIGHLIGHT", 1, 1, 1, 0.08); tb.hl:SetAllPoints()
        tb.label = fs(tb, 12, GOLD, "CENTER")
        tb.label:SetPoint("CENTER")
        tb:SetScript("OnClick", function(self)
            local d = self.def
            if d and ns.ShowOwn then ns.ShowOwn(d.name, d.id) end
        end)
        tb:Hide()
        frame.tabs[i] = tb
    end

    ---------------- fondos de columnas y divisores ----------------
    local left = rect(frame, "BACKGROUND", 0.045, 0.045, 0.056, 1)
    left:SetPoint("TOPLEFT", 1, -HEAD_H); left:SetPoint("BOTTOMLEFT", 1, FOOT_H)
    left:SetWidth(LEFT_W - 1)
    local footBg = rect(frame, "BACKGROUND", 0.042, 0.042, 0.052, 1)
    footBg:SetPoint("BOTTOMLEFT", 1, 1); footBg:SetPoint("BOTTOMRIGHT", -1, 1); footBg:SetHeight(FOOT_H - 1)
    -- divisor bajo la cabecera: filete dorado que se desvanece hacia los lados
    local top = grad(frame:CreateTexture(nil, "ARTWORK"), "HORIZONTAL", { GOLD[1], GOLD[2], GOLD[3], 0.45 }, { GOLD[1], GOLD[2], GOLD[3], 0.05 })
    top:SetPoint("TOPLEFT", 1, -HEAD_H); top:SetPoint("TOPRIGHT", -1, -HEAD_H); top:SetHeight(1)
    local foot = rect(frame, "ARTWORK", 1, 1, 1, 0.08)
    foot:SetPoint("BOTTOMLEFT", 1, FOOT_H); foot:SetPoint("BOTTOMRIGHT", -1, FOOT_H); foot:SetHeight(1)
    local mid = rect(frame, "ARTWORK", 1, 1, 1, 0.08)
    mid:SetPoint("TOPLEFT", LEFT_W, -HEAD_H - 1); mid:SetPoint("BOTTOMLEFT", LEFT_W, FOOT_H + 1); mid:SetWidth(1)
    -- sombras interiores bajo la cabecera y sobre el pie
    local sh1 = grad(frame:CreateTexture(nil, "ARTWORK"), "VERTICAL", { 0, 0, 0, 0.35 }, { 0, 0, 0, 0 })
    sh1:SetPoint("TOPLEFT", 1, -HEAD_H - 1); sh1:SetPoint("TOPRIGHT", -1, -HEAD_H - 1); sh1:SetHeight(10)
    local sh2 = grad(frame:CreateTexture(nil, "ARTWORK"), "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, 0.30 })
    sh2:SetPoint("BOTTOMLEFT", 1, FOOT_H + 1); sh2:SetPoint("BOTTOMRIGHT", -1, FOOT_H + 1); sh2:SetHeight(8)

    ---------------- buscador ----------------
    local search = CreateFrame("EditBox", "CrafterFinderSearchBox", frame)
    search:SetSize(324, 32)
    search:SetPoint("TOPLEFT", 14, -(HEAD_H + 14))
    search:SetAutoFocus(false)
    search:SetFont(FONT, 13, "")
    search:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    search:SetTextInsets(34, 30, 0, 0)
    search:SetMaxLetters(60)
    search.bg = grad(search:CreateTexture(nil, "BACKGROUND"), "VERTICAL", { 1, 1, 1, 0.075 }, { 1, 1, 1, 0.03 })
    search.bg:SetAllPoints()
    search.edge = border(search, 1, 1, 1, 0.10)
    local mag = search:CreateTexture(nil, "ARTWORK")
    mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    mag:SetSize(14, 14)
    mag:SetPoint("LEFT", 12, 0)
    mag:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    mag:SetAlpha(0.7)
    search.placeholder = fs(search, 13, MUTED)
    search.placeholder:SetPoint("LEFT", 34, 0)
    search.placeholder:SetText(T.SEARCH)
    local function setEdge(on)
        if on then setBorder(search.edge, GOLD[1], GOLD[2], GOLD[3], 0.50) else setBorder(search.edge, 1, 1, 1, 0.10) end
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

    ---------------- chips de dificultad ----------------
    frame.chips = {}
    local function updateChips()
        for _, ch in ipairs(frame.chips) do
            local on = (state.diff == ch.value)
            local c = ch.color
            ch.bg:SetColorTexture(c[1], c[2], c[3], on and 0.22 or 0.04)
            setBorder(ch.edge, c[1], c[2], c[3], on and 0.70 or 0.14)
            ch.label:SetTextColor(on and 1 or c[1], on and 1 or c[2], on and 1 or c[3])
            ch.dot:SetShown(ch.value ~= nil)
        end
    end
    frame.updateChips = updateChips
    local defs = { { nil, T.ALL, GOLD, 52 } }
    for i = 0, 3 do defs[#defs + 1] = { i, T.DIFF[i], DIFF[i], 64 } end
    local prev
    for _, df in ipairs(defs) do
        local ch = CreateFrame("Button", nil, frame)
        ch:SetSize(df[4], 24)
        if prev then ch:SetPoint("LEFT", prev, "RIGHT", 4, 0) else ch:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8) end
        ch.value, ch.color = df[1], df[3]
        ch.bg = rect(ch, "BACKGROUND", 1, 1, 1, 0.04); ch.bg:SetAllPoints()
        ch.edge = border(ch, 1, 1, 1, 0.12)
        ch.hl = rect(ch, "HIGHLIGHT", 1, 1, 1, 0.08); ch.hl:SetAllPoints()
        ch.dot = rect(ch, "ARTWORK", df[3][1], df[3][2], df[3][3], 1)
        ch.dot:SetSize(5, 5)
        ch.dot:SetPoint("LEFT", 8, 0)
        ch.label = fs(ch, 11, df[3], "CENTER")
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
    local chipLine = rect(frame, "ARTWORK", 1, 1, 1, 0.06)
    chipLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -(HEAD_H + 14 + 32 + 8 + 24 + 9))
    chipLine:SetSize(LEFT_W - 1, 1)

    ---------------- lista ----------------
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
    view.empty:SetText(T.EMPTY)
    view.empty:Hide()

    ---------------- detalle ----------------
    local d = CreateFrame("Frame", nil, frame)
    d:SetPoint("TOPLEFT", LEFT_W + 1, -HEAD_H - 1)
    d:SetPoint("BOTTOMRIGHT", -1, FOOT_H + 1)
    -- fondo sólido algo más claro que la lista, con degradado muy suave hacia abajo
    d.bg = rect(d, "BACKGROUND", 0.075, 0.075, 0.09, 1)
    d.bg:SetAllPoints()
    d.glow = grad(d:CreateTexture(nil, "BACKGROUND", nil, 1), "VERTICAL", { GOLD[1], GOLD[2], GOLD[3], 0.05 }, { GOLD[1], GOLD[2], GOLD[3], 0 })
    d.glow:SetPoint("TOPLEFT"); d.glow:SetPoint("TOPRIGHT"); d.glow:SetHeight(180)

    -- tarjeta del objeto resultante
    local card = CreateFrame("Frame", nil, d)
    card:SetPoint("TOPLEFT", 20, -20)
    card:SetSize(CARD_W, 104)
    card.bg = grad(card:CreateTexture(nil, "BACKGROUND"), "HORIZONTAL", { 1, 1, 1, 0.065 }, { 1, 1, 1, 0.02 })
    card.bg:SetAllPoints()
    card.edge = border(card, 1, 1, 1, 0.09)
    d.cardTop = rect(card, "OVERLAY", GOLD[1], GOLD[2], GOLD[3], 0.4)
    d.cardTop:SetPoint("TOPLEFT", 0, 0); d.cardTop:SetPoint("TOPRIGHT", 0, 0); d.cardTop:SetHeight(2)
    d.card = card
    -- halo + icono grande con marco de calidad
    local haloF = CreateFrame("Frame", nil, card)
    haloF:SetSize(74, 74)
    haloF:SetPoint("LEFT", 14, -1)
    d.halo = border(haloF, GOLD[1], GOLD[2], GOLD[3], 0.14)
    d.icon = makeIcon(card, 64)
    d.icon:SetPoint("CENTER", haloF, "CENTER", 0, 0)
    d.icon:SetEdge(GOLD[1], GOLD[2], GOLD[3], 0.45)
    d.name = fs(card, 20, { 1, 1, 1 })
    d.name:SetPoint("TOPLEFT", haloF, "TOPRIGHT", 16, -8)
    d.name:SetWidth(CARD_W - 74 - 14 - 16 - 16)
    d.name:SetWordWrap(false)
    -- píldora de dificultad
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
    -- indicador de scroll
    d.thumb = rect(d.scroll, "OVERLAY", GOLD[1], GOLD[2], GOLD[3], 0.35)
    d.thumb:SetWidth(3)
    d.thumb:Hide()

    -- información: título de sección + caja
    d.secInfo = makeSection(d.content)
    d.secInfo.label:SetText(upper(T.INFO))
    d.box = CreateFrame("Frame", nil, d.content)
    d.box:SetSize(CW, 40)
    d.box.bg = rect(d.box, "BACKGROUND", 0, 0, 0, 0.30)
    d.box.bg:SetAllPoints()
    d.box.edge = border(d.box, 1, 1, 1, 0.07)
    d.box.accent = rect(d.box, "BORDER", GOLD[1], GOLD[2], GOLD[3], 0.35)
    d.box.accent:SetPoint("TOPLEFT", 0, 0); d.box.accent:SetPoint("BOTTOMLEFT", 0, 0); d.box.accent:SetWidth(2)
    d.infoLines = {}

    -- reactivos: tarjetas
    d.secReag = makeSection(d.content)
    d.secReag.label:SetText(upper(T.REAGENTS))
    d.reagents = {}
    for i = 1, MAX_REAG do
        local line = CreateFrame("Frame", nil, d.content)
        line:SetSize(CW, 46)
        line.bg = grad(line:CreateTexture(nil, "BACKGROUND"), "HORIZONTAL", { 1, 1, 1, 0.06 }, { 1, 1, 1, 0.02 })
        line.bg:SetAllPoints()
        line.edge = border(line, 1, 1, 1, 0.07)
        line.icon = makeIcon(line, 32)
        line.icon:SetPoint("LEFT", 8, 0)
        line.text = fs(line, 14, TEXT)
        line.text:SetPoint("TOPLEFT", line.icon, "TOPRIGHT", 12, -1)
        line.text:SetWidth(CW - 8 - 32 - 12 - 74)
        line.text:SetWordWrap(false)
        line.qual = fs(line, 10, MUTED)
        line.qual:SetPoint("BOTTOMLEFT", line.icon, "BOTTOMRIGHT", 12, 1)
        -- cantidad en una pequeña placa
        line.cbg = rect(line, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.12)
        line.cbg:SetSize(48, 26)
        line.cbg:SetPoint("RIGHT", -10, 0)
        line.count = fs(line, 14, GOLD_HI, "CENTER")
        line.count:SetPoint("CENTER", line.cbg, "CENTER", 0, 0)
        line:EnableMouse(true)
        line.hl = rect(line, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.09); line.hl:SetAllPoints()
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

    ---------------- pie ----------------
    frame.count = fs(frame, 12, TEXT)
    frame.count:SetPoint("BOTTOMLEFT", 22, 16)
    local whisper = makeButton(frame, 100, 28, T.WHISPER, true)
    whisper:SetPoint("BOTTOMRIGHT", -16, 9)
    whisper:SetScript("OnClick", function()
        -- solo un nombre de jugador (sin espacios, barras ni códigos): nunca se arma un comando con texto ajeno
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
    -- aviso de datos de caché / antiguos (naranja, entre el contador y los botones)
    frame.notice = fs(frame, 12, { 1, 0.65, 0.2 })
    frame.notice:SetPoint("LEFT", frame.count, "RIGHT", 24, 0)
    frame.notice:SetPoint("RIGHT", findBtn, "LEFT", -14, 0)
    frame.notice:SetJustifyH("LEFT")
    frame.notice:SetWordWrap(false)
end

--------------------------------------------------------------------------
-- Buscador de artesanos: panel que cubre la ventana. Core.lua hace la búsqueda en vivo
-- (ns.Search / ns.SearchState / ns.OpenCrafter) y avisa con ns.FinderUpdate cada vez que cambia algo.
--------------------------------------------------------------------------
local finder
local FROWS, FROW_H = 8, 42
local FROW_W = W - 64 - 16
local FCHIPS = 7
local fOffset = 0
local fProf        -- filtro de profesión (nombre en minúsculas) o nil = todas

-- resultados que pasan el filtro de profesión
local function filteredResults(st)
    if not fProf then return st.results end
    local out = {}
    for _, r in ipairs(st.results) do
        if tostring(r.prof):lower() == fProf then out[#out + 1] = r end
    end
    return out
end

local function whisperName(name)
    -- solo un nombre de jugador (sin espacios, barras ni códigos): nunca se arma un comando con texto ajeno
    local who = tostring(name or ""):gsub("[%c%s|/]", "")
    if who ~= "" then ChatFrame_OpenChat("/w " .. who .. " ") end
end

-- chips de profesión: «Todas» + las profesiones que han aparecido en los resultados
local function updateProfChips(st)
    local seen, list = {}, {}
    for _, r in ipairs(st.results) do
        local k = tostring(r.prof):lower()
        if not seen[k] then seen[k] = true; list[#list + 1] = { key = k, name = r.prof } end
    end
    if fProf and not seen[fProf] then fProf = nil end   -- la profesión filtrada ya no existe (nueva búsqueda)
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
            ch.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], on and 0.22 or 0.04)
            setBorder(ch.edge, GOLD[1], GOLD[2], GOLD[3], on and 0.70 or 0.14)
            ch.label:SetTextColor(on and 1 or GOLD[1], on and 1 or GOLD[2], on and 1 or GOLD[3])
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
    finder.status:SetText(msg)
    if st.status == "searching" then finder.status:SetTextColor(GOLD_HI[1], GOLD_HI[2], GOLD_HI[3])
    else finder.status:SetTextColor(MUTED[1], MUTED[2], MUTED[3]) end
    local maxOff = math.max(0, n - FROWS)
    fOffset = math.max(0, math.min(maxOff, fOffset))
    -- barra de scroll (solo si hay más filas de las visibles)
    finder.track:SetShown(n > FROWS)
    if n > FROWS then
        local th = FROWS * FROW_H
        local h = math.max(24, math.floor(th * FROWS / n))
        finder.thumb:SetHeight(h)
        finder.thumb:ClearAllPoints()
        finder.thumb:SetPoint("TOP", finder.track, "TOP", 0, -math.floor((th - h) * fOffset / maxOff))
    end
    for i = 1, FROWS do
        local row, r = finder.rows[i], list[fOffset + i]
        row.res = r
        row:SetShown(r ~= nil)
        if r then
            row.name:SetText(r.who)
            row.prof:SetText(r.prof)
            local lv = (r.cur and r.max) and (r.cur .. " / " .. r.max .. "  ·  ") or ""
            local ex = (#r.ex > 0) and ("  ·  " .. table.concat(r.ex, ", ")) or ""
            row.info:SetText(lv .. T.FRECIPES:format(r.count) .. ex)
        end
    end
    -- sin resultados al terminar: explicación clara; sin canal ni grupo: otra
    local empty = (total == 0) and ((st.status == "done" and T.FNOBODY) or (st.status == "noroute" and T.FNOROUTE)) or ""
    if total > 0 and n == 0 then empty = T.FNOFILTER end
    finder.empty:SetText(empty or "")
    finder.hint:SetShown(n > 0)
    finder.clear:SetEnabled(total > 0 or st.status ~= "idle" or (finder.edit:GetText() or "") ~= "")
end

local function runSearch()
    fProf = nil
    local ok, why = ns.Search(finder.edit:GetText() or "")
    if not ok then renderFinder(why == "cooldown" and T.FCOOL or T.FSHORT) else fOffset = 0; renderFinder() end
end

-- botón Limpiar: vacía el texto, cierra la búsqueda en curso y quita filtros y resultados
local function clearSearch()
    if ns.SearchCancel then ns.SearchCancel("limpiar") end
    fProf = nil; fOffset = 0
    finder.edit:SetText("")
    renderFinder()
end

local function createFinder()
    if not frame then createFrame() end
    finder = CreateFrame("Frame", "CrafterFinderFinder", frame)
    finder:SetPoint("TOPLEFT", 1, -1)
    finder:SetPoint("BOTTOMRIGHT", -1, 1)
    finder:SetFrameLevel(frame:GetFrameLevel() + 50)
    finder:EnableMouse(true)
    finder:EnableMouseWheel(true)
    local bg = rect(finder, "BACKGROUND", 0.055, 0.055, 0.067, 1)
    bg:SetAllPoints()
    local head = grad(finder:CreateTexture(nil, "BACKGROUND", nil, 1), "VERTICAL", { 1, 1, 1, 0.045 }, { 1, 1, 1, 0 })
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(HEAD_H - 1)
    local accent = rect(finder, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.9)
    accent:SetSize(3, 44); accent:SetPoint("TOPLEFT", 17, -17)
    finder.title = fs(finder, 21, { 1, 1, 1 })
    finder.title:SetPoint("TOPLEFT", 31, -16)
    finder.title:SetText(T.FTITLE)
    finder.sub = fs(finder, 12, MUTED)
    finder.sub:SetPoint("TOPLEFT", finder.title, "BOTTOMLEFT", 0, -8)
    finder.sub:SetWidth(W - 260)
    finder.sub:SetWordWrap(false)
    finder.sub:SetText(T.FSUB)
    local top = grad(finder:CreateTexture(nil, "ARTWORK"), "HORIZONTAL", { GOLD[1], GOLD[2], GOLD[3], 0.45 }, { GOLD[1], GOLD[2], GOLD[3], 0.05 })
    top:SetPoint("TOPLEFT", 0, -HEAD_H); top:SetPoint("TOPRIGHT", 0, -HEAD_H); top:SetHeight(1)

    local close = makeButton(finder, 28, 28, "×", false)
    close:SetPoint("TOPRIGHT", -10, -10)
    close:SetScript("OnClick", function() frame:Hide() end)
    finder.back = makeButton(finder, 150, 28, T.FBACK, false)
    finder.back:SetPoint("RIGHT", close, "LEFT", -8, 0)
    finder.back:SetScript("OnClick", function() finder:Hide() end)

    -- campo de texto (mismo estilo que el buscador de recetas) y botón Buscar
    local edit = CreateFrame("EditBox", "CrafterFinderFinderBox", finder)
    edit:SetSize(W - 64 - 112 - 90 - 20, 34)
    edit:SetPoint("TOPLEFT", 32, -(HEAD_H + 18))
    edit:SetAutoFocus(false)
    edit:SetFont(FONT, 14, "")
    edit:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
    edit:SetTextInsets(14, 14, 0, 0)
    edit:SetMaxLetters(30)
    edit.bg = grad(edit:CreateTexture(nil, "BACKGROUND"), "VERTICAL", { 1, 1, 1, 0.075 }, { 1, 1, 1, 0.03 })
    edit.bg:SetAllPoints()
    edit.edge = border(edit, 1, 1, 1, 0.10)
    edit.placeholder = fs(edit, 14, MUTED)
    edit.placeholder:SetPoint("LEFT", 14, 0)
    edit.placeholder:SetText(T.FPLACE)
    edit:SetScript("OnTextChanged", function(self)
        self.placeholder:SetShown((self:GetText() or "") == "")
        if finder and finder.clear and finder.rows then renderFinder() end
    end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus(); runSearch() end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusGained", function(self) setBorder(self.edge, GOLD[1], GOLD[2], GOLD[3], 0.50) end)
    edit:SetScript("OnEditFocusLost", function(self) setBorder(self.edge, 1, 1, 1, 0.10) end)
    finder.edit = edit
    finder.go = makeButton(finder, 112, 34, T.FGO, true)
    finder.go:SetPoint("LEFT", edit, "RIGHT", 10, 0)
    finder.go:SetScript("OnClick", runSearch)
    finder.clear = makeButton(finder, 90, 34, T.FCLEAR, false)
    finder.clear:SetPoint("LEFT", finder.go, "RIGHT", 10, 0)
    finder.clear:SetScript("OnClick", clearSearch)

    finder.status = fs(finder, 13, MUTED)
    finder.status:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 2, -12)

    -- filtro por profesión: «Todas» + las profesiones de los resultados
    finder.chips = {}
    local prev
    for i = 1, FCHIPS do
        local ch = CreateFrame("Button", nil, finder)
        ch:SetSize(60, 24)
        if prev then ch:SetPoint("LEFT", prev, "RIGHT", 4, 0) else ch:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 0, -34) end
        ch.bg = rect(ch, "BACKGROUND", 1, 1, 1, 0.04); ch.bg:SetAllPoints()
        ch.edge = border(ch, 1, 1, 1, 0.12)
        ch.hl = rect(ch, "HIGHLIGHT", 1, 1, 1, 0.08); ch.hl:SetAllPoints()
        ch.label = fs(ch, 11, GOLD, "CENTER")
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

    -- lista de resultados (se va llenando); rueda del ratón o barra para ver más
    finder.rows = {}
    local listTop = HEAD_H + 18 + 34 + 12 + 18 + 24 + 14 + 12
    finder.track = CreateFrame("Button", nil, finder)
    finder.track:SetSize(8, FROWS * FROW_H - 4)
    finder.track:SetPoint("TOPLEFT", 32 + FROW_W + 6, -listTop)
    local trackBg = rect(finder.track, "BACKGROUND", 1, 1, 1, 0.05); trackBg:SetAllPoints()
    finder.thumb = CreateFrame("Frame", nil, finder.track)
    finder.thumb:SetSize(8, 40)
    finder.thumb:SetPoint("TOP")
    local thumbBg = rect(finder.thumb, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.55); thumbBg:SetAllPoints()
    -- clic en la barra: salta a esa posición (si el cliente da el cursor); arriba/abajo si no
    finder.track:SetScript("OnClick", function(self)
        local st = ns.SearchState()
        local n = #filteredResults(st)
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
    for i = 1, FROWS do
        local row = CreateFrame("Button", nil, finder)
        row:SetSize(FROW_W, FROW_H - 4)
        row:SetPoint("TOPLEFT", 32, -(listTop + (i - 1) * FROW_H))
        row.bg = rect(row, "BACKGROUND", 1, 1, 1, 0.035); row.bg:SetAllPoints()
        row.edge = border(row, 1, 1, 1, 0.07)
        row.hl = rect(row, "HIGHLIGHT", GOLD[1], GOLD[2], GOLD[3], 0.10); row.hl:SetAllPoints()
        row.bar = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.8)
        row.bar:SetSize(2, FROW_H - 12); row.bar:SetPoint("LEFT", 0, 0)
        row.name = fs(row, 14, { 1, 1, 1 })
        row.name:SetPoint("TOPLEFT", 16, -6)
        row.prof = fs(row, 13, GOLD_HI)
        row.prof:SetPoint("LEFT", row.name, "RIGHT", 14, 0)
        row.info = fs(row, 11, MUTED)
        row.info:SetPoint("BOTTOMLEFT", 16, 6)
        row.info:SetWidth(FROW_W - 16 - 230)
        row.info:SetWordWrap(false)
        row.whisper = makeButton(row, 96, 26, T.WHISPER, false)
        row.whisper:SetPoint("RIGHT", -10, 0)
        row.whisper:SetScript("OnClick", function() if row.res then whisperName(row.res.who) end end)
        -- abre su ventana de profesión (lista completa de recetas)
        row.view = makeButton(row, 108, 26, T.FVIEW, true)
        row.view:SetPoint("RIGHT", row.whisper, "LEFT", -8, 0)
        row.view:SetScript("OnClick", function() if row.res then ns.OpenCrafter(row.res) end end)
        -- clic en la fila: lista completa con la petición de siempre (abre la ventana normal de recetas)
        row:SetScript("OnClick", function() if row.res then ns.OpenCrafter(row.res) end end)
        row:Hide()
        finder.rows[i] = row
    end
    finder.empty = fs(finder, 14, MUTED, "CENTER")
    finder.empty:SetPoint("TOP", finder, "TOP", 0, -(listTop + 70))
    finder.empty:SetWidth(560)
    finder.empty:SetWordWrap(true)
    finder.hint = fs(finder, 11, MUTED)
    finder.hint:SetPoint("BOTTOMLEFT", 32, 14)
    finder.hint:SetText(T.FHINT)
    finder:SetScript("OnMouseWheel", function(_, delta) fOffset = fOffset - delta; renderFinder() end)
    finder:Hide()
end

function ns.FinderUpdate() if finder and finder:IsShown() then renderFinder() end end
function ns.FinderHide() if finder then finder:Hide() end end
function ns.FinderShown() return finder ~= nil and finder:IsShown() and true or false end

-- /cf buscar [texto] y el botón «Buscar artesanos»: abre el panel y, si hay texto, busca
function ns.OpenFinder(text)
    ns.UserOpen()
    if not frame then createFrame() end
    ns.InstallHide()
    if not finder then createFinder() end
    -- si hay una carga en curso, el panel la cubre sin cancelarla
    finder.back:SetEnabled(state.data ~= nil)
    if (text or "") ~= "" then finder.edit:SetText(ns.CleanSearch and ns.CleanSearch(text) or "") end
    finder:Show()
    frame:Show()
    frame:Raise()
    fOffset = 0
    renderFinder()
    if (text or "") ~= "" then runSearch() end
end

-- botón del minimapa: clic izquierdo = buscador abierto/cerrado; clic derecho = ventana principal
function ns.ToggleFinder()
    if frame and frame:IsShown() and finder and finder:IsShown() then frame:Hide() else ns.OpenFinder() end
end
function ns.ToggleMain()
    if frame and frame:IsShown() and not (finder and finder:IsShown()) then frame:Hide(); return end
    if finder then finder:Hide() end
    ns.ShowOwn()
end

--------------------------------------------------------------------------
-- Estado de carga: la ventana se abre al instante del clic con un indicador animado,
-- el paso actual, el progreso real de los trozos y, si falla, el error con «Reintentar».
-- Core.lua solo llama a ns.LoadStart / LoadStep / LoadProgress / LoadFail; ShowData la sustituye
-- por las recetas en la misma ventana.
--------------------------------------------------------------------------
local ld = {}            -- { status = "loading"|"error"|nil, target, prof, step, t0, cur, total, title, detail, onCancel, onRetry }
local loader

-- Regla: si el usuario cierra la ventana (X o Escape), NADA puede volver a abrirla salvo un clic nuevo
-- en un enlace o /cf. Respuestas tardías, duplicadas, reintentos y temporizadores solo pueden ACTUALIZAR una
-- ventana ya visible. Un permiso de apertura (ns.UserOpen) lo dan el clic, /cf y «Reintentar»; se retira al cerrar.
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
    if err then loader.title:SetTextColor(1, 0.55, 0.3) else loader.title:SetTextColor(GOLD_HI[1], GOLD_HI[2], GOLD_HI[3]) end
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
        -- barra que se mueve: segmento que rebota de lado a lado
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

-- X, Escape y «Cancelar» acaban aquí (idempotente): cancela la petición en curso
function ns.LoadCancel()
    local cancel = (ld.status == "loading") and ld.onCancel or nil
    stopLoad()
    if cancel then pcall(cancel) end
end

-- Cerrar la ventana (X o Escape) cancela la petición en curso, con la carga o con datos ya mostrados: sus
-- temporizadores y respuestas quedan invalidados. Se instala SIEMPRE (también si la ventana se abrió sin carga,
-- p. ej. /cf ver con datos en caché).
function ns.InstallHide()
    if not frame then return end
    frame:SetScript("OnHide", function()
        openUntil = 0
        -- cerrar la ventana cierra el buscador: las respuestas que lleguen después se ignoran
        if ns.SearchCancel then pcall(ns.SearchCancel, "ventana cerrada (X o Escape)") end
        if finder then finder:Hide() end
        local wasLoading = ld.status == "loading"
        ns.LoadCancel()
        if loader then stopLoad() end
        if not wasLoading and ns.CancelRequest then pcall(ns.CancelRequest, "ventana cerrada (X o Escape)") end
    end)
end

local function createLoader()
    loader = CreateFrame("Frame", "CrafterFinderLoader", frame)
    loader:SetPoint("TOPLEFT", 1, -HEAD_H - 1)
    loader:SetPoint("BOTTOMRIGHT", -1, 1)
    loader:SetFrameLevel(frame:GetFrameLevel() + 40)
    loader:EnableMouse(true)
    local bg = rect(loader, "BACKGROUND", 0.055, 0.055, 0.067, 1)
    bg:SetAllPoints()
    loader.title = fs(loader, 20, GOLD_HI, "CENTER")
    loader.title:SetPoint("CENTER", 0, 80)
    loader.step = fs(loader, 14, TEXT, "CENTER")
    loader.step:SetPoint("TOP", loader.title, "BOTTOM", 0, -16)
    loader.step:SetWidth(560)
    loader.step:SetWordWrap(true)
    -- pista de la barra (300 x 6): segmento animado o relleno de progreso real
    loader.track = CreateFrame("Frame", nil, loader)
    loader.track:SetSize(300, 6)
    loader.track:SetPoint("CENTER", 0, -10)
    local tbg = rect(loader.track, "BACKGROUND", 0, 0, 0, 0.55)
    tbg:SetAllPoints()
    border(loader.track, GOLD[1], GOLD[2], GOLD[3], 0.30)
    loader.fill = grad(loader.track:CreateTexture(nil, "ARTWORK"), "VERTICAL", { 0.98, 0.86, 0.55, 1 }, { 0.68, 0.54, 0.24, 1 })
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
    -- cerrar la ventana (X o Escape) mientras carga cancela la petición
    ns.InstallHide()
end

-- info = { target, prof, guid, skillLine, step, onCancel, onRetry }
function ns.LoadStart(info)
    ns.UserOpen()   -- el clic en el enlace (o «Reintentar») es una apertura pedida por el usuario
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
    else frame.accent:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9) end
    frame.meta:SetText(ld.prof)
    frame.realm:SetText("")
    local okr, realmTxt = pcall(function() return ns.HomeRealmShort and info.guid and ns.HomeRealmShort(info.guid, true) end)
    if okr and realmTxt then frame.realm:SetText(realmTxt) end
    local oki, icon = pcall(professionIcon, { id = info.skillLine, skillLine = info.skillLine, recipes = {} })
    frame.profIcon:SetIcon(oki and icon or nil)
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
-- cierra la ventana de CrossRealm Crafters (p. ej. antes de dejar abrir la ventana nativa de Blizzard)
function ns.HideWindow() if frame and frame:IsShown() then frame:Hide() end end
function ns.WindowShown() return frame ~= nil and frame:IsShown() and true or false end
function ns.LoadState()
    return { status = ld.status, target = ld.target, prof = ld.prof, step = ld.step, cur = ld.cur, total = ld.total,
        title = ld.title, detail = ld.detail, loader = loader }
end

function ns.ShowData(sender, data)
    if not mayShow("ShowData") then return false end
    if not frame then createFrame() end
    ns.InstallHide()
    -- las recetas sustituyen a la carga en la misma ventana (sin cerrarla ni volver a abrirla)
    if ld.status then ld.status = nil end
    if loader then loader:Hide() end
    if finder then finder:Hide() end
    -- el nombre del jugador y los textos que se pintan nunca llevan «|» (colores, enlaces |H, texturas |T)
    local plain = ns.Plain or function(s) return (tostring(s or ""):gsub("|", "")) end
    local owner = plain(data.owner or sender, 64)
    data.name = data.name and plain(data.name, 60) or data.name
    data.notice = data.notice and plain(data.notice, 200) or data.notice
    state.data, state.owner, state.query = data, sender, ""
    state.collapsed = {}
    state.diff = nil
    if frame.updateChips then frame.updateChips() end
    CrafterFinderSearchBox:SetText("")
    state.query = ""
    state.selected = data.recipes[1]
    local color = data.class and C_ClassColor and C_ClassColor.GetClassColor(data.class)
    frame.player:SetText(color and color:WrapTextInColorCode(owner) or owner)
    if color and type(color.r) == "number" then
        frame.accent:SetColorTexture(color.r, color.g, color.b, 0.9)
    else
        frame.accent:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
    end
    local meta = (data.level and data.level > 0) and T.LEVEL:format(data.level) or ""
    if data.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] then
        meta = meta .. (meta ~= "" and " · " or "") .. LOCALIZED_CLASS_NAMES_MALE[data.class]
    end
    frame.meta:SetText(meta)
    -- reino de origen del dueño (realmID del GUID) y si coincide con el tuyo
    local okr, realmTxt = pcall(function() return ns.HomeRealmShort and data.guid and ns.HomeRealmShort(data.guid, true) end)
    frame.realm:SetText((okr and realmTxt) or "")
    -- profesión: icono, nombre y barra de habilidad
    frame.profIcon:SetIcon(professionIcon(data))
    frame.rankName:SetText(data.name or "")
    local barW = 250
    if data.cur and (data.max or 0) > 0 then
        frame.rank:SetText("|cffd9b56b" .. data.cur .. "|r / " .. (data.max or 0))
        local frac = math.min(1, data.cur / math.max(1, data.max or 1))
        frame.bar.fill:SetWidth(math.max(1, (barW - 2) * frac))
        frame.bar.fill:Show(); frame.bar.shine:Show()
    elseif data.rankName then
        -- enlace ajeno: solo se conoce el rango (por el spellID) y su máximo, no los puntos actuales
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
end

-- recargar nombres de objeto cuando el cliente los descargue
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
pcall(ev.RegisterEvent, ev, "ITEM_DATA_LOAD_RESULT")
pcall(ev.RegisterEvent, ev, "SPELL_DATA_LOAD_RESULT")
ev:SetScript("OnEvent", function()
    if frame and frame:IsShown() and state.selected then updateDetail() end
end)
