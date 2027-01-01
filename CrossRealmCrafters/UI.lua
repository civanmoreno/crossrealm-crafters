-- CrossRealm Crafters: the window for recipes of players from OTHER realms, and the crafter search.
-- It is a copy of the game's own profession window (same size, positions, templates and art of Blizzard_Professions in
-- WoW Forever), filled with the data the other player's addon sends. The real window cannot be used: the game only
-- fills it with its own data, and it has none for other realms. Nothing of Blizzard's window is changed or replaced.
-- Every template is created with a protected call: if the client lacks one, a simple look-alike is used.
local ADDON, ns = ...
local es = (GetLocale() or ""):sub(1, 2) == "es"
local T = es and {
    SEARCH = "Buscar", ALL = "Todas", REAGENTS = "Reactivos:", WHISPER = "Susurrar",
    EMPTY = "Ninguna receta coincide.", DIFFICULTY = "Dificultad",
    DIFF = { [0] = "Óptima", "Media", "Fácil", "Trivial" },
    LOADING = "Cargando recetas", WAITING = "Esperando respuesta… %d s", CHUNKS = "Trozos recibidos: %d de %d",
    CANCEL = "Cancelar", RETRY = "Reintentar", CLOSE = "Cerrar", BACK = "Volver a la búsqueda",
    FTITLE = "Buscar artesanos", PROFS = "Profesiones",
    FLOOK = "Buscando artesanos…\nSuelen aparecer en unos segundos.",
    FSUB = "Ahora mismo no hay artesanos en la lista.\n\nSi tienes profesiones, márcalas abajo a la izquierda y pulsa «Listarme»: los demás te verán aquí.",
    FPLACE = "Profesión, objeto o receta", FGO = "Buscar",
    FSEARCHING = "Buscando… %d respuestas", FSEARCHING1 = "Buscando… 1 respuesta", FFOUND = "%d artesanos encontrados",
    FFOUND1 = "1 artesano encontrado", FIDLE = "También puedes escribir una profesión o un objeto («encantamiento», «capa») para preguntar a todos los conectados con el addon.",
    FSHORT = "Escribe al menos 2 letras.", FCOOL = "Espera unos segundos entre búsquedas.",
    FNOBODY = "Nadie ha respondido todavía.\nSolo responden jugadores conectados con CrossRealm Crafters. Prueba con otra palabra.",
    FWAIT = "Buscando artesanos…\nSuele tardar unos segundos.", FONLINE = "En línea", FNCRAFT = "%d artesanos", FNCRAFT1 = "1 artesano",
    FNOROUTE = "No hay por dónde preguntar.\n\nLa búsqueda usa el canal oculto de CrossRealm Crafters, la hermandad y el grupo, y ahora no hay ninguno disponible. Prueba de nuevo en unos segundos.",
    FRECIPES = "%d recetas", FSUMMARY = "%d recetas · %d artesanos",
    FBOARD = "Artesanos disponibles", FAVAIL = "Disponible", FOFFER = "Mis servicios", FPICK = "Pulsa una profesión para ver sus recetas", FOTHER = "Otro reino", CHATS = "Conversaciones", CHATSN = "Mensajes (%d)", CHATSB = "Mensajes", CHATSEND = "Enviar",
    CHATSTART = "Conversación con %s. Lo que escribas aquí se queda en esta ventana; los susurros normales siguen en tu chat.", CHATPLACE = "Escribe un mensaje…", CHATTODAY = "Nueva conversación", TOAST = "Mensaje de %s", TOASTSUB = "Clic para responder · clic derecho: cerrar", FSEEN = "Visto hace poco", TOASTBACK = "%s ha vuelto", CHATAWAY = "No está conectado", CHATSENDING = "Enviando…", CHATRETRY = "%s · Reintentar", FLEVEL = "Nivel %d/%d", FCLICK = "Clic para ver las recetas", FJOIN = "Listarme", FLEAVE = "Salir de la lista", FIN = "En la lista", FOUT = "Sin listar", FTAB = "Artesanos", FRECS = "Recetas", FFOOT = "La lista se actualiza sola.", CHATNONE = "Todavía no tienes conversaciones.\n\nPulsa Susurrar en un artesano para hablar con él desde aquí. Si alguien te escribe, aparecerá en esta pestaña.", FOPENK = "Para ofrecer tus profesiones, ábrelas antes una vez (tecla K).",
    FCLEAR = "Limpiar", FVIEW = "Recetas", FFOUNDF = "%d de %d artesanos (filtrados por profesión)",
    FNOFILTER = "Ningún artesano de esa profesión.\n\nElige «Todas» para ver el resto de resultados.",
} or {
    SEARCH = "Search", ALL = "All", REAGENTS = "Reagents:", WHISPER = "Whisper",
    EMPTY = "No recipes match.", DIFFICULTY = "Difficulty",
    DIFF = { [0] = "Optimal", "Medium", "Easy", "Trivial" },
    LOADING = "Loading recipes", WAITING = "Waiting for a reply… %d s", CHUNKS = "Chunks received: %d of %d",
    CANCEL = "Cancel", RETRY = "Retry", CLOSE = "Close", BACK = "Back to search",
    FTITLE = "Find crafters", PROFS = "Professions",
    FLOOK = "Looking for crafters…\nThey usually appear in a few seconds.",
    FSUB = "There are no crafters in the list right now.\n\nIf you have professions, tick them at the bottom left and press \"List me\": others will see you here.",
    FPLACE = "Profession, item or recipe", FGO = "Search",
    FSEARCHING = "Searching… %d replies", FSEARCHING1 = "Searching… 1 reply", FFOUND = "%d crafters found",
    FFOUND1 = "1 crafter found", FIDLE = "You can also type a profession or an item (\"enchanting\", \"cloak\") to ask everyone online with the addon.",
    FSHORT = "Type at least 2 letters.", FCOOL = "Wait a few seconds between searches.",
    FNOBODY = "Nobody replied yet.\nOnly online players with CrossRealm Crafters answer. Try another word.",
    FWAIT = "Looking for crafters…\nThis usually takes a few seconds.", FONLINE = "Online", FNCRAFT = "%d crafters", FNCRAFT1 = "1 crafter",
    FNOROUTE = "Nowhere to ask.\n\nThe search uses CrossRealm Crafters's hidden channel, your guild and your group, and none is available right now. Try again in a few seconds.",
    FRECIPES = "%d recipes", FSUMMARY = "%d recipes · %d crafters",
    FBOARD = "Crafters available", FAVAIL = "Available", FOFFER = "My services", FPICK = "Click a profession to see its recipes", FOTHER = "Other realm", CHATS = "Conversations", CHATSN = "Messages (%d)", CHATSB = "Messages", CHATSEND = "Send",
    CHATSTART = "Conversation with %s. What you write here stays in this window; normal whispers are still in your chat.", CHATPLACE = "Write a message…", CHATTODAY = "New conversation", TOAST = "Message from %s", TOASTSUB = "Click to answer · right click: close", FSEEN = "Seen recently", TOASTBACK = "%s is back", CHATAWAY = "Not online", CHATSENDING = "Sending…", CHATRETRY = "%s · Retry", FLEVEL = "Level %d/%d", FCLICK = "Click to see the recipes", FJOIN = "List me", FLEAVE = "Unlist me", FIN = "Listed", FOUT = "Not listed", FTAB = "Crafters", FRECS = "Recipes", FFOOT = "The list updates by itself.", CHATNONE = "You have no conversations yet.\n\nPress Whisper on a crafter to talk to them from here. If somebody writes to you, it will appear in this tab.", FOPENK = "To offer your professions, first open each one once (K key).",
    FCLEAR = "Clear", FVIEW = "Recipes", FFOUNDF = "%d of %d crafters (filtered by profession)",
    FNOFILTER = "No crafters with that profession.\n\nPick \"All\" to see the other results.",
}
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
-- the addon's own icon: portrait of the crafter search, and of a profession whose icon the game does not give
local ADDON_ICON = "Interface\\AddOns\\CrossRealmCrafters\\Media\\icon.tga"
local STATUSBAR = "Interface\\TargetingFrame\\UI-StatusBar"
local HL_ROW = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
local PLUS, MINUS = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"
local ONLINE = "Interface\\FriendsFrame\\StatusIcon-Online"
local OFFLINE = "Interface\\FriendsFrame\\StatusIcon-Offline"
local GOLD, TEXT, MUTED, GREEN = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.62, 0.62, 0.62 }, { 0.4, 0.87, 0.53 }

-- measurements of the game's window (Blizzard_Professions, Camelot files)
local W, H = 673, 594                        -- ProfessionsFrame
local TOP, LEFT, BOT = 72, 5, 5              -- where the recipe list starts
local LIST_W = 304                           -- CraftingPage.RecipeList
local DET_X, DET_W, DET_H = LEFT + LIST_W + 2, 360, 484   -- CraftingPage.SchematicForm
local RANK_X, RANK_Y = 110, 40               -- CraftingPage.RankBar
local ROW_H, HDR_H = 20, 25                  -- recipe, category
local SLOT_W, SLOT_H, SLOT_COL = 160, 50, 4  -- reagent slots: two columns of four
local MAX_REAG = 8
local TITLE = "CrossRealm Crafters"

local frame, view
local state = { collapsed = {}, selected = nil, data = nil, owner = nil, query = "", diff = nil }

local function plain(s, max)
    if ns.Plain then return ns.Plain(s, max) end
    return (tostring(s or ""):gsub("|", ""))
end

--------------------------------------------------------------------------
-- Game data (each call is checked: older and newer clients differ)
--------------------------------------------------------------------------
local asked = {}     -- what was already requested from the server, so that an item without data is not requested forever
local function requestItem(id)
    if asked[id] then return end
    asked[id] = true
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end
local function itemName(id)
    local n
    if C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(id) end
    if type(n) ~= "string" and C_Item and C_Item.GetItemInfo then n = C_Item.GetItemInfo(id) end
    if type(n) ~= "string" and GetItemInfo then n = GetItemInfo(id) end
    if type(n) == "string" and n ~= "" then return n end
    requestItem(id)
    return nil
end
local function itemIcon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or nil
end
local function itemQuality(id)
    local q = id and C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
    if type(q) == "number" then return q end
    if id then requestItem(id) end
    return nil
end
-- item made by a recipe, or nil (enchantments)
local function outputItem(r)
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeOutputItemData then
        local ok, o = pcall(C_TradeSkillUI.GetRecipeOutputItemData, r.id)
        if ok and type(o) == "table" and type(o.itemID) == "number" then return o.itemID end
    end
end
-- text under the name, as in the game's window: the recipe's description
local function recipeDescription(r)
    local ok, d
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeDescription then ok, d = pcall(C_TradeSkillUI.GetRecipeDescription, r.id, {}) end
    if not ok or type(d) ~= "string" or d == "" then
        if C_Spell and C_Spell.GetSpellDescription then ok, d = pcall(C_Spell.GetSpellDescription, r.id) end
    end
    if ok and type(d) == "string" and d ~= "" then return d end
    if not asked["s" .. r.id] and C_Spell and C_Spell.RequestLoadSpellData then
        asked["s" .. r.id] = true
        pcall(C_Spell.RequestLoadSpellData, r.id)
    end
    return ""
end
-- how many of an item you carry (bags and bank), for "2/5" in the reagents, as in the game's window
local function itemCount(id)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not fn then return 0 end
    local ok, n = pcall(fn, id, true, false, true)
    if ok and type(n) == "number" and not (issecretvalue and issecretvalue(n)) then return n end
    return 0
end
local function gameText(name, default)
    local v = _G[name]
    return type(v) == "string" and v or default
end
local function sound(name)
    local kit = SOUNDKIT and SOUNDKIT[name]
    if kit and PlaySound then pcall(PlaySound, kit) end
end

-- the client's own id of a profession (Enum.Profession), which chooses its bar and its background
local function professionEnum(id)
    if id and C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
        local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, id)
        if ok and type(info) == "table" then return info.profession end
    end
end

--------------------------------------------------------------------------
-- Drawing utilities
--------------------------------------------------------------------------
-- CreateFrame with a Blizzard template that might not exist in this client (nil then)
local function tpl(kind, name, parent, template)
    local ok, f = pcall(CreateFrame, kind, name, parent, template)
    if ok and f then return f end
    return nil
