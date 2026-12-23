-- CrossRealm Crafters: recipe window in the game's own style. It is built from Blizzard's templates and textures
-- (portrait frame with title and close button, inset panels, red panel buttons, search box, quest-log highlights,
-- +/- headers and the status-bar texture of the skill bars), so it looks like the rest of the client's interface.
-- Layout: side bar on the left (player, professions with their skill, actions, skill bar) and a main column with
-- the search box, the difficulty filters, the recipe list and the detail panel (item + reagents) on its right.
-- Every template is created with a protected call: if this client lacks one, a simple look-alike is used.
local ADDON, ns = ...
local es = (GetLocale() or ""):sub(1, 2) == "es"
local T = es and {
    SEARCH = "Buscar receta, categoría o reactivo…", ALL = "Todas", RECIPES = "%d de %d recetas", REAGENTS = "Reactivos", WHISPER = "Susurrar",
    LEVEL = "Nivel %d", EMPTY = "Ninguna receta coincide.\nPrueba con menos letras o quita los filtros.", INFO = "Información", NREAG = "%d reactivos", ONEREAG = "1 reactivo",
    COLLAPSE = "Plegar todo", EXPAND = "Desplegar todo", MAX = "máx.", UNKNOWN = "nivel desconocido",
    DIFF = { [0] = "Óptima", "Media", "Fácil", "Trivial" },
    LOADING = "Cargando recetas", WAITING = "Esperando respuesta… %d s", CHUNKS = "Trozos recibidos: %d de %d",
    CANCEL = "Cancelar", RETRY = "Reintentar", CLOSE = "Cerrar",
    FIND = "Buscar artesanos", FTITLE = "Buscar artesanos",
    FSUB = "Escribe una profesión o un objeto («encantamiento», «capa»). Se pregunta en vivo a los jugadores conectados con CrossRealm Crafters.",
    FSIDE = "Jugadores conectados con CrossRealm Crafters",
    FPLACE = "Profesión, objeto o receta", FGO = "Buscar", FBACK = "Volver a las recetas",
    FSEARCHING = "Buscando… %d respuestas", FSEARCHING1 = "Buscando… 1 respuesta", FFOUND = "%d artesanos encontrados",
    FFOUND1 = "1 artesano encontrado", FIDLE = "Empieza a escribir (2 letras o más) y los resultados aparecen solos.",
    FSHORT = "Escribe al menos 2 letras.", FCOOL = "Espera unos segundos entre búsquedas.",
    FNOBODY = "Nadie ha respondido todavía.\nSolo responden jugadores conectados con CrossRealm Crafters. Prueba con otra palabra.",
    FWAIT = "Buscando artesanos…\nSuele tardar unos segundos.", FONLINE = "En línea", FNCRAFT = "%d artesanos", FNCRAFT1 = "1 artesano",
    FNOROUTE = "No hay por dónde preguntar.\n\nLa búsqueda usa el canal oculto de CrossRealm Crafters, la hermandad y el grupo, y ahora no hay ninguno disponible. Prueba de nuevo en unos segundos.",
    FRECIPES = "%d recetas", FSUMMARY = "%d recetas · %d artesanos",
    FCLEAR = "Limpiar", FVIEW = "Ver recetas", FFOUNDF = "%d de %d artesanos (filtrados por profesión)",
    FNOFILTER = "Ningún artesano de esa profesión.\n\nElige «Todas» para ver el resto de resultados.",
    UTITLE = "%s aún no está cargada", USUB = "Un clic y tus recetas aparecen aquí.", UBTN = "Cargar %s",
    UWAIT = "Cargando %s…", UWAITSUB = "Un momento.",
    UFAIL = "No se pudo cargar %s", UFAILSUB = "El juego no la abrió. Ábrela una vez con la tecla K y se guardará sola.", URETRY = "Reintentar",
    PROFS = "Profesiones", SKILL = "Habilidad %s", SKILLL = "Habilidad", SHIFTLINK = "Mayús + clic: enlazar en el chat",
    SUMMARY = "Recetas", CREATES = "Crea:", EFFECT = "Efecto:",
} or {
    SEARCH = "Search recipe, category or reagent…", ALL = "All", RECIPES = "%d of %d recipes", REAGENTS = "Reagents", WHISPER = "Whisper",
    LEVEL = "Level %d", EMPTY = "No recipes match.\nTry fewer letters or clear the filters.", INFO = "Information", NREAG = "%d reagents", ONEREAG = "1 reagent",
    COLLAPSE = "Collapse all", EXPAND = "Expand all", MAX = "max", UNKNOWN = "unknown level",
    DIFF = { [0] = "Optimal", "Medium", "Easy", "Trivial" },
    LOADING = "Loading recipes", WAITING = "Waiting for a reply… %d s", CHUNKS = "Chunks received: %d of %d",
    CANCEL = "Cancel", RETRY = "Retry", CLOSE = "Close",
    FIND = "Find crafters", FTITLE = "Find crafters",
    FSUB = "Type a profession or an item (\"enchanting\", \"cloak\"). Players online with CrossRealm Crafters are asked live.",
    FSIDE = "Online players with CrossRealm Crafters",
    FPLACE = "Profession, item or recipe", FGO = "Search", FBACK = "Back to recipes",
    FSEARCHING = "Searching… %d replies", FSEARCHING1 = "Searching… 1 reply", FFOUND = "%d crafters found",
    FFOUND1 = "1 crafter found", FIDLE = "Start typing (2 letters or more) and results appear by themselves.",
    FSHORT = "Type at least 2 letters.", FCOOL = "Wait a few seconds between searches.",
    FNOBODY = "Nobody replied yet.\nOnly online players with CrossRealm Crafters answer. Try another word.",
    FWAIT = "Looking for crafters…\nThis usually takes a few seconds.", FONLINE = "Online", FNCRAFT = "%d crafters", FNCRAFT1 = "1 crafter",
    FNOROUTE = "Nowhere to ask.\n\nThe search uses CrossRealm Crafters's hidden channel, your guild and your group, and none is available right now. Try again in a few seconds.",
    FRECIPES = "%d recipes", FSUMMARY = "%d recipes · %d crafters",
    FCLEAR = "Clear", FVIEW = "View recipes", FFOUNDF = "%d of %d crafters (filtered by profession)",
    FNOFILTER = "No crafters with that profession.\n\nPick \"All\" to see the other results.",
    UTITLE = "%s isn't loaded yet", USUB = "One click and your recipes show up here.", UBTN = "Load %s",
    UWAIT = "Loading %s…", UWAITSUB = "Just a moment.",
    UFAIL = "Couldn't load %s", UFAILSUB = "The game didn't open it. Open it once with the K key and it will be saved by itself.", URETRY = "Try again",
    PROFS = "Professions", SKILL = "Skill %s", SKILLL = "Skill", SHIFTLINK = "Shift + click: link in chat",
    SUMMARY = "Recipes", CREATES = "Creates:", EFFECT = "Effect:",
}
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
-- the addon's own icon: same as the minimap button and the .toc IconTexture (also the window's portrait)
local ADDON_ICON = "Interface\\AddOns\\CrossRealmCrafters\\Media\\icon.tga"
-- the game's own font, with its usual drop shadow
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local FONT_SCALE = 1.15

-- Blizzard's interface colors
local GOLD = { 1, 0.82, 0 }                  -- NORMAL_FONT_COLOR: titles, headings, labels
local TEXT = { 1, 1, 1 }                     -- HIGHLIGHT_FONT_COLOR
local MUTED = { 0.62, 0.62, 0.62 }           -- secondary text
local ICON_EDGE = { 0.20, 0.20, 0.20 }       -- icon frame without quality
local BAR = { 0.10, 0.30, 0.90 }             -- skill bars (the blue of the profession rank bar)
-- difficulty: the game's trade skill colors (optimal, medium, easy, trivial)
local DIFF = {
    [0] = { 1, 0.50, 0.25 }, [1] = { 1, 1, 0 }, [2] = { 0.25, 0.75, 0.25 }, [3] = { 0.50, 0.50, 0.50 },
}
local HL_ROW = "Interface\\QuestFrame\\UI-QuestTitleHighlight"        -- hover of list rows
local HL_SEL = "Interface\\QuestFrame\\UI-QuestLogTitleHighlight"     -- selected row
local STATUSBAR = "Interface\\TargetingFrame\\UI-StatusBar"
local PLUS, MINUS = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"
local PLUS_HL = "Interface\\Buttons\\UI-PlusButton-Hilight"
local ONLINE = "Interface\\FriendsFrame\\StatusIcon-Online"

-- measurements
local W, H = 900, 640
local PADL, PADR, BOT = 12, 12, 12
local TOP = 62                               -- top of the side bar and of the filter row (below title and portrait)
local SEARCH_Y = 30                          -- the search box sits in the band to the right of the portrait
local SIDE_W = 210
local MAIN_X = PADL + SIDE_W + 10            -- left edge of the main column
local MAIN_W = W - PADR - MAIN_X
local SEARCH_H, CHIP_H = 22, 22
local LIST_TOP = TOP + CHIP_H + 8            -- top of the list / results
local LIST_W = 360                           -- recipe list (inset panel)
local DET_X = MAIN_X + LIST_W + 10           -- detail panel on its right
local DET_W = W - PADR - DET_X
local DET_H = H - BOT - LIST_TOP
local REAG_TOP, REAG_STEP = 112, 40
local ROW_H, HDR_H = 40, 24                  -- recipe row, category heading
local MAX_REAG = 8
local MAX_TABS = 6
local TITLE = "CrossRealm Crafters"

local frame, view, provider
local state = { collapsed = {}, selected = nil, data = nil, owner = nil, query = "", diff = nil }

