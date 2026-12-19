-- CrossRealm Crafters: botón del minimapa. Sin librerías externas.
-- Clic izquierdo: abre/cierra el buscador de artesanos. Clic derecho: abre/cierra la ventana principal.
-- Arrastrar: mueve el botón alrededor del minimapa (ángulo guardado en CrafterFinderDB.minimap.angle).
-- /cf minimapa: muestra u oculta el botón (CrafterFinderDB.minimap.hide). Entrada también en el menú de addons si existe.
local ADDON, ns = ...

local es = false
do
    local ok, loc = pcall(GetLocale)
    es = ok and (loc == "esES" or loc == "esMX")
end
local T = es and {
    TITLE = "CrossRealm Crafters",
    LEFT = "Clic izquierdo: buscar artesanos",
    RIGHT = "Clic derecho: mis recetas (ventana principal)",
    DRAG = "Arrastrar: mover el botón",
    HIDE = "/cf minimapa: ocultar este botón",
    HIDDEN = "CrossRealm Crafters: botón del minimapa oculto (/cf minimapa para mostrarlo)",
    SHOWN = "CrossRealm Crafters: botón del minimapa visible",
} or {
    TITLE = "CrossRealm Crafters",
    LEFT = "Left-click: find crafters",
    RIGHT = "Right-click: my recipes (main window)",
    DRAG = "Drag: move the button",
    HIDE = "/cf minimap: hide this button",
    HIDDEN = "CrossRealm Crafters: minimap button hidden (/cf minimap to show it)",
    SHOWN = "CrossRealm Crafters: minimap button shown",
}

local ICON = "Interface\\Icons\\Trade_BlackSmithing" -- martillo y yunque; mismo icono en el menú de addons
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local button

local function cfg()
    if type(CrafterFinderDB) ~= "table" then return nil end
    if type(CrafterFinderDB.minimap) ~= "table" then CrafterFinderDB.minimap = {} end
    local m = CrafterFinderDB.minimap
    if type(m.angle) ~= "number" then m.angle = 225 end
    return m
end

local function place()
    local m = cfg()
    if not (button and m and Minimap) then return end
    local rad = math.rad(m.angle)
    local c, s = math.cos(rad), math.sin(rad)
    local r = (Minimap:GetWidth() or 140) / 2 + 5
    local x, y = c * r, s * r
    -- minimapas cuadrados (otros addons de interfaz): recortar a la esquina
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape ~= "ROUND" then
        local half = (Minimap:GetWidth() or 140) / 2 + 5
        local f = 1 / math.max(math.abs(c), math.abs(s), 0.0001)
        x, y = math.max(-half, math.min(half, c * r * f)), math.max(-half, math.min(half, s * r * f))
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function onDragUpdate()
    local m = cfg()
    if not (m and Minimap) then return end
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local sc = Minimap:GetEffectiveScale()
    if not (mx and cx and sc and sc > 0) then return end
    m.angle = math.deg(atan2(cy / sc - my, cx / sc - mx)) % 360
    place()
end

local function showTooltip(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(T.TITLE, 1, 0.82, 0)
    GameTooltip:AddLine(T.LEFT, 1, 1, 1)
    GameTooltip:AddLine(T.RIGHT, 1, 1, 1)
    GameTooltip:AddLine(T.DRAG, 0.7, 0.7, 0.7)
    GameTooltip:AddLine(T.HIDE, 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function click(mouse)
    if mouse == "RightButton" then
        if ns.ToggleMain then pcall(ns.ToggleMain) end
    else
        if ns.ToggleFinder then pcall(ns.ToggleFinder) end
    end
end
ns.MinimapClick = click

local function create()
    if button or not Minimap then return end
    button = CreateFrame("Button", "CrafterFinderMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:SetPoint("TOPLEFT", 7, -6)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")
    button:SetScript("OnClick", function(_, mouse) click(mouse) end)
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", onDragUpdate) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    place()
end

function ns.MinimapRefresh()
    local m = cfg()
    if not m then return end
    if m.hide then
        if button then button:Hide() end
    else
        create()
        if button then button:Show(); place() end
    end
end

-- /cf minimapa
function ns.MinimapToggle()
    local m = cfg()
    if not m then return nil end
    m.hide = not m.hide
    ns.MinimapRefresh()
    return not m.hide
end
function ns.MinimapMessage(visible) return visible and T.SHOWN or T.HIDDEN end

function ns.MinimapInit()
    ns.MinimapRefresh()
    -- menú de addons del cliente (AddonCompartment), si existe
    if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
        pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
            text = T.TITLE,
            icon = ICON,
            notCheckable = true,
            registerForAnyClick = true,
            func = function(_, data, _, _, mouse)
                -- según la versión del cliente el botón llega como 5.º argumento o en data.buttonName
                if type(mouse) ~= "string" and type(data) == "table" then mouse = data.buttonName end
                click(mouse)
            end,
            funcOnEnter = function(self) showTooltip(self) end,
            funcOnLeave = function() if GameTooltip then GameTooltip:Hide() end end,
        })
    end
end