end
-- text in one of the game's font objects
local function text(parent, font, justify, layer)
    local f = parent:CreateFontString(nil, layer or "ARTWORK")
    local obj = _G[font] or _G.GameFontNormal
    if not (obj and pcall(f.SetFontObject, f, obj)) then f:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "") end
    f:SetJustifyH(justify or "LEFT")
    return f
end
local function setColor(f, c) f:SetTextColor(c[1], c[2], c[3]) end
-- sets an atlas of the game; false if the client lacks it
local function atlas(t, name, useSize)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    if not ok or info == nil then return false end
    return (pcall(t.SetAtlas, t, name, useSize and true or false)) and true or false
end
local function fill(parent, layer, r, g, b, a, sub)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetColorTexture(r, g, b, a)
    t:SetAllPoints()
    return t
end
-- width of a text (estimated when the client gives nothing usable)
local function textW(f, s)
    local w = f.GetStringWidth and f:GetStringWidth()
    if type(w) ~= "number" or w <= 0 then w = #tostring(s or "") * 7 end
    return w
end
-- panel with the art of the game's recipe list
local function listPanel(parent)
    local f = CreateFrame("Frame", nil, parent)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    if not atlas(bg, "Professions-background-summarylist") then bg:SetColorTexture(0, 0, 0, 0.35) end
    return f
end
local function makeButton(parent, w, h, label)
    local b = tpl("Button", nil, parent, "SharedButtonSmallTemplate") or tpl("Button", nil, parent, "UIPanelButtonTemplate")
    if not b then
        b = CreateFrame("Button", nil, parent)
        fill(b, "BACKGROUND", 0.45, 0.06, 0.04, 1)
        fill(b, "HIGHLIGHT", 1, 1, 1, 0.12)
        if _G.GameFontNormalSmall then pcall(b.SetNormalFontObject, b, _G.GameFontNormalSmall) end
    end
    b:SetSize(w, h)
    b:SetText(label)
    return b
end
-- box with the rounded border of the game's tooltips; c = background color, e = border color
local function boxed(f, c, e)
    if f.SetBackdrop then
        pcall(function()
            f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            f:SetBackdropColor(c[1], c[2], c[3], c[4] or 1)
            f:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
        end)
    else
        f.boxTex = f.boxTex or fill(f, "BACKGROUND", 0, 0, 0, 1)
        f.boxTex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    end
end
local function makeBox(kind, parent, c, e)
    local f = tpl(kind, nil, parent, "BackdropTemplate") or CreateFrame(kind, nil, parent)
    boxed(f, c, e)
    return f
end
-- the game's search box (magnifier, grey hint, clear button); a plain field if it is missing
local function makeSearch(name, parent, hint)
    local e = tpl("EditBox", name, parent, "SearchBoxTemplate")
    if e then
        e.native = true
        if e.Instructions then e.Instructions:SetText(hint) end
    else
        e = CreateFrame("EditBox", name, parent)
        fill(e, "BACKGROUND", 0, 0, 0, 0.6)
        if _G.ChatFontNormal then pcall(e.SetFontObject, e, _G.ChatFontNormal) end
        e:SetTextInsets(6, 6, 0, 0)
    end
    e:SetAutoFocus(false)
    return e
end
-- our handlers plus the template's (hint text, clear button, focus look)
local function wireSearch(e, onChanged, onEnter, onEscape)
    e:SetScript("OnTextChanged", function(self, userInput)
        if self.native and SearchBoxTemplate_OnTextChanged then pcall(SearchBoxTemplate_OnTextChanged, self) end
        onChanged(self, userInput)
    end)
    e:SetScript("OnEnterPressed", onEnter)
    e:SetScript("OnEscapePressed", onEscape)
end
-- item button: one of the game's (template), or a plain icon with the slot frame
local function makeItemButton(parent, kind, template, size)
    local b = tpl(kind, nil, parent, template)
    if not (b and b.Icon) then
        b = CreateFrame("Button", nil, parent)
        b.Icon = b:CreateTexture(nil, "ARTWORK")
        b.Icon:SetAllPoints()
        b.frameTex = b:CreateTexture(nil, "OVERLAY")
        b.frameTex:SetPoint("TOPLEFT"); b.frameTex:SetPoint("BOTTOMRIGHT", 1, -1)
        if not atlas(b.frameTex, "Professions-Slot-Frame") then b.frameTex:Hide() end
        b.simple = true
    end
    b:SetSize(size, size)
    if kind == "ItemButton" then
        b.Icon:ClearAllPoints()
        b.Icon:SetAllPoints()
        if b.ClearNormalTexture then pcall(b.ClearNormalTexture, b) end   -- the big empty-slot frame of bag buttons
    end
    -- SetItem is a method of the game's item buttons: this one has its own name
    function b:Fill(icon, quality, itemID)
        self.Icon:SetTexture(icon or QUESTION)
        self.Icon:Show()
        if self.simple then return end
        local set = type(quality) == "number" and quality or 1
        if self.SetSlotQuality then
            if not pcall(self.SetSlotQuality, self, set) and self.IconBorder then self.IconBorder:Hide() end
        elseif SetItemButtonQuality then
            pcall(SetItemButtonQuality, self, set, itemID)
        end
    end
    return b
end

-- title bar and portrait of the window
local function setTitle(t)
    if frame.SetTitle and pcall(frame.SetTitle, frame, t) then return end
    local fs = frame.TitleText or (frame.TitleContainer and frame.TitleContainer.TitleText)
    if fs and fs.SetText then fs:SetText(t) end
end
local function setPortrait(icon)
    pcall(function()
        if frame.SetPortraitToAsset then frame:SetPortraitToAsset(icon)
        elseif frame.portrait and SetPortraitToTexture then SetPortraitToTexture(frame.portrait, icon) end
    end)
end
-- "Leatherworking [Alice]", as the game does for a linked profession
local function professionTitle(name, owner)
    local ok, t = pcall(string.format, gameText("TRADE_SKILL_TITLE", "%s"), name)
    if not ok then t = name end
    return t .. " |cffffffff[" .. owner .. "]|r"
end
local PROF_ICONS = { [164] = "INV_Hammer_20", [165] = "INV_Misc_ArmorKit_17", [171] = "Trade_Alchemy", [185] = "INV_Misc_Food_15",
    [186] = "Trade_Mining", [197] = "Trade_Tailoring", [202] = "Trade_Engineering", [333] = "Trade_Engraving", [129] = "Spell_Holy_SealOfSacrifice" }
local function professionIcon(id)
    if id and C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillTexture then
        local ok, tx = pcall(C_TradeSkillUI.GetTradeSkillTexture, id)
        if ok and (type(tx) == "number" and tx > 0 or type(tx) == "string" and tx ~= "") then return tx end
    end
    return PROF_ICONS[id] and "Interface\\Icons\\" .. PROF_ICONS[id] or ADDON_ICON
end