-- Item name and icon. Newer clients only have C_Item (the global GetItemInfo / GetItemIcon are gone), older ones
-- only the globals: each call is checked, and nil is returned while the game has not loaded the item yet.
local function itemName(id)
    local n
    if C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(id) end
    if type(n) ~= "string" and C_Item and C_Item.GetItemInfo then n = C_Item.GetItemInfo(id) end
    if type(n) ~= "string" and GetItemInfo then n = GetItemInfo(id) end
    if type(n) == "table" then n = n.itemName end
    if type(n) ~= "string" or n == "" then
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        return nil
    end
    return n
end
local function itemIcon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or nil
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
-- uses one of the game's font objects (same font, size and shadow/outline as Blizzard's windows); keeps the
-- addon's font when the client lacks it
local function useFont(f, name)
    local obj = _G[name]
    if type(obj) == "table" or type(obj) == "userdata" then pcall(f.SetFontObject, f, obj) end
end

local function fs(parent, size, col, justify, layer)
    local f = parent:CreateFontString(nil, layer or "OVERLAY")
    f:SetFont(FONT, size * FONT_SCALE, "")
    f:SetShadowOffset(1, -1)
    f:SetShadowColor(0, 0, 0, 1)
    if col then f:SetTextColor(col[1], col[2], col[3]) end
    f:SetJustifyH(justify or "LEFT")
    return f
end

-- true when the game knows this atlas (art of the profession window); never errors
local function hasAtlas(name)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    return ok and info ~= nil
end
-- sets an atlas when available; returns false so the caller can keep its fallback look
local function atlas(t, name)
    if not hasAtlas(name) then return false end
    return (pcall(t.SetAtlas, t, name)) and true or false
end

local function rect(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(r, g, b, a or 1)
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

-- texture from the game's files (with an optional blend mode and tint)
local function tex(parent, layer, file, blend, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(file)
    if blend then t:SetBlendMode(blend) end
    if r then t:SetVertexColor(r, g, b, a or 1) end
    return t
end

-- width of a text (estimated when the client gives nothing usable)
local function textW(f, s)
    local w = f.GetStringWidth and f:GetStringWidth()
    if type(w) ~= "number" or w <= 0 then w = #tostring(s or "") * 7 end
    return w
end

-- CreateFrame with a Blizzard template that might not exist in this client (nil then)
local function tpl(kind, name, parent, template)
    local ok, f = pcall(CreateFrame, kind, name, parent, template)
    if ok and f then return f end
    return nil
end

local BACKDROP_TIP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local BACKDROP_DIALOG = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 },
}
-- frame with a backdrop (BackdropTemplate on modern clients, SetBackdrop directly on old ones)
local function backdropFrame(kind, name, parent, bd, bg, edge)
    local f = tpl(kind, name, parent, "BackdropTemplate") or CreateFrame(kind, name, parent)
    if f.SetBackdrop then
        pcall(f.SetBackdrop, f, bd)
        if bg then pcall(f.SetBackdropColor, f, bg[1], bg[2], bg[3], bg[4] or 1) end
        if edge then pcall(f.SetBackdropBorderColor, f, edge[1], edge[2], edge[3], edge[4] or 1) end
    end
    return f
end

-- Content area: a soft dark tint over the window's art, no inner border (the inset frame's edges looked heavy).
-- Opaque version (notices drawn over the list): solid.
local function panel(parent, opaque)
    local f = CreateFrame("Frame", nil, parent)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    b:SetColorTexture(0, 0, 0, opaque and 1 or 0.32)
    b:SetAllPoints()
    if opaque then b:SetColorTexture(0.05, 0.05, 0.05, 1) end
    f.tint = b
    return f
end

-- item icon with a thin frame in the item's quality color
local function makeIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.bg = rect(f, "BACKGROUND", 0, 0, 0, 0.8)
    f.bg:SetAllPoints()
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.edge = border(f, ICON_EDGE[1], ICON_EDGE[2], ICON_EDGE[3], 1)
    f.slot = f:CreateTexture(nil, "OVERLAY")
    if atlas(f.slot, "Professions-Slot-Frame") then
        f.slot:SetPoint("TOPLEFT", -1, 1); f.slot:SetPoint("BOTTOMRIGHT", 2, -2)
    else
        f.slot:Hide()
    end
    function f:SetIcon(t) self.tex:SetTexture(t or QUESTION) end
    function f:SetEdge(r, g, b, a) setBorder(self.edge, r, g, b, a) end
    return f
end

-- the game's red panel button (UIPanelButtonTemplate); a plain button if the template is missing
-- quiet text link (inside lists): muted gold, white on hover, no button art
local function makeLink(parent, label)
    local b = CreateFrame("Button", nil, parent)
    local t = fs(b, 11, GOLD, "RIGHT")
    t:SetPoint("RIGHT"); t:SetAlpha(0.75)
    b.label = t
    function b:SetLabel(x) t:SetText(x); self:SetSize(math.max(textW(t, x), #x * 6) + 4, 18) end
    b:SetLabel(label)
    b:SetScript("OnEnter", function() t:SetTextColor(1, 1, 1); t:SetAlpha(1) end)
    b:SetScript("OnLeave", function() t:SetTextColor(GOLD[1], GOLD[2], GOLD[3]); t:SetAlpha(0.75) end)
    function b:SetEnabled(on) if on then self:Enable() else self:Disable() end; self:SetAlpha(on and 1 or 0.4) end
    return b
end

local function makeButton(parent, w, h, label)
    local b = tpl("Button", nil, parent, "UIPanelButtonTemplate")
    if not b then
        b = CreateFrame("Button", nil, parent)
        b.bg = rect(b, "BACKGROUND", 0.45, 0.06, 0.04, 1); b.bg:SetAllPoints()
        border(b, 0.8, 0.65, 0.2, 1)
        local hl = rect(b, "HIGHLIGHT", 1, 1, 1, 0.12); hl:SetAllPoints()
        local t = fs(b, 11, GOLD, "CENTER"); t:SetPoint("CENTER")
        b.fallbackLabel = t
    end
    b:SetSize(w, h)
    b.label = b.fallbackLabel or (b.GetFontString and b:GetFontString())
    function b:SetLabel(t)
        if self.fallbackLabel then self.fallbackLabel:SetText(t) else self:SetText(t) end
        self.label = self.fallbackLabel or self:GetFontString() or self.label
    end
    b:SetLabel(label)
    function b:SetEnabled(on)
        if on then self:Enable() else self:Disable() end
        if self.fallbackLabel then self:SetAlpha(on and 1 or 0.5) end
    end
    return b
end

-- the game's search box (SearchBoxTemplate: magnifier, grey hint, clear button); a plain field if it is missing.
-- The template's own handlers are called from ours (see wireSearch).
local function makeSearch(name, parent, w, hint)
    local e = tpl("EditBox", name, parent, "SearchBoxTemplate")
    if e then
        e.native = true
        if e.Instructions then e.Instructions:SetText(hint) end
    else
        e = backdropFrame("EditBox", name, parent, BACKDROP_TIP, { 0, 0, 0, 0.6 }, { 0.5, 0.5, 0.5, 1 })
        e:SetFont(FONT, 12 * FONT_SCALE, "")
        e:SetTextInsets(8, 8, 0, 0)
        e.hint = fs(e, 12, MUTED)
        e.hint:SetPoint("LEFT", 8, 0)
        e.hint:SetText(hint)
    end
    e:SetSize(w, SEARCH_H)
    e:SetAutoFocus(false)
    return e
end
-- our handlers plus the template's (hint text, clear button, focus look)
local function wireSearch(e, onChanged, onEnter, onEscape)
    e:SetScript("OnTextChanged", function(self, userInput)
        if self.native and SearchBoxTemplate_OnTextChanged then pcall(SearchBoxTemplate_OnTextChanged, self) end
        if self.hint then self.hint:SetShown((self:GetText() or "") == "") end
        onChanged(self, userInput)
    end)
    e:SetScript("OnEditFocusGained", function(self)
        if self.native and SearchBoxTemplate_OnEditFocusGained then pcall(SearchBoxTemplate_OnEditFocusGained, self) end
    end)
    e:SetScript("OnEditFocusLost", function(self)
        if self.native and SearchBoxTemplate_OnEditFocusLost then pcall(SearchBoxTemplate_OnEditFocusLost, self) end
    end)
    e:SetScript("OnEnterPressed", onEnter)
    e:SetScript("OnEscapePressed", onEscape)
end

-- Side bar entry (your professions, the crafter search's profession filter), drawn like the game's skill bars:
-- the icon on the left and a framed bar with the name inside on the left and the value on the right
-- ("150 / 300", or a counter). The bar fills in blue with the skill; the selected entry gets a gold frame.
local function makeEntry(kind, parent, h, withIcon)
    local e = CreateFrame(kind, nil, parent)
    e:SetSize(SIDE_W - 12, h)
    if kind == "Button" then
        e.hl = rect(e, "HIGHLIGHT", 1, 1, 1, 0.04)
        e.hl:SetAllPoints()
    end
    local x = 4
    if withIcon then
        e.iconF = makeIcon(e, h - 6)
        e.iconF:SetPoint("LEFT", 3, 0)
        e.icon = e.iconF.tex
        x = h - 6 + 9
    end
    local barW = SIDE_W - 12 - x - 4
    e.barF = CreateFrame("Frame", nil, e)
    e.barF.bg = rect(e.barF, "BACKGROUND", 0, 0, 0, 0.55); e.barF.bg:SetAllPoints()
    e.barEdge = border(e.barF, 1, 1, 1, 0)
    e.barF:SetPoint("LEFT", x, 0)
    e.barF:SetSize(barW, 20)
    e.mfill = tex(e.barF, "ARTWORK", STATUSBAR, nil, BAR[1], BAR[2], BAR[3], 0.9)
    e.mfill:SetPoint("TOPLEFT", 1, -1); e.mfill:SetPoint("BOTTOMLEFT", 1, 1)
    e.mfill:SetWidth(1)
    e.mfill:Hide()
    -- the professions book (K): gold name in GameFontNormal, the value on the bar in TextStatusBarText
    e.n = fs(e.barF, 10, TEXT, "RIGHT")
    useFont(e.n, "TextStatusBarText")
    e.n:SetPoint("RIGHT", -6, 0)
    e.label = fs(e.barF, 11, GOLD)
    useFont(e.label, "GameFontNormal")
    e.label:SetPoint("LEFT", 6, 0)
    e.label:SetPoint("RIGHT", e.n, "LEFT", -4, 0)
    e.label:SetWordWrap(false)
    e.sub = e.n
    function e:SetActive(on, dim)
        local c = (dim and not on) and MUTED or GOLD
        self.label:SetTextColor(c[1], c[2], c[3])
        if on then setBorder(self.barEdge, GOLD[1], GOLD[2], GOLD[3], 0.45)
        else setBorder(self.barEdge, 1, 1, 1, 0) end
        if self.iconF then
            if on then self.iconF:SetEdge(GOLD[1], GOLD[2], GOLD[3], 1)
            else self.iconF:SetEdge(ICON_EDGE[1], ICON_EDGE[2], ICON_EDGE[3], 1) end
        end
        if self.icon and self.icon.SetDesaturated then self.icon:SetDesaturated(dim and not on or false) end
    end
    -- value on the right of the bar: "cur / max" with the bar filled, a text (rank only), or left as it is (counter)
    function e:SetSkill(cur, max, text)
        local hasBar = type(cur) == "number" and type(max) == "number" and max > 0
        self.mfill:SetShown(hasBar)
        if hasBar then
            self.n:SetText(cur .. " / " .. max)
            self.mfill:SetWidth(math.max(1, (barW - 2) * math.max(0, math.min(1, cur / max))))
        elseif type(text) == "string" and text ~= "" then
            self.n:SetText(text)
        end
    end
    return e
end

-- window title (the template's title bar)
local function setTitle(f, text)
    if not f then return end
    if f.SetTitle and pcall(f.SetTitle, f, text) then return end
    local t = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
        or (f.GetName and type(f:GetName()) == "string" and _G[f:GetName() .. "TitleText"])
    if t and t.SetText then t:SetText(text) end
end

--------------------------------------------------------------------------
-- Tooltip: own frame with the game's tooltip look, filled with the lines of the item tooltip. It never touches the
-- game's GameTooltip (which is shared with the rest of the UI) and is not protected, so it is fine in combat.
-- If the game gives no lines for the item, the normal GameTooltip is used as a fallback.
--------------------------------------------------------------------------
local TIP_W, TIP_PAD = 290, 10
local ctip
local tipFor   -- { kind = "recipe"|"reagent", owner, r | id } of the tooltip on screen (to redraw it when item data arrives)

local function tipFrame()
    if ctip then return ctip end
    -- the game's tooltip backdrop (dark background, grey tooltip border)
    local t = tpl("Frame", "CrossRealmCraftersTip", UIParent, "TooltipBackdropTemplate")
    if not t then
        t = backdropFrame("Frame", "CrossRealmCraftersTip", UIParent, BACKDROP_TIP, { 0.05, 0.05, 0.08, 0.95 }, { 0.7, 0.7, 0.7, 1 })
    end
    t:SetFrameStrata("TOOLTIP")
    t:SetSize(TIP_W, 40)
    t:SetClampedToScreen(true)
    t:EnableMouse(false)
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
            ln = { l = fs(t, i == 1 and 13 or 11, TEXT), r = fs(t, 11, TEXT, "RIGHT") }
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
-- side bar summary: recipes per difficulty of the whole profession, under the last visible entry
local function updateSummary()
    local sum = frame and frame.summary
    if not sum then return end
    local data = state.data
    if not data or data.unscanned or not data.recipes or #data.recipes == 0 then sum:Hide(); return end
    local n = { [0] = 0, 0, 0, 0 }
    for _, r in ipairs(data.recipes) do
        local k = n[r.diff or 0] and (r.diff or 0) or 0
        n[k] = n[k] + 1
    end
    for i = 0, 3 do sum.rows[i].n:SetText(tostring(n[i])) end
    sum.total:SetText(tostring(#data.recipes))
    local last
    for _, tb in ipairs(frame.tabs) do if tb:IsShown() then last = tb end end
    if frame.single:IsShown() then last = frame.single end
    sum:ClearAllPoints()
    if last then sum:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4, -18)
    else sum:SetPoint("TOPLEFT", frame.side, "TOPLEFT", 10, -84) end
    sum:Show()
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
    -- folded categories: the normal view keeps its own; a search or a difficulty filter has a separate set that
    -- starts all open (so every match is visible) and is cleared whenever the text or the filter changes
    local ctab = state.collapsed
    if searching then
        local key = q .. "\0" .. tostring(state.diff)
        if state.searchKey ~= key or not state.searchCollapsed then
            state.searchKey, state.searchCollapsed = key, {}
        end
        ctab = state.searchCollapsed
    else
        state.searchKey, state.searchCollapsed = nil, nil
    end
    local flat = {}
    for ci, cname in ipairs(state.data.cats) do
        local g = groups[ci]
        if g then
            local collapsed = ctab[ci] and true or false
            flat[#flat + 1] = { header = true, cat = ci, name = cname, collapsed = collapsed, n = #g, ctab = ctab }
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
    updateSummary()
    if frame.search and frame.search.clear then frame.search.clear:SetShown((state.query or "") ~= "") end
end

local retries = 0

-- chat link of a recipe (trade skill link, else the result item, else the spell); nil if the game gives none
local function recipeLink(r)
    if not r or not r.id then return nil end
    local tries = {
        function() return C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink and C_TradeSkillUI.GetRecipeLink(r.id) end,
        function() return C_TradeSkillUI and C_TradeSkillUI.GetRecipeItemLink and C_TradeSkillUI.GetRecipeItemLink(r.id) end,
        function() return C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(r.id) end,
        function() return GetSpellLink and GetSpellLink(r.id) end,
    }
    for _, fn in ipairs(tries) do
        local ok, l = pcall(fn)
        if ok and type(l) == "string" and l:find("|H", 1, true) then return l end
    end
    return nil
end
ns.RecipeLink = recipeLink

-- Shift+click (the game's "chat link" modifier) on a recipe, the result icon or a reagent puts its link in the chat
local function isLinkClick()
    if IsModifiedClick then
        local ok, v = pcall(IsModifiedClick, "CHATLINK")
        if ok and v then return true end
    end
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end
local function insertLink(l)
    if type(l) ~= "string" or not l:find("|H", 1, true) then return end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(l) then return end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(l) end
end
local function itemLinkInChat(id)
    if not id then return end
    local link
    if C_Item and C_Item.GetItemInfo then
        local _, l = C_Item.GetItemInfo(id)
        link = l
    end
    if type(link) ~= "string" and GetItemInfo then
        local _, l = GetItemInfo(id)
        link = l
    end
    insertLink(link)
end

local function linkInChat(r)
    local l = recipeLink(r)
    if not l then return end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(l) then return end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(l) end
end

local function hexColor(c)
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

local refreshSoon
-- detail panel on the right: icon, name in quality color, category · difficulty, "Link in chat", then
-- "Reagents:" and one reagent per line (icon with the quantity in its corner, as in the game, and the name)
local function updateDetail()
    local d = frame.detail
    local r = state.selected
    d.body:SetShown(r ~= nil)
    if not r then return end
    d.icon:SetIcon((r.icon and r.icon ~= 0) and r.icon or QUESTION)
    local info, complete = recipeInfo(r)
    d.name:SetText((info and info.name) or r.name)
    local nc = (info and info.color) or recipeQuality(r)
    if nc then
        d.name:SetTextColor(nc[1], nc[2], nc[3])
        d.icon:SetEdge(nc[1], nc[2], nc[3], 1)
    else
        d.name:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
        d.icon:SetEdge(ICON_EDGE[1], ICON_EDGE[2], ICON_EDGE[3], 1)
    end
    local c = DIFF[r.diff] or DIFF[0]
    local catName = state.data and state.data.cats and state.data.cats[r.cat]
    local parts = {}
    if type(catName) == "string" and catName ~= "" then parts[#parts + 1] = catName end
    parts[#parts + 1] = hexColor(c) .. (T.DIFF[r.diff] or T.DIFF[0]) .. "|r"
    d.sub:SetText(table.concat(parts, "  ·  "))
    if d.shownRecipe ~= r then
        d.shownRecipe = r
        retries = 0
    end
    if not complete then refreshSoon() end

    local nr = #r.reag
    d.reagLabel:SetText(nr > 0 and (T.REAGENTS .. ":") or T.NREAG:format(0))
    for i = 1, MAX_REAG do
        local rg = d.reagents[i]
        local e = r.reag[i]
        if e then
            rg.itemID = e[1]
            rg.icon:SetIcon(itemIcon(e[1]))
            local q
            if C_Item and C_Item.GetItemQualityByID then q = C_Item.GetItemQualityByID(e[1]) end
            local col = type(q) == "number" and q > 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
            if col then
                rg.icon:SetEdge(col.r, col.g, col.b, 1)
                rg.text:SetTextColor(col.r, col.g, col.b)
            else
                rg.icon:SetEdge(ICON_EDGE[1], ICON_EDGE[2], ICON_EDGE[3], 1)
                rg.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
            end
            rg.count:SetText(tostring(e[2]))
            rg.text:SetText(itemName(e[1]) or ("item:" .. e[1]))
            rg:Show()
        else
            rg:Hide()
        end
    end
    local more = nr - MAX_REAG
    d.more:SetShown(more > 0)
    if more > 0 then d.more:SetText("+" .. more) end

    -- item / effect text under the reagents, clipped to the room left in the panel
    local y = REAG_TOP + math.min(nr, MAX_REAG) * REAG_STEP + (more > 0 and 18 or 0) + 8
    local out = {}
    for _, ln in ipairs((info and info.lines) or {}) do
        local t = ln.l
        if type(ln.r) == "string" and ln.r ~= "" then t = (t or "") .. "   " .. ln.r end
        if type(t) == "string" and t ~= "" then
            local lc = ln.lc or TEXT
            -- only plain text: textures, colors and links of the tooltip line are stripped
            -- the game's plural code "1 |4hour:hours;" → "1 hour" (singular after a 1, plural otherwise)
            t = t:gsub("(%d+)(%s*)|4([^:;]*):([^;]*);", function(n, sp, one, many)
                return n .. sp .. (tonumber(n) == 1 and one or many)
            end)
            t = t:gsub("|4[^:;]*:([^;]*);", "%1")
            t = t:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            t = t:gsub("|H.-|h(.-)|h", "%1"):gsub("|", "")
            if t ~= "" then out[#out + 1] = hexColor(lc) .. t .. "|r" end
        end
    end
    local room = DET_H - y - 30 - 12
    local hasInfo = #out > 0 and room > 30
    d.infoSep:SetShown(hasInfo); d.infoLabel:SetShown(hasInfo); d.info:SetShown(hasInfo)
    if hasInfo then
        d.infoSep:ClearAllPoints()
        d.infoSep:SetPoint("TOPLEFT", 12, -y); d.infoSep:SetPoint("TOPRIGHT", -12, -y)
        d.infoLabel:ClearAllPoints()
        d.infoLabel:SetPoint("TOPLEFT", 12, -(y + 10))
        d.infoLabel:SetText((info and info.item) and T.CREATES or T.EFFECT)
        d.info:ClearAllPoints()
        d.info:SetPoint("TOPLEFT", 14, -(y + 30))
        d.info:SetHeight(room)
        d.info:SetText(table.concat(out, "\n"))
    end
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

-- A single row template for headings and recipes (the ScrollBox reuses the frames).
local ROW_W = LIST_W - 26
local INDENT = 18                            -- recipes under their category heading
local function buildRow(row)
    -- ----- recipe: icon, name in the item's quality color, second line in the difficulty color -----
    row.hl = tex(row, "HIGHLIGHT", HL_ROW, "ADD", 1, 1, 1, 0.22)
    row.hl:SetAllPoints()
    -- recipes sit indented under their category (INDENT)
    row.sel = tex(row, "BACKGROUND", HL_SEL, "ADD", 1, 1, 1, 0.35)   -- tinted with the difficulty color
    row.sel:SetPoint("TOPLEFT", INDENT - 4, 0); row.sel:SetPoint("BOTTOMRIGHT")
    row.icon = makeIcon(row, 26)
    row.icon:SetPoint("LEFT", INDENT + 6, 0)
    row.text = fs(row, 12, TEXT)
    row.text:SetPoint("TOPLEFT", row, "TOPLEFT", INDENT + 40, -5)
    row.text:SetWidth(ROW_W - INDENT - 40 - 6)
    row.text:SetWordWrap(false)
    row.sub = fs(row, 10, MUTED)
    row.sub:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", INDENT + 40, 5)
    row.sub:SetWidth(ROW_W - INDENT - 40 - 6)
    row.sub:SetWordWrap(false)
    -- the addon's own tooltip of the result item (see "Tooltip")
    row:SetScript("OnEnter", function(self) if self.recipe then showRecipeTooltip(self, self.recipe) end end)
    row:SetScript("OnLeave", function() hideTip() end)
    -- ----- category heading, as in the game's profession window: +/- button and gold name -----
    row.exp = row:CreateTexture(nil, "ARTWORK")
    row.exp:SetSize(16, 16)
    row.exp:SetPoint("LEFT", 4, 0)
    row.exphl = tex(row, "HIGHLIGHT", PLUS_HL, "ADD")
    row.exphl:SetAllPoints(row.exp)
    row.cat = fs(row, 12, GOLD)
    row.cat:SetPoint("LEFT", 24, 0)
    row.n = fs(row, 11, MUTED, "RIGHT")
    row.n:SetPoint("RIGHT", -8, 0)
    function row:Refresh()
        if self.recipe then
            local on = self.recipe == state.selected
            self.sel:SetShown(on)
            if on then
                local c = DIFF[self.recipe.diff] or DIFF[0]
                self.sel:SetVertexColor(c[1], c[2], c[3], 0.35)
            end
        end
    end
end

-- name in the item's quality color, quality-colored icon frame, subtitle in the difficulty color
local function styleRecipeRow(row, r)
    local q = recipeQuality(r)
    if q then
        row.text:SetTextColor(q[1], q[2], q[3])
        row.icon:SetEdge(q[1], q[2], q[3], 1)
    else
        row.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
        row.icon:SetEdge(ICON_EDGE[1], ICON_EDGE[2], ICON_EDGE[3], 1)
    end
    local c = DIFF[r.diff] or DIFF[0]
    row.sub:SetTextColor(c[1], c[2], c[3])
    local nr = #r.reag
    row.sub:SetText((T.DIFF[r.diff] or T.DIFF[0]) .. "  ·  " .. (nr == 1 and T.ONEREAG or T.NREAG:format(nr)))
end

-- Category heading of the game's own profession window (ProfessionsRecipeListCategoryTemplate: its collapse
-- arrow, its bar and border). It lives in Blizzard_ProfessionsTemplates, loaded on demand; when a client lacks
-- it, the heading drawn by initItem (+/- button) is used.
local catTemplate
local function categoryTemplate()
    if catTemplate ~= nil then return catTemplate end
    catTemplate = false
    if not (InCombatLockdown and InCombatLockdown()) and C_AddOns and C_AddOns.LoadAddOn then
        pcall(C_AddOns.LoadAddOn, "Blizzard_ProfessionsTemplates")
    end
    local probe = tpl("Button", nil, UIParent, "ProfessionsRecipeListCategoryTemplate")
    if probe and probe.SetHeaderText and probe.UpdateCollapsedState then
        catTemplate = "ProfessionsRecipeListCategoryTemplate"
    end
    if probe then pcall(probe.Hide, probe) end
    if ns.dlog then ns.dlog("UI category heading: " .. (catTemplate or "own (+/-)")) end
    return catTemplate
end
local function initNativeHeader(btn, d)
    pcall(function()
        if btn.RankBar then btn.RankBar:Hide() end
        btn:SetHeaderText(d.name)
        btn:UpdateCollapsedState(d.collapsed and true or false)
    end)
    btn:SetScript("OnClick", function()
        local t = d.ctab or state.collapsed
        t[d.cat] = not t[d.cat]
        rebuildList()
    end)
end

local function initItem(row, d)
    if not row.text then buildRow(row) end
    local isHeader = d.header and true or false
    row.icon:SetShown(not isHeader); row.text:SetShown(not isHeader); row.sub:SetShown(not isHeader)
    row.hl:SetShown(true)
    row.exp:SetShown(isHeader); row.exphl:SetShown(isHeader); row.cat:SetShown(isHeader); row.n:SetShown(isHeader)
    if isHeader then
        row.recipe = nil
        row.sel:Hide()
        row.cat:SetText(d.name)
        row.n:SetText(tostring(d.n or 0))
        row.exp:SetTexture(d.collapsed and PLUS or MINUS)
        row:SetScript("OnClick", function()
            local t = d.ctab or state.collapsed
            t[d.cat] = not t[d.cat]
            rebuildList()
        end)
    else
        local r = d.recipe
        row.recipe = r
        row.text:SetText(r.name)
        row.icon:SetIcon((r.icon and r.icon ~= 0) and r.icon or QUESTION)
        styleRecipeRow(row, r)
        row:SetScript("OnClick", function()
            if isLinkClick() then linkInChat(r) else select_(r) end
        end)
        row:Refresh()
    end
end

--------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------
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
-- The game refuses to anchor a protected frame to our (plain) button ("Cannot anchor protected frames to
-- regions"), so the overlay is placed on UIParent at the button's screen position and size, out of combat only.
local function placeOverlay(o)
    local v = o.visual
    local l, t, w, h = v:GetLeft(), v:GetTop(), v:GetWidth(), v:GetHeight()
    local vs, us = v:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(l) ~= "number" or type(t) ~= "number" or type(w) ~= "number" or type(h) ~= "number"
        or type(vs) ~= "number" or type(us) ~= "number" or us <= 0 then
        return false
    end
    local k = vs / us
    o:ClearAllPoints()
    o:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * k, t * k)
    o:SetSize(w * k, h * k)
    return true
end
local function syncOverlays()
    if InCombatLockdown and InCombatLockdown() then combatPending = true; return end
    local open = frame and frame:IsShown()
    for _, o in ipairs(overlays) do
        local v = o.visual
        pcall(function()
            local a = v:GetAlpha()
            if type(a) ~= "number" then a = 1 end
            if open and v:IsVisible() and a > 0 then
                placeOverlay(o)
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
-- icons of your own professions by name (the game's own profession icon)
local function professionIcons()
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
    return icons
end

-- side bar entry for someone else's profession (or the one being loaded): not clickable, always selected
local function showSingle(name, count, cur, max, text)
    local s = frame and frame.single
    if not s then return end
    local plain = ns.Plain or function(x) return (tostring(x or ""):gsub("|", "")) end
    name = plain(name or "", 40)
    s:SetShown(name ~= "")
    if name == "" then return end
    s.label:SetText(name)
    s.n:SetText(count and tostring(count) or "")
    s.icon:SetTexture(professionIcons()[name:lower()] or ADDON_ICON)
    s:SetActive(true)
    s:SetSkill(cur, max, text)
end

-- profession list of the side bar: only when your own data is shown (data.own); the active one is data's
local function updateTabs(data)
    if not frame or not frame.tabs then return end
    if ensureOverlays then ensureOverlays() end
    tabsInfo = {}
    local tabs = (data and data.own and ns.OwnTabs) and ns.OwnTabs() or {}
    local plain = ns.Plain or function(s) return (tostring(s or ""):gsub("|", "")) end
    local icons = professionIcons()
    for i = 1, MAX_TABS do
        local tb, d = frame.tabs[i], tabs[i]
        tb.def = d
        tb:SetShown(d ~= nil)   -- plain frame: safe also in combat
        if d then
            local on = data and ((data.id ~= nil and data.id == d.id) or tostring(data.name or ""):lower() == tostring(d.name):lower()) or false
            local name = plain(d.name, 24)
            tb.label:SetText(name)
            local cnt = tonumber(d.count)
            if on and data.recipes then cnt = #data.recipes end
            tb.n:SetText((d.scanned and cnt) and tostring(cnt) or "")
            tb.icon:SetTexture(icons[name:lower()] or ADDON_ICON)
            tb:SetActive(on, not d.scanned)
            local cur, mx = tonumber(d.cur), tonumber(d.max)
            if on and data and tonumber(data.cur) then cur, mx = tonumber(data.cur), tonumber(data.max) end
            tb:SetSkill(cur, mx)
            tabsInfo[#tabsInfo + 1] = { name = name, active = on, scanned = d.scanned, id = d.id, spell = d.spell }
        end
        -- an unloaded profession: the click on its entry casts its spell (secure) and Core reads it hidden
        secureLoad(tb.sec, d and d.spell, d and not d.scanned)
    end
    if data and not data.own then
        local rankText = data.rankName and (data.rankName .. " · " .. T.MAX .. " " .. (data.max or 0)) or nil
        showSingle(data.name, data.recipes and #data.recipes, tonumber(data.cur), tonumber(data.max), rankText)
    else
        showSingle("")
    end
    syncOverlays()
end
function ns.TabsState() return tabsInfo end
-- data the window shows now (so the automatic load knows whether to refresh it) and tab refresh
function ns.CurrentView() return frame and frame:IsShown() and state.data or nil end
function ns.RefreshTabs() if frame and frame:IsShown() and state.data then updateTabs(state.data) end end

-- The window itself: the game's portrait frame (title bar, close button, portrait with the addon's icon). Older
-- clients without it get the button frame, then the basic frame, then a dialog-style backdrop.
-- Window background, drawn over the template's rock texture (inside its border): deep charcoal, a soft warm
-- glow coming down from the title and a slightly darker foot. Made of thin bands (works on every client).
local function paintBackground(f)
    local L, T, R, B = 3, -21, -3, 3
    local art = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    art:SetPoint("TOPLEFT", L, T); art:SetPoint("BOTTOMRIGHT", R, B)
    if not atlas(art, "Profession-Background-Overview") then art:Hide(); return end
    -- the header strip of the profession window (its top 54 px hold the crease under the title)
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", L, T); header:SetPoint("TOPRIGHT", R, T)
    header:SetHeight(54)
    if header.SetClipsChildren then header:SetClipsChildren(true) end
    header:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1)))
    local h = header:CreateTexture(nil, "BACKGROUND", nil, -3)
    if atlas(h, "Profession-Background-Template2") then
        h:SetPoint("TOPLEFT"); h:SetPoint("TOPRIGHT")
        local okInfo, info = pcall(C_Texture.GetAtlasInfo, "Profession-Background-Template2")
        local aw, ah = okInfo and info and info.width, okInfo and info and info.height
        h:SetHeight((type(aw) == "number" and aw > 0 and type(ah) == "number") and (W - 6) * ah / aw or 54)
    else
        h:Hide()
    end
end

local function makeWindow()
    local f
    for _, name in ipairs({ "PortraitFrameTemplate", "ButtonFrameTemplate", "BasicFrameTemplateWithInset", "BasicFrameTemplate" }) do
        f = tpl("Frame", "CrossRealmCraftersFrame", UIParent, name)
        if f then break end
    end
    if not f then
        f = backdropFrame("Frame", "CrossRealmCraftersFrame", UIParent, BACKDROP_DIALOG, { 1, 1, 1, 1 })
        local close = tpl("Button", nil, f, "UIPanelCloseButton") or CreateFrame("Button", nil, f)
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() f:Hide() end)
        f.title = fs(f, 13, GOLD, "CENTER")
        f.title:SetPoint("TOP", 0, -14)
        f.TitleText = f.title
    end
    -- the button frame's own inset and button bar are not used (the window draws its own panels)
    if f.Inset and f.Inset.Hide then f.Inset:Hide() end
    pcall(function() if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end end)
    -- portrait: the addon's icon, round like every portrait of the game
    pcall(function()
        if f.SetPortraitToAsset then
            f:SetPortraitToAsset(ADDON_ICON)
        else
            local p = f.portrait or (f.PortraitContainer and f.PortraitContainer.portrait)
            if p then
                if SetPortraitToTexture then SetPortraitToTexture(p, ADDON_ICON) else p:SetTexture(ADDON_ICON) end
            end
        end
    end)
    paintBackground(f)
    setTitle(f, TITLE)
    return f
end

local function createFrame()
    frame = makeWindow()
    frame:SetSize(W, H)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if not (InCombatLockdown and InCombatLockdown()) then
            for _, o in ipairs(overlays) do pcall(o.Hide, o) end
        end
        self:StartMoving()
    end)
    -- remembers where the player left the window (saved with the rest of the data)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        syncOverlays()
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
        frame:HookScript("OnShow", function()
            syncOverlays()
            -- the first time the buttons have no screen position until the next frame
            if C_Timer and C_Timer.After then C_Timer.After(0, syncOverlays) end
        end)
    end)

    -- everything of the recipe view lives in "content", hidden while the crafter search is shown
    local content = CreateFrame("Frame", nil, frame)
    content:SetAllPoints()
    content:Show()
    frame.content = content

    ---------------- side bar: player, professions, actions and skill ----------------
    local side = panel(content)
    side:SetPoint("TOPLEFT", frame, "TOPLEFT", PADL, -TOP)
    side:SetSize(SIDE_W, H - TOP - BOT)
    frame.side = side
    frame.player = fs(side, 15, TEXT)
    frame.player:SetPoint("TOPLEFT", 10, -10)
    frame.player:SetWidth(SIDE_W - 20)
    frame.player:SetWordWrap(false)
    frame.meta = fs(side, 11, MUTED)
    frame.meta:SetPoint("TOPLEFT", frame.player, "BOTTOMLEFT", 0, -3)
    frame.meta:SetWidth(SIDE_W - 20)
    frame.meta:SetWordWrap(false)
    local lbl = fs(side, 12, GOLD)
    lbl:SetPoint("TOPLEFT", 10, -54)
    lbl:SetText(T.PROFS)
    local lblLine = rect(side, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.12)
    lblLine:SetPoint("TOPLEFT", 10, -72); lblLine:SetPoint("TOPRIGHT", -10, -72); lblLine:SetHeight(1)

    frame.tabs = {}
    for i = 1, MAX_TABS do
        local tb = makeEntry("Button", side, 36, true)
        tb:SetPoint("TOPLEFT", side, "TOPLEFT", 6, -(80 + (i - 1) * 40))
        -- the visible entry always selects the profession (also in combat, when the overlay does not exist or is hidden)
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
    -- someone else's profession: a single, always selected entry in the place of the first one
    frame.single = makeEntry("Frame", side, 36, true)
    frame.single:SetPoint("TOPLEFT", side, "TOPLEFT", 6, -80)
    frame.single:Hide()

    -- summary of the shown profession: recipes per difficulty (click = filter), placed under the last entry
    local sum = CreateFrame("Frame", nil, side)
    sum:SetSize(SIDE_W - 20, 22 + 22 + 4 * 20)
    sum.label = fs(sum, 12, GOLD)
    sum.label:SetPoint("TOPLEFT", 0, 0)
    sum.label:SetText(T.SUMMARY)
    sum.total = fs(sum, 11, MUTED, "RIGHT")
    sum.total:SetPoint("TOPRIGHT", 0, 0)
    local sumLine = rect(sum, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.12)
    sumLine:SetPoint("TOPLEFT", 0, -18); sumLine:SetPoint("TOPRIGHT", 0, -18); sumLine:SetHeight(1)
    sum.rows = {}
    for i = 0, 3 do
        local b = CreateFrame("Button", nil, sum)
        b:SetSize(SIDE_W - 20, 20)
        b:SetPoint("TOPLEFT", 0, -(24 + i * 20))
        b.value = i
        b.sel = tex(b, "BACKGROUND", HL_SEL, "ADD", DIFF[i][1], DIFF[i][2], DIFF[i][3], 0.3); b.sel:SetAllPoints(); b.sel:Hide()
        b.hl = tex(b, "HIGHLIGHT", HL_ROW, "ADD", 1, 1, 1, 0.2); b.hl:SetAllPoints()
        b.label = fs(b, 11, DIFF[i])
        b.label:SetPoint("LEFT", 6, 0)
        b.label:SetText(T.DIFF[i])
        b.n = fs(b, 11, TEXT, "RIGHT")
        b.n:SetPoint("RIGHT", -6, 0)
        b:SetScript("OnClick", function(self)
            if state.diff == self.value then state.diff = nil else state.diff = self.value end
            if frame.updateChips then frame.updateChips() end
            rebuildList()
        end)
        sum.rows[i] = b
    end
    sum:Hide()
    frame.summary = sum

    local findBtn = makeButton(side, SIDE_W - 20, 22, T.FIND)
    findBtn:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 10, 10)
    findBtn:SetScript("OnClick", function() ns.OpenFinder("") end)
    frame.findBtn = findBtn
    local whisper = makeButton(side, SIDE_W - 20, 22, T.WHISPER)
    whisper:SetPoint("BOTTOMLEFT", findBtn, "TOPLEFT", 0, 4)
    whisper:SetScript("OnClick", function()
        -- only a player name (no spaces, slashes or codes): a command is never built from foreign text
        local who = state.owner and tostring(state.owner):gsub("[%c%s|/]", "")
        if who and who ~= "" then ChatFrame_OpenChat("/w " .. who .. " ") end
    end)
    whisper:Hide()
    frame.whisper = whisper
    -- notice for cached / old data (orange, above the buttons)
    frame.notice = fs(side, 11, { 1, 0.5, 0.25 })
    frame.notice:SetWidth(SIDE_W - 20)
    frame.notice:SetWordWrap(true)
    frame.notice:SetPoint("BOTTOMLEFT", findBtn, "TOPLEFT", 0, 6)

    ---------------- search box (to the right of the portrait) ----------------
    local search = makeSearch("CrossRealmCraftersSearchBox", content, LIST_W - 8, T.SEARCH)
    search:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X + 8, -SEARCH_Y)
    search:SetMaxLetters(60)
    wireSearch(search, function(self)
        local text = self:GetText() or ""
        if text ~= state.query then
            state.query = text
            rebuildList()
        end
    end, function(self) self:ClearFocus() end, function(self)
        if (self:GetText() or "") ~= "" then self:SetText("") end
        self:ClearFocus()
    end)
    frame.search = search

    ---------------- difficulty filters: text in the difficulty color, quest-log highlight when chosen ----------------
    frame.chips = {}
    local function updateChips()
        for _, ch in ipairs(frame.chips) do
            ch.sel:SetShown(state.diff == ch.value)
        end
        if frame.summary then
            for i = 0, 3 do frame.summary.rows[i].sel:SetShown(state.diff == i) end
        end
    end
    frame.updateChips = updateChips
    local defs = { { nil, T.ALL, TEXT } }
    for i = 0, 3 do defs[#defs + 1] = { i, T.DIFF[i], DIFF[i] } end
    local prev
    for _, df in ipairs(defs) do
        local ch = CreateFrame("Button", nil, content)
        ch.value = df[1]
        ch.sel = tex(ch, "BACKGROUND", HL_SEL, "ADD", df[3][1], df[3][2], df[3][3], 0.3)
        ch.sel:SetAllPoints()
        ch.hl = tex(ch, "HIGHLIGHT", HL_ROW, "ADD", 1, 1, 1, 0.2)
        ch.hl:SetAllPoints()
        ch.label = fs(ch, 11, df[3], "CENTER")
        ch.label:SetPoint("CENTER")
        ch.label:SetText(df[2])
        ch:SetSize(math.max(textW(ch.label, df[2]), #df[2] * 7) + 22, CHIP_H)
        if prev then ch:SetPoint("LEFT", prev, "RIGHT", 4, 0) else ch:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X + 4, -TOP) end
        ch:SetScript("OnClick", function(self)
            if state.diff == self.value then state.diff = nil else state.diff = self.value end
            updateChips()
            rebuildList()
        end)
        frame.chips[#frame.chips + 1] = ch
        prev = ch
    end
    updateChips()
    -- "12 of 41 recipes" at the right end of the list's filter row
    frame.count = fs(content, 11, MUTED, "RIGHT")
    frame.count:SetPoint("RIGHT", frame, "TOPLEFT", MAIN_X + MAIN_W - 4, -(TOP + CHIP_H / 2))

    ---------------- list (inset panel) ----------------
    local listPanel = panel(content)
    listPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X, -LIST_TOP)
    listPanel:SetSize(LIST_W, DET_H)
    local scrollBox = CreateFrame("Frame", nil, listPanel, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", listPanel, "TOPLEFT", 4, -4)
    scrollBox:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMLEFT", 4 + ROW_W, 4)
    local scrollBar = CreateFrame("EventFrame", nil, listPanel, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, -2)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 2)
    local lv = CreateScrollBoxListLinearView()
    lv:SetElementExtentCalculator(function(_, d) return d.header and HDR_H or ROW_H end)
    local nativeCat = categoryTemplate()
    lv:SetElementFactory(function(factory, d)
        if nativeCat and d and d.header then factory(nativeCat, initNativeHeader) else factory("Button", initItem) end
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, lv)
    pcall(function() scrollBox:SetPanExtent(ROW_H * 2) end)
    view = { scrollBox = scrollBox }
    view.empty = fs(listPanel, 12, MUTED, "CENTER")
    view.empty:SetPoint("CENTER", scrollBox)
    view.empty:SetWidth(ROW_W - 24)
    view.empty:SetWordWrap(true)
    view.empty:SetText(T.EMPTY)
    view.empty:Hide()

    ---------------- detail panel (right of the list): item, "Link in chat" and the reagents ----------------
    local d = panel(content)
    d:SetPoint("TOPLEFT", frame, "TOPLEFT", DET_X, -LIST_TOP)
    d:SetSize(DET_W, DET_H)
    d.body = CreateFrame("Frame", nil, d)
    d.body:SetAllPoints()
    local body = d.body
    d.icon = makeIcon(body, 40)
    d.icon:SetPoint("TOPLEFT", 12, -12)
    -- result icon: the addon's own item tooltip
    d.icon:EnableMouse(true)
    d.icon:SetScript("OnEnter", function(self) showRecipeTooltip(self, state.selected) end)
    d.icon:SetScript("OnLeave", function() hideTip() end)
    d.name = fs(body, 13, TEXT)
    d.name:SetPoint("TOPLEFT", body, "TOPLEFT", 60, -13)
    d.name:SetWidth(DET_W - 60 - 12)
    d.name:SetWordWrap(true)
    pcall(function() d.name:SetMaxLines(2) end)
    d.sub = fs(body, 11, MUTED)
    d.sub:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -3)
    d.sub:SetWidth(DET_W - 60 - 12)
    d.sub:SetWordWrap(false)
    d.icon:SetScript("OnMouseUp", function() if isLinkClick() then linkInChat(state.selected) end end)
    d.hint = fs(body, 10, MUTED)
    d.hint:SetPoint("TOPLEFT", 12, -62)
    d.hint:SetText(T.SHIFTLINK)
    local sep = rect(body, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.12)
    sep:SetPoint("TOPLEFT", 12, -80); sep:SetPoint("TOPRIGHT", -12, -80); sep:SetHeight(1)
    d.reagLabel = fs(body, 12, GOLD)
    d.reagLabel:SetPoint("TOPLEFT", 12, -90)
    -- reagents: icon with the quantity in its lower right corner (as in the game) and the name beside it
    d.reagents = {}
    for i = 1, MAX_REAG do
        local rg = CreateFrame("Frame", nil, body)
        rg:SetSize(DET_W - 20, REAG_STEP - 4)
        rg:SetPoint("TOPLEFT", body, "TOPLEFT", 10, -(REAG_TOP + (i - 1) * REAG_STEP))
        rg.hl = tex(rg, "HIGHLIGHT", HL_ROW, "ADD", 1, 1, 1, 0.18); rg.hl:SetAllPoints()
        rg.icon = makeIcon(rg, 32)
        rg.icon:SetPoint("LEFT", 2, 0)
        rg.count = fs(rg.icon, 12, TEXT, "RIGHT")
        rg.count:SetFont(FONT, 12 * FONT_SCALE, "OUTLINE")
        rg.count:SetPoint("BOTTOMRIGHT", rg.icon, "BOTTOMRIGHT", -2, 2)
        rg.text = fs(rg, 12, TEXT)
        rg.text:SetPoint("LEFT", rg.icon, "RIGHT", 8, 0)
        rg.text:SetPoint("RIGHT", rg, "RIGHT", -4, 0)
        rg.text:SetWordWrap(false)
        rg:EnableMouse(true)
        rg:SetScript("OnEnter", function(self) showReagentTooltip(self, self.itemID) end)
        rg:SetScript("OnMouseUp", function(self) if isLinkClick() then itemLinkInChat(self.itemID) end end)
        rg:SetScript("OnLeave", function() hideTip() end)
        rg:Hide()
        d.reagents[i] = rg
    end
    d.more = fs(body, 11, MUTED)
    d.more:SetPoint("TOPLEFT", body, "TOPLEFT", 14, -(REAG_TOP + MAX_REAG * REAG_STEP + 2))
    d.more:Hide()
    -- what the recipe makes: the item's tooltip lines (or the spell description), below the reagents
    d.infoSep = rect(body, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.12)
    d.infoSep:SetHeight(1)
    d.infoLabel = fs(body, 12, GOLD)
    d.info = fs(body, 11, TEXT)
    d.info:SetWidth(DET_W - 26)
    d.info:SetWordWrap(true)
    pcall(function() d.info:SetJustifyV("TOP") end)
    frame.detail = d

    ---------------- notice of an unloaded profession (covers the main column) ----------------
    local u = panel(content, true)
    u:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X, -(SEARCH_Y - 4))
    u:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADR, BOT)
    u:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
    u:Hide()
    -- a failure while building this notice must never keep the window from opening: the notice is simply left out
    local okU, errU = pcall(function()
        u:EnableMouse(true)
        u.icon = makeIcon(u, 48)
        u.icon:SetPoint("CENTER", u, "CENTER", 0, 70)
        u.title = fs(u, 16, GOLD, "CENTER")
        u.title:SetPoint("TOP", u.icon, "BOTTOM", 0, -14)
        u.sub = fs(u, 12, TEXT, "CENTER")
        u.sub:SetPoint("TOP", u.title, "BOTTOM", 0, -8)
        u.sub:SetWidth(380)
        u.sub:SetWordWrap(true)
        u.btn = makeButton(u, 220, 26, "")
        u.btn:SetPoint("TOP", u.sub, "BOTTOM", 0, -20)
        u.btn.tabPre = function(_, sec)
            local dd = state.data
            if dd and dd.unscanned and sec:GetAttribute("type") == "spell" and ns.ClickLoadBegin then ns.ClickLoadBegin(dd.id, dd.name) end
        end
        u.btn.tabPost = function()
            local dd = state.data
            if dd and dd.unscanned and ns.ShowOwn then ns.ShowOwn(dd.name, dd.id) end
        end
        u.btn:SetScript("OnClick", u.btn.tabPost)
    end)
    if okU then
        frame.unl = u
    else
        u:Hide(); u:EnableMouse(false)
        if ns.dlog then ns.dlog("UI the notice of an unloaded profession could not be built: " .. tostring(errU), true) end
    end
end

--------------------------------------------------------------------------
-- Crafter search: shown in the same window instead of the recipe view (same side bar + main column layout). Core.lua does the live
-- search (ns.Search / ns.SearchState / ns.OpenCrafter) and calls ns.FinderUpdate every time something changes.
-- Results are grouped by recipe: a gold heading (recipe, profession · crafters) and one line per crafter.
--------------------------------------------------------------------------
local finder
local FROWS = 8                       -- items that fit for sure (scroll step and scroll bar)
local FAREA_H = H - BOT - LIST_TOP - 12   -- height of the results area (inside the inset panel)
local FHDR_H, FROW_ITEM_H, FCARD_PAD, FCARD_GAP = 28, 28, 0, 8
local FMAXROWS = 16                   -- row frames reused for the visible items
local FROW_W = MAIN_W - 12 - 12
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
    local function add(key, label, r, byProf)
        local g = groups[key]
        if not g then g = { label = label, prof = not byProf and r.prof or nil, list = {} }; groups[key] = g; order[#order + 1] = g end
        g.list[#g.list + 1] = r
    end
    for _, r in ipairs(list) do
        if #r.ex > 0 then
            for _, e in ipairs(r.ex) do add("r:" .. tostring(e):lower(), tostring(e), r) end
        else
            add("p:" .. tostring(r.prof):lower(), tostring(r.prof), r, true)
        end
    end
    local items = {}
    for _, g in ipairs(order) do
        items[#items + 1] = { header = true, label = g.label, prof = g.prof, n = #g.list }
        for k, r in ipairs(g.list) do items[#items + 1] = { res = r, last = (k == #g.list) } end
    end
    return items, #order
end

local function whisperName(name)
    -- only a player name (no spaces, slashes or codes): a command is never built from foreign text
    local who = tostring(name or ""):gsub("[%c%s|/]", "")
    if who ~= "" then ChatFrame_OpenChat("/w " .. who .. " ") end
end

-- profession filter of the side bar: "All" + the professions that appeared in the results, with counters
local function updateProfChips(st)
    local seen, list = {}, {}
    for _, r in ipairs(st.results) do
        local k = tostring(r.prof):lower()
        if not seen[k] then seen[k] = { key = k, name = r.prof, n = 0 }; list[#list + 1] = seen[k] end
        seen[k].n = seen[k].n + 1
    end
    if fProf and not seen[fProf] then fProf = nil end   -- the filtered profession no longer exists (new search)
    table.sort(list, function(a, b) return a.key < b.key end)
    local icons = professionIcons()
    for i = 1, FCHIPS do
        local ch = finder.chips[i]
        local d = (i == 1) and { key = nil, name = T.ALL, n = #st.results } or list[i - 1]
        ch.def = d
        ch:SetShown(d ~= nil and (i == 1 or #list > 0))
        if d then
            ch.label:SetText(d.name)
            ch.n:SetText(tostring(d.n or 0))
            if ch.icon then
                ch.icon:SetTexture(i == 1 and ADDON_ICON or (icons[tostring(d.name):lower()] or ADDON_ICON))
            end
            ch:SetActive(fProf == d.key)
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
    if st.status == "searching" then finder.status:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    else finder.status:SetTextColor(MUTED[1], MUTED[2], MUTED[3]) end
    local items, ngroups = buildItems(list)
    finder.summary:SetText(n > 0 and T.FSUMMARY:format(ngroups, n) or "")
    local ni = #items
    local maxOff = math.max(0, ni - FROWS)
    fOffset = math.max(0, math.min(maxOff, fOffset))
    -- scroll bar (only if there are more items than the ones that surely fit)
    finder.track:SetShown(ni > FROWS)
    if ni > FROWS then
        local th = FAREA_H
        local h = math.max(24, math.floor(th * FROWS / ni))
        finder.thumb:SetHeight(h)
        finder.thumb:ClearAllPoints()
        finder.thumb:SetPoint("TOP", finder.track, "TOP", 0, -math.floor((th - h) * fOffset / maxOff))
    end
    -- items are laid out one after another as cards: heading + crafter lines, a gap after the last one
    local y, full = 0, false
    for i = 1, FMAXROWS do
        local row, it = finder.rows[i], items[fOffset + i]
        local h = it and (it.header and FHDR_H or (FROW_ITEM_H + (it.last and FCARD_PAD or 0)))
        if it and not full and y + h > FAREA_H + 2 then full = true end
        if not it or full then
            row.res = false
            row:SetShown(false)
        else
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X + 6, -(LIST_TOP + 6 + y))
            row:SetHeight(h)
            row:SetShown(true)
            y = y + h + ((it.last) and FCARD_GAP or 0)
            local head = it.header and true or false
            row.hname:SetShown(head); row.hn:SetShown(head); row.hsep:SetShown(head)
            row.hl:SetShown(not head); row.dot:SetShown(not head)
            row.name:SetShown(not head); row.info:SetShown(not head)
            row.whisper:SetShown(not head); row.view:SetShown(not head)
            if head then
                row.res = false
                row.hname:SetText(it.label)
                local cnt = it.n == 1 and T.FNCRAFT1 or T.FNCRAFT:format(it.n)
                row.hn:SetText(it.prof and (tostring(it.prof) .. "  ·  " .. cnt) or cnt)
            else
                local r = it.res
                row.res = r
                row.name:SetText(r.who)
                -- everyone who answers is online right now; level, recipes and home realm of the crafter
                local parts = { T.FONLINE }
                if r.cur and r.max then parts[#parts + 1] = r.cur .. "/" .. r.max end
                parts[#parts + 1] = T.FRECIPES:format(r.count)
                local okr, realm = pcall(function() return ns.HomeRealmShort and r.guid and ns.HomeRealmShort(r.guid, true) end)
                if okr and realm then parts[#parts + 1] = realm end
                row.info:SetText(table.concat(parts, " · "))
            end
        end
    end
    -- friendly states with nothing to list: idle, searching, nobody answered, nowhere to ask, filter without crafters
    local empty = ""
    if total == 0 then
        if st.status == "done" then empty = T.FNOBODY
        elseif st.status == "noroute" then empty = T.FNOROUTE
        elseif st.status == "searching" then empty = T.FWAIT
        else empty = T.FSUB .. "\n\n" .. T.FIDLE end
    end
    if total > 0 and n == 0 then empty = T.FNOFILTER end
    finder.empty:SetText(empty or "")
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
    -- the search lives in the same window: while it is shown the recipe view is hidden and the title changes
    finder = CreateFrame("Frame", "CrossRealmCraftersFinder", frame)
    finder:SetAllPoints()
    finder:SetFrameLevel(frame:GetFrameLevel() + 50)
    finder:EnableMouseWheel(true)
    finder:SetScript("OnShow", function()
        if frame.content then frame.content:Hide() end
        setTitle(frame, TITLE .. " - " .. T.FTITLE)
        syncOverlays()
    end)
    finder:SetScript("OnHide", function()
        if frame.content then frame.content:Show() end
        setTitle(frame, TITLE)
        syncOverlays()
    end)

    ---------------- side bar: title, profession filter, back ----------------
    local side = panel(finder)
    side:SetPoint("TOPLEFT", frame, "TOPLEFT", PADL, -TOP)
    side:SetSize(SIDE_W, H - TOP - BOT)
    finder.title = fs(side, 15, TEXT)
    finder.title:SetPoint("TOPLEFT", 10, -10)
    finder.title:SetWidth(SIDE_W - 20)
    finder.title:SetWordWrap(false)
    finder.title:SetText(T.FTITLE)
    finder.sub = fs(side, 11, MUTED)
    finder.sub:SetPoint("TOPLEFT", finder.title, "BOTTOMLEFT", 0, -3)
    finder.sub:SetWidth(SIDE_W - 20)
    finder.sub:SetWordWrap(true)
    finder.sub:SetText(T.FSIDE)
    local lbl = fs(side, 12, GOLD)
    lbl:SetPoint("TOPLEFT", 10, -78)
    lbl:SetText(T.PROFS)
    local lblLine = rect(side, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.12)
    lblLine:SetPoint("TOPLEFT", 10, -96); lblLine:SetPoint("TOPRIGHT", -10, -96); lblLine:SetHeight(1)
    finder.chips = {}
    for i = 1, FCHIPS do
        local ch = makeEntry("Button", side, 32, true)
        ch:SetPoint("TOPLEFT", side, "TOPLEFT", 6, -(104 + (i - 1) * 36))
        ch:SetScript("OnClick", function(self)
            fProf = self.def and self.def.key or nil
            fOffset = 0
            renderFinder()
        end)
        ch:Hide()
        finder.chips[i] = ch
    end
    finder.back = makeButton(side, SIDE_W - 20, 22, T.FBACK)
    finder.back:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 10, 10)
    finder.back:SetScript("OnClick", function() finder:Hide() end)

    ---------------- main column: search field, Search and Clear, status, results ----------------
    local edit = makeSearch("CrossRealmCraftersFinderBox", finder, MAIN_W - 8 - 100 - 6 - 90 - 6, T.FPLACE)
    edit:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X + 8, -SEARCH_Y)
    edit:SetMaxLetters(30)
    wireSearch(edit, function(self, userInput)
        if finder and finder.clear and finder.rows then renderFinder() end
        if userInput then scheduleLive() end   -- only what the player types, never a programmatic SetText
    end, function(self) self:ClearFocus(); runSearch() end, function(self) self:ClearFocus() end)
    finder.edit = edit
    finder.go = makeButton(finder, 100, SEARCH_H, T.FGO)
    finder.go:SetPoint("LEFT", edit, "RIGHT", 6, 0)
    finder.go:SetScript("OnClick", runSearch)
    finder.clear = makeButton(finder, 90, SEARCH_H, T.FCLEAR)
    finder.clear:SetPoint("LEFT", finder.go, "RIGHT", 6, 0)
    finder.clear:SetScript("OnClick", clearSearch)

    local rowY = -(TOP + CHIP_H / 2)
    finder.status = fs(finder, 11, MUTED)
    finder.status:SetPoint("LEFT", frame, "TOPLEFT", MAIN_X + 4, rowY)
    finder.summary = fs(finder, 11, MUTED, "RIGHT")
    finder.summary:SetPoint("RIGHT", frame, "TOPLEFT", MAIN_X + MAIN_W - 4, rowY)

    -- results (inset panel), filled as they arrive; mouse wheel or bar to see more
    local area = panel(finder)
    area:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X, -LIST_TOP)
    area:SetSize(MAIN_W, H - BOT - LIST_TOP)
    finder.area = area
    finder.rows = {}
    finder.track = CreateFrame("Button", nil, finder)
    finder.track:SetSize(10, FAREA_H)
    finder.track:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X + 6 + FROW_W + 2, -(LIST_TOP + 6))
    local trackBg = rect(finder.track, "BACKGROUND", 0, 0, 0, 0.5)
    trackBg:SetPoint("TOP"); trackBg:SetPoint("BOTTOM"); trackBg:SetWidth(6)
    finder.thumb = CreateFrame("Frame", nil, finder.track)
    finder.thumb:SetSize(10, 40)
    finder.thumb:SetPoint("TOP")
    local thumbBg = tex(finder.thumb, "ARTWORK", STATUSBAR, nil, 0.6, 0.6, 0.6, 1)
    thumbBg:SetPoint("TOP"); thumbBg:SetPoint("BOTTOM"); thumbBg:SetWidth(6)
    -- click on the bar: jumps to that position (if the client gives the cursor); down otherwise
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
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X + 6, -(LIST_TOP + 6 + (i - 1) * FROW_ITEM_H))
        -- recipe heading, as in the game: gold name, "profession · N crafters" and a faint gold rule under it
        row.hname = fs(row, 13, GOLD)
        row.hname:SetPoint("LEFT", 6, 1)
        row.hn = fs(row, 11, MUTED, "RIGHT")
        row.hn:SetPoint("RIGHT", -6, 1)
        row.hsep = rect(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.12)
        row.hsep:SetPoint("BOTTOMLEFT", 4, 1); row.hsep:SetPoint("BOTTOMRIGHT", -4, 1); row.hsep:SetHeight(1)
        -- crafter line: online icon, name, details, Whisper and View recipes; quest-log highlight on hover
        row.hl = tex(row, "HIGHLIGHT", HL_ROW, "ADD", 1, 1, 1, 0.18)
        row.hl:SetAllPoints()
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetTexture(ONLINE)
        row.dot:SetSize(14, 14); row.dot:SetPoint("LEFT", 14, 0)
        row.name = fs(row, 12, TEXT)
        row.name:SetPoint("LEFT", 32, 0)
        row.name:SetWidth(130)
        row.name:SetWordWrap(false)
        row.info = fs(row, 11, MUTED)
        row.info:SetPoint("LEFT", 168, 0)
        row.info:SetWidth(FROW_W - 168 - 8 - 110 - 4 - 90 - 8)
        row.info:SetWordWrap(false)
        row.view = makeLink(row, T.FVIEW)
        row.view:SetPoint("RIGHT", -8, 0)
        row.whisper = makeLink(row, T.WHISPER)
        row.whisper:SetPoint("RIGHT", row.view, "LEFT", -14, 0)
        row.whisper:SetScript("OnClick", function() if row.res then whisperName(row.res.who) end end)
        -- opens their profession window (full recipe list)
        row.view:SetScript("OnClick", function() if row.res then ns.OpenCrafter(row.res) end end)
        -- click on the line: full list with the usual request (opens the normal recipe window)
        row:SetScript("OnClick", function() if row.res then ns.OpenCrafter(row.res) end end)
        row:Hide()
        finder.rows[i] = row
    end
    finder.empty = fs(finder, 12, MUTED, "CENTER")
    finder.empty:SetPoint("TOP", frame, "TOPLEFT", MAIN_X + MAIN_W / 2, -(LIST_TOP + 90))
    finder.empty:SetWidth(420)
    finder.empty:SetWordWrap(true)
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
    -- SetScript drops the hooks added with HookScript, so the click areas are taken away here as well: if they
    -- stayed on the screen, a click where a profession was would load it and open the window again
    frame:SetScript("OnHide", function()
        openUntil = 0
        hideTip()
        syncOverlays()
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
    -- an opaque panel over the main column (the side bar keeps showing who and what is being loaded)
    loader = CreateFrame("Frame", "CrossRealmCraftersLoader", frame.content or frame)
    loader:SetPoint("TOPLEFT", frame, "TOPLEFT", MAIN_X, -(SEARCH_Y - 4))
    loader:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADR, BOT)
    loader:SetFrameLevel(frame:GetFrameLevel() + 40)
    loader:EnableMouse(true)
    local bg = loader:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetColorTexture(0.05, 0.05, 0.06, 1)
    bg:SetAllPoints()
    loader.title = fs(loader, 16, GOLD, "CENTER")
    loader.title:SetPoint("CENTER", 0, 80)
    loader.step = fs(loader, 12, TEXT, "CENTER")
    loader.step:SetPoint("TOP", loader.title, "BOTTOM", 0, -10)
    loader.step:SetWidth(460)
    loader.step:SetWordWrap(true)
    -- bar (300 x 14, the game's status-bar texture): moving segment or real progress fill
    loader.track = CreateFrame("Frame", nil, loader)
    loader.track:SetSize(300, 14)
    loader.track:SetPoint("CENTER", 0, -10)
    local tbg = rect(loader.track, "BACKGROUND", 0, 0, 0, 0.6)
    tbg:SetAllPoints()
    local tedge = backdropFrame("Frame", nil, loader.track, BACKDROP_TIP, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75, 1 })
    tedge:SetPoint("TOPLEFT", -4, 4); tedge:SetPoint("BOTTOMRIGHT", 4, -4)
    loader.fill = tex(loader.track, "ARTWORK", STATUSBAR, nil, BAR[1], BAR[2], BAR[3], 1)
    loader.fill:SetHeight(12)
    loader.fill:SetWidth(90)
    loader.fill:SetPoint("LEFT", loader.track, "LEFT", 1, 0)
    loader.sub = fs(loader, 11, MUTED, "CENTER")
    loader.sub:SetPoint("TOP", loader.track, "BOTTOM", 0, -12)
    loader.cancel = makeButton(loader, 112, 22, T.CANCEL)
    loader.cancel:SetPoint("CENTER", 0, -80)
    loader.cancel:SetScript("OnClick", function() ns.LoadCancel(); frame:Hide() end)
    loader.retry = makeButton(loader, 112, 22, T.RETRY)
    loader.retry:SetPoint("CENTER", -60, -60)
    loader.retry:SetScript("OnClick", function()
        local again = ld.onRetry
        if again then pcall(again) end
    end)
    loader.close = makeButton(loader, 112, 22, T.CLOSE)
    loader.close:SetPoint("CENTER", 60, -60)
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
    showSingle(ld.prof)
    if finder then finder:Hide() end
    local class
    if info.guid and GetPlayerInfoByGUID then
        local okc, _, _, eng = pcall(GetPlayerInfoByGUID, info.guid)
        if okc and type(eng) == "string" then class = eng end
    end
    local color = class and C_ClassColor and C_ClassColor.GetClassColor(class)
    frame.player:SetText(color and color:WrapTextInColorCode(ld.target) or ld.target)
    frame.meta:SetText("")
    frame.notice:SetText("")
    frame.count:SetText("")
    if frame.summary then frame.summary:Hide() end
    frame.whisper:Hide()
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
        u.title:SetText(T.UWAIT:format(name)); u.sub:SetText(T.UWAITSUB); u.btn:SetLabel(T.UWAIT:format(name))
        u.btn:SetAlpha(0.5)
    elseif data.loadFail then
        u.title:SetText(T.UFAIL:format(name)); u.sub:SetText(T.UFAILSUB); u.btn:SetLabel(T.URETRY)
        u.btn:SetAlpha(canLoad and 1 or 0)
    else
        u.title:SetText(T.UTITLE:format(name)); u.sub:SetText(T.USUB); u.btn:SetLabel(T.UBTN:format(name))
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
    state.searchCollapsed, state.searchKey = nil, nil
    state.diff = nil
    if frame.updateChips then frame.updateChips() end
    CrossRealmCraftersSearchBox:SetText("")
    state.query = ""
    state.selected = data.recipes[1]
    local color = data.class and C_ClassColor and C_ClassColor.GetClassColor(data.class)
    frame.player:SetText(color and color:WrapTextInColorCode(owner) or owner)
    local meta = (data.level and data.level > 0) and T.LEVEL:format(data.level) or ""
    if data.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[data.class] then
        meta = meta .. (meta ~= "" and " · " or "") .. LOCALIZED_CLASS_NAMES_MALE[data.class]
    end
    frame.meta:SetText(meta)
    -- Whisper only for someone else's recipes; the cached-data notice sits above the buttons
    local other = sender ~= UnitName("player")
    frame.whisper:SetShown(other)
    frame.notice:ClearAllPoints()
    frame.notice:SetPoint("BOTTOMLEFT", other and frame.whisper or frame.findBtn, "TOPLEFT", 0, 6)
    frame.notice:SetText(data.notice or "")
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