--------------------------------------------------------------------------
-- Tooltips (the game's) and chat links
--------------------------------------------------------------------------
local function hideTip() if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end end
local function showTip(owner, ...)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    for i = 1, select("#", ...), 2 do
        local method, id = select(i, ...)
        if GameTooltip[method] and id and pcall(GameTooltip[method], GameTooltip, id) then
            GameTooltip:Show()
            return
        end
    end
end
local function recipeTip(owner, r)
    if r then showTip(owner, "SetRecipeResultItem", r.id, "SetSpellByID", r.id) end
end
local function reagentTip(owner, id) showTip(owner, "SetItemByID", id) end

-- chat link of a recipe (trade skill link, else the result item, else the spell); nil if the game gives none
local function recipeLink(r)
    if not r or not r.id then return nil end
    local C, S = C_TradeSkillUI or {}, C_Spell or {}
    for _, fn in ipairs({ C.GetRecipeLink or false, C.GetRecipeItemLink or false, S.GetSpellLink or false, GetSpellLink or false }) do
        if fn then
            local ok, l = pcall(fn, r.id)
            if ok and type(l) == "string" and l:find("|H", 1, true) then return l end
        end
    end
    return nil
end
ns.RecipeLink = recipeLink
-- Shift+click (the game's "chat link" modifier)
local function isLinkClick()
    if IsModifiedClick then
        local ok, v = pcall(IsModifiedClick, "CHATLINK")
        if ok and v then return true end
    end
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end
local function openChat(t)
    local fn = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
    if fn then fn(t) end
end
local function insertLink(l)
    if type(l) ~= "string" or not l:find("|H", 1, true) then return end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(l) then return end
    openChat(l)
end
local function itemLink(id)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not (fn and id) then return nil end
    local _, l = fn(id)
    return l
end

--------------------------------------------------------------------------
-- Recipe list
--------------------------------------------------------------------------
local select_

local function rebuildList()
    if not frame or not state.data then return end
    local q = strtrim(state.query):lower():gsub("%s+", "")
    local searching = q ~= "" or state.diff ~= nil
    local function has(s) return s and s:lower():gsub("%s+", ""):find(q, 1, true) end
    local groups = {}
    for _, r in ipairs(state.data.recipes) do
        local match = q == "" or has(r.name) or has(state.data.cats[r.cat])
        if not match then
            for _, x in ipairs(r.reag) do
                if has(itemName(x[1])) then match = true; break end
            end
        end
        if match and (state.diff == nil or (r.diff or 0) == state.diff) then
            groups[r.cat] = groups[r.cat] or {}
            table.insert(groups[r.cat], r)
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
            flat[#flat + 1] = { header = true, cat = ci, name = cname, collapsed = collapsed, ctab = ctab }
            if not collapsed then
                for _, r in ipairs(g) do flat[#flat + 1] = { recipe = r } end
            end
        end
    end
    view.scrollBox:SetDataProvider(CreateDataProvider(flat), true)   -- true: keeps the scroll position
    view.empty:SetShown(#flat == 0)
end

-- difficulty chosen in the Filter menu (nil = all)
function ns.SetDifficulty(d)
    state.diff = d
    rebuildList()
end

local SKILLUP = { [0] = "Professions-Icon-Skill-High", "Professions-Icon-Skill-Medium", "Professions-Icon-Skill-Low" }
local SKILLUP_COLOR = { [0] = { 1, 0.5, 0.25 }, { 1, 1, 0 }, { 0.25, 0.75, 0.25 } }
-- plain row for clients without the game's templates. The list reuses its frames, so the same one can be a heading now
-- and a recipe later: it has the pieces of both and each use shows its own.
local function plainRow(row, head)
    if not row.plain then
        row.plain = true
        row.Arrow = row:CreateTexture(nil, "ARTWORK")
        row.Arrow:SetSize(14, 14); row.Arrow:SetPoint("LEFT", 4, 0)
        row.Head = text(row, "GameFontNormal")
        row.Head:SetPoint("LEFT", 24, 0)
        row.SkillUps = CreateFrame("Button", nil, row)
        row.SkillUps:SetSize(26, 15)
        row.SkillUps.Icon = row.SkillUps:CreateTexture(nil, "OVERLAY")
        row.SkillUps.Icon:SetPoint("RIGHT", 0, -1)
        row.SkillUps.Icon:SetSize(10, 10)
        row.Label = text(row, "GameFontHighlight", "LEFT", "OVERLAY")
        row.Label:SetPoint("LEFT", row.SkillUps, "RIGHT", 4, 0)
        row.SelectedOverlay = fill(row, "BACKGROUND", 1, 0.82, 0, 0.2)
        fill(row, "HIGHLIGHT", 1, 1, 1, 0.08)
    end
    row.Arrow:SetShown(head); row.Head:SetShown(head)
    row.Label:SetShown(not head); row.SkillUps:SetShown(not head); row.SelectedOverlay:SetShown(false)
end

-- category heading: the game's (arrow, bar), or a plain one with +/-
local function initHeader(btn, d)
    btn.recipe = nil
    if btn.SetHeaderText and btn.UpdateCollapsedState then
        pcall(function()
            if btn.RankBar then btn.RankBar:Hide() end
            btn:SetHeaderText(d.name)
            btn:UpdateCollapsedState(d.collapsed)
        end)
    else
        plainRow(btn, true)
        btn.Arrow:SetTexture(d.collapsed and PLUS or MINUS)
        btn.Head:SetText(d.name)
        btn:SetScript("OnEnter", nil)
        btn:SetScript("OnLeave", nil)
    end
    btn:SetScript("OnClick", function()
        d.ctab[d.cat] = not d.ctab[d.cat]
        rebuildList()
    end)
end

local function rowColor(row, hover)
    local c = not hover and PROFESSION_RECIPE_COLOR or nil
    if c and c.GetRGB then row.Label:SetVertexColor(c:GetRGB()) else row.Label:SetVertexColor(1, 1, 1) end
end
local function initRecipe(row, d)
    if row.plain or not row.SkillUps then plainRow(row, false) end
    local r = d.recipe
    row.recipe = r
    if row.LockedIcon then row.LockedIcon:Hide() end
    if row.Count then row.Count:Hide() end
    row.Label:SetText(r.name)
    row.Label:SetWidth(LIST_W - 75)
    row.Label:SetWordWrap(false)
    rowColor(row)
    row.SelectedOverlay:SetShown(r == state.selected)
    local function click(_, button)
        if button == "RightButton" then return end   -- in the game: favorites menu, which is only for your own recipes
        if isLinkClick() then insertLink(recipeLink(r)) return end
        select_(r)
        sound("UI_90_BLACKSMITHING_TREEITEMCLICK")
    end
    local function enter()
        rowColor(row, true)
        if row.Label.IsTruncated and row.Label:IsTruncated() == true and GameTooltip then
            GameTooltip:SetOwner(row.Label, "ANCHOR_RIGHT")
            GameTooltip:SetText(r.name, 1, 1, 1)
            GameTooltip:Show()
        end
    end
    local function leave() rowColor(row); hideTip() end
    -- icon of skill-up difficulty; trivial recipes have none
    local up = row.SkillUps
    up:ClearAllPoints()
    up:SetPoint("LEFT", row, "LEFT", -1, r.diff == 0 and 1 or 0)
    up:SetShown(SKILLUP[r.diff] ~= nil)
    if SKILLUP[r.diff] then
        if not atlas(up.Icon, SKILLUP[r.diff], true) then
            local c = SKILLUP_COLOR[r.diff]
            up.Icon:SetColorTexture(c[1], c[2], c[3], 1)
        end
        if up.Text then up.Text:Hide() end
    end
    up:SetScript("OnClick", click)
    up:SetScript("OnEnter", enter)
    up:SetScript("OnLeave", leave)
    row:SetScript("OnClick", click)
    row:SetScript("OnEnter", enter)
    row:SetScript("OnLeave", leave)
end

-- Blizzard_ProfessionsTemplates is loaded on demand by the game. Returns a template if it really works here, else nil.
local function rowTemplate(name, method)
    local probe = tpl("Button", nil, UIParent, name)
    if not probe then return nil end
    probe:Hide()
    return probe[method] and name or nil
end

local function createList(content)
    local list = listPanel(content)
    list:SetPoint("TOPLEFT", LEFT, -TOP)
    list:SetPoint("BOTTOMLEFT", LEFT, BOT)
    list:SetWidth(LIST_W)
    frame.list = list

    -- Filter: the game's button, here with the recipe's difficulty
    local filter = tpl("DropdownButton", nil, list, "WowStyle1FilterDropdownTemplate")
    if filter then
        local ok = pcall(function()
            filter:SetPoint("TOPRIGHT", -8, -9)
            filter:SetupMenu(function(_, root)
                root:CreateTitle(T.DIFFICULTY)
                local function isSel(v) return (state.diff == nil and v == -1) or state.diff == v end
                local function setSel(v) if v == -1 then v = nil end; ns.SetDifficulty(v) end
                root:CreateRadio(T.ALL, isSel, setSel, -1)
                for i = 0, 3 do root:CreateRadio(T.DIFF[i], isSel, setSel, i) end
            end)
            if filter.SetIsDefaultCallback then
                filter:SetIsDefaultCallback(function() return state.diff == nil end)
                filter:SetDefaultCallback(function() ns.SetDifficulty(nil) end)
            end
        end)
        if not ok then filter:Hide(); filter = nil end
    end
    frame.filter = filter

    local search = makeSearch("CrossRealmCraftersSearchBox", list, gameText("SEARCH", T.SEARCH))
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", 13, -8)
    if filter then search:SetPoint("RIGHT", filter, "LEFT", -4, 0) else search:SetPoint("RIGHT", list, "RIGHT", -10, 0) end
    search:SetMaxLetters(60)
    wireSearch(search, function(self)
        local t = self:GetText() or ""
        if t ~= state.query then
            state.query = t
            rebuildList()
        end
    end, function(self) self:ClearFocus() end, function(self)
        if (self:GetText() or "") ~= "" then self:SetText("") end
        self:ClearFocus()
    end)
    frame.search = search

    local scrollBox = CreateFrame("Frame", nil, list, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", 8, -35)
    scrollBox:SetPoint("BOTTOMRIGHT", -20, 5)
    local scrollBar = CreateFrame("EventFrame", nil, list, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 0, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 0, 0)
    local lv = CreateScrollBoxListLinearView(5, 5, 0, 5, 1)
    lv:SetElementExtentCalculator(function(_, d) return d.header and HDR_H or ROW_H end)
    local headTpl = rowTemplate("ProfessionsRecipeListCategoryTemplate", "SetHeaderText")
    local rowTpl = rowTemplate("ProfessionsRecipeListRecipeTemplate", "SetLabelFontColors")
    if ns.dlog then ns.dlog(("UI rows: %s / %s, filter: %s"):format(tostring(headTpl), tostring(rowTpl), tostring(filter ~= nil))) end
    lv:SetElementFactory(function(factory, d)
        if d.header then factory(headTpl or "Button", initHeader) else factory(rowTpl or "Button", initRecipe) end
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, lv)
    view = { scrollBox = scrollBox }
    view.empty = text(list, "GameFontNormal", "CENTER")
    view.empty:SetPoint("TOP", 0, -60)
    view.empty:SetWidth(200)
    view.empty:SetText(gameText("PROFESSIONS_NO_JOURNAL_ENTRIES", T.EMPTY))
    view.empty:Hide()
end

--------------------------------------------------------------------------
-- Detail of the selected recipe (the game's SchematicForm)
--------------------------------------------------------------------------
local function updateDetail()
    local d, r = frame.detail, state.selected
    d.body:SetShown(r ~= nil)
    if not r then return end
    local item = outputItem(r)
    local quality = item and itemQuality(item)
    d.icon:Fill((r.icon and r.icon ~= 0) and r.icon or QUESTION, quality, item)
    d.name:SetText(r.name)
    local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if c then d.name:SetTextColor(c.r, c.g, c.b) else d.name:SetTextColor(1, 1, 1) end
    d.desc:SetText(recipeDescription(r))
    d.reagLabel:SetShown(#r.reag > 0)
    for i = 1, MAX_REAG do
        local slot, e = d.reagents[i], r.reag[i]
        slot:SetShown(e ~= nil)
        if e then
            slot.itemID = e[1]
            slot.button:Fill(itemIcon(e[1]), itemQuality(e[1]), e[1])
            local ok, n = pcall(string.format, gameText("TRADESKILL_REAGENT_COUNT", "%s/%s"), itemCount(e[1]), e[2])
            slot.text:SetText((ok and n or tostring(e[2])) .. " " .. (itemName(e[1]) or "…"))
        end
    end
end

select_ = function(r)
    state.selected = r
    updateDetail()
    if view then
        view.scrollBox:ForEachFrame(function(row)
            if row.recipe and row.SelectedOverlay then row.SelectedOverlay:SetShown(row.recipe == state.selected) end
        end)
    end
end

local function createDetail(content)
    local d = CreateFrame("Frame", nil, content)
    d:SetPoint("TOPLEFT", DET_X, -TOP)
    d:SetSize(DET_W, DET_H)
    d.bg = d:CreateTexture(nil, "BACKGROUND")
    d.bg:SetAllPoints()
    local edge = d:CreateTexture(nil, "BORDER")
    edge:SetAllPoints()
    if not atlas(edge, "common-insideframe") then edge:Hide() end
    d.body = CreateFrame("Frame", nil, d)
    d.body:SetAllPoints()
    local body = d.body

    d.icon = makeItemButton(body, "Button", "ProfessionsOutputButtonTemplate", 47)
    d.icon:SetPoint("TOPLEFT", 28, -28)
    if not d.icon.simple then d.icon.Icon:SetSize(53, 53) end
    if d.icon.CountShadow then d.icon.CountShadow:Hide() end
    d.icon:SetScript("OnEnter", function(self) recipeTip(self, state.selected) end)
    d.icon:SetScript("OnLeave", hideTip)
    d.icon:SetScript("OnClick", function() if isLinkClick() then insertLink(recipeLink(state.selected)) end end)

    d.name = text(body, "GameFontHighlightMed2")
    d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 14, -2)
    d.name:SetWidth(225)
    d.desc = text(body, "GameFontHighlightSmall2")
    d.desc:SetPoint("TOPLEFT", d.icon, "BOTTOMLEFT", -1, -12)
    d.desc:SetWidth(305)
    pcall(d.desc.SetMaxLines, d.desc, 10)
    d.reagLabel = text(body, "GameFontNormalSmall")
    d.reagLabel:SetPoint("TOPLEFT", d.desc, "BOTTOMLEFT", 0, -24)
    d.reagLabel:SetText(gameText("PROFESSIONS_REAGENT_CONTAINER_LABEL", T.REAGENTS))

    d.reagents = {}
    for i = 1, MAX_REAG do
        local slot = CreateFrame("Frame", nil, body)
        slot:SetSize(SLOT_W, SLOT_H)
        slot:SetPoint("TOPLEFT", d.reagLabel, "TOPLEFT",
            1 + math.floor((i - 1) / SLOT_COL) * (SLOT_W + 5), -16 - ((i - 1) % SLOT_COL) * (SLOT_H - 5))
        slot.button = makeItemButton(slot, "ItemButton", "ProfessionsButtonTemplate", 39)
        slot.button:SetPoint("LEFT")
        slot.button:SetScript("OnEnter", function(self) reagentTip(self, slot.itemID) end)
        slot.button:SetScript("OnLeave", hideTip)
        slot.button:SetScript("OnClick", function() if isLinkClick() then insertLink(itemLink(slot.itemID)) end end)
        slot.text = text(slot, "GameFontHighlight")
        slot.text:SetPoint("LEFT", 46, 0)
        slot.text:SetSize(SLOT_W - 48, 36)
        slot:Hide()
        d.reagents[i] = slot
    end
    frame.detail = d
end

--------------------------------------------------------------------------
-- Skill bar under the title (the game's ProfessionsRankBarTemplate)
--------------------------------------------------------------------------
local function simpleBar(content)
    local b = CreateFrame("StatusBar", nil, content)
    b:SetSize(441, 16)
    b:SetPoint("TOPLEFT", RANK_X + 5, -RANK_Y - 3)
    b:SetStatusBarTexture(STATUSBAR)
    b:SetStatusBarColor(0.1, 0.3, 0.9)
    fill(b, "BACKGROUND", 0, 0, 0, 0.6)
    b.label = text(b, "GameFontHighlightSmall", "CENTER", "OVERLAY")
    b.label:SetPoint("CENTER")
    b:Hide()
    return b
end
local function createRank(content)
    local b = tpl("Frame", nil, content, "ProfessionsRankBarTemplate")
    if b and b.Update and b.Rank then
        -- the template listens to YOUR skill changes and would write your own level here
        b.ownerManagesEvents = true
        b:SetScript("OnEvent", nil)
        b:SetScript("OnShow", nil)
        if b.UnregisterAllEvents then b:UnregisterAllEvents() end
        b:SetPoint("TOPLEFT", RANK_X, -RANK_Y)
        b:SetFrameStrata(frame:GetFrameStrata())
        b:SetFrameLevel((content:GetFrameLevel() or 1) + 5)
        if b.ExpansionDropdownButton then b.ExpansionDropdownButton:Hide() end
        b:Hide()
        frame.rank = b
    end
    frame.rankSimple = simpleBar(content)
end
local function updateRank(data)
    local cur, max = tonumber(data and data.cur), tonumber(data and data.max)
    local known = cur ~= nil and max ~= nil and max > 0
    if frame.rank then frame.rank:SetShown(known) end
    frame.rankSimple:Hide()
    if not known then return end
    if frame.rank then
        local ok, err = pcall(frame.rank.Update, frame.rank, { professionID = data.id, professionName = data.name,
            profession = professionEnum(data.id) or data.name, skillLevel = cur, maxSkillLevel = max, skillModifier = 0 })
        if ok then return end
        if ns.dlog then ns.dlog("UI rank bar: " .. tostring(err)) end
        frame.rank:Hide()
    end
    local b = frame.rankSimple
    b:SetMinMaxValues(0, max)
    b:SetValue(cur)
    b.label:SetText(("%s %d/%d"):format(data.name, cur, max))
    b:Show()
end

--------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------
-- background of the game's window, over the template's own
local function paintBackground(f)
    if f.TopTileStreaks then f.TopTileStreaks:Hide() end
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    bg:SetPoint("TOPLEFT", 3, -21); bg:SetPoint("BOTTOMRIGHT", -3, 3)
    if not atlas(bg, "Profession-Background-Overview") then bg:Hide() end
    local page = f:CreateTexture(nil, "BACKGROUND", nil, -3)
    page:SetPoint("TOPLEFT", 3, -21)
    if not atlas(page, "Profession-Background-Template2", true) then page:Hide() end
    f.page = page
end

local function createFrame()
    if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_ProfessionsTemplates") end
    for _, name in ipairs({ "PortraitFrameTemplate", "ButtonFrameTemplate", "BasicFrameTemplate" }) do
        frame = tpl("Frame", "CrossRealmCraftersFrame", UIParent, name)
        if frame then break end
    end
    frame = frame or CreateFrame("Frame", "CrossRealmCraftersFrame", UIParent)
    if frame.Inset and frame.Inset.Hide then frame.Inset:Hide() end
    frame:SetSize(W, H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    paintBackground(frame)
    -- opens where the game opens its profession window; it can be dragged, and the place is remembered
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", 35, -116)
    local p = ns.db and ns.db.window
    if type(p) == "table" and type(p.point) == "string" and type(p.rel) == "string"
        and type(p.x) == "number" and type(p.y) == "number" and p.x == p.x and p.y == p.y
        and math.abs(p.x) < 5000 and math.abs(p.y) < 5000 then
        frame:ClearAllPoints()
        if not pcall(frame.SetPoint, frame, p.point, UIParent, p.rel, p.x, p.y) then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", 35, -116)   -- a damaged saved position never leaves the window without an anchor
        end
    end
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        pcall(function()
            local point, _, rel, x, y = self:GetPoint()
            if ns.db and type(point) == "string" and type(x) == "number" and type(y) == "number" then
                ns.db.window = { point = point, rel = type(rel) == "string" and rel or point, x = x, y = y }
            end
        end)
    end)
    tinsert(UISpecialFrames, "CrossRealmCraftersFrame")

    -- everything of the recipe view lives in "content", hidden while the crafter search is shown
    local content = CreateFrame("Frame", nil, frame)
    content:SetAllPoints()
    content:Show()
    frame.content = content
    createRank(content)
    createList(content)
    createDetail(content)

    -- bottom row, where the game has its Create buttons: date of saved data, and the way back to the search
    frame.back = makeButton(content, 130, 22, T.BACK)
    frame.back:SetPoint("BOTTOMRIGHT", -9, 9)
    frame.back:SetScript("OnClick", function() ns.OpenFinder() end)
    frame.back:Hide()
    frame.notice = text(content, "GameFontDisableSmall")
    frame.notice:SetPoint("LEFT", content, "BOTTOMLEFT", DET_X + 8, 20)
    frame.notice:SetWidth(DET_W - 8 - 145)

    frame:Hide()
    ns.InstallHide()
end

--------------------------------------------------------------------------
-- Crafter search, in the same window: professions on the left (where the game has its recipe list), crafters on the
-- right. Core.lua does the live search (ns.Search / ns.SearchState / ns.OpenCrafter) and calls ns.FinderUpdate.
-- Results are grouped by recipe: a heading (recipe, profession · crafters) and one line per crafter.
--------------------------------------------------------------------------
local finder
local FWIN = 820                             -- the search is wider than the recipe view
local FSIDE_W = 220
local FX = LEFT + FSIDE_W + 2                -- results panel
local FW = FWIN - 4 - FX
local FHEAD = 50                             -- status line of the panel
local FAREA_H = H - TOP - BOT - FHEAD - 6
local FHDR_H, FROW_ITEM_H, FCARD_GAP = 28, 36, 8
local CARD_H, CARD_STEP, FCARDS = 60, 65, 7   -- one card per crafter in the list: height, distance, how many fit
local BUBBLE_W, BUBBLES, CHAT_HEAD, CHAT_ROW = 380, 24, 46, 42   -- conversation: text width, pool, header, row of the list
local LOOK_TIME = 25                         -- an empty list says "looking for" this long after opening
local CARD_PROFS, CARD_PROF_W = 6, 46
local CHIP_H = 24                            -- profession of the left column
local FROWS = 12                             -- items that fit for sure (scroll step and scroll bar)
local FMAXROWS = 20                          -- row frames reused for the visible items
local FROW_W = FW - 22
local FCHIPS = 14
local FOFFERS = 6                            -- own professions that can be offered
local fOffset = 0
local fProf        -- profession filter (lowercase name) or nil = all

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
        if not g then g = { label = label, prof = not byProf and r.prof or nil, id = r.id, list = {} }; groups[key] = g; order[#order + 1] = g end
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
        items[#items + 1] = { header = true, label = g.label, prof = g.prof, id = g.id, n = #g.list }
        for k, r in ipairs(g.list) do items[#items + 1] = { res = r, last = (k == #g.list) } end
    end
    return items, #order
end

local inbox = false  -- tab on screen: false = crafters, true = messages
local chatting       -- conversation on screen (in the messages tab), or nil
local showChat
-- Whisper: opens the conversation in this window
local function whisperTo(r)
    local c = r and ns.ChatWith(r.sender, r.guid)
    if c then showChat(c) end
end

-- professions that appeared in the results, with counters; click = filter
local function updateProfChips(st, fits)
    local seen, list = {}, {}
    for _, r in ipairs(st.results) do
        local k = tostring(r.prof):lower()
        if not seen[k] then seen[k] = { key = k, name = r.prof, n = 0, id = r.id }; list[#list + 1] = seen[k] end
        seen[k].n = seen[k].n + 1
    end
    if fProf and not seen[fProf] then fProf = nil end   -- the filtered profession no longer exists (new search)
    table.sort(list, function(a, b) return a.key < b.key end)
    for i = 1, FCHIPS do
        local ch = finder.chips[i]
        local d = i <= fits and ((i == 1) and { key = nil, name = T.ALL, n = finder.total } or list[i - 1]) or nil
        ch.def = d
        ch:SetShown(d ~= nil)
        if d then
            ch.label:SetText(d.name)
            ch.icon:SetShown(d.id ~= nil)
            if d.id then ch.icon:SetTexture(professionIcon(d.id)) end
            ch.n:SetText(tostring(d.n or 0))
            ch.sel:SetShown(fProf == d.key)
        end
    end
end

-- professions that a player offers in the list (empty if they are not in it)
local function offeredBy(c)
    local out = {}
    for _, r in ipairs(ns.Board()) do if ns.SamePlayer(r.sender, c.sender) then out[#out + 1] = r end end
    return out
end

-- conversations, in the place of the professions while one is on screen
local function updateChatList(height)
    local list = ns.Chats()
    for _, ch in ipairs(finder.chips) do ch:SetShown(false) end
    for i, b in ipairs(finder.convs) do
        local c = i * (CHAT_ROW + 2) <= height and list[i] or nil
        b.chat = c
        b:SetShown(c ~= nil)
        if c then
            local last = c.lines[#c.lines]
            local prof = offeredBy(c)[1]
            b.icon:SetTexture(prof and professionIcon(prof.id) or ADDON_ICON)
            b.name:SetText(c.who)
            b.time:SetText(last and date("%H:%M", last.t) or "")
            b.last:SetText(last and ((last.out and "> " or "") .. last.text) or T.CHATTODAY)
            setColor(b.last, c.unread > 0 and TEXT or MUTED)
            b.badge:SetShown(c.unread > 0)
            b.count:SetText(c.unread > 0 and tostring(math.min(99, c.unread)) or "")
            b.sel:SetShown(c == chatting)
            b.bar:SetShown(c == chatting)
        end
    end
end

-- Messages from the newest (bottom) upwards, as many as fit: mine on the right, theirs on the left, the game's notices in
-- the middle. The hour goes under the last message of each group.
local function renderChat()
    local p, c = finder.chat, chatting
    local room = H - TOP - BOT - CHAT_HEAD - 44 - 12
    local function put(i, line, y)
        local b = p.bubbles[i]
        local sys, out = line.sys or line.hint, line.out
        b.text:SetWidth(sys and 380 or BUBBLE_W)
        b.text:SetText(line.text)
        b.text:SetJustifyH(sys and "CENTER" or "LEFT")
        local len = #line.text * 8
        local w = b.text.GetUnboundedStringWidth and b.text:GetUnboundedStringWidth()
        if type(w) ~= "number" or w <= 0 then w = len end
        local maxW = sys and 380 or BUBBLE_W
        w = math.max(20, math.min(maxW, w + 4))
        local h = b.text.GetStringHeight and b.text:GetStringHeight()
        if type(h) ~= "number" or h <= 0 then h = math.ceil(len / maxW) * 13 end
        b.text:SetWidth(w)
        local low = line.state == "failed" and 16 or 0       -- room for "not delivered · Retry" under it
        y = y + low
        if y + h + 14 > room then return nil end
        b:ClearAllPoints()
        b:SetSize(w + 18, h + 14)
        if sys then
            b:SetPoint("BOTTOM", p.back, "BOTTOM", 0, y)
            boxed(b, { 0, 0, 0, 0 }, { 0, 0, 0, 0 })
            b.text:SetTextColor(line.sys and 1 or 0.62, line.sys and 0.55 or 0.62, line.sys and 0.25 or 0.62)
        elseif out then
            b:SetPoint("BOTTOMRIGHT", p.back, "BOTTOMRIGHT", -8, y)
            if low > 0 then boxed(b, { 0.28, 0.07, 0.06, 0.95 }, { 0.80, 0.25, 0.20, 0.9 })
            else boxed(b, { 0.10, 0.20, 0.36, 0.95 }, { 0.30, 0.50, 0.80, 0.9 }) end
            local c = line.state == "sending" and 0.65 or 1
            b.text:SetTextColor(c, c, c)
        else
            b:SetPoint("BOTTOMLEFT", p.back, "BOTTOMLEFT", 8, y)
            boxed(b, { 0.19, 0.145, 0.09, 0.95 }, { 0.60, 0.47, 0.24, 0.9 })
            b.text:SetTextColor(1, 1, 1)
        end
        b.hour:ClearAllPoints()
        if out then b.hour:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", -4, 5) else b.hour:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 4, 5) end
        b.hour:SetText(line.state == "sending" and T.CHATSENDING or (line.t and line.last and not sys) and date("%H:%M", line.t) or "")
        b.line = line
        b.retry:SetShown(low > 0)
        if low > 0 then
            b.retry.label:SetText(T.CHATRETRY:format(line.why or ""))
            b.retry:SetWidth(textW(b.retry.label, line.why) + 4)
        end
        b:Show()
        return y + h + 14
    end
    local n = #c.lines
    p.off = math.max(0, math.min(math.max(0, n - 1), p.off or 0))
    local y, used = 6, 0
    for i = n - p.off, 0, -1 do
        if used >= BUBBLES then break end
        local line, after = c.lines[i], c.lines[i + 1]
        if i == 0 then line = { hint = true, text = T.CHATSTART:format(c.who) } end
        -- end of a group: the next message is from the other one, or comes more than 5 minutes later
        line.last = after == nil or after.sys or (after.out and true or false) ~= (line.out and true or false) or after.t - (line.t or 0) > 300
        local top = put(used + 1, line, y)
        if not top then break end
        used = used + 1
        local before = c.lines[i - 1]
        y = top + ((before and (before.out and true or false) == (line.out and true or false)) and 2 or 9)
    end
    for i = used + 1, BUBBLES do p.bubbles[i]:Hide() end
end

-- what the panel lists: the current search or, without one, the crafters who offer their services
local function finderState()
    local st = ns.SearchState()
    if st.status ~= "idle" then return st end
    local list = ns.Board()
    return { status = "idle", n = #list, results = list }
end

-- one card per crafter: { res = first profession, profs = all of them (the filter chooses crafters, not professions) }
local function buildCards(list, all)
    local by, out = {}, {}
    for _, r in ipairs(list) do
        local c = by[r.sender]
        if not c then c = { res = r, profs = {}, best = 0 }; by[r.sender] = c; out[#out + 1] = c end
        c.best = math.max(c.best, r.cur or 0)
    end
    for _, r in ipairs(all) do
        local c = by[r.sender]
        if c then c.profs[#c.profs + 1] = r end
    end
    table.sort(out, function(a, b)
        if a.best ~= b.best then return a.best > b.best end
        return a.res.sender < b.res.sender
    end)
    return out
end

local function otherRealm(guid)
    local ok, h = pcall(ns.HomeRealm, guid)
    return ok and type(h) == "table" and h.same == false
end

local function renderCards(cards)
    for i, card in ipairs(finder.cards) do
        local c = cards and cards[fOffset + i]
        card.res = c and c.res or false
        card:SetShown(c ~= nil)
        if c then
            card.name:SetText(c.res.who)
            card.dot:SetTexture(c.res.old and OFFLINE or ONLINE)    -- grey: seen a while ago, not heard again yet
            -- whoever is here is available (green dot); only what is special is written
            card.realm:SetText(c.res.old and "|cff9e9e9e" .. T.FSEEN .. "|r" or otherRealm(c.res.guid) and "|cffffa633" .. T.FOTHER .. "|r" or "")
            -- big icon: the profession being filtered, or the one with the highest level
            local top
            for _, r in ipairs(c.profs) do
                if fProf and tostring(r.prof):lower() == fProf then top = r break end
                if not top or (r.cur or 0) > (top.cur or 0) then top = r end
            end
            card.icon:SetTexture(professionIcon(top and top.id))
            card.top = top
            for k, b in ipairs(card.profs) do
                local r = c.profs[k]
                b.res = r or false
                b:SetShown(r ~= nil)
                if r then
                    b.icon:SetTexture(professionIcon(r.id))
                    b.level:SetText(r.cur and tostring(r.cur) or "")
                    setColor(b.level, r.cur and r.cur == r.max and GOLD or TEXT)      -- at the maximum: gold
                    b.sel:SetShown(fProf == tostring(r.prof):lower())
                end
            end
        end
    end
end

local function renderFinder(msgOverride)
    if not finder then return end
    local st = finderState()
    local mine = ns.MyProfessions()
    local nm = math.min(#mine, FOFFERS)
    local listed, ticked = ns.Listed(), false
    for i, b in ipairs(finder.offers) do
        local p = i <= nm and mine[i] or nil
        b.id = p and p.id
        b:SetShown(p ~= nil)
        if p then
            ticked = ticked or p.on
            b.icon:SetTexture(professionIcon(p.id))
            b.label:SetText(p.name)
            b.level:SetText(p.cur and tostring(p.cur) or "")
            b.box:SetChecked(p.on)
            b.icon:SetAlpha(p.on and 1 or 0.4)
            setColor(b.label, p.on and TEXT or MUTED)
        end
    end
    local boxH = nm > 0 and (36 + nm * 24 + 40) or 88
    finder.services:SetHeight(boxH)
    finder.openK:SetShown(nm == 0)
    finder.work:SetShown(nm > 0)
    finder.work:SetText(listed and T.FLEAVE or T.FJOIN)
    finder.work:SetEnabled(listed or ticked)
    finder.me:SetShown(nm > 0)
    finder.me:SetText(listed and T.FIN or T.FOUT)
    setColor(finder.me, listed and GREEN or MUTED)
    finder.meTint:SetShown(listed and nm > 0)
    local cards = st.status == "idle" and buildCards(filteredResults(st), st.results) or nil
    finder.total = cards and #buildCards(st.results, st.results) or #st.results
    local fits = math.floor((H - TOP - BOT - boxH - 2 - 36) / (CHIP_H + 1))
    local unread = ns.Unread()
    finder.tabList:Mark(not inbox, T.FTAB)
    finder.msgs:Mark(inbox, unread > 0 and T.CHATSN:format(unread) or T.CHATSB, unread > 0)
    finder.sideTitle:SetText(inbox and T.CHATS or T.PROFS)
    finder.area:SetShown(not inbox)
    finder.chat:SetShown(inbox)
    finder.clear:SetShown(st.status ~= "idle" or (finder.edit:GetText() or "") ~= "")
    if inbox then
        updateChatList(H - TOP - BOT - boxH - 2 - 32)
        finder.chat.field:SetShown(chatting ~= nil)
        finder.chat.send:SetShown(chatting ~= nil)
        finder.chat.back:SetShown(chatting ~= nil)
        finder.chat.none:SetText(chatting and "" or T.CHATNONE)
        finder.chat.noneIcon:SetShown(chatting == nil)
        if not chatting then
            finder.chat.name:SetText(T.CHATSB)
            finder.chat.realm:SetText("")
            for _, b in ipairs(finder.chat.profs) do b.res = false; b:SetShown(false) end
            return
        end
        local offers = offeredBy(chatting)
        local tags = {}
        if chatting.away then tags[1] = "|cffff7359" .. T.CHATAWAY .. "|r"
        elseif #offers > 0 then tags[1] = "|cff66dd88" .. T.FAVAIL .. "|r" end
        if otherRealm(chatting.guid) then tags[#tags + 1] = T.FOTHER end
        finder.chat.realm:SetText(table.concat(tags, " · "))
        for k, b in ipairs(finder.chat.profs) do
            local r = offers[k]
            b.res = r or false
            b:SetShown(r ~= nil)
            if r then b.icon:SetTexture(professionIcon(r.id)) end
        end
        renderChat()
        return
    end
    for _, b in ipairs(finder.convs) do b:SetShown(false) end
    updateProfChips(st, fits)
    local list = filteredResults(st)
    local total = st.n or 0
    local n = #list
    local msg = ""
    if msgOverride then msg = msgOverride
    elseif st.status == "idle" then msg = T.FBOARD
    elseif st.status == "searching" then msg = (total == 1) and T.FSEARCHING1 or T.FSEARCHING:format(total)
    elseif st.status == "done" then
        if fProf and total > 0 then msg = T.FFOUNDF:format(n, total)
        elseif n > 0 then msg = (n == 1) and T.FFOUND1 or T.FFOUND:format(n) end
    end
    finder.status:SetText(msg)
    local items, ngroups = {}, 0
    if not cards then items, ngroups = buildItems(list) end
    finder.summary:SetText(n > 0 and (cards and ((#cards == 1 and T.FNCRAFT1 or T.FNCRAFT:format(#cards)) .. " · " .. T.FPICK) or T.FSUMMARY:format(ngroups, n)) or "")
    local ni, page = cards and #cards or #items, cards and FCARDS or FROWS
    finder.count, finder.page = ni, page
    local maxOff = math.max(0, ni - page)
    fOffset = math.max(0, math.min(maxOff, fOffset))
    finder.track:SetShown(maxOff > 0)
    if maxOff > 0 then
        local h = math.max(24, math.floor(FAREA_H * page / ni))
        finder.thumb:SetHeight(h)
        finder.thumb:ClearAllPoints()
        finder.thumb:SetPoint("TOP", finder.track, "TOP", 0, -math.floor((FAREA_H - h) * fOffset / maxOff))
    end
    renderCards(cards)
    finder.foot:SetShown(cards ~= nil and ni > 0 and ni < FCARDS)
    -- items are laid out one after another: heading + crafter lines, a gap after the last one
    local y, full = 0, false
    for i = 1, FMAXROWS do
        local row, it = finder.rows[i], items[fOffset + i]
        local h = it and (it.header and FHDR_H or FROW_ITEM_H)
        if it and not full and y + h > FAREA_H then full = true end
        if not it or full then
            row.res = false
            row:SetShown(false)
        else
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", finder.area, "TOPLEFT", 6, -(FHEAD + y))
            row:SetHeight(h)
            row:SetShown(true)
            y = y + h + (it.last and FCARD_GAP or 0)
            local head = it.header and true or false
            row.hname:SetShown(head); row.hn:SetShown(head); row.hbg:SetShown(head); row.rule:SetShown(head); row.bg:SetShown(not head)
            row.hl:SetShown(not head); row.dot:SetShown(not head)
            row.name:SetShown(not head); row.info:SetShown(not head)
            row.whisper:SetShown(not head); row.view:SetShown(not head); row.icon:SetShown(head)
            if head then
                row.res = false
                row.hname:SetText(it.label)
                row.icon:SetTexture(professionIcon(it.id))
                local cnt = it.n == 1 and T.FNCRAFT1 or T.FNCRAFT:format(it.n)
                row.hn:SetText(it.prof and (tostring(it.prof) .. " · " .. cnt) or cnt)
            else
                local r = it.res
                row.res = r
                row.name:SetText(r.who)
                -- everyone who answers is online right now; level, recipes and home realm of the crafter
                local parts = { (r.listed or ns.IsListed(r.sender)) and "|cff66dd88" .. T.FAVAIL .. "|r" or T.FONLINE }
                if r.cur and r.max then parts[#parts + 1] = r.cur .. "/" .. r.max end
                parts[#parts + 1] = T.FRECIPES:format(r.count)
                if otherRealm(r.guid) then parts[#parts + 1] = "|cffffa633" .. T.FOTHER .. "|r" end
                row.info:SetText(table.concat(parts, " · "))
            end
        end
    end
    -- nothing to list: idle, searching, nobody answered, nowhere to ask, filter without crafters
    local empty = ""
    if total == 0 then
        if st.status == "done" then empty = T.FNOBODY
        elseif st.status == "noroute" then empty = T.FNOROUTE
        elseif st.status == "searching" then empty = T.FWAIT
        elseif GetTime() - (finder.openedAt or 0) < LOOK_TIME then empty = T.FLOOK
        else empty = T.FSUB .. "\n\n" .. T.FIDLE end
    elseif n == 0 then
        empty = T.FNOFILTER
    end
    finder.empty:SetText(empty)
    finder.emptyIcon:SetShown(empty ~= "")
end

-- puts a conversation on screen (nil = back to the list)
showChat = function(c)
    chatting, inbox = c, c ~= nil
    if c then
        ns.ChatRead(c)
        if ns.HideToast then ns.HideToast(c) end
        local p = finder.chat
        p.name:SetText(c.who)
        p.off = 0
        p.input:SetText("")
    end
    renderFinder()
    if c then finder.chat.input:SetFocus() end
end

-- notice of a message while the window is closed: a click opens that conversation. It never opens by itself.
local toast
local function showToast(c, line)
    if not toast then
        toast = tpl("Button", "CrossRealmCraftersToast", UIParent, "BackdropTemplate") or CreateFrame("Button", "CrossRealmCraftersToast", UIParent)
        boxed(toast, { 0.05, 0.04, 0.03, 0.95 }, { 0.8, 0.65, 0.25, 1 })
        toast:SetSize(300, 54)
        toast:SetPoint("TOP", 0, -140)
        toast:SetFrameStrata("HIGH")
        fill(toast, "HIGHLIGHT", 1, 0.82, 0, 0.08)
        local icon = toast:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(ADDON_ICON)
        icon:SetSize(36, 36); icon:SetPoint("LEFT", 9, 0)
        toast.title = text(toast, "GameFontNormal")
        toast.title:SetPoint("TOPLEFT", 54, -7); toast.title:SetWidth(238); toast.title:SetWordWrap(false)
        toast.body = text(toast, "GameFontHighlightSmall")
        toast.body:SetPoint("TOPLEFT", 54, -23); toast.body:SetWidth(238); toast.body:SetWordWrap(false)
        toast.sub = text(toast, "GameFontDisableSmall")
        toast.sub:SetPoint("TOPLEFT", 54, -37)
        toast.sub:SetText(T.TOASTSUB)
        toast.sub:SetWidth(238); toast.sub:SetWordWrap(false)
        function ns.HideToast(of) if toast.chat == of then toast:Hide() end end
        toast:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        toast:SetScript("OnClick", function(self, button)
            self:Hide()
            if button ~= "RightButton" then ns.OpenChat(self.chat) end
        end)
    end
    toast.chat = c
    toast.title:SetText((line.notice and T.TOASTBACK or T.TOAST):format(c.who) .. (c.unread > 1 and not line.notice and " (" .. c.unread .. ")" or ""))
    toast.body:SetText(line.text)
    toast:Show()
    sound("TELL_MESSAGE")
    if FlashClientIcon then pcall(FlashClientIcon) end      -- the game's icon in the task bar, as with any whisper
    -- it goes away by itself after a while (the minimap button keeps the number); with that button hidden, it stays
    local tok = {}
    toast.token = tok
    C_Timer.After(45, function()
        if toast.token == tok and ns.MinimapVisible and ns.MinimapVisible() then toast:Hide() end
    end)
end

-- a new line in a conversation (Core.lua)
function ns.ChatUpdate(c, line)
    if not (finder and finder:IsShown()) then
        if line and (line.notice or not line.out and not line.sys) then showToast(c, line) end
        return
    end
    if c == chatting then ns.ChatRead(c); finder.chat.off = 0
    elseif line and (line.notice or not line.out and not line.sys) then sound("TELL_MESSAGE") end
    renderFinder()
end

local liveToken = 0   -- each keystroke / manual search invalidates the pending "search while typing"

local function runSearch()
    liveToken = liveToken + 1
    chatting, inbox = nil, false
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
        local q = ns.CleanSearch(finder.edit:GetText() or "")
        if #q < 2 then return end
        local st = ns.SearchState()
        if st.status ~= "idle" and st.text == q then return end   -- that very search is already running or done
        local ok, why = ns.Search(q)
        if ok then
            fProf = nil; fOffset = 0; chatting, inbox = nil, false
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
    if ns.SearchCancel then ns.SearchCancel("clear") end
    fProf = nil; fOffset = 0
    finder.edit:SetText("")
    renderFinder()
end

local function showRecipesHeader()
    local d = state.data
    if not d then return end
    setTitle(professionTitle(d.name or "", plain(d.owner or state.owner, 64)))
    setPortrait(professionIcon(d.id))
end

-- profession of a crafter: icon and level; click = recipes
local function makeProfButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(CARD_PROF_W, 22)
    b.sel = fill(b, "BACKGROUND", 1, 0.82, 0, 0.2)
    b.sel:Hide()
    fill(b, "HIGHLIGHT", 1, 1, 1, 0.12)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("LEFT", 2, 0)
    b.level = text(b, "GameFontHighlightSmall")
    b.level:SetPoint("LEFT", 23, 0)
    b:SetScript("OnClick", function() if b.res then ns.OpenCrafter(b.res) end end)
    b:SetScript("OnEnter", function()
        local r = b.res
        if not (r and GameTooltip) then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(r.prof, 1, 0.82, 0)
        if r.cur and r.max then GameTooltip:AddLine(T.FLEVEL:format(r.cur, r.max), 1, 1, 1) end
        GameTooltip:AddLine(T.FRECIPES:format(r.count), 1, 1, 1)
        GameTooltip:AddLine(T.FCLICK, 0.4, 0.87, 0.53)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", hideTip)
    return b
end

-- top of a panel: a soft band with a gold line under it
local function makeHead(parent, h)
    local head = CreateFrame("Frame", nil, parent)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT")
    head:SetHeight(h)
    fill(head, "BACKGROUND", 1, 0.82, 0, 0.06, 2)
    local rule = head:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 0.82, 0, 0.35)
    rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT"); rule:SetHeight(1)
    return head
end

-- tab of the band under the title: lit, with a gold line, while its page is on screen
local function makeTab(parent, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 30)
    b.on = fill(b, "BACKGROUND", 1, 0.82, 0, 0.1)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(2)
    fill(b, "HIGHLIGHT", 1, 1, 1, 0.06)
    b.label = text(b, "GameFontNormal", "CENTER")
    b.label:SetPoint("CENTER", 0, 1)
    function b:Mark(on, label, alert)
        self.on:SetShown(on)
        self.line:SetColorTexture(1, 0.82, 0, on and 0.9 or 0.2)
        self.label:SetText(label)
        if alert then self.label:SetTextColor(1, 0.45, 0.3) else setColor(self.label, on and GOLD or MUTED) end
    end
    return b
end

local function createFinder()
    finder = CreateFrame("Frame", "CrossRealmCraftersFinder", frame)
    finder:SetAllPoints()
    finder:SetFrameLevel((frame:GetFrameLevel() or 1) + 50)
    finder:EnableMouseWheel(true)
    finder:Hide()
    finder:SetScript("OnShow", function()
        frame.content:Hide()
        frame:SetWidth(FWIN)
        -- who has gone disappears without touching anything
        if not finder.tick then finder.tick = C_Timer.NewTicker(10, ns.FinderUpdate) end
        frame.page:SetAlpha(0)          -- drawn for the width of the recipe view
        setTitle(T.FTITLE)
        setPortrait(ADDON_ICON)
    end)
    finder:SetScript("OnHide", function()
        frame.content:Show()
        if finder.tick then finder.tick:Cancel(); finder.tick = nil end
        frame:SetWidth(W)
        frame.page:SetAlpha(1)
        showRecipesHeader()
    end)

    ---------------- band under the title: search box, Search and Clear ----------------
    local edit = makeSearch("CrossRealmCraftersFinderBox", finder, T.FPLACE)
    edit:SetSize(232, 22)
    edit:SetPoint("TOPLEFT", 85, -38)
    edit:SetMaxLetters(30)
    wireSearch(edit, function(_, userInput)
        if finder.ready then renderFinder() end
        if userInput then scheduleLive() end   -- only what the player types, never a programmatic SetText
    end, function(self) self:ClearFocus(); runSearch() end, function(self) self:ClearFocus() end)
    finder.edit = edit
    finder.go = makeButton(finder, 90, 22, T.FGO)
    finder.go:SetPoint("LEFT", edit, "RIGHT", 8, 0)
    finder.go:SetScript("OnClick", runSearch)
    finder.clear = makeButton(finder, 90, 22, T.FCLEAR)
    finder.clear:SetPoint("LEFT", finder.go, "RIGHT", 4, 0)
    finder.clear:SetScript("OnClick", clearSearch)
    finder.msgs = makeTab(finder, 128)
    finder.msgs:SetPoint("TOPRIGHT", -8, -38)
    finder.msgs:SetScript("OnClick", function()
        if inbox then return end
        showChat(ns.Chats()[1])
        if not inbox then inbox = true; renderFinder() end      -- no conversations yet: the page says how to start one
    end)
    finder.tabList = makeTab(finder, 112)
    finder.tabList:SetPoint("RIGHT", finder.msgs, "LEFT", -2, 0)
    finder.tabList:SetScript("OnClick", function() showChat(nil) end)

    ---------------- left: professions found ----------------
    local side = listPanel(finder)
    side:SetPoint("TOPLEFT", LEFT, -TOP)
    side:SetWidth(FSIDE_W)
    local services = listPanel(finder)            -- under it: what I offer
    services:SetPoint("BOTTOMLEFT", LEFT, BOT)
    services:SetWidth(FSIDE_W)
    side:SetPoint("BOTTOMLEFT", services, "TOPLEFT", 0, 2)
    finder.services = services
    fill(side, "BACKGROUND", 0, 0, 0, 0.15, 1)
    local lbl = text(makeHead(side, 27), "GameFontNormal")
    lbl:SetPoint("LEFT", 12, 0)
    finder.sideTitle = lbl
    finder.chips = {}
    for i = 1, FCHIPS do
        local ch = CreateFrame("Button", nil, side)
        ch:SetSize(FSIDE_W - 12, CHIP_H)
        ch:SetPoint("TOPLEFT", 6, -(32 + (i - 1) * (CHIP_H + 1)))
        ch.sel = CreateFrame("Frame", nil, ch)       -- selected: gold tint with a bar on the left, as in the conversations
        ch.sel:SetAllPoints()
        ch.sel:SetFrameLevel(ch:GetFrameLevel() or 1)
        fill(ch.sel, "BACKGROUND", 1, 0.82, 0, 0.14)
        local bar = ch.sel:CreateTexture(nil, "ARTWORK")
        bar:SetColorTexture(1, 0.82, 0, 0.9)
        bar:SetPoint("TOPLEFT"); bar:SetPoint("BOTTOMLEFT"); bar:SetWidth(2)
        ch.sel:Hide()
        fill(ch, "HIGHLIGHT", 1, 1, 1, 0.07)
        ch.n = text(ch, "GameFontHighlightSmall", "RIGHT")
        ch.n:SetPoint("RIGHT", -8, 0)
        ch.label = text(ch, "GameFontHighlight")
        ch.icon = ch:CreateTexture(nil, "ARTWORK")
        ch.icon:SetSize(18, 18)
        ch.icon:SetPoint("LEFT", 8, 0)
        ch.label:SetPoint("LEFT", 33, 0)
        ch.label:SetPoint("RIGHT", ch.n, "LEFT", -4, 0)
        ch.label:SetWordWrap(false)
        ch:SetScript("OnClick", function(self)
            fProf = self.def and self.def.key or nil
            fOffset = 0
            renderFinder()
        end)
        ch:Hide()
        finder.chips[i] = ch
    end

    -- conversations: icon of their profession, name, hour and last message, unread ones
    finder.convs = {}
    for i = 1, 11 do
        local b = CreateFrame("Button", nil, side)
        b:SetSize(FSIDE_W - 12, CHAT_ROW)
        b:SetPoint("TOPLEFT", 6, -(32 + (i - 1) * (CHAT_ROW + 2)))
        fill(b, "BACKGROUND", 0, 0, 0, 0.25)
        b.sel = fill(b, "BACKGROUND", 1, 0.82, 0, 0.14, 1)
        fill(b, "HIGHLIGHT", 1, 1, 1, 0.07)
        b.bar = b:CreateTexture(nil, "ARTWORK")
        b.bar:SetColorTexture(1, 0.82, 0, 0.9)
        b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(2)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(28, 28)
        b.icon:SetPoint("LEFT", 8, 0)
        b.time = text(b, "GameFontDisableSmall", "RIGHT")
        b.time:SetPoint("TOPRIGHT", -6, -7)
        b.name = text(b, "GameFontNormal")
        b.name:SetPoint("TOPLEFT", 43, -6)
        b.name:SetPoint("RIGHT", b.time, "LEFT", -4, 0)
        b.name:SetWordWrap(false)
        b.badge = b:CreateTexture(nil, "ARTWORK")
        b.badge:SetColorTexture(0.75, 0.1, 0.08, 1)
        b.badge:SetSize(20, 14)
        b.badge:SetPoint("BOTTOMRIGHT", -6, 6)
        b.count = text(b, "GameFontHighlightSmall", "CENTER", "OVERLAY")
        b.count:SetPoint("CENTER", b.badge)
        b.last = text(b, "GameFontHighlightSmall")
        b.last:SetPoint("BOTTOMLEFT", 43, 7)
        b.last:SetPoint("RIGHT", b.badge, "LEFT", -4, 0)
        b.last:SetWordWrap(false)
        b:SetScript("OnClick", function(self) if self.chat then showChat(self.chat) end end)
        b:Hide()
        finder.convs[i] = b
    end

    -- my professions, to tick the ones I offer; under them, whether I am in the list and the button to enter or leave
    fill(services, "BACKGROUND", 0, 0, 0, 0.15, 1)
    local shead = makeHead(services, 27)
    local stitle = text(shead, "GameFontNormal")
    stitle:SetPoint("LEFT", 12, 0)
    stitle:SetText(T.FOFFER)
    finder.openK = text(services, "GameFontDisableSmall")
    finder.openK:SetPoint("TOPLEFT", 12, -34)
    finder.openK:SetWidth(FSIDE_W - 24)
    finder.openK:SetText(T.FOPENK)
    finder.work = makeButton(services, FSIDE_W - 20, 22, T.FJOIN)
    finder.work:SetPoint("BOTTOM", 0, 9)
    finder.work:SetScript("OnClick", function() ns.SetListed(not ns.Listed()); renderFinder() end)
    finder.meTint = fill(services, "BACKGROUND", 0.3, 0.9, 0.4, 0.07, 2)      -- green while others can see me
    finder.meTint:Hide()
    finder.me = text(shead, "GameFontNormalSmall", "RIGHT")
    finder.me:SetPoint("RIGHT", -10, 0)
    finder.offers = {}
    for i = 1, FOFFERS do
        local b = CreateFrame("Button", nil, services)
        b:SetSize(FSIDE_W - 16, 24)
        b:SetPoint("TOPLEFT", 8, -(32 + (i - 1) * 24))
        fill(b, "HIGHLIGHT", 1, 1, 1, 0.08)
        b.box = tpl("CheckButton", nil, b, "UICheckButtonTemplate")
        if not b.box then
            b.box = CreateFrame("CheckButton", nil, b)
            b.box:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
            b.box:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
        end
        b.box:SetSize(20, 20)
        b.box:SetPoint("LEFT", 0, 0)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(16, 16)
        b.icon:SetPoint("LEFT", 25, 0)
        b.level = text(b, "GameFontDisableSmall", "RIGHT")
        b.level:SetPoint("RIGHT", -6, 0)
        b.label = text(b, "GameFontHighlight")
        b.label:SetPoint("LEFT", 48, 0)
        b.label:SetPoint("RIGHT", b.level, "LEFT", -4, 0)
        b.label:SetWordWrap(false)
        local function toggle() if b.id then ns.ToggleOffer(b.id); renderFinder() end end   -- redrawn from what is saved
        b:SetScript("OnClick", toggle)
        b.box:SetScript("OnClick", toggle)
        b:Hide()
        finder.offers[i] = b
    end

    ---------------- right: status line and crafters; mouse wheel or bar to see more ----------------
    local area = listPanel(finder)
    area:SetPoint("TOPLEFT", FX, -TOP)
    area:SetSize(FW, H - TOP - BOT)
    finder.area = area
    fill(area, "BACKGROUND", 0, 0, 0, 0.25, 1)
    local top = makeHead(area, CHAT_HEAD)
    finder.status = text(top, "GameFontNormalLarge")
    finder.status:SetPoint("TOPLEFT", 14, -8)
    finder.status:SetWidth(FW - 28)
    finder.status:SetWordWrap(false)
    finder.summary = text(top, "GameFontHighlightSmall")
    finder.summary:SetPoint("BOTTOMLEFT", 14, 7)
    finder.summary:SetTextColor(0.75, 0.72, 0.65)
    finder.track = CreateFrame("Button", nil, area)
    finder.track:SetSize(10, FAREA_H)
    finder.track:SetPoint("TOPRIGHT", -4, -FHEAD)
    local trackTex = finder.track:CreateTexture(nil, "BACKGROUND")
    trackTex:SetPoint("TOP"); trackTex:SetPoint("BOTTOM"); trackTex:SetWidth(8)
    if not atlas(trackTex, "minimal-scrollbar-track-middle") then trackTex:SetColorTexture(0, 0, 0, 0.4) end
    finder.thumb = CreateFrame("Frame", nil, finder.track)
    finder.thumb:SetSize(8, 40)
    finder.thumb:SetPoint("TOP")
    local thumbTex = finder.thumb:CreateTexture(nil, "ARTWORK")
    thumbTex:SetAllPoints()
    if not atlas(thumbTex, "minimal-scrollbar-thumb-middle") then thumbTex:SetColorTexture(0.6, 0.6, 0.6, 0.8) end
    -- click on the bar: jumps to that position (if the client gives the cursor); down otherwise
    finder.track:SetScript("OnClick", function(self)
        local n, page = finder.count or 0, finder.page or FROWS
        if n <= page then return end
        local frac
        if GetCursorPosition and self.GetTop and self.GetEffectiveScale then
            local ok, _, y = pcall(GetCursorPosition)
            local top, sc, h = self:GetTop(), self:GetEffectiveScale(), self:GetHeight()
            if ok and y and type(top) == "number" and type(sc) == "number" and sc > 0 and type(h) == "number" and h > 0 then
                frac = (top - y / sc) / h
            end
        end
        if frac then fOffset = math.floor(math.max(0, math.min(1, frac)) * (n - page) + 0.5)
        else fOffset = fOffset + page end
        renderFinder()
    end)
    -- a card per crafter of the list: name, Whisper and their professions (icon and level; click = recipes)
    finder.cards = {}
    for i = 1, FCARDS do
        local card = makeBox("Frame", area, { 0.07, 0.055, 0.04, 0.9 }, { 0.45, 0.36, 0.2, 0.9 })
        card:SetSize(FROW_W, CARD_H)
        card:SetPoint("TOPLEFT", 6, -(FHEAD + (i - 1) * CARD_STEP))
        fill(card, "HIGHLIGHT", 1, 0.82, 0, 0.05)
        local slot = makeBox("Frame", card, { 0, 0, 0, 0.8 }, { 0.7, 0.56, 0.28, 1 })
        slot:SetSize(46, 46)
        slot:SetPoint("LEFT", 7, 0)
        card.icon = slot:CreateTexture(nil, "ARTWORK")
        card.icon:SetPoint("TOPLEFT", 4, -4); card.icon:SetPoint("BOTTOMRIGHT", -4, 4)
        card.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local dot = card:CreateTexture(nil, "ARTWORK")
        dot:SetTexture(ONLINE)
        dot:SetSize(14, 14); dot:SetPoint("TOPLEFT", 59, -9)
        card.dot = dot
        card.whisper = makeButton(card, 90, 24, T.WHISPER)
        card.whisper:SetPoint("RIGHT", -10, 0)
        card.view = makeButton(card, 90, 24, T.FRECS)
        card.view:SetPoint("RIGHT", card.whisper, "LEFT", -6, 0)
        card.view:SetScript("OnClick", function() if card.top then ns.OpenCrafter(card.top) end end)
        card.whisper:SetScript("OnClick", function() if card.res then whisperTo(card.res) end end)
        card.realm = text(card, "GameFontNormalSmall", "RIGHT")
        card.realm:SetPoint("TOPRIGHT", -212, -11)
        card.name = text(card, "GameFontNormal")
        card.name:SetPoint("TOPLEFT", 76, -9)
        card.name:SetPoint("RIGHT", card.realm, "LEFT", -6, 0)
        card.name:SetWordWrap(false)
        card.profs = {}
        for k = 1, CARD_PROFS do
            local b = makeProfButton(card)
            b:SetPoint("BOTTOMLEFT", 57 + (k - 1) * CARD_PROF_W, 6)
            card.profs[k] = b
        end
        card:Hide()
        finder.cards[i] = card
    end
    finder.rows = {}
    for i = 1, FMAXROWS do
        local row = CreateFrame("Button", nil, area)
        row:SetSize(FROW_W, FROW_ITEM_H)
        -- recipe heading, like the categories of the game's list
        row.hbg = fill(row, "BACKGROUND", 1, 0.82, 0, 0.08)
        row.bg = fill(row, "BACKGROUND", 0, 0, 0, 0.3)
        row.rule = row:CreateTexture(nil, "BORDER")
        row.rule:SetColorTexture(1, 0.82, 0, 0.3)
        row.rule:SetPoint("BOTTOMLEFT"); row.rule:SetPoint("BOTTOMRIGHT"); row.rule:SetHeight(1)
        row.hn = text(row, "GameFontHighlightSmall", "RIGHT")
        row.hn:SetPoint("RIGHT", -8, 0)
        row.hname = text(row, "GameFontNormal")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", 4, 0)
        row.hname:SetPoint("LEFT", 30, 0)
        row.hname:SetPoint("RIGHT", row.hn, "LEFT", -6, 0)
        row.hname:SetWordWrap(false)
        -- crafter: online icon, name, details under it, Whisper and View recipes
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        row.hl:SetTexture(HL_ROW)
        row.hl:SetBlendMode("ADD")
        row.hl:SetAlpha(0.25)
        row.hl:SetAllPoints()
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetTexture(ONLINE)
        row.dot:SetSize(14, 14); row.dot:SetPoint("TOPLEFT", 8, -3)
        row.view = makeButton(row, 80, 20, T.FVIEW)
        row.view:SetPoint("RIGHT", -6, 0)
        row.whisper = makeButton(row, 80, 20, T.WHISPER)
        row.whisper:SetPoint("RIGHT", row.view, "LEFT", -4, 0)
        row.name = text(row, "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 26, -4)
        row.name:SetPoint("RIGHT", row.whisper, "LEFT", -6, 0)
        row.name:SetWordWrap(false)
        row.info = text(row, "GameFontDisableSmall")
        row.info:SetPoint("BOTTOMLEFT", 26, 4)
        row.info:SetPoint("RIGHT", row.whisper, "LEFT", -6, 0)
        row.info:SetWordWrap(false)
        row.whisper:SetScript("OnClick", function() if row.res then whisperTo(row.res) end end)
        local function open() if row.res then ns.OpenCrafter(row.res) end end
        row.view:SetScript("OnClick", open)
        row:SetScript("OnClick", open)
        row:Hide()
        finder.rows[i] = row
    end
    finder.foot = text(area, "GameFontDisableSmall", "CENTER")
    finder.foot:SetPoint("BOTTOM", 0, 12)
    finder.foot:SetText(T.FFOOT)
    finder.emptyIcon = area:CreateTexture(nil, "ARTWORK")
    finder.emptyIcon:SetTexture(ADDON_ICON)
    finder.emptyIcon:SetSize(56, 56)
    finder.emptyIcon:SetPoint("TOP", 0, -90)
    finder.emptyIcon:SetAlpha(0.8)
    finder.empty = text(area, "GameFontHighlight", "CENTER")
    finder.empty:SetPoint("TOP", 0, -162)
    finder.empty:SetWidth(FW - 80)
    ---------------- right, instead of the list: a conversation ----------------
    local chat = listPanel(finder)
    chat:SetPoint("TOPLEFT", FX, -TOP)
    chat:SetSize(FW, H - TOP - BOT)
    chat:Hide()
    finder.chat = chat
    -- header: who, and the professions they offer
    fill(chat, "BACKGROUND", 0, 0, 0, 0.15, 1)
    local head = makeHead(chat, CHAT_HEAD)
    chat.name = text(head, "GameFontNormalLarge")
    chat.name:SetPoint("TOPLEFT", 14, -8)
    chat.name:SetWidth(FW - 200)
    chat.name:SetWordWrap(false)
    chat.realm = text(head, "GameFontNormalSmall")
    chat.realm:SetPoint("BOTTOMLEFT", 14, 7)
    chat.realm:SetTextColor(1, 0.65, 0.2)
    chat.profs = {}
    for k = 1, CARD_PROFS do
        local b = makeProfButton(head)
        b:SetSize(26, 26)
        b.icon:SetSize(22, 22)
        b:SetPoint("RIGHT", -8 - (k - 1) * 28, 0)
        chat.profs[k] = b
    end
    -- messages
    chat.back = CreateFrame("Frame", nil, chat)
    chat.back:SetPoint("TOPLEFT", 0, -CHAT_HEAD)
    chat.back:SetPoint("BOTTOMRIGHT", 0, 44)
    fill(chat.back, "BACKGROUND", 0, 0, 0, 0.3)
    chat.bubbles = {}
    for i = 1, BUBBLES do
        local b = makeBox("Frame", chat.back, { 0, 0, 0, 0 }, { 0, 0, 0, 0 })
        b.text = text(b, "GameFontHighlight")
        b.text:SetPoint("TOPLEFT", 9, -7)
        b.hour = text(b, "GameFontDisableSmall")
        b.retry = CreateFrame("Button", nil, b)
        b.retry:SetHeight(15)
        b.retry:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", -2, -1)
        b.retry.label = text(b.retry, "GameFontNormalSmall", "RIGHT")
        b.retry.label:SetPoint("RIGHT")
        b.retry.label:SetTextColor(1, 0.45, 0.35)
        b.retry:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 0.82, 0) end)
        b.retry:SetScript("OnLeave", function(self) self.label:SetTextColor(1, 0.45, 0.35) end)
        b.retry:Hide()
        b:SetHyperlinksEnabled(true)          -- item links in a message work as in the chat
        b:SetScript("OnHyperlinkClick", function(_, link, txt, button)
            if SetItemRef then ns.SecureCall(SetItemRef, link, txt, button) end
        end)
        b:Hide()
        chat.bubbles[i] = b
    end
    local function deliver(msg, again) return chatting ~= nil and ns.ChatSend(chatting, msg, again) end
    for _, b in ipairs(chat.bubbles) do
        b.retry:SetScript("OnClick", function() if b.line and b.line.state == "failed" then deliver(b.line.text, b.line) end end)
    end
    chat:EnableMouseWheel(true)
    chat:SetScript("OnMouseWheel", function(_, delta)
        chat.off = (chat.off or 0) + delta * 2
        if chatting then renderChat() end
    end)
    -- answer
    chat.send = makeButton(chat, 90, 26, T.CHATSEND)
    chat.send:SetPoint("BOTTOMRIGHT", -8, 9)
    local field = makeBox("Frame", chat, { 0, 0, 0, 0.75 }, { 0.5, 0.42, 0.28, 1 })
    field:SetPoint("BOTTOMLEFT", 8, 8)
    field:SetPoint("RIGHT", chat.send, "LEFT", -6, 0)
    field:SetHeight(28)
    local input = CreateFrame("EditBox", "CrossRealmCraftersChatBox", field)
    if _G.ChatFontNormal then input:SetFontObject(_G.ChatFontNormal) end
    input:SetAutoFocus(false)
    input:SetMaxBytes(240)                -- limit of a whisper, with its mark
    input:SetPoint("TOPLEFT", 9, -4)
    input:SetPoint("BOTTOMRIGHT", -9, 4)
    chat.hint = text(input, "GameFontDisable")
    chat.hint:SetPoint("LEFT", 1, 0)
    chat.hint:SetText(T.CHATPLACE)
    local function send()
        if deliver(input:GetText()) then input:SetText("") end
    end
    input:SetScript("OnTextChanged", function(self)
        local some = (self:GetText() or ""):find("%S") ~= nil
        chat.hint:SetShown((self:GetText() or "") == "")
        chat.send:SetEnabled(some)
    end)
    input:SetScript("OnEnterPressed", send)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    chat.send:SetScript("OnClick", send)
    chat.input, chat.field = input, field
    -- no conversations yet
    chat.noneIcon = chat:CreateTexture(nil, "ARTWORK")
    chat.noneIcon:SetTexture(ADDON_ICON)
    chat.noneIcon:SetSize(56, 56)
    chat.noneIcon:SetPoint("TOP", 0, -130)
    chat.noneIcon:SetAlpha(0.8)
    chat.none = text(chat, "GameFontHighlight", "CENTER")
    chat.none:SetPoint("TOP", 0, -202)
    chat.none:SetWidth(FW - 140)

    finder:SetScript("OnMouseWheel", function(_, delta) fOffset = fOffset - delta; renderFinder() end)
    finder.ready = true
end

function ns.FinderUpdate() if finder and finder:IsShown() then renderFinder() end end
function ns.FinderShown() return finder ~= nil and finder:IsShown() and true or false end

-- /cf, /cf search [text], the minimap button and "Back to search": opens the panel and, if there is text, searches
function ns.OpenFinder(txt)
    ns.UserOpen()
    if not frame then createFrame() end
    if not finder then createFinder() end
    if (txt or "") ~= "" then finder.edit:SetText(ns.CleanSearch and ns.CleanSearch(txt) or "") end
    finder:Show()
    frame:Show()
    frame:Raise()
    fOffset = 0
    ns.BoardAsk()
    finder.openedAt = GetTime()
    C_Timer.After(LOOK_TIME + 0.5, ns.FinderUpdate)
    renderFinder()
    if (txt or "") ~= "" then runSearch() return end
    -- somebody wrote while it was closed: straight to their conversation
    for _, c in ipairs(ns.Chats()) do
        if c.unread > 0 then showChat(c) break end
    end
end
-- opens the window in a conversation
function ns.OpenChat(c)
    ns.OpenFinder()
    if c then showChat(c) end
end
function ns.ToggleFinder()
    if ns.WindowShown() and ns.FinderShown() then frame:Hide() else ns.OpenFinder() end
end

--------------------------------------------------------------------------
-- Loading state: the window opens the instant you click, with an animated indicator,
-- the current step, the real chunk progress and, on failure, the error with "Retry".
-- Core.lua only calls ns.LoadStart / LoadStep / LoadProgress / LoadFail; ShowData replaces it
-- with the recipes in the same window.
--------------------------------------------------------------------------
local ld = {}            -- { status = "loading"|"error"|nil, target, prof, step, t0, cur, total, title, detail, onCancel, onRetry }
local loader
local TRACK_W = 300

-- Rule: if the user closes the window (X or Escape), NOTHING can open it again except a new click
-- on a link or /cf. Late or duplicate replies, retries and timers can only UPDATE an
-- already visible window. An opening permission (ns.UserOpen) is granted by the click, /cf and "Retry"; it is withdrawn on close.
local OPEN_GRACE = 40
local openUntil = 0
function ns.UserOpen() openUntil = GetTime() + OPEN_GRACE end
local function mayShow() return ns.WindowShown() or GetTime() <= openUntil end

local function stopLoad()
    ld.status = nil
    if loader then loader:Hide() end
end

local function renderLoad()
    if not (loader and ld.status) then return end
    local err = ld.status == "error"
    loader.title:SetText(err and ld.title or T.LOADING)
    loader.step:SetText(err and ld.detail or ld.step or "")
    loader.track:SetShown(not err)
    loader.cancel:SetShown(not err)
    loader.retry:SetShown(err)
    loader.close:SetShown(err)
    loader.sub:SetShown(not err)
    if err then return end
    if ld.total and ld.total > 0 then
        loader.sub:SetText(T.CHUNKS:format(ld.cur or 0, ld.total))
        loader.fill:SetWidth(math.max(1, TRACK_W * math.min(1, (ld.cur or 0) / ld.total)))
    else
        loader.sub:SetText(T.WAITING:format(math.max(0, math.floor(GetTime() - (ld.t0 or GetTime())))))
    end
end

local function loadSweep()
    if not (loader and ld.status == "loading") then return end
    loader.fill:ClearAllPoints()
    if ld.total and ld.total > 0 then
        loader.fill:SetPoint("LEFT")
    else
        -- moving bar: a segment bouncing from side to side
        local p = (GetTime() * 0.9) % 2
        if p > 1 then p = 2 - p end
        p = p * p * (3 - 2 * p)
        loader.fill:SetWidth(90)
        loader.fill:SetPoint("LEFT", p * (TRACK_W - 90), 0)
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
-- timers and replies are invalidated. Installed when the window is created.
function ns.InstallHide()
    frame:SetScript("OnShow", function() sound("UI_PROFESSIONS_WINDOW_OPEN") end)
    frame:SetScript("OnHide", function()
        sound("UI_PROFESSIONS_WINDOW_CLOSE")
        openUntil = 0
        state.fromFinder = false
        hideTip()
        -- closing the window closes the finder: replies arriving afterwards are ignored
        if ns.SearchCancel then pcall(ns.SearchCancel, "window closed (X or Escape)") end
        if finder then finder:Hide() end
        ns.LoadCancel()
        if ns.CancelRequest then pcall(ns.CancelRequest) end
    end)
end

local function createLoader()
    -- an opaque panel over the list and the detail (title and portrait keep showing who and what is being loaded)
    loader = CreateFrame("Frame", "CrossRealmCraftersLoader", frame.content)
    loader:SetPoint("TOPLEFT", LEFT, -TOP)
    loader:SetPoint("BOTTOMRIGHT", -4, BOT)
    loader:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
    loader:EnableMouse(true)
    fill(loader, "BACKGROUND", 0.05, 0.05, 0.06, 1, -8)
    loader.title = text(loader, "GameFontNormalLarge", "CENTER")
    loader.title:SetPoint("CENTER", 0, 110)
    loader.step = text(loader, "GameFontHighlight", "CENTER")
    loader.step:SetPoint("TOP", loader.title, "BOTTOM", 0, -12)
    loader.step:SetWidth(460)
    loader.track = CreateFrame("Frame", nil, loader)
    loader.track:SetSize(TRACK_W, 14)
    loader.track:SetPoint("CENTER", 0, 10)
    fill(loader.track, "BACKGROUND", 0, 0, 0, 0.8)
    loader.fill = loader.track:CreateTexture(nil, "ARTWORK")
    loader.fill:SetTexture(STATUSBAR)
    loader.fill:SetVertexColor(0.1, 0.3, 0.9)
    loader.fill:SetSize(90, 12)
    loader.fill:SetPoint("LEFT")
    loader.sub = text(loader, "GameFontDisableSmall", "CENTER")
    loader.sub:SetPoint("TOP", loader.track, "BOTTOM", 0, -12)
    loader.cancel = makeButton(loader, 112, 22, T.CANCEL)
    loader.cancel:SetPoint("CENTER", 0, -60)
    loader.cancel:SetScript("OnClick", function() ns.LoadCancel(); frame:Hide() end)
    loader.retry = makeButton(loader, 112, 22, T.RETRY)
    loader.retry:SetPoint("CENTER", -60, -60)
    loader.retry:SetScript("OnClick", function() if ld.onRetry then pcall(ld.onRetry) end end)
    loader.close = makeButton(loader, 112, 22, T.CLOSE)
    loader.close:SetPoint("CENTER", 60, -60)
    loader.close:SetScript("OnClick", function() stopLoad(); frame:Hide() end)
    loader:SetScript("OnUpdate", loadSweep)
    loader:Hide()
end

-- info = { target, prof, guid, skillLine, step, onCancel, onRetry }
function ns.LoadStart(info)
    ns.UserOpen()   -- clicking the link (or "Retry") is an opening requested by the user
    if not frame then createFrame() end
    if not loader then createLoader() end
    -- opened from the search or the list: there is a way back
    state.fromFinder = ns.FinderShown() or (state.fromFinder and ld.target == plain(info.target, 64)) or false
    if finder then finder:Hide() end
    ld = { status = "loading", target = plain(info.target, 64), prof = plain(info.prof, 60), step = info.step or "",
        t0 = GetTime(), onCancel = info.onCancel, onRetry = info.onRetry }
    state.data = nil
    setTitle(professionTitle(ld.prof, ld.target))
    setPortrait(professionIcon(info.skillLine))
    updateRank(nil)
    frame.notice:SetText("")
    frame.back:SetShown(state.fromFinder or ns.SearchState().status ~= "idle")
    loader:Show()
    frame:Show()
    frame:Raise()
    renderLoad()
end

function ns.LoadStep(t)
    if ld.status ~= "loading" then return end
    ld.step = t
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
function ns.HideWindow() if frame and frame:IsShown() then frame:Hide() end end
function ns.WindowShown() return frame ~= nil and frame:IsShown() and true or false end
function ns.LoadState()
    return { status = ld.status, target = ld.target, prof = ld.prof, step = ld.step, cur = ld.cur, total = ld.total,
        title = ld.title, detail = ld.detail, loader = loader }
end

--------------------------------------------------------------------------
-- Shows the recipes of another player
--------------------------------------------------------------------------
function ns.ShowData(sender, data)
    if not mayShow() then return false end
    if not frame then createFrame() end
    -- the texts drawn never carry "|" (colors, |H links, |T textures)
    data.name = plain(data.name, 60)
    data.notice = data.notice and plain(data.notice, 200) or nil
    -- fresh data of the profession already on screen (saved data is shown at once and refreshed when the owner
    -- answers): what the user was looking at is kept
    local old = state.data
    local same = old ~= nil and frame:IsShown() and state.owner == sender and old.name:lower() == data.name:lower()
    local wanted = same and state.selected and state.selected.id
    state.data, state.owner = data, sender
    if not same then
        state.collapsed, state.searchCollapsed, state.searchKey = {}, nil, nil
        state.diff, state.query = nil, ""
        CrossRealmCraftersSearchBox:SetText("")
    end
    state.selected = nil
    for _, r in ipairs(data.recipes) do
        if r.id == wanted then state.selected = r; break end
        -- otherwise the first one of the list
        if not state.selected or r.cat < state.selected.cat then state.selected = r end
    end
    -- the recipes replace the load in the same window (without closing or reopening it)
    ld.status = nil
    if loader then loader:Hide() end
    if finder and not same then finder:Hide() end
    if not ns.FinderShown() then showRecipesHeader() end
    updateRank(data)
    local bgName
    if Professions and Professions.GetProfessionBackgroundAtlas then
        local ok, a = pcall(Professions.GetProfessionBackgroundAtlas, { profession = professionEnum(data.id), professionName = data.name })
        bgName = ok and type(a) == "string" and a or nil
    end
    if not atlas(frame.detail.bg, bgName or "Professions-Recipe-Background") then frame.detail.bg:SetColorTexture(0, 0, 0, 0.35) end
    frame.notice:SetText(data.notice or "")
    frame.back:SetShown(state.fromFinder or ns.SearchState().status ~= "idle")
    frame:Show()
    if not same then frame:Raise() end
    rebuildList()
    updateDetail()
end

-- names, icons and qualities the client downloads later
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
pcall(ev.RegisterEvent, ev, "ITEM_DATA_LOAD_RESULT")
pcall(ev.RegisterEvent, ev, "SPELL_DATA_LOAD_RESULT")
local refreshQueued
ev:SetScript("OnEvent", function()
    if refreshQueued or not ns.WindowShown() or not state.selected then return end
    refreshQueued = true     -- they arrive in bursts: one redraw is enough
    C_Timer.After(0.1, function()
        refreshQueued = false
        if ns.WindowShown() and state.data and state.selected then updateDetail() end
    end)
end)
