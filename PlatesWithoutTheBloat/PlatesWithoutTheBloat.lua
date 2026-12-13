-- PlatesWithoutTheBloat
-- Name über dem Lebensbalken, Klassen-Icon neben dem Level, eigene Lebensanzeige
-- und Debuffs über dem Namen. Alles andere an den Nameplates bleibt wie es ist.
-- /pwtb        -> Einstellungen öffnen
-- /pwtb minimap -> Minimap-Symbol ein/aus

local ADDON = ...
local TITLE = "PlatesWithoutTheBloat"

-- Sprache: Deutsch, wenn das Spiel auf Deutsch läuft, sonst Englisch.
-- Alle Texte stehen auf Deutsch im Code, die englische Übersetzung liegt in EN (weiter unten in Locale.lua).
local IS_DE = (GetLocale() == "deDE")
PlatesWithoutTheBloat_EN = PlatesWithoutTheBloat_EN or {}
local function L(s)
    if IS_DE or type(s) ~= "string" then return s end
    return PlatesWithoutTheBloat_EN[s] or s
end

local DEFAULTS = {
    -- Name
    nameSize   = 16,
    nameY      = 1,
    whiteNames = true,
    -- Klassen-Icon
    iconSize   = 31,
    iconX      = 0,
    iconY      = 0,
    iconShape  = "rounded",   -- square, rounded, circle
    -- Lebensanzeige
    healthMode = "percent",  -- blizzard, off, current, short, percent, curpct, curmax, missing
    healthPos  = "CENTER",     -- LEFT, CENTER, RIGHT
    healthSize = 14,
    healthX    = 11,
    healthY    = 0,
    -- Debuffs (eigene Anzeige über dem Namen)
    ownDebuffs  = true,
    debuffSize  = 27,
    debuffMax   = 6,
    debuffY     = 2,
    -- Gegner-Buffs (links neben dem Balken)
    buffMode    = "dispel",   -- off, dispel, all
    buffMax     = 3,
    buffSize    = 28,
    buffX       = 4,
    buffY       = -4,
    -- Restzeit-Anzeige auf den Symbolen
    debuffTimer = "edge",     -- both, numbers, swipe, edge, none
    buffTimer   = "numbers",
    -- Notlösung, falls die Aura-Anzeige nicht verfügbar ist
    nameLift    = "cast",     -- always, target, cast, off
    debuffSpace = 18,
    -- Level-Box
    ownLevel    = true,       -- eigene Level-Box statt Blizzards (frei platzierbar)
    levelGap    = 0,
    levelSize   = 24,
    levelY      = 0,
    levelFont   = 13,         -- Schriftgröße der Level-Zahl
    levelAlign  = "CENTER",   -- LEFT, CENTER, RIGHT
    levelOutline = "OUTLINE", -- "", OUTLINE, THICKOUTLINE
    levelElite  = true,       -- Elite/Rar an der Level-Box zeigen
    -- Zielmarkierung (Totenkopf, Stern ...)
    markerMove  = true,       -- rechts neben das Klassen-Icon setzen
    markerGap   = 2,
    markerSize  = 16,
    -- Glow um die Level-Box beim angeklickten Ziel (0-100)
    levelGlow   = 100,
    -- Zauberleiste der Gegner (unter dem Balken)
    ownCast     = true,
    castWidth   = 168,          -- 0 = so breit wie der Lebensbalken
    castHeight  = 26,
    castGap     = 3,          -- Abstand unter dem Balken
    castX       = 16,          -- seitlich verschieben
    castFont    = 18,
    castIcon    = true,
    castWarn    = "both", -- wann die Leiste blinkt: important, me, both, all, off
    previewBlink = false,     -- in der Vorschau blinken lassen (stört sonst)
    castGrayNoKick = true,    -- Leiste grau, wenn der Zauber nicht unterbrechbar ist
}

local CAST_WARN = {
    { "important", "Wichtige Zauber" },
    { "me",        "Zauber auf mich" },
    { "both",      "Wichtig oder auf mich" },
    { "all",       "Jeder Zauber" },
    { "off",       "Nie" },
}

local LEVEL_ALIGN = {
    { "LEFT", "Links" }, { "CENTER", "Mitte" }, { "RIGHT", "Rechts" },
}
local LEVEL_OUTLINE = {
    { "",             "Dünn (ohne Rand)" },
    { "OUTLINE",      "Normal" },
    { "THICKOUTLINE", "Dick" },
}

local TIMER_STYLES = {
    { "both",    "Zirkel + Sekunden" },
    { "numbers", "Nur Sekunden" },
    { "swipe",   "Nur grauer Zirkel" },
    { "edge",    "Zirkel mit Leuchtkante" },
    { "none",    "Keine Anzeige" },
}

local ALLY_BUFF_MODES = {
    { "off",      "Aus" },
    { "mine",     "Nur meine" },
    { "all",      "Alle" },
    { "blizzard", "Wie Blizzard" },
}

local BUFF_MODES = {
    { "dispel", "Nur bannbare" },
    { "all",    "Alle" },
    { "off",    "Aus" },
}

-- Blizzards Aura-Container: das Spiel wählt, sortiert und zeichnet die Auren selbst.
-- So funktioniert es auch im Kampf, obwohl Addons die Auren nicht lesen dürfen.
local CONTAINER_OK = C_XMLUtil and C_XMLUtil.GetTemplateInfo
    and C_XMLUtil.GetTemplateInfo("CustomAuraContainerTemplate") and true or false

local ICON_SHAPES = {
    { "square",  "Eckig" },
    { "rounded", "Leicht abgerundet" },
    { "circle",  "Rund" },
}
-- Masken aus dem Spiel: abgerundetes Quadrat (wie Zauber-Icons) und Kreis
local SHAPE_MASKS = {
    rounded = "Interface\\Common\\common-iconmask",
    circle  = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
}

local HEALTH_MODES = {
    { "blizzard", "Wie Blizzard" },
    { "off",      "Aus" },
    { "current",  "Aktuell (6,598)" },
    { "short",    "Kurz (6.6K)" },
    { "percent",  "Prozent (88%)" },
    { "curpct",   "Aktuell + %" },
    { "curmax",   "Aktuell / Max" },
    { "missing",  "Fehlend (-902)" },
}
local HEALTH_POS = {
    { "LEFT", "Links" }, { "CENTER", "Mitte" }, { "RIGHT", "Rechts" },
}

local db
local StyleLevelText -- weiter unten definiert

-- Werte, die es zweimal gibt: für angeklickte Ziele und für alle anderen.
-- Angeklickte Nameplates werden größer dargestellt, deshalb passen dort andere Abstände.
local STATE_KEYS = { nameSize = true, nameY = true, iconSize = true, iconX = true, iconY = true,
                     iconShape = true, levelGap = true, levelSize = true, levelY = true, levelFont = true, markerGap = true, markerSize = true,
                     castWidth = true, castHeight = true, castGap = true, castX = true, castFont = true }
local editState = "normal" -- welcher Satz gerade im Fenster bearbeitet wird

-- Standardwerte getrennt für Normal und angeklicktes Ziel
local STATE_DEFAULTS = {
    normal = { nameSize = 16, nameY = 1, iconSize = 31, iconX = 0, iconY = 0, iconShape = "rounded",
               levelGap = 0, levelSize = 24, levelY = 0, levelFont = 13, markerGap = 2, markerSize = 16,
               castWidth = 168, castHeight = 26, castGap = 3, castX = 16, castFont = 18 },
    target = { nameSize = 16, nameY = 1, iconSize = 36, iconX = 1, iconY = -1, iconShape = "circle",
               levelGap = 2, levelSize = 27, levelY = 1, levelFont = 12, markerGap = 2, markerSize = 16,
               castWidth = 168, castHeight = 26, castGap = 3, castX = 16, castFont = 18 },
}

local function StateOf(unit)
    return (unit and UnitIsUnit(unit, "target")) and "target" or "normal"
end

-- Wert lesen: V("iconX", "target")
local function V(key, state)
    if STATE_KEYS[key] then return db[state or "normal"][key] end
    return db[key]
end

-- Buff-Werte gibt es getrennt für Gegner und Verbündete
local SIDE_KEYS = { buffMode = true, buffMax = true, buffSize = true, buffX = true, buffY = true, buffTimer = true }
local SIDE_DEFAULTS = {
    enemy = { buffMode = "dispel", buffMax = 3, buffSize = 28, buffX = 4, buffY = -4, buffTimer = "numbers" },
    ally  = { buffMode = "mine",   buffMax = 3, buffSize = 16, buffX = 4, buffY = 0,  buffTimer = "both" },
}
local editSide = "enemy" -- welche Seite gerade im Fenster bearbeitet wird

local function SideOf(unit)
    return (unit and UnitCanAttack("player", unit)) and "enemy" or "ally"
end

-- Buff-Wert lesen: VS("buffY", "ally")
local function VS(key, side) return db.sides[side][key] end

-- Für das Einstellungsfenster: liest und schreibt immer den gerade gewählten Satz
local function Get(key)
    if SIDE_KEYS[key] then return VS(key, editSide) end
    return V(key, editState)
end
-- Einstellungen, die erst nach einem Neuladen der Oberfläche ganz greifen
local RELOAD_KEYS = { whiteNames = true }
local panel

-- Fenster nur dann in die ESC-Liste aufnehmen, wenn kein Ziel anvisiert ist
function TSNUpdateEscape()
    local name = "PlatesWithoutTheBloatOptions"
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == name then table.remove(UISpecialFrames, i) end
    end
    if not UnitExists("target") then tinsert(UISpecialFrames, name) end
end
local function Set(key, value)
    if SIDE_KEYS[key] then
        db.sides[editSide][key] = value
    elseif STATE_KEYS[key] then
        db[editState][key] = value
    else
        db[key] = value
    end
    if RELOAD_KEYS[key] and panel and panel.NeedReload then panel.NeedReload() end
    -- einmal etwas eingestellt: Fenster öffnet sich beim Einloggen nicht mehr von selbst
    if PlatesWithoutTheBloatDB then PlatesWithoutTheBloatDB.edited = true end
end

------------------------------------------------------------------------
-- Klassen-Icons
------------------------------------------------------------------------

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
                  "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
local COORDS = CLASS_ICON_TCOORDS or {
    WARRIOR = {0, 0.25, 0, 0.25},       MAGE    = {0.25, 0.49609375, 0, 0.25},
    ROGUE   = {0.49609375, 0.7421875, 0, 0.25}, DRUID = {0.7421875, 0.98828125, 0, 0.25},
    HUNTER  = {0, 0.25, 0.25, 0.5},     SHAMAN  = {0.25, 0.49609375, 0.25, 0.5},
    PRIEST  = {0.49609375, 0.7421875, 0.25, 0.5}, WARLOCK = {0.7421875, 0.98828125, 0.25, 0.5},
    PALADIN = {0, 0.25, 0.5, 0.75},
}

local function SetClassIcon(tex, class)
    local atlas = "classicon-" .. class:lower()
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetAtlas(atlas)
        return "Atlas"
    elseif COORDS[class] then
        tex:SetTexture(CLASS_ICONS)
        tex:SetTexCoord(unpack(COORDS[class]))
        return "Bild"
    end
end

------------------------------------------------------------------------
-- Lebenstext (im Kampf sind die Werte "geheim": wir dürfen sie anzeigen,
-- aber nicht damit rechnen. Deshalb nur SetFormattedText und pcall.)
------------------------------------------------------------------------

local function Pretty(fn, v)
    if not fn then return v end
    local ok, r = pcall(fn, v)
    return ok and r or v
end

local function Percent(unit, cur, max)
    if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        return UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
    end
    return cur / max * 100 -- klappt nur außerhalb vom Kampf
end

-- Schreibt den Text ins FontString. true = hat geklappt
local function WriteHealth(fs, mode, unit, cur, max, missing, pct)
    return pcall(function()
        if mode == "current" then
            fs:SetFormattedText("%s", Pretty(BreakUpLargeNumbers, cur))
        elseif mode == "short" then
            fs:SetFormattedText("%s", Pretty(AbbreviateNumbers or AbbreviateLargeNumbers, cur))
        elseif mode == "percent" then
            fs:SetFormattedText("%.0f%%", pct)
        elseif mode == "curpct" then
            fs:SetFormattedText("%s  %.0f%%", Pretty(BreakUpLargeNumbers, cur), pct)
        elseif mode == "curmax" then
            fs:SetFormattedText("%s / %s", Pretty(BreakUpLargeNumbers, cur), Pretty(BreakUpLargeNumbers, max))
        elseif mode == "missing" then
            fs:SetFormattedText("-%s", Pretty(BreakUpLargeNumbers, missing))
        else
            fs:SetText("")
        end
    end)
end

local function StyleHealthText(fs, bar)
    local font = fs:GetFont() or STANDARD_TEXT_FONT
    fs:SetFont(font, db.healthSize, "OUTLINE")
    fs:ClearAllPoints()
    fs:SetPoint(db.healthPos, bar, db.healthPos, db.healthX, db.healthY)
    fs:SetJustifyH(db.healthPos)
end

-- Blizzards eigenen Lebenstext ein- oder ausblenden
local function SetBlizzardHealthTextVisible(bar, visible)
    local function apply(...)
        for i = 1, select("#", ...) do
            local r = select(i, ...)
            if r and r.GetObjectType and r:GetObjectType() == "FontString" then
                pcall(r.SetAlpha, r, visible and 1 or 0)
            end
        end
    end
    apply(bar:GetRegions())
    for _, child in ipairs({ bar:GetChildren() }) do
        apply(child:GetRegions())
    end
end

local function UpdateHealth(uf, unit)
    local bar = uf.healthBar
    if not bar then return end

    if not uf.TSNText then
        -- direkt am UnitFrame, damit der Text mitwächst, wenn das Ziel größer dargestellt wird
        local holder = CreateFrame("Frame", nil, uf)
        holder:SetFrameLevel(bar:GetFrameLevel() + 10)
        holder:SetAllPoints(bar)
        uf.TSNText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    end
    local fs = uf.TSNText

    if db.healthMode == "blizzard" then
        fs:Hide()
        SetBlizzardHealthTextVisible(bar, true)
        return
    end

    StyleHealthText(fs, bar)
    local cur, max, missing = UnitHealth(unit), UnitHealthMax(unit), UnitHealthMissing and UnitHealthMissing(unit)
    local okPct, pct = pcall(Percent, unit, cur, max)
    local ok = WriteHealth(fs, db.healthMode, unit, cur, max, missing, okPct and pct or 0)

    if ok then
        fs:Show()
        SetBlizzardHealthTextVisible(bar, false)
    else
        -- Spiel lässt es gerade nicht zu -> Blizzards Text zeigen statt gar nichts
        fs:Hide()
        SetBlizzardHealthTextVisible(bar, true)
    end
end

------------------------------------------------------------------------
-- Name, Icon, Debuffs
------------------------------------------------------------------------

-- Abstand Name -> Balken, inklusive Platz für die Debuffs
local NAME_LIFT = {
    { "cast",   "Nach meinem Debuff" },
    { "target", "Ziel im Kampf" },
    { "always", "Immer" },
    { "off",    "Nie" },
}

-- Deine Debuffs und wie lange sie halten (Sekunden).
-- Erkannt wird über den Zaubernamen, deutsch und englisch.
local DEBUFF_SPELLS = {
    ["Flame Shock"] = 12, ["Flammenschock"] = 12,
    ["Frost Shock"] = 8,  ["Frostschock"]   = 8,
}

-- Soll der Name auf dieser Nameplate gerade über die Debuffs?
local function OwnDebuffsActive()
    return CONTAINER_OK and db.ownDebuffs
end

local function Lifted(uf, unit)
    -- mit eigener Debuff-Anzeige liegen die Debuffs schon über dem Namen
    if OwnDebuffsActive() then return false end
    local mode = db.nameLift
    if mode == "always" then return true end
    if mode == "off" or not uf or not unit then return false end
    if mode == "target" then
        return InCombatLockdown() and UnitIsUnit(unit, "target")
    end
    -- "cast": solange dein Debuff laut Timer noch läuft
    return uf.TSNDebuffUntil and uf.TSNDebuffUntil > GetTime()
end

-- Abstand Name -> Balken, inklusive Platz für die Debuffs
local function NameOffset(uf, unit, forceLift, forceState)
    local lift = forceLift
    if lift == nil then lift = Lifted(uf, unit) end
    local st = forceState or StateOf(unit)
    return V("nameY", st) + (lift and db.debuffSpace or 0)
end

-- Ecken des Icons per Maske formen
local function ApplyShape(owner, tex, state)
    if not owner.TSNMask and tex.AddMaskTexture then
        owner.TSNMask = owner:CreateMaskTexture()
        owner.TSNMask:SetAllPoints(tex)
    end
    local mask = owner.TSNMask
    if not mask then return end
    tex:RemoveMaskTexture(mask)
    local file = SHAPE_MASKS[V("iconShape", state)]
    if file then
        mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        tex:AddMaskTexture(mask)
    end
end

local function PlaceName(uf, unit)
    local name, bar = uf.name, uf.healthBar
    if not (name and bar) then return end
    name:ClearAllPoints()
    name:SetPoint("BOTTOM", bar, "TOP", 0, NameOffset(uf, unit))
    local font, _, flags = name:GetFont()
    if font then name:SetFont(font, V("nameSize", StateOf(unit)), flags) end
    if db.whiteNames then name:SetTextColor(1, 1, 1) end
    name:SetAlpha(1)
end

local function PlaceIcon(uf, unit)
    local bar = uf.healthBar
    if not bar then return end
    if not uf.TSNIcon then
        -- direkt am UnitFrame, damit das Icon mitwächst und beim Ziel nicht verschwindet
        local holder = CreateFrame("Frame", nil, uf)
        holder:SetFrameLevel(bar:GetFrameLevel() + 10)
        local icon = holder:CreateTexture(nil, "OVERLAY")
        icon:SetAllPoints()
        uf.TSNIcon, uf.TSNIconTex = holder, icon
    end
    local holder = uf.TSNIcon
    local st = StateOf(unit)
    holder:SetSize(V("iconSize", st), V("iconSize", st))
    holder:ClearAllPoints()
    if db.ownLevel and uf.TSNLevel and uf.TSNLevel:IsShown() then
        -- direkt hinter der eigenen Level-Box: "Abstand seitlich" zählt ab der Box
        holder:SetPoint("LEFT", uf.TSNLevel, "RIGHT", V("iconX", st), V("iconY", st))
    else
        holder:SetPoint("LEFT", bar, "RIGHT", V("iconX", st), V("iconY", st))
    end

    -- Klasse und "ist Spieler" können geheim sein (z. B. in Instanzen):
    -- dann nichts damit anfangen und das Icon einfach weglassen
    local okC, isPlayer, class = pcall(function()
        local p = UnitIsPlayer(unit)
        local _, c = UnitClass(unit)
        if issecretvalue and (issecretvalue(p) or issecretvalue(c)) then return false end
        return p and true or false, c
    end)
    local shown = false
    if okC and isPlayer and type(class) == "string" then
        local okS, mode = pcall(SetClassIcon, uf.TSNIconTex, class)
        if okS and mode then
            uf.TSNMode = mode
            pcall(ApplyShape, holder, uf.TSNIconTex, st)
            shown = true
        end
    end
    holder:SetShown(shown)
end

------------------------------------------------------------------------
-- Auren über Blizzards Aura-Container
------------------------------------------------------------------------

-- Die Symbole werden immer in Grundgröße gebaut und dann per Skalierung
-- vergrößert/verkleinert. So greift eine Größenänderung sofort, ohne Neuladen.
local AURA_BASE = 20

local function AuraLayout()
    local size = AURA_BASE
    return {
        elementWidth = size, elementHeight = size,
        elementSpacing = 2, lineSpacing = 2,
        groupSpacing = 2, groupLineSpacing = 2,
        maximumLineSize = 12 * (size + 2),
    }
end

-- Alle Restzeit-Anzeigen merken, damit der Stil sofort umgestellt werden kann
local COOLDOWNS = {
    debuffs = setmetatable({}, { __mode = "k" }),
    buffs   = setmetatable({}, { __mode = "k" }),
}

local function ApplyTimerStyle(cd, kind, container)
    local style = db.debuffTimer
    if kind == "buffs" then style = VS("buffTimer", container and container.TSNSide or "enemy") end
    local swipe = (style == "both" or style == "swipe" or style == "edge")
    local numbers = (style == "both" or style == "numbers")
    pcall(function()
        cd:SetDrawSwipe(swipe)
        cd:SetDrawEdge(style == "edge")
        cd:SetHideCountdownNumbers(not numbers)
    end)
end

local function ApplyAllTimerStyles()
    for kind, list in pairs(COOLDOWNS) do
        for cd, c in pairs(list) do ApplyTimerStyle(cd, kind, c) end
    end
end

-- Wird vom Spiel für jedes neue Aura-Symbol aufgerufen
local function InitAuraButton(button, kind, container)
    button:SetSize(AURA_BASE, AURA_BASE)
    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetAllPoints()
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if button.SetIcon then button:SetIcon(icon) end

    local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cd:SetAllPoints()
    cd:EnableMouse(false)
    cd:SetReverse(true)
    -- kleinere Zahl für die Restzeit, damit sie nicht über das Symbol hinausragt
    if cd.SetCountdownFont then pcall(cd.SetCountdownFont, cd, "GameFontHighlightSmallOutline") end
    COOLDOWNS[kind][cd] = container
    ApplyTimerStyle(cd, kind, container)
    if button.SetDurationCooldown then button:SetDurationCooldown(cd) end

    local count = cd:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    count:SetPoint("BOTTOMRIGHT", 2, -1)
    if button.SetApplicationCount then button:SetApplicationCount(count) end
end

local function MakeContainer(uf, kind)
    local ok, c = pcall(function()
        local c
        c = CreateFrame("AuraContainer", nil, uf, "CustomAuraContainerTemplate")
        c:SetSize(1, 1)
        c:AddAuraGroup("main", kind == "debuffs" and "HARMFUL|PLAYER" or "HELPFUL|RAID_PLAYER_DISPELLABLE", {
            maxFrameCount = kind == "debuffs" and db.debuffMax or 3,
            sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Expiration,
            sortDirection = AuraContainerSortDirection and AuraContainerSortDirection.Normal,
            initializeFrame = function(button) InitAuraButton(button, kind, c) end,
            layout = AuraLayout(),
        })
        if kind == "debuffs" then
            -- über dem Namen, von links nach rechts
            c:SetFlowLayoutAnchorPoint("BOTTOMLEFT")
            c:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Up)
        else
            -- links neben dem Balken, vom Balken weg nach links
            c:SetFlowLayoutAnchorPoint("BOTTOMRIGHT")
            c:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Left, AnchorUtil.FlowDirection.Up)
        end
        c:SetEnabled(false)
        return c
    end)
    return ok and c or nil
end

-- Container ein-/ausschalten, Filter, Anzahl, Größe und Position setzen
local function ConfigureContainer(c, unit, filter, max, size, point, rel, relPoint, x, y)
    pcall(function()
        c:SetAuraGroupFilterString("main", filter)
        c:SetAuraGroupMaxFrameCount("main", max)
        -- Größe über Skalierung; Abstände dabei zurückrechnen, damit sie in Pixeln stimmen
        local scale = size / AURA_BASE
        c:SetScale(scale)
        c:ClearAllPoints()
        c:SetPoint(point, rel, relPoint, x / scale, y / scale)
        if c.TSNUnit ~= unit then
            c:SetEnabled(true)
            c:SetUnit(unit)
            c.TSNUnit = unit
        elseif c.UpdateAllAuras then
            c:UpdateAllAuras()
        end
        c:Show()
    end)
end

local function DisableContainer(c)
    if not c then return end
    pcall(function() c:SetEnabled(false); c:Hide() end)
    c.TSNUnit = nil
end

local function SetBlizzardAurasVisible(uf, visible)
    if uf.AurasFrame then pcall(uf.AurasFrame.SetAlpha, uf.AurasFrame, visible and 1 or 0) end
end

local function UpdateAuras(uf, unit)
    if not CONTAINER_OK or not uf.healthBar then return end
    local bar = uf.healthBar
    local hostile = UnitCanAttack("player", unit)

    -- Deine Debuffs über dem Namen
    if db.ownDebuffs and hostile then
        uf.TSNDebuffs = uf.TSNDebuffs or MakeContainer(uf, "debuffs")
        if uf.TSNDebuffs then
            local y = NameOffset(uf, unit, false) + V("nameSize", StateOf(unit)) + 2 + db.debuffY
            ConfigureContainer(uf.TSNDebuffs, unit, "HARMFUL|PLAYER", db.debuffMax, db.debuffSize,
                "BOTTOMLEFT", bar, "TOPLEFT", 0, y)
        end
    else
        DisableContainer(uf.TSNDebuffs)
    end

    -- Buffs links neben dem Balken, für Gegner und Verbündete getrennt eingestellt
    local side = hostile and "enemy" or "ally"
    local mode = VS("buffMode", side)
    if mode ~= "off" and mode ~= "blizzard" then
        uf.TSNBuffs = uf.TSNBuffs or MakeContainer(uf, "buffs")
        local c = uf.TSNBuffs
        if c then
            local filter
            if side == "enemy" then
                filter = mode == "dispel" and "HELPFUL|RAID_PLAYER_DISPELLABLE" or "HELPFUL"
            else
                filter = mode == "mine" and "HELPFUL|PLAYER" or "HELPFUL"
            end
            if c.TSNSide ~= side then
                c.TSNSide = side
                for cd, owner in pairs(COOLDOWNS.buffs) do
                    if owner == c then ApplyTimerStyle(cd, "buffs", c) end
                end
            end
            ConfigureContainer(c, unit, filter, VS("buffMax", side), VS("buffSize", side),
                "BOTTOMRIGHT", bar, "BOTTOMLEFT", -VS("buffX", side), VS("buffY", side))
        end
    else
        DisableContainer(uf.TSNBuffs)
    end

    -- Blizzards eigene Auren ausblenden, sobald wir sie selbst steuern (sonst doppelt).
    -- Bei Verbündeten bleiben sie nur bei "Wie Blizzard" sichtbar.
    local showBlizzard
    if hostile then
        showBlizzard = not db.ownDebuffs
    else
        showBlizzard = (mode == "blizzard")
    end
    SetBlizzardAurasVisible(uf, showBlizzard)
end

-- Level-Box dicht an den Balken setzen (falls Blizzard das zulässt)
-- Blizzards Level-Box verstecken. Sie taucht bei jeder Aktualisierung wieder auf,
-- deshalb wird sie zusätzlich nach jedem "Show" sofort wieder versteckt.
-- Blizzard zeigt das Level über zwei verschiedene Teile: LevelFrame (beim Ziel)
-- und PlayerLevelDiffFrame (bei nicht angeklickten Nameplates). Beide verstecken.
local LEVEL_PARTS = { "LevelFrame", "PlayerLevelDiffFrame" }

local function HookLevelPart(lf)
    if lf.TSNHooked then return end
    lf.TSNHooked = true
    -- Blizzard blendet die Teile auf verschiedenen Wegen wieder ein: alle abfangen
    hooksecurefunc(lf, "Show", function(self)
        if db and db.ownLevel then self.TSNHidden = true; pcall(self.Hide, self) end
    end)
    hooksecurefunc(lf, "SetShown", function(self, shown)
        if db and db.ownLevel and shown then self.TSNHidden = true; pcall(self.Hide, self) end
    end)
    hooksecurefunc(lf, "SetAlpha", function(self, a)
        if db and db.ownLevel and not self.TSNBusy then
            local okA, isVisible = pcall(function() return a > 0 end)
            if okA and isVisible then
                self.TSNBusy = true
                pcall(self.SetAlpha, self, 0)
                self.TSNBusy = false
            end
        end
    end)
end

local function SetBlizzardLevelVisible(uf, unit, visible)
    for _, key in ipairs(LEVEL_PARTS) do
        local lf = uf[key]
        if lf then
            HookLevelPart(lf)
            if visible then
                pcall(lf.SetAlpha, lf, 1)
                -- nur wieder zeigen, was wir selbst versteckt haben
                if lf.TSNHidden then lf.TSNHidden = nil; pcall(lf.Show, lf) end
            else
                pcall(lf.SetAlpha, lf, 0)
                local okShown, shown = pcall(lf.IsShown, lf)
                if okShown and shown then lf.TSNHidden = true; pcall(lf.Hide, lf) end
            end
        end
    end

    -- Falls die Level-Zahl woanders hängt: Text mit der Level-Zahl suchen und ausblenden
    if visible or not unit then return end
    local okLvl, lvl = pcall(function() return tostring(UnitLevel(unit)) end)
    if not okLvl then return end
    local function scan(frame, depth)
        if depth > 3 or frame == uf.TSNLevel then return end
        for _, r in ipairs({ frame:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "FontString" then
                local okT, t = pcall(r.GetText, r)
                if okT and t and (t == lvl or t == "??") then
                    pcall(r.SetAlpha, r, 0)
                    local parent = r:GetParent()
                    if parent and parent ~= uf and parent ~= uf.healthBar then pcall(parent.SetAlpha, parent, 0) end
                end
            end
        end
        for _, child in ipairs({ frame:GetChildren() }) do
            if child ~= uf.TSNLevel and child ~= uf.TSNIcon and child ~= uf.TSNDebuffs
               and child ~= uf.TSNBuffs and not (uf.TSNText and child == uf.TSNText:GetParent()) then
                scan(child, depth + 1)
            end
        end
    end
    pcall(scan, uf, 0)
end

-- Level-Zahl: Größe, Dicke und Ausrichtung in der Box
StyleLevelText = function(box, text, size)
    local font = text:GetFont() or STANDARD_TEXT_FONT
    text:SetFont(font, size, "OUTLINE")
    text:ClearAllPoints()
    local x = (db.levelAlign == "LEFT" and 3) or (db.levelAlign == "RIGHT" and -3) or 0
    text:SetPoint(db.levelAlign, box, db.levelAlign, x, 0)
    text:SetJustifyH(db.levelAlign)
end

local function PlaceLevel(uf, unit)
    local bar = uf.healthBar
    if not bar then return end

    if not db.ownLevel then
        if uf.TSNLevel then uf.TSNLevel:Hide() end
        SetBlizzardLevelVisible(uf, unit, true)
        return
    end

    -- Blizzards Level-Box lässt sich nicht verschieben -> ausblenden und eigene zeigen
    if not uf.TSNLevel then
        local f = CreateFrame("Frame", nil, uf, "BackdropTemplate")
        -- über allem anderen auf der Nameplate, auch über Blizzards Level-Box
        f:SetFrameLevel(bar:GetFrameLevel() + 30)
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        f:SetBackdropColor(0, 0, 0, 1)
        f:SetBackdropBorderColor(0.9, 0.75, 0.2)
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.text:SetPoint("CENTER", 0, 0)
        uf.TSNLevel = f
    end
    local f, st = uf.TSNLevel, StateOf(unit)
    -- immer über beiden Blizzard-Level-Teilen liegen
    pcall(function()
        local level = bar:GetFrameLevel() + 30
        for _, key in ipairs(LEVEL_PARTS) do
            local part = uf[key]
            if part then
                f:SetFrameStrata(part:GetFrameStrata())
                level = math.max(level, part:GetFrameLevel() + 10)
            end
        end
        f:SetFrameLevel(level)
    end)
    local h = V("levelSize", st)
    f:SetSize(h + 4, h)

    -- Glow beim angeklickten Ziel: weicher gelber Schein um die Box
    if not f.glow then
        f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        f.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        f.glow:SetBlendMode("ADD")
        f.glow:SetVertexColor(1, 0.9, 0.2)
    end
    f.glow:ClearAllPoints()
    f.glow:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.glow:SetSize((h + 4) * 1.9, h * 1.9)
    f.glow:SetAlpha(db.levelGlow / 100)
    f.glow:SetShown(st == "target" and db.levelGlow > 0)
    f:ClearAllPoints()
    f:SetPoint("LEFT", bar, "RIGHT", V("levelGap", st), V("levelY", st))
    StyleLevelText(f, f.text, V("levelFont", st))

    -- Elite / Rar: "+" hinter der Zahl und farbiger Rahmen
    local okC, class = pcall(UnitClassification, unit)
    if not okC or type(class) ~= "string" or (issecretvalue and issecretvalue(class)) then class = "normal" end
    local elite = db.levelElite and (class == "elite" or class == "rareelite" or class == "worldboss")
    local rare = db.levelElite and (class == "rare" or class == "rareelite")
    if st == "target" then
        f:SetBackdropBorderColor(1, 0.95, 0.15)   -- gelb wie Blizzards Ziel-Rahmen
    elseif rare then
        f:SetBackdropBorderColor(0.8, 0.8, 0.9)   -- silber
    elseif elite then
        f:SetBackdropBorderColor(1, 0.85, 0.1)    -- hellgold
    else
        f:SetBackdropBorderColor(0.9, 0.75, 0.2)  -- normal
    end

    -- Level und Farbe wie bei Blizzard (grau, grün, gelb, orange, rot; ?? = viel höher)
    local ok = pcall(function()
        local lvl = UnitLevel(unit)
        if lvl and lvl > 0 then
            f.text:SetText(lvl .. (elite and "+" or ""))
            local c = GetCreatureDifficultyColor and GetCreatureDifficultyColor(lvl)
            if c then f.text:SetTextColor(c.r, c.g, c.b) else f.text:SetTextColor(1, 0.82, 0) end
        else
            f.text:SetText("??")
            f.text:SetTextColor(1, 0.1, 0.1)
        end
    end)
    if not ok then f.text:SetText("") end
    f:Show()
    SetBlizzardLevelVisible(uf, unit, false)
end

-- Zielmarkierung (Totenkopf usw.) rechts neben das Klassen-Icon setzen,
-- damit sie und das Icon sich nicht überdecken
local markerWarned = false
local function PlaceMarker(uf, unit)
    local rt = uf.RaidTargetFrame
    if not db.markerMove or not rt or not uf.healthBar then return end
    local st = StateOf(unit)
    local ok = pcall(function()
        rt:ClearAllPoints()
        if uf.TSNIcon and uf.TSNIcon:IsShown() then
            rt:SetPoint("LEFT", uf.TSNIcon, "RIGHT", V("markerGap", st), 0)
        else
            -- kein Klassen-Icon (z. B. Mob): Markierung nimmt dessen Platz ein
            rt:SetPoint("LEFT", uf.healthBar, "RIGHT", V("iconX", st), V("iconY", st))
        end
        rt:SetSize(V("markerSize", st), V("markerSize", st))
    end)
    if not ok and not markerWarned then
        markerWarned = true
        db.markerMove = false
        print("|cffffd200" .. TITLE .. ":|r " .. L("Blizzard erlaubt das Verschieben der Zielmarkierung nicht. Option wurde ausgeschaltet."))
    end
end

------------------------------------------------------------------------
-- Zauberleiste der Gegner: eigene, größere Leiste statt Blizzards
------------------------------------------------------------------------

-- Kontrollzauber, bei denen die Leiste blinkt (deutsch und englisch)
-- Kontrollzauber (CC), bei denen die Leiste blinkt.
-- 1) Genaue Namen: Spieler-Zauber aus Classic, deutsch und englisch
local CC_SPELLS = {}
for _, n in ipairs({
    -- Magier
    "Polymorph", "Polymorph: Pig", "Polymorph: Turtle", "Polymorph: Cow", "Verwandlung",
    "Verwandlung: Schwein", "Verwandlung: Schildkröte", "Verwandlung: Kuh",
    -- Hexenmeister
    "Fear", "Furcht", "Howl of Terror", "Schreckensgeheul", "Seduction", "Verführung",
    "Banish", "Verbannen", "Enslave Demon", "Dämonensklave", "Death Coil", "Todesmantel",
    -- Priester
    "Mind Control", "Gedankenkontrolle", "Shackle Undead", "Untote fesseln",
    "Psychic Scream", "Psychischer Schrei",
    -- Druide
    "Hibernate", "Winterschlaf", "Entangling Roots", "Wucherwurzeln", "Cyclone", "Wirbelsturm",
    "Bash", "Hieb",
    -- Jäger
    "Scare Beast", "Wildtier verängstigen", "Freezing Trap", "Eiskältefalle",
    "Wyvern Sting", "Wyverngift", "Scatter Shot", "Streuschuss",
    -- Paladin
    "Turn Undead", "Untote vertreiben", "Hammer of Justice", "Hammer der Gerechtigkeit",
    "Repentance", "Buße",
    -- Schamane / Sonstige
    "Hex", "Verhexen", "War Stomp", "Kriegsdonner",
    -- Typische Mob-Zauber
    "Sleep", "Schlaf", "Dominate Mind", "Gedanken beherrschen", "Wind Blast", "Windstoß",
    "Windblast", "Knockdown", "Niederschlagen", "Knock Away", "Wegschlagen",
    "Wing Buffet", "Flügelstoß", "Terrify", "Verängstigen", "Terrifying Screech",
    "Schrecklicher Schrei", "Bellowing Roar", "Dröhnendes Gebrüll", "Intimidating Roar",
    "Einschüchterndes Gebrüll", "Frost Nova", "Frostnova", "Net", "Netz", "Web", "Gespinst",
    "Shrink", "Schrumpfen", "Charm", "Bezaubern", "Silence", "Stille", "Trample", "Zertrampeln",
}) do CC_SPELLS[n:lower()] = true end

-- 2) Stichwörter: fängt auch unbekannte Mob-Zauber ab (z. B. "Furchteinflößendes Geheul")
local CC_WORDS = {
    "fear", "terrif", "terror", "horror", "scream", "panic", "sleep", "slumber", "polymorph",
    "hex", "charm", "dominat", "mind control", "seduc", "banish", "hibernat", "roots",
    "entangl", "freez", "frost nova", "stun", "stomp", "knock", "silenc", "wind blast",
    "windblast", "cyclone", "shackle", "sap", "blind", "gouge", "paraly", "petrif", "net",
    "web", "trample", "shrink",
    "furcht", "schreck", "entsetz", "schrei", "panik", "schlaf", "verwandl", "verhex",
    "bezauber", "beherrsch", "gedankenkontroll", "verführ", "verbann", "wurzel",
    "gefrier", "frostnova", "betäub", "stampf", "rückstoß", "niederschlag", "stille",
    "windstoß", "wirbelsturm", "fessel", "kopfnuss", "blenden", "solarplexus",
    "versteiner", "lähm", "netz", "gespinst", "zertrampel", "schrumpf",
}

-- Ist dieser Zaubername ein Kontrollzauber? (Wirft einen Fehler, wenn der Name geheim ist.)
local function IsCC(name)
    local n = name:lower()
    if CC_SPELLS[n] then return true end
    for _, w in ipairs(CC_WORDS) do
        if n:find(w, 1, true) then return true end
    end
    return false
end

-- Zum Prüfen: /pwtb casts schreibt jeden Zauber deines Ziels in den Chat
local castDebug = false

-- Blizzards Zauberleiste unsichtbar machen (sie wird immer wieder eingeblendet)
local function HideBlizzardCast(uf, hide)
    local cb = uf.CastBarsContainer
    if not cb then return end
    if not cb.TSNHooked then
        cb.TSNHooked = true
        hooksecurefunc(cb, "SetAlpha", function(self, a)
            if db and db.ownCast and not self.TSNBusy then
                local okA, isVisible = pcall(function() return a > 0 end)
                if okA and isVisible then
                    self.TSNBusy = true
                    pcall(self.SetAlpha, self, 0)
                    self.TSNBusy = false
                end
            end
        end)
    end
    pcall(cb.SetAlpha, cb, hide and 0 or 1)
end

local function CastFrame(uf)
    if uf.TSNCast then return uf.TSNCast end
    local c = CreateFrame("Frame", nil, uf, "BackdropTemplate")
    c:SetFrameLevel(uf.healthBar:GetFrameLevel() + 20)
    c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    c:SetBackdropColor(0, 0, 0, 0.75)
    c:SetBackdropBorderColor(0, 0, 0, 1)

    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetPoint("TOPLEFT", 1, -1)
    c.bar:SetPoint("BOTTOMRIGHT", -1, 1)
    c.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")

    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- Graues Overlay: "nicht unterbrechbar". Das Spiel blendet es selbst ein (geheimer Wert).
    c.kickGate = CreateFrame("Frame", nil, c)
    c.kickGate:SetAllPoints(c.bar)
    c.kickGate:SetFrameLevel(c.bar:GetFrameLevel() + 1)
    local gray = c.kickGate:CreateTexture(nil, "OVERLAY")
    gray:SetAllPoints()
    gray:SetColorTexture(0.45, 0.45, 0.45, 0.9)
    c.kickGate:SetAlpha(0)

    -- Text liegt über dem Overlay, damit er lesbar bleibt
    local textHolder = CreateFrame("Frame", nil, c)
    textHolder:SetAllPoints(c.bar)
    textHolder:SetFrameLevel(c.bar:GetFrameLevel() + 4)
    c.text = textHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.text:SetPoint("LEFT", 4, 0)
    c.text:SetPoint("RIGHT", -4, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetWordWrap(false)

    -- Warnung bei wichtigen Zaubern (Sheep, Fear ...): rotes, schnell blinkendes Overlay.
    -- "gate" wird vom Spiel selbst ein- oder ausgeblendet (SetAlphaFromBoolean),
    -- weil das Addon den Zauber im Kampf nicht lesen darf.
    c.gate = CreateFrame("Frame", nil, c)
    c.gate:SetAllPoints(c)
    c.gate:SetFrameLevel(c.bar:GetFrameLevel() + 2)
    c.pulse = CreateFrame("Frame", nil, c.gate, "BackdropTemplate")
    c.pulse:SetPoint("TOPLEFT", -2, 2)
    c.pulse:SetPoint("BOTTOMRIGHT", 2, -2)
    c.pulse:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    c.pulse:SetBackdropColor(1, 0, 0, 0.45)
    c.pulse:SetBackdropBorderColor(1, 0.1, 0.1, 1)
    c.blink = c.pulse:CreateAnimationGroup()
    c.blink:SetLooping("BOUNCE")
    local a = c.blink:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.1)
    a:SetDuration(0.12)
    c.gate:SetAlpha(0)

    -- Fortschritt: Start/Ende dürfen geheim sein, die aktuelle Zeit nicht
    c:SetScript("OnUpdate", function(self)
        if self.active then self.bar:SetValue(GetTime() * 1000) end
    end)
    c:Hide()
    uf.TSNCast = c
    return c
end

local function LayoutCast(uf, unit)
    local c, bar, st = uf.TSNCast, uf.healthBar, StateOf(unit)
    local w = V("castWidth", st)
    if w == 0 then w = bar:GetWidth() end
    local h = V("castHeight", st)
    c:SetSize(w, h)
    c:ClearAllPoints()
    c:SetPoint("TOP", bar, "BOTTOM", (db.castIcon and (h / 2) or 0) + V("castX", st), -V("castGap", st))
    c.icon:SetShown(db.castIcon)
    c.icon:SetSize(h, h)
    c.icon:ClearAllPoints()
    c.icon:SetPoint("RIGHT", c, "LEFT", -1, 0)
    local font = c.text:GetFont() or STANDARD_TEXT_FONT
    c.text:SetFont(font, V("castFont", st), "OUTLINE")
end

local function StopCast(uf)
    local c = uf and uf.TSNCast
    if not c then return end
    c.active = false
    c.blink:Stop()
    c.gate:SetAlpha(0)
    c:Hide()
end

local function StartCast(uf, unit)
    if not db.ownCast or not uf.healthBar then return end
    local c = CastFrame(uf)
    LayoutCast(uf, unit)

    -- "nil" heißt: zaubert nicht. Ein geheimer Wert lässt sich nicht vergleichen -> dann zaubert er.
    local function missing(v)
        local ok, isNil = pcall(function() return v == nil end)
        return ok and isNil
    end
    local channel = false
    local name, _, texture, startMS, endMS, _, _, noKick, spellID = UnitCastingInfo(unit)
    if missing(name) then
        local n2, _, t2, s2, e2, _, nk2, id2 = UnitChannelInfo(unit)
        name, texture, startMS, endMS, noKick, spellID = n2, t2, s2, e2, nk2, id2
        channel = true
    end
    if missing(name) then StopCast(uf) return end

    -- Name und Symbol dürfen geheim sein: nur weiterreichen, nicht lesen
    pcall(c.text.SetText, c.text, name)
    pcall(c.icon.SetTexture, c.icon, texture)
    -- Fortschritt: am besten über Blizzards Zeitobjekt, das animiert die Leiste selbst
    c.active = false
    local okTimer = false
    local durFn = channel and UnitChannelDuration or UnitCastingDuration
    if durFn and c.bar.SetTimerDuration then
        okTimer = pcall(function()
            local dur = durFn(unit)
            c.bar:SetReverseFill(false)
            if channel and Enum and Enum.StatusBarTimerDirection then
                c.bar:SetTimerDuration(dur, nil, Enum.StatusBarTimerDirection.RemainingTime)
            else
                c.bar:SetTimerDuration(dur)
            end
        end)
    end
    if not okTimer then
        local okRange = pcall(function()
            c.bar:SetMinMaxValues(startMS, endMS)
            c.bar:SetReverseFill(channel)
        end)
        c.active = okRange
        if not okRange then c.bar:SetMinMaxValues(0, 1); c.bar:SetValue(1) end
    end

    if channel then c.bar:SetStatusBarColor(0.2, 0.8, 0.3) else c.bar:SetStatusBarColor(1, 0.7, 0) end

    -- Nicht unterbrechbar? Dann grau. Der Wert kann geheim sein -> direkt an die Anzeige geben.
    c.kickGate:SetAlpha(0)
    if db.castGrayNoKick then
        if c.kickGate.SetAlphaFromBoolean then
            pcall(c.kickGate.SetAlphaFromBoolean, c.kickGate, noKick, 1, 0)
        else
            pcall(function() c.kickGate:SetAlpha(noKick and 1 or 0) end)
        end
    end

    -- Wichtiger Zauber? Zwei Wege:
    -- 1) Name lesbar (außerhalb vom Kampf): eigene CC-Liste
    -- 2) Name geheim (im Kampf): Blizzard stuft den Zauber selbst als "wichtig" ein,
    --    die Antwort ist geheim und geht direkt an die Anzeige (SetAlphaFromBoolean)
    local okCC, isCC = pcall(IsCC, name)
    local okImp, important = false, nil
    if C_Spell and C_Spell.IsSpellImportant then
        okImp, important = pcall(C_Spell.IsSpellImportant, spellID)
    end
    -- Zielt der Zauber auf mich? (Ziel des Zaubernden = ich; kann ebenfalls geheim sein)
    local okMe, onMe = pcall(UnitIsUnit, unit .. "target", "player")

    -- Wert (geheim oder nicht) an das Blink-Overlay geben
    local function Gate(value)
        if c.gate.SetAlphaFromBoolean then
            return pcall(c.gate.SetAlphaFromBoolean, c.gate, value, 1, 0)
        end
        return pcall(function() c.gate:SetAlpha(value and 1 or 0) end)
    end

    local mode = db.castWarn
    local warnShown = "nein"
    c.gate:SetAlpha(0)
    if mode == "all" then
        c.gate:SetAlpha(1)
        warnShown = "ja (jeder Zauber)"
    elseif mode == "important" or mode == "both" then
        if okCC and isCC then
            c.gate:SetAlpha(1)
            warnShown = "ja (Liste)"
        elseif okImp then
            local okSet = Gate(important)
            warnShown = okSet and "Blizzard entscheidet (geheim)" or "nicht möglich"
        end
        -- "Wichtig oder auf mich": ist es nicht wichtig, zählt noch das Ziel
        if mode == "both" and okMe then
            local okPlain, plainMe = pcall(function() return onMe == true end)
            if okPlain and plainMe then c.gate:SetAlpha(1); warnShown = "ja (auf mich)" end
        end
    elseif mode == "me" then
        if okMe then
            local okSet = Gate(onMe)
            warnShown = okSet and "auf mich: Spiel entscheidet" or "nicht möglich"
        else
            warnShown = "nicht möglich"
        end
    end
    if mode ~= "off" then
        if not c.blink:IsPlaying() then c.blink:Play() end
    else
        c.blink:Stop()
    end

    if castDebug and UnitIsUnit(unit, "target") then
        local secret = issecretvalue and issecretvalue(name)
        local shown = secret and "(geheim)" or (okCC and name) or "?"
        print("|cffffd200" .. TITLE .. ":|r Zauber: " .. tostring(shown)
            .. "  |  Warnung: " .. warnShown
            .. "  |  Blizzard-Einstufung: " .. (okImp and "verfügbar" or "fehlt"))
    end
    c:Show()
end

local function UpdateCast(uf, unit)
    HideBlizzardCast(uf, db.ownCast)
    if not db.ownCast then StopCast(uf) return end
    if uf.TSNCast and uf.TSNCast:IsShown() then LayoutCast(uf, unit) end
end

local function Update(unit)
    if not db or not unit or not unit:find("^nameplate") then return end
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    local uf = plate and plate.UnitFrame
    if not uf then return end
    PlaceName(uf, unit)
    PlaceLevel(uf, unit)
    PlaceIcon(uf, unit)
    PlaceMarker(uf, unit)
    UpdateCast(uf, unit)
    UpdateHealth(uf, unit)
    UpdateAuras(uf, unit)
end

local UpdatePreview

local function UpdateAll()
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local uf = plate.UnitFrame
        if uf and uf.unit then Update(uf.unit) end
    end
    ApplyAllTimerStyles()
    if UpdatePreview then UpdatePreview() end
end

------------------------------------------------------------------------
-- Einstellungsfenster: Bausteine
------------------------------------------------------------------------

local LABEL_X, CONTROL_X, CONTROL_W, DESC_W = 24, 316, 176, 284
local ROW_H = 44

local function Header(page, text, y)
    local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", LABEL_X - 8, y)
    h:SetText(L(text))
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("LEFT", h, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", page, "RIGHT", -16, 0)
    return y - 24
end

-- Zeile mit Titel und Erklärung darunter. Gibt die y-Position für die nächste Zeile zurück.
local function Row(page, y, title, desc)
    local l = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    l:SetPoint("TOPLEFT", LABEL_X, y)
    l:SetText(L(title))
    local d = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    d:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -3)
    d:SetWidth(DESC_W)
    d:SetJustifyH("LEFT")
    d:SetText(L(desc))
    return y - ROW_H
end

local function Slider(page, y, key, minV, maxV)
    local function OnChange(v)
        v = math.floor(v + 0.5)
        if Get(key) ~= v then Set(key, v); UpdateAll() end
    end

    if MinimalSliderWithSteppersMixin and CreateMinimalSliderFormatter then
        local ok, s = pcall(CreateFrame, "Frame", nil, page, "MinimalSliderWithSteppersTemplate")
        if ok and s then
            s:SetPoint("TOPLEFT", CONTROL_X, y + 3)
            s:SetSize(CONTROL_W, 20)
            local L = MinimalSliderWithSteppersMixin.Label
            s:Init(Get(key), minV, maxV, maxV - minV, {
                [L.Right] = CreateMinimalSliderFormatter(L.Right, function(v)
                    return tostring(math.floor(v + 0.5))
                end),
            })
            s:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged,
                function(_, v) OnChange(v) end, s)
            s.TSNKey = key
            s.Refresh = function() s:SetValue(Get(key)) end
            return s
        end
    end

    local s = CreateFrame("Slider", nil, page, "BackdropTemplate")
    s:SetPoint("TOPLEFT", CONTROL_X, y)
    s:SetSize(CONTROL_W - 30, 14)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(1)
    s:SetObeyStepOnDrag(true)
    s:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local val = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    val:SetPoint("LEFT", s, "RIGHT", 8, 0)
    s:SetScript("OnValueChanged", function(_, v)
        val:SetText(math.floor(v + 0.5))
        OnChange(v)
    end)
    s.TSNKey = key
    s.Refresh = function() s:SetValue(Get(key)) end
    return s
end

-- Auswahl als Aufklappliste (Dropdown). Falls das Spiel die Vorlage nicht kennt:
-- Rückfall auf die Auswahl mit Pfeilen.
local ArrowSelector
local function Selector(page, y, key, options)
    local function Opts() return type(options) == "function" and options() or options end
    local okDD, dd = false, nil
    if MenuUtil then okDD, dd = pcall(CreateFrame, "DropdownButton", nil, page, "WowStyle1DropdownTemplate") end
    if okDD and dd and dd.SetupMenu then
        dd:SetPoint("TOPLEFT", CONTROL_X, y + 5)
        dd:SetWidth(CONTROL_W)
        dd:SetupMenu(function(_, root)
            for _, o in ipairs(Opts()) do
                local value = o[1]
                root:CreateRadio(L(o[2]),
                    function() return Get(key) == value end,
                    function()
                        Set(key, value)
                        UpdateAll()
                    end)
            end
        end)
        dd.TSNKey = key
        dd.Refresh = function() dd:GenerateMenu() end
        return dd
    end
    return ArrowSelector(page, y, key, options)
end

-- Auswahl mit Pfeilen links und rechts: ◀ Wert ▶
ArrowSelector = function(page, y, key, options)
    local f = CreateFrame("Frame", nil, page, "BackdropTemplate")
    f:SetPoint("TOPLEFT", CONTROL_X, y + 4)
    f:SetSize(CONTROL_W, 22)
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    f:SetBackdropColor(0, 0, 0, 0.5)
    f:SetBackdropBorderColor(0.6, 0.5, 0.2)

    local text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER")

    local function Opts() return type(options) == "function" and options() or options end
    local function Index()
        for i, o in ipairs(Opts()) do if o[1] == Get(key) then return i end end
        return 1
    end
    local function Step(dir)
        local list = Opts()
        local i = (Index() - 1 + dir) % #list + 1
        Set(key, list[i][1])
        f.Refresh()
        UpdateAll()
    end
    local function Arrow(dir)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(20, 20)
        b:SetPoint(dir < 0 and "LEFT" or "RIGHT", dir < 0 and 1 or -1, 0)
        local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-"
                              or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
        b:SetNormalTexture(base .. "Up")
        b:SetPushedTexture(base .. "Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetScript("OnClick", function() Step(dir) end)
    end
    Arrow(-1); Arrow(1)

    f.TSNKey = key
    f.Refresh = function() text:SetText(L(Opts()[Index()][2])) end
    return f
end

local function Check(page, y, key, onChange)
    local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", CONTROL_X - 4, y + 6)
    cb:SetScript("OnClick", function(self)
        Set(key, self:GetChecked() and true or false)
        if onChange then onChange() end
        UpdateAll()
    end)
    cb.TSNKey = key
    cb.Refresh = function() cb:SetChecked(Get(key)) end
    return cb
end

------------------------------------------------------------------------
-- Vorschau (nachgebaute Nameplate)
------------------------------------------------------------------------

local preview
local previewIndex = 1
local PREVIEW_CUR, PREVIEW_MAX = 6598, 7500

local function BuildPreview(parent, y)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetPoint("TOPLEFT", 16, y)
    box:SetPoint("TOPRIGHT", -16, y)
    box:SetHeight(128)
    box:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    box:SetBackdropColor(0, 0, 0, 0.55)
    box:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)

    -- nichts darf über den Rand der Vorschau hinausragen
    if box.SetClipsChildren then box:SetClipsChildren(true) end

    local caption = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    caption:SetPoint("TOPLEFT", 10, -8)

    -- Bühne: alles Nachgebaute hängt hier dran und wird gemeinsam skaliert
    local stage = CreateFrame("Frame", nil, box)
    stage:SetSize(1, 1)
    stage:SetPoint("CENTER", box, "CENTER", 0, -8)

    local bar = CreateFrame("StatusBar", nil, stage)
    bar:SetSize(160, 18)
    bar:SetPoint("CENTER", stage, "CENTER", 0, 0)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.85, 0.1, 0.1)
    bar:SetMinMaxValues(0, PREVIEW_MAX)
    bar:SetValue(PREVIEW_CUR)

    local border = CreateFrame("Frame", nil, bar, "BackdropTemplate")
    border:SetPoint("TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", 3, -3)
    border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
    border:SetBackdropBorderColor(0.9, 0.75, 0.2)

    local hp = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")

    local lvl = CreateFrame("Frame", nil, stage, "BackdropTemplate")
    lvl:SetSize(22, 20)
    lvl:SetPoint("LEFT", bar, "RIGHT", 4, 0)
    lvl:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    lvl:SetBackdropColor(0, 0, 0, 0.8)
    lvl:SetBackdropBorderColor(0.9, 0.75, 0.2)
    local lvlText = lvl:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lvlText:SetPoint("CENTER")
    lvlText:SetText("60")

    local name = stage:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local icon = stage:CreateTexture(nil, "OVERLAY")

    -- Beispiel-Zauberleiste (blinkt, wenn das Blinken an ist)
    local cast = CreateFrame("Frame", nil, stage, "BackdropTemplate")
    cast:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    cast:SetBackdropColor(0, 0, 0, 0.75)
    cast.bar = CreateFrame("StatusBar", nil, cast)
    cast.bar:SetPoint("TOPLEFT", 1, -1)
    cast.bar:SetPoint("BOTTOMRIGHT", -1, 1)
    cast.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    cast.bar:SetMinMaxValues(0, 1)
    cast.bar:SetValue(0.6)
    cast.icon = cast:CreateTexture(nil, "ARTWORK")
    cast.icon:SetTexture("Interface\\Icons\\Spell_Nature_Polymorph")
    cast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cast.text = cast.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cast.text:SetPoint("LEFT", 4, 0)
    cast.text:SetText("Polymorph")
    cast.blink = cast:CreateAnimationGroup()
    cast.blink:SetLooping("BOUNCE")
    local blinkA = cast.blink:CreateAnimation("Alpha")
    blinkA:SetFromAlpha(1)
    blinkA:SetToAlpha(0.2)
    blinkA:SetDuration(0.12)

    -- Beispiel-Debuffs und -Buffs (werden in UpdatePreview angeordnet)
    local function MakeIcons(paths)
        local list = {}
        for i = 1, 8 do
            local t = stage:CreateTexture(nil, "OVERLAY")
            t:SetTexture(paths[(i - 1) % #paths + 1])
            t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            -- Beispiel für die Restzeit-Anzeige: grauer Schatten (Zirkel) und Sekunden
            t.shade = stage:CreateTexture(nil, "OVERLAY", nil, 2)
            t.shade:SetColorTexture(0, 0, 0, 0.6)
            t.shade:SetPoint("TOPLEFT", t, "TOPLEFT")
            t.shade:SetPoint("TOPRIGHT", t, "TOPRIGHT")
            t.edge = stage:CreateTexture(nil, "OVERLAY", nil, 3)
            t.edge:SetColorTexture(1, 0.9, 0.5, 0.9)
            t.edge:SetHeight(1)
            t.edge:SetPoint("TOPLEFT", t.shade, "BOTTOMLEFT")
            t.edge:SetPoint("TOPRIGHT", t.shade, "BOTTOMRIGHT")
            t.num = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
            t.num:SetPoint("CENTER", t, "CENTER", 0, 0)
            t.num:SetText(tostring(4 + i * 3))
            list[i] = t
        end
        return list
    end
    local debuffs = MakeIcons({ "Interface\\Icons\\Spell_Fire_FlameShock",
        "Interface\\Icons\\Spell_Frost_FrostShock", "Interface\\Icons\\Spell_Nature_EarthShock" })
    local buffs = MakeIcons({ "Interface\\Icons\\Spell_Holy_PowerWordShield",
        "Interface\\Icons\\Spell_Nature_Regeneration", "Interface\\Icons\\Spell_Holy_WordFortitude" })

    local function Arrow(dir, x)
        local b = CreateFrame("Button", nil, box)
        b:SetSize(22, 22)
        b:SetPoint("TOPRIGHT", x, -4)
        local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-"
                              or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
        b:SetNormalTexture(base .. "Up")
        b:SetPushedTexture(base .. "Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetScript("OnClick", function()
            previewIndex = (previewIndex - 1 + dir) % #CLASSES + 1
            UpdatePreview()
        end)
    end
    -- Schalter unten rechts in der Vorschau: Blinken an/aus (nur Vorschau)
    local blinkCb = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
    blinkCb:SetSize(20, 20)
    blinkCb:SetPoint("BOTTOMRIGHT", -84, 4)
    local blinkLbl = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    blinkLbl:SetPoint("LEFT", blinkCb, "RIGHT", 2, 0)
    blinkLbl:SetText(L("Vorschau blinkt"))
    blinkCb:SetScript("OnClick", function(self)
        db.previewBlink = self:GetChecked() and true or false
        UpdatePreview()
    end)
    box.blinkCb = blinkCb

    Arrow(-1, -30)
    Arrow(1, -6)

    preview = { blinkCb = blinkCb, box = box, stage = stage, caption = caption, lvlText = lvlText, cast = cast, bar = bar, hp = hp, name = name, icon = icon,
                debuffs = debuffs, buffs = buffs, lvl = lvl }
end


-- Vorschau-Symbol mit Restzeit-Stil zeichnen
local function PreviewTimer(t, style, shown)
    t:SetShown(shown)
    local swipe = shown and (style == "both" or style == "swipe" or style == "edge")
    t.shade:SetShown(swipe)
    t.shade:SetHeight(math.max(1, t:GetHeight() * 0.4))
    t.edge:SetShown(swipe and style == "edge")
    t.num:SetShown(shown and (style == "both" or style == "numbers"))
end

UpdatePreview = function()
    if not preview or not db then return end
    local p = preview
    p.blinkCb:SetChecked(db.previewBlink)
    local class = CLASSES[previewIndex]
    local className = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
    local stLabel = L(editState == "target" and "Angeklicktes Ziel" or "Normal")
    p.caption:SetText(L("Vorschau") .. ": " .. className .. "  ·  " .. stLabel .. "  ·  " .. L("Pfeile = Klasse wechseln"))

    local font = p.name:GetFont()
    p.name:SetFont(font, Get("nameSize"), "OUTLINE")
    p.name:SetText(L("Gegnername"))
    if db.whiteNames then p.name:SetTextColor(1, 1, 1) else p.name:SetTextColor(1, 0.25, 0.25) end
    p.name:ClearAllPoints()
    -- in der Vorschau liegen immer Debuffs drauf, also so zeigen, als wäre der Name oben
    p.name:SetPoint("BOTTOM", p.bar, "TOP", 0,
        NameOffset(nil, nil, not OwnDebuffsActive() and db.nameLift ~= "off", editState))

    p.icon:SetSize(Get("iconSize"), Get("iconSize"))
    p.icon:ClearAllPoints()
    if db.ownLevel then
        p.icon:SetPoint("LEFT", p.lvl, "RIGHT", Get("iconX"), Get("iconY"))
    else
        p.icon:SetPoint("LEFT", p.bar, "RIGHT", Get("iconX"), Get("iconY"))
    end
    SetClassIcon(p.icon, class)
    ApplyShape(p.stage, p.icon, editState)

    -- Lebenstext
    local mode = db.healthMode
    if mode == "blizzard" then
        p.hp:SetFont(p.hp:GetFont(), 11, "OUTLINE")
        p.hp:ClearAllPoints()
        p.hp:SetPoint("RIGHT", p.bar, "RIGHT", -4, 0)
        p.hp:SetText(BreakUpLargeNumbers and BreakUpLargeNumbers(PREVIEW_CUR) or PREVIEW_CUR)
        p.hp:Show()
    elseif mode == "off" then
        p.hp:Hide()
    else
        StyleHealthText(p.hp, p.bar)
        WriteHealth(p.hp, mode, nil, PREVIEW_CUR, PREVIEW_MAX, PREVIEW_MAX - PREVIEW_CUR,
                    PREVIEW_CUR / PREVIEW_MAX * 100)
        p.hp:Show()
    end

    -- Debuffs: eigene Anzeige über dem Namen, sonst wie bei Blizzard direkt über dem Balken
    local own = OwnDebuffsActive()
    local dSize = own and db.debuffSize or 16
    local dCount = own and db.debuffMax or 3
    local dY = own and (NameOffset(nil, nil, false, editState) + Get("nameSize") + 2 + db.debuffY) or 2
    for i, t in ipairs(p.debuffs) do
        t:ClearAllPoints()
        t:SetSize(dSize, dSize)
        t:SetPoint("BOTTOMLEFT", p.bar, "TOPLEFT", (i - 1) * (dSize + 2), dY)
        -- in der Vorschau höchstens 3 Beispiel-Debuffs
        PreviewTimer(t, own and db.debuffTimer or "both", i <= math.min(dCount, 3))
    end

    -- Level-Box
    p.lvl:ClearAllPoints()
    if db.ownLevel then
        p.lvl:SetPoint("LEFT", p.bar, "RIGHT", Get("levelGap"), Get("levelY"))
        p.lvl:SetSize(Get("levelSize") + 4, Get("levelSize"))
        StyleLevelText(p.lvl, p.lvlText, Get("levelFont"))
    else
        p.lvl:SetPoint("LEFT", p.bar, "RIGHT", 4, 0)
        p.lvl:SetSize(22, 20)
    end

    -- Gegner-Buffs links neben dem Balken
    local showBuffs = CONTAINER_OK and Get("buffMode") ~= "off"
    local bs = Get("buffSize")
    for i, t in ipairs(p.buffs) do
        t:ClearAllPoints()
        t:SetSize(bs, bs)
        t:SetPoint("BOTTOMRIGHT", p.bar, "BOTTOMLEFT", -Get("buffX") - (i - 1) * (bs + 2), Get("buffY"))
        PreviewTimer(t, Get("buffTimer"), showBuffs and i <= Get("buffMax") and i <= 4)
    end
    -- Zauberleiste
    local castH = Get("castHeight")
    local c = p.cast
    if db.ownCast then
        local cw = Get("castWidth")
        if cw == 0 then cw = 160 end
        c:SetSize(cw, castH)
        c:ClearAllPoints()
        c:SetPoint("TOP", p.bar, "BOTTOM", (db.castIcon and (castH / 2) or 0) + Get("castX"), -Get("castGap"))
        c.icon:SetShown(db.castIcon)
        c.icon:SetSize(castH, castH)
        c.icon:ClearAllPoints()
        c.icon:SetPoint("RIGHT", c, "LEFT", -1, 0)
        c.text:SetFont(c.text:GetFont() or STANDARD_TEXT_FONT, Get("castFont"), "OUTLINE")
        if db.castWarn ~= "off" then
            c.bar:SetStatusBarColor(1, 0.15, 0.15)
            c:SetBackdropBorderColor(1, 0.2, 0.2, 1)
            if db.previewBlink then
                if not c.blink:IsPlaying() then c.blink:Play() end
            else
                c.blink:Stop()
                c:SetAlpha(1) -- rot, aber ruhig
            end
        else
            c.bar:SetStatusBarColor(1, 0.7, 0)
            c:SetBackdropBorderColor(0, 0, 0, 1)
            c.blink:Stop()
            c:SetAlpha(1)
        end
        c:Show()
    else
        c.blink:Stop()
        c:Hide()
    end

    -- Balkenfarbe zeigt, welche Seite bei den Buffs gerade bearbeitet wird
    if editSide == "ally" then p.bar:SetStatusBarColor(0.1, 0.8, 0.1) else p.bar:SetStatusBarColor(0.85, 0.1, 0.1) end

    -- Alles so verschieben und verkleinern, dass es in die Vorschau passt
    local barW, barH = 160, 18
    local nBuffs = showBuffs and math.min(Get("buffMax"), 4) or 0
    local left = barW / 2 + (nBuffs > 0 and (Get("buffX") + nBuffs * (bs + 2)) or 0)
    local lvlW = db.ownLevel and (Get("levelSize") + 4) or 22
    local right = barW / 2 + (db.ownLevel and Get("levelGap") or 4) + lvlW
        + Get("iconX") + Get("iconSize")
    local up = barH / 2 + math.max(NameOffset(nil, nil, false, editState) + Get("nameSize"),
        own and (dY + dSize) or 0)
    local down = barH / 2 + math.max(0, -Get("buffY"), -Get("iconY"),
        db.ownCast and (Get("castGap") + castH) or 0)
    local availW, availH = p.box:GetWidth() - 24, p.box:GetHeight() - 30
    if availW <= 0 then availW = 400 end -- Fenster noch nicht gezeichnet
    if availH <= 0 then availH = 98 end
    local scale = math.min(1, availW / (left + right), availH / (up + down))
    p.stage:SetScale(scale)
    p.bar:ClearAllPoints()
    p.bar:SetPoint("CENTER", p.stage, "CENTER", (left - right) / 2, (down - up) / 2)
end

------------------------------------------------------------------------
-- Einstellungsfenster
------------------------------------------------------------------------

local function CreateMainFrame()
    local ok, f = pcall(CreateFrame, "Frame", "PlatesWithoutTheBloatOptions", UIParent, "PortraitFrameTemplate")
    if ok and f then
        if f.SetTitle then f:SetTitle(TITLE) end
        local _, myClass = UnitClass("player")
        local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
        if portrait then SetClassIcon(portrait, myClass) end
        f.contentTop = -30
    else
        f = CreateFrame("Frame", "PlatesWithoutTheBloatOptions", UIParent, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
        local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("TOP", 0, -16)
        t:SetText(TITLE)
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -6, -6)
        f.contentTop = -36
    end

    local bg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetPoint("TOPLEFT", 8, f.contentTop + 4)
    bg:SetPoint("BOTTOMRIGHT", -8, 8)
    bg:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble")
    bg:SetVertexColor(0.35, 0.35, 0.35)
    if not bg:GetTexture() then bg:SetColorTexture(0.08, 0.08, 0.08, 0.95) end

    f:SetSize(540, 800)
    f:SetClampedToScreen(true)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    -- ESC: Ist ein Ziel anvisiert, hebt der erste Druck nur das Ziel auf.
    -- Erst der nächste Druck (ohne Ziel) schließt das Fenster.
    f:SetScript("OnShow", function() TSNUpdateEscape() end)
    TSNUpdateEscape()
    return f
end


-- Umschalter "Normal | Angeklicktes Ziel". Alle Umschalter teilen sich den Zustand.
local stateButtons = {}
local UpdateCopyBars -- weiter unten im Fenster gebaut
local function MarkState()
    for _, b in ipairs(stateButtons) do
        local on = (b.state == editState)
        b.text:SetTextColor(on and 1 or 0.6, on and 0.82 or 0.6, on and 0 or 0.6)
        b:SetBackdropBorderColor(on and 1 or 0.4, on and 0.82 or 0.4, on and 0 or 0.4)
    end
    if UpdateCopyBars then UpdateCopyBars() end
end

local sideButtons = {}
local function MarkSide()
    for _, b in ipairs(sideButtons) do
        local on = (b.side == editSide)
        b.text:SetTextColor(on and 1 or 0.6, on and 0.82 or 0.6, on and 0 or 0.6)
        b:SetBackdropBorderColor(on and 1 or 0.4, on and 0.82 or 0.4, on and 0 or 0.4)
    end
    if UpdateCopyBars then UpdateCopyBars() end
end

local function SideSwitch(pg, y)
    local function SideButton(side, label, x)
        local b = CreateFrame("Button", nil, pg, "BackdropTemplate")
        b:SetSize(150, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        b:SetBackdropColor(0, 0, 0, 0.5)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.text:SetPoint("CENTER")
        b.text:SetText(L(label))
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b.side = side
        b:SetScript("OnClick", function()
            editSide = side
            MarkSide()
            panel.Refresh()
        end)
        table.insert(sideButtons, b)
    end
    SideButton("enemy", "Gegner", LABEL_X - 6)
    SideButton("ally", "Verbündete", LABEL_X + 150)
    local hint = pg:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", LABEL_X - 4, y - 30)
    hint:SetWidth(490)
    hint:SetJustifyH("LEFT")
    hint:SetText(L("Buffs auf Gegnern und auf Verbündeten stellst du hier getrennt ein."))
    return y - 52
end

local function StateSwitch(pg, y)
    local function StateButton(st, label, x)
        local b = CreateFrame("Button", nil, pg, "BackdropTemplate")
        b:SetSize(150, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        b:SetBackdropColor(0, 0, 0, 0.5)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.text:SetPoint("CENTER")
        b.text:SetText(L(label))
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b.state = st
        b:SetScript("OnClick", function()
            editState = st
            MarkState()
            panel.Refresh()
        end)
        table.insert(stateButtons, b)
    end
    StateButton("normal", "Normal", LABEL_X - 6)
    StateButton("target", "Angeklicktes Ziel", LABEL_X + 150)
    local hint = pg:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", LABEL_X - 4, y - 30)
    hint:SetWidth(490)
    hint:SetJustifyH("LEFT")
    hint:SetText(L("Angeklickte Ziele werden größer und mit gelbem Rahmen gezeigt. Hier stellst du beide getrennt ein."))
    return y - 52
end

-- Bringt ein Profil auf den aktuellen Stand (fehlende Werte, alte Versionen umrechnen)
local function PrepareProfile(saved)
    if saved.nameOverDebuffs == false and saved.nameLift == nil then saved.nameLift = "off" end
    saved.nameOverDebuffs = nil
    for k, v in pairs(DEFAULTS) do
        if saved[k] == nil then saved[k] = v end
    end
    -- zwei Sätze für Name & Icon: normal und angeklicktes Ziel
    for _, st in ipairs({ "normal", "target" }) do
        saved[st] = saved[st] or {}
        for k in pairs(STATE_KEYS) do
            if saved[st][k] == nil then saved[st][k] = STATE_DEFAULTS[st][k] end
        end
    end
    if not saved.migratedOwnLevel then
        for _, st in ipairs({ "normal", "target" }) do
            if saved[st].iconX and saved[st].iconX >= 20 then
                saved[st].iconX = saved[st].iconX - 26
            end
        end
        saved.iconX = 3
        saved.migratedOwnLevel = true
    end
    saved.levelSnap = nil
    if saved.castBlinkCC ~= nil then
        saved.castWarn = saved.castBlinkCC and "important" or "off"
        saved.castBlinkCC = nil
    end
    saved.sides = saved.sides or {}
    if not saved.migratedAllyOff then
        if saved.sides.ally then
            saved.sides.ally.buffMode = "off"
            saved.sides.ally.buffMax = 3
        end
        saved.migratedAllyOff = true
    end
    for side, defaults in pairs(SIDE_DEFAULTS) do
        saved.sides[side] = saved.sides[side] or {}
        for k, v in pairs(defaults) do
            if saved.sides[side][k] == nil then
                -- Gegner übernehmen die bisherigen Einstellungen
                if side == "enemy" and saved[k] ~= nil then v = saved[k] end
                saved.sides[side][k] = v
            end
        end
    end
    return saved
end

-- Profile: mehrere Einstellungs-Sätze, pro Charakter wählbar
local META_KEYS = { profiles = true, edited = true, welcomed = true, minimap = true }
local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = DeepCopy(v) end
    return c
end

local function ActiveProfileName()
    return (PlatesWithoutTheBloatChar and PlatesWithoutTheBloatChar.profile) or "Standard"
end

local function UseProfile(name)
    local root = PlatesWithoutTheBloatDB
    if not root.profiles[name] then name = "Standard" end
    PlatesWithoutTheBloatChar = PlatesWithoutTheBloatChar or {}
    PlatesWithoutTheBloatChar.profile = name
    db = PrepareProfile(root.profiles[name])
end

local function ProfileNames()
    local list = {}
    for n in pairs(PlatesWithoutTheBloatDB.profiles) do table.insert(list, n) end
    table.sort(list, function(a, b)
        if a == "Standard" then return true end
        if b == "Standard" then return false end
        return a:lower() < b:lower()
    end)
    return list
end

local function CreatePanel()
    panel = CreateMainFrame()
    local top = panel.contentTop
    panel.controls = {}
    local function Add(c, key)
        table.insert(panel.controls, c)
        return c
    end

    local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", 62, top - 2)
    sub:SetText("|cff4fa3ff" .. (UnitName("player") or "") .. "|r")

    -- Profil-Leiste oben rechts:  Profil: [◀ Name ▶]  [Neu]  [Löschen]
    local profLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    profLabel:SetPoint("TOPRIGHT", -262, top - 2)
    profLabel:SetText(L("Profil:"))

    local prof = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    prof:SetSize(130, 20)
    prof:SetPoint("LEFT", profLabel, "RIGHT", 6, 0)
    prof:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    prof:SetBackdropColor(0, 0, 0, 0.5)
    prof:SetBackdropBorderColor(0.6, 0.5, 0.2)
    local profText = prof:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    profText:SetPoint("LEFT", 20, 0)
    profText:SetPoint("RIGHT", -20, 0)
    profText:SetWordWrap(false)

    local function RefreshAfterProfile()
        profText:SetText(ActiveProfileName())
        panel.Refresh()
        UpdateAll()
    end
    local function StepProfile(dir)
        local list, cur = ProfileNames(), ActiveProfileName()
        local idx = 1
        for i, n in ipairs(list) do if n == cur then idx = i end end
        UseProfile(list[(idx - 1 + dir) % #list + 1])
        RefreshAfterProfile()
    end
    for _, dir in ipairs({ -1, 1 }) do
        local b = CreateFrame("Button", nil, prof)
        b:SetSize(18, 18)
        b:SetPoint(dir < 0 and "LEFT" or "RIGHT", dir < 0 and 1 or -1, 0)
        local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-"
                              or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
        b:SetNormalTexture(base .. "Up")
        b:SetPushedTexture(base .. "Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetScript("OnClick", function() StepProfile(dir) end)
    end

    -- Neues Profil: Name eingeben, startet als Kopie des aktuellen Profils
    StaticPopupDialogs["PLATESWITHOUTTHEBLOAT_NEWPROFILE"] = {
        text = L("Name für das neue Profil:\n(Es startet als Kopie von \"%s\".)"),
        button1 = ACCEPT or "OK",
        button2 = CANCEL or "Abbrechen",
        hasEditBox = true,
        maxLetters = 24,
        OnAccept = function(self)
            local box = self.editBox or self.EditBox
            local name = box and strtrim(box:GetText() or "") or ""
            if name == "" then return end
            local root = PlatesWithoutTheBloatDB
            if root.profiles[name] then
                print("|cffffd200" .. TITLE .. ":|r " .. L("Ein Profil \"%s\" gibt es schon."):format(name))
                return
            end
            root.profiles[name] = DeepCopy(db)
            UseProfile(name)
            RefreshAfterProfile()
        end,
        EditBoxOnEnterPressed = function(self)
            local parent = self:GetParent()
            StaticPopupDialogs["PLATESWITHOUTTHEBLOAT_NEWPROFILE"].OnAccept(parent)
            parent:Hide()
        end,
        EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    StaticPopupDialogs["PLATESWITHOUTTHEBLOAT_DELPROFILE"] = {
        text = L("Profil \"%s\" wirklich löschen?"),
        button1 = YES or "Ja",
        button2 = NO or "Nein",
        OnAccept = function()
            local name = ActiveProfileName()
            if name == "Standard" then return end
            PlatesWithoutTheBloatDB.profiles[name] = nil
            UseProfile("Standard")
            RefreshAfterProfile()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }

    local newBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    newBtn:SetSize(52, 20)
    newBtn:SetPoint("LEFT", prof, "RIGHT", 4, 0)
    newBtn:SetText(L("Neu"))
    newBtn:SetScript("OnClick", function()
        StaticPopup_Show("PLATESWITHOUTTHEBLOAT_NEWPROFILE", ActiveProfileName())
    end)

    local delBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    delBtn:SetSize(62, 20)
    delBtn:SetPoint("LEFT", newBtn, "RIGHT", 2, 0)
    delBtn:SetText(L("Löschen"))
    delBtn:SetScript("OnClick", function()
        if ActiveProfileName() == "Standard" then
            print("|cffffd200" .. TITLE .. ":|r " .. L("Das Profil \"Standard\" kann nicht gelöscht werden."))
            return
        end
        StaticPopup_Show("PLATESWITHOUTTHEBLOAT_DELPROFILE", ActiveProfileName())
    end)
    panel.RefreshProfile = function() profText:SetText(ActiveProfileName()) end

    BuildPreview(panel, top - 22)

    -- Reiter
    local tabs, pages = {}, {}
    local tabY = top - 162
    local function ShowPage(i)
        panel.currentPage = i
        for j, pg in ipairs(pages) do
            pg:SetShown(i == j)
            tabs[j].text:SetTextColor(i == j and 1 or 0.6, i == j and 0.82 or 0.6, i == j and 0 or 0.6)
            tabs[j].line:SetShown(i == j)
        end
    end
    local tabNames = { "Name", "Icon", "Balken", "Level", "Zauber", "Debuffs", "Buffs", "Marker" }
    panel.tabNames, panel.pages = tabNames, pages
    for i, n in ipairs(tabNames) do
        local b = CreateFrame("Button", nil, panel)
        b:SetSize(62, 24)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * 63, tabY)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.text:SetPoint("CENTER")
        b.text:SetText(L(n))
        b.line = b:CreateTexture(nil, "ARTWORK")
        b.line:SetColorTexture(1, 0.82, 0, 1)
        b.line:SetHeight(2)
        b.line:SetPoint("BOTTOMLEFT", 8, 0)
        b.line:SetPoint("BOTTOMRIGHT", -8, 0)
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetScript("OnClick", function() ShowPage(i) end)
        tabs[i] = b

        local pg = CreateFrame("Frame", nil, panel)
        pg:SetPoint("TOPLEFT", 0, tabY - 34)
        pg:SetPoint("BOTTOMRIGHT", 0, 50)
        pages[i] = pg
    end
    local sep = panel:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(1, 1, 1, 0.12)
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", 18, tabY - 26)
    sep:SetPoint("TOPRIGHT", -18, tabY - 26)

    -- Seite 1: Name
    local pg, y = pages[1], -4

    y = StateSwitch(pg, y)

    y = Header(pg, "Name", y)
    Add(Slider(pg, y, "nameSize", 8, 24))
    y = Row(pg, y, "Schriftgröße", "Wie groß der Name über dem Lebensbalken ist.")
    Add(Slider(pg, y, "nameY", -10, 30))
    y = Row(pg, y, "Abstand zum Balken", "Wie weit der Name über dem Balken schwebt. Höher = weiter oben.")
    Add(Check(pg, y, "whiteNames"))
    y = Row(pg, y, "Namen weiß", "An: alle Namen weiß. Aus: Blizzards Farben, z. B. rot für Gegner. Ausschalten braucht Neuladen.")

    -- Seite 2: Klassen-Icon
    pg, y = pages[2], -4
    y = StateSwitch(pg, y)
    y = Header(pg, "Klassen-Icon", y)
    Add(Slider(pg, y, "iconSize", 6, 40))
    y = Row(pg, y, "Größe", "Größe des Klassen-Symbols. Erscheint nur bei Spielern, nicht bei Mobs.")
    Add(Selector(pg, y, "iconShape", ICON_SHAPES))
    y = Row(pg, y, "Ecken", "Form des Icons: eckig, leicht abgerundet oder ganz rund.")
    Add(Slider(pg, y, "iconX", -60, 80))
    y = Row(pg, y, "Abstand seitlich", "Lücke zwischen Level-Box und Icon. Minus schiebt das Icon näher heran.")
    Add(Slider(pg, y, "iconY", -30, 30))
    Row(pg, y, "Hoch / runter", "Plus schiebt das Icon nach oben, Minus nach unten.")

    -- Seite 2: Lebensanzeige
    pg, y = pages[3], -4
    y = Header(pg, "Text im Lebensbalken", y)
    Add(Selector(pg, y, "healthMode", HEALTH_MODES))
    y = Row(pg, y, "Anzeige", "Was als Zahl im Balken steht. \"Wie Blizzard\" lässt alles unverändert.")
    Add(Selector(pg, y, "healthPos", HEALTH_POS))
    y = Row(pg, y, "Position", "Ob der Text links, in der Mitte oder rechts im Balken sitzt.")
    Add(Slider(pg, y, "healthSize", 7, 20))
    y = Row(pg, y, "Schriftgröße", "Wie groß die Zahl ist.")
    Add(Slider(pg, y, "healthX", -40, 40))
    y = Row(pg, y, "Seitlich verschieben", "Feinjustierung nach links (Minus) oder rechts (Plus).")
    Add(Slider(pg, y, "healthY", -20, 20))
    y = Row(pg, y, "Hoch / runter", "Feinjustierung nach oben (Plus) oder unten (Minus).")

    -- Seite 3: Level-Box
    pg, y = pages[4], -4
    y = StateSwitch(pg, y)
    y = Header(pg, "Level-Box", y)
    Add(Check(pg, y, "ownLevel"))
    y = Row(pg, y, "Eigene Level-Box", "Ersetzt Blizzards Level-Box durch eine, die sich frei platzieren lässt.")
    Add(Slider(pg, y, "levelGap", -6, 20))
    y = Row(pg, y, "Abstand zum Balken", "Lücke zwischen Balken und Level-Box. 0 = berührt sich.")
    Add(Slider(pg, y, "levelSize", 10, 32))
    y = Row(pg, y, "Größe", "Wie groß die Level-Box ist.")
    Add(Slider(pg, y, "levelY", -20, 20))
    y = Row(pg, y, "Hoch / runter", "Plus schiebt die Level-Box nach oben, Minus nach unten.")
    Add(Slider(pg, y, "levelFont", 6, 20))
    y = Row(pg, y, "Schriftgröße", "Wie groß die Level-Zahl in der Box ist.")
    Add(Selector(pg, y, "levelAlign", LEVEL_ALIGN))
    y = Row(pg, y, "Zahl ausrichten", "Ob die Zahl links, mittig oder rechts in der Box sitzt.")
    Add(Check(pg, y, "levelElite"))
    y = Row(pg, y, "Elite und Rar zeigen", "Elite: \"+\" hinter der Zahl und heller Goldrand. Rar: Silberrand.")
    Add(Slider(pg, y, "levelGlow", 0, 100))
    Row(pg, y, "Glow beim Ziel", "Wie stark die Level-Box leuchtet, wenn das Ziel angeklickt ist. 0 = aus.")

    -- Seite 4: Zauberleiste
    pg, y = pages[5], -4
    y = StateSwitch(pg, y)
    y = Header(pg, "Zauberleiste der Gegner", y)
    Add(Check(pg, y, "ownCast"))
    y = Row(pg, y, "Eigene Zauberleiste", "Ersetzt Blizzards Leiste unter dem Balken durch eine größere, besser lesbare.")
    Add(Slider(pg, y, "castWidth", 0, 250))
    y = Row(pg, y, "Breite", "Wie breit die Leiste ist. 0 = genau so breit wie der Lebensbalken.")
    Add(Slider(pg, y, "castHeight", 6, 30))
    y = Row(pg, y, "Höhe", "Wie hoch die Leiste ist. Das Zauber-Symbol wächst mit.")
    Add(Slider(pg, y, "castGap", -10, 30))
    y = Row(pg, y, "Abstand zum Balken", "Wie weit die Leiste unter dem Lebensbalken sitzt.")
    Add(Slider(pg, y, "castX", -80, 80))
    y = Row(pg, y, "Links / rechts", "Minus schiebt die Leiste nach links, Plus nach rechts.")
    Add(Slider(pg, y, "castFont", 6, 22))
    y = Row(pg, y, "Schriftgröße", "Wie groß der Name des Zaubers ist.")
    Add(Check(pg, y, "castIcon"))
    y = Row(pg, y, "Zauber-Symbol zeigen", "Das Symbol des Zaubers links neben der Leiste.")
    Add(Check(pg, y, "castGrayNoKick"))
    y = Row(pg, y, "Grau, wenn nicht unterbrechbar", "Die Leiste wird grau, wenn du den Zauber nicht kicken kannst (z. B. mit Earth Shock).")
    Add(Selector(pg, y, "castWarn", CAST_WARN))
    Row(pg, y, "Rot blinken bei", "\"Wichtig\": was Blizzard als gefährlich markiert. \"Auf mich\": wenn der Gegner dich anvisiert.")

    -- Seite 8: Zielmarkierung
    pg, y = pages[8], -4
    y = StateSwitch(pg, y)
    y = Header(pg, "Zielmarkierung (Totenkopf, Stern ...)", y)
    Add(Check(pg, y, "markerMove"))
    y = Row(pg, y, "Neben das Klassen-Icon", "Setzt die Markierung rechts neben das Klassen-Icon, damit sich beide nicht überdecken.")
    Add(Slider(pg, y, "markerGap", -4, 20))
    y = Row(pg, y, "Abstand zum Icon", "Lücke zwischen Klassen-Icon und Markierung.")
    Add(Slider(pg, y, "markerSize", 8, 32))
    y = Row(pg, y, "Größe", "Wie groß die Markierung ist.")


    -- Seite 5: Debuffs
    pg, y = pages[6], -4
    if CONTAINER_OK then
        y = Header(pg, "Deine Debuffs auf Gegnern", y)
        Add(Check(pg, y, "ownDebuffs"))
        y = Row(pg, y, "Über dem Namen zeigen", "Deine Debuffs (z. B. Flame Shock) sitzen über dem Namen statt darauf.")
        Add(Slider(pg, y, "debuffSize", 10, 40))
        y = Row(pg, y, "Größe", "Wie groß die Debuff-Symbole sind.")
        Add(Slider(pg, y, "debuffMax", 1, 10))
        y = Row(pg, y, "Höchstens", "Wie viele Debuffs maximal angezeigt werden.")
        Add(Slider(pg, y, "debuffY", -10, 30))
        y = Row(pg, y, "Abstand zum Namen", "Wie weit die Debuffs über dem Namen schweben.")
        Add(Selector(pg, y, "debuffTimer", TIMER_STYLES))
        Row(pg, y, "Restzeit", "Wie die verbleibende Zeit auf dem Symbol angezeigt wird.")
    else
        -- Notlösung, falls das Spiel die Aura-Anzeige nicht anbietet
        y = Header(pg, "Deine Debuffs auf Gegnern", y)
        Add(Selector(pg, y, "nameLift", NAME_LIFT))
        y = Row(pg, y, "Name springt hoch", "Wann der Name über deine Debuffs springt, damit sie ihn nicht verdecken.")
        Add(Slider(pg, y, "debuffSpace", 0, 40))
        y = Row(pg, y, "Platz für Debuffs", "Wie viel Platz zwischen Balken und Name frei bleibt.")
        local note3 = pg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        note3:SetPoint("TOPLEFT", LABEL_X, y)
        note3:SetWidth(490)
        note3:SetJustifyH("LEFT")
        note3:SetText(L("Dein Spiel bietet die Aura-Anzeige für Addons nicht an. Deshalb gibt es hier nur die Notlösung."))
    end

    -- Seite 6: Buffs
    pg, y = pages[7], -4
    if CONTAINER_OK then
        y = SideSwitch(pg, y)
        y = Header(pg, "Buffs", y)
        Add(Selector(pg, y, "buffMode", function()
            return editSide == "ally" and ALLY_BUFF_MODES or BUFF_MODES
        end))
        y = Row(pg, y, "Anzeigen", "Gegner: \"Nur bannbare\" = was du purgen kannst. Verbündete: \"Nur meine\" = was du selbst gezaubert hast.")
        Add(Slider(pg, y, "buffMax", 1, 8))
        y = Row(pg, y, "Höchstens", "Wie viele Buffs maximal zu sehen sind. Die wichtigsten zuerst.")
        Add(Slider(pg, y, "buffSize", 10, 40))
        y = Row(pg, y, "Größe", "Wie groß die Buff-Symbole links neben dem Balken sind.")
        Add(Slider(pg, y, "buffX", -20, 40))
        y = Row(pg, y, "Abstand zum Balken", "Wie weit die Buffs links vom Balken entfernt sind.")
        Add(Slider(pg, y, "buffY", -30, 40))
        y = Row(pg, y, "Hoch / runter", "Plus schiebt die Buffs nach oben, Minus nach unten.")
        Add(Selector(pg, y, "buffTimer", TIMER_STYLES))
        y = Row(pg, y, "Restzeit", "Wie die verbleibende Zeit auf dem Symbol angezeigt wird.")
        local note4 = pg:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        note4:SetPoint("TOPLEFT", LABEL_X, y + 6)
        note4:SetWidth(490)
        note4:SetJustifyH("LEFT")
        note4:SetText(L("In Dungeons und Raids sperrt Blizzard die Nameplates von Verbündeten für Addons."))
    else
        local note4b = pg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        note4b:SetPoint("TOPLEFT", LABEL_X, y)
        note4b:SetWidth(490)
        note4b:SetJustifyH("LEFT")
        note4b:SetText(L("Dein Spiel bietet die Aura-Anzeige für Addons nicht an."))
    end

    -- Kopier-Leiste ganz unten in Reitern mit Umschalter:
    -- kopiert die Werte NUR dieses Reiters auf die andere Seite (Normal <-> Ziel, Gegner <-> Verbündete)
    local STATE_LABEL = { normal = "Normal", target = "Angeklicktes Ziel" }
    local SIDE_LABEL = { enemy = "Gegner", ally = "Verbündete" }
    local function OtherState() return editState == "normal" and "target" or "normal" end
    local function OtherSide() return editSide == "enemy" and "ally" or "enemy" end
    local copyBars = {}

    local function CopyPage(page, kind)
        local to = kind == "state" and OtherState() or OtherSide()
        for _, c in ipairs(panel.controls) do
            local key = c.TSNKey
            if key and c:GetParent() == page then
                if kind == "state" and STATE_KEYS[key] then
                    db[to][key] = db[editState][key]
                elseif kind == "side" and SIDE_KEYS[key] then
                    local v, fits = db.sides[editSide][key], true
                    if key == "buffMode" then
                        -- Gegner und Verbündete haben unterschiedliche Modi: nur übernehmen, was es drüben gibt
                        fits = false
                        for _, o in ipairs(to == "ally" and ALLY_BUFF_MODES or BUFF_MODES) do
                            if o[1] == v then fits = true end
                        end
                    end
                    if fits then db.sides[to][key] = v end
                end
            end
        end
        if PlatesWithoutTheBloatDB then PlatesWithoutTheBloatDB.edited = true end
        -- danach direkt die Zielseite zeigen
        if kind == "state" then editState = to; MarkState() else editSide = to; MarkSide() end
        panel.Refresh()
        UpdateAll()
    end

    StaticPopupDialogs["PLATESWITHOUTTHEBLOAT_COPY"] = {
        text = L("Alle Einstellungen dieses Reiters von \"%s\" nach \"%s\" kopieren?\n\nDie Werte dort werden überschrieben."),
        button1 = YES or "Ja",
        button2 = NO or "Nein",
        OnAccept = function(_, data) if data then CopyPage(data.page, data.kind) end end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }

    local function CopyBar(page, kind)
        local line = page:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 0.82, 0, 0.25)
        line:SetHeight(1)
        line:SetPoint("BOTTOMLEFT", 18, 36)
        line:SetPoint("BOTTOMRIGHT", -18, 36)
        local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
        b:SetSize(300, 22)
        b:SetPoint("BOTTOM", 0, 8)
        b.kind = kind
        b:SetScript("OnClick", function()
            local from, to
            if kind == "state" then from, to = STATE_LABEL[editState], STATE_LABEL[OtherState()]
            else from, to = SIDE_LABEL[editSide], SIDE_LABEL[OtherSide()] end
            StaticPopup_Show("PLATESWITHOUTTHEBLOAT_COPY", L(from), L(to), { page = page, kind = kind })
        end)
        table.insert(copyBars, b)
    end
    UpdateCopyBars = function()
        for _, b in ipairs(copyBars) do
            local to = b.kind == "state" and STATE_LABEL[OtherState()] or SIDE_LABEL[OtherSide()]
            b:SetText(L("Alles nach \"%s\" kopieren"):format(L(to)))
        end
    end
    for _, i in ipairs({ 1, 2, 4, 5, 8 }) do CopyBar(pages[i], "state") end
    if CONTAINER_OK then CopyBar(pages[7], "side") end

    -- Fußzeile
    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 22, 22)
    hint:SetText(L("/pwtb öffnet dieses Fenster  ·  Änderungen gelten sofort"))

    -- Knopf zum Neuladen: erscheint nur, wenn eine Änderung ihn braucht
    local reload = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reload:SetSize(130, 22)
    reload:SetPoint("BOTTOMRIGHT", -174, 16)
    reload:SetText(L("UI neu laden"))
    reload:SetScript("OnClick", function()
        if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
    end)
    reload:Hide()
    panel.NeedReload = function()
        reload:Show()
        hint:SetText("|cffffd200" .. L("Eine Änderung greift erst nach dem Neuladen.") .. "|r")
    end

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetSize(150, 22)
    reset:SetPoint("BOTTOMRIGHT", -18, 16)
    reset:SetText(L("Reiter zurücksetzen"))
    -- Setzt nur die Einstellungen des offenen Reiters zurück
    -- (bei Reitern mit Umschalter nur die gerade gewählte Seite: Normal/Ziel bzw. Gegner/Verbündete)
    local function ResetCurrentPage()
        local page = panel.pages[panel.currentPage]
        for _, c in ipairs(panel.controls) do
            local key = c.TSNKey
            if key and c:GetParent() == page then
                local default = DEFAULTS[key]
                if SIDE_KEYS[key] then default = SIDE_DEFAULTS[editSide][key] end
                if STATE_KEYS[key] then default = STATE_DEFAULTS[editState][key] end
                if default ~= nil then Set(key, default) end
            end
        end
        panel.Refresh()
        UpdateAll()
    end

    StaticPopupDialogs["PLATESWITHOUTTHEBLOAT_RESET"] = {
        text = L("Einstellungen im Reiter \"%s\" auf Standard zurücksetzen?\n\nDie anderen Reiter bleiben unverändert."),
        button1 = YES or "Ja",
        button2 = NO or "Nein",
        OnAccept = ResetCurrentPage,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    reset:SetScript("OnClick", function()
        StaticPopup_Show("PLATESWITHOUTTHEBLOAT_RESET", L(panel.tabNames[panel.currentPage] or ""))
    end)

    panel.Refresh = function()
        if panel.RefreshProfile then panel.RefreshProfile() end
        for _, c in ipairs(panel.controls) do c.Refresh() end
        UpdatePreview()
    end
    ShowPage(1)
    MarkState()
    MarkSide()
end

local function TogglePanel()
    if not panel then
        local _, myClass = UnitClass("player")
        for i, c in ipairs(CLASSES) do if c == myClass then previewIndex = i end end
        CreatePanel()
    end
    if panel:IsShown() then
        panel:Hide()
    else
        panel:Show()
        panel.Refresh()
    end
end

local function ShowPanel()
    if not (panel and panel:IsShown()) then TogglePanel() end
end

------------------------------------------------------------------------
-- Minimap-Symbol (ohne Zusatz-Bibliotheken)
------------------------------------------------------------------------

-- Bild für das Minimap-Symbol (icon.tga im Addon-Ordner)
local MINIMAP_ICON = "Interface\\AddOns\\PlatesWithoutTheBloat\\icon"
local mmButton

local function MinimapSettings()
    PlatesWithoutTheBloatDB.minimap = PlatesWithoutTheBloatDB.minimap or { hide = false, angle = 215 }
    return PlatesWithoutTheBloatDB.minimap
end

local function PlaceMinimapButton()
    if not mmButton then return end
    local a = math.rad(MinimapSettings().angle or 215)
    local r = Minimap:GetWidth() / 2 + 5
    mmButton:ClearAllPoints()
    mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function CreateMinimapButton()
    local b = CreateFrame("Button", "PlatesWithoutTheBloatMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(19, 19)
    icon:SetPoint("CENTER", 0, 0)
    icon:SetTexture(MINIMAP_ICON)
    -- rund zuschneiden, damit es in den Ring passt
    local mask = b:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    b.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b:SetScript("OnClick", function() TogglePanel() end)
    -- Ziehen: Symbol wandert am Rand der Minimap entlang
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale
            MinimapSettings().angle = math.deg(math.atan2(py - my, px - mx))
            PlaceMinimapButton()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(TITLE)
        GameTooltip:AddLine(L("Klicken: Einstellungen öffnen"), 1, 1, 1)
        GameTooltip:AddLine(L("Ziehen: Symbol verschieben"), 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    mmButton = b
end

local function UpdateMinimapButton()
    local hide = MinimapSettings().hide
    if hide then
        if mmButton then mmButton:Hide() end
        return
    end
    if not mmButton then CreateMinimapButton() end
    PlaceMinimapButton()
    mmButton:Show()
end

------------------------------------------------------------------------
-- Eintrag im Spielmenü unter Optionen > AddOns
------------------------------------------------------------------------

local function RegisterSettingsCategory()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local f = CreateFrame("Frame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(TITLE)

    local desc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(500)
    desc:SetJustifyH("LEFT")
    desc:SetText(L("Alle Einstellungen findest du im eigenen Fenster. Du kannst es auch jederzeit mit /pwtb öffnen."))

    local open = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    open:SetSize(200, 26)
    open:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
    open:SetText(L("Einstellungen öffnen"))
    open:SetScript("OnClick", function()
        -- Spielmenü schließen, damit das Fenster frei sichtbar ist
        if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
        if GameMenuFrame and GameMenuFrame:IsShown() then pcall(HideUIPanel, GameMenuFrame) end
        ShowPanel()
    end)

    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", open, "BOTTOMLEFT", -4, -14)
    local cbText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cbText:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cbText:SetText(L("Minimap-Symbol zeigen"))
    cb:SetScript("OnClick", function(self)
        MinimapSettings().hide = not self:GetChecked()
        UpdateMinimapButton()
    end)
    f:SetScript("OnShow", function() cb:SetChecked(not MinimapSettings().hide) end)

    local category = Settings.RegisterCanvasLayoutCategory(f, TITLE)
    Settings.RegisterAddOnCategory(category)
end

------------------------------------------------------------------------
-- Events und Hooks
------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("NAME_PLATE_UNIT_ADDED")
ev:RegisterEvent("UNIT_NAME_UPDATE")
ev:RegisterEvent("UNIT_HEALTH")
ev:RegisterEvent("UNIT_MAXHEALTH")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
for _, e in ipairs({ "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE" }) do
    ev:RegisterEvent(e)
end
local CAST_START = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_DELAYED = true,
    UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_CHANNEL_UPDATE = true }

-- Hast du gerade einen deiner Debuffs auf dein Ziel gewirkt?
local function OnPlayerCast(spellID)
    local ok, name = pcall(function()
        return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
            or (GetSpellInfo and GetSpellInfo(spellID))
    end)
    if not ok or not name then return end
    local okLookup, duration = pcall(function() return DEBUFF_SPELLS[name] end)
    if not okLookup or not duration then return end

    local plate = C_NamePlate.GetNamePlateForUnit("target")
    local uf = plate and plate.UnitFrame
    if not uf then return end
    uf.TSNDebuffUntil = GetTime() + duration
    Update(uf.unit)
    C_Timer.After(duration + 0.1, function()
        if uf.unit then Update(uf.unit) end -- Name wieder runter
    end)
end

ev:SetScript("OnEvent", function(_, event, arg, _, spellID)
    if event == "ADDON_LOADED" then
        if arg == ADDON then
            -- Umzug vom alten Namen "TafkatSimpleNames": alte Einstellungen einmal übernehmen
            if PlatesWithoutTheBloatDB == nil and TafkatSimpleNamesDB ~= nil then
                PlatesWithoutTheBloatDB = TafkatSimpleNamesDB
            end
            if PlatesWithoutTheBloatChar == nil and TafkatSimpleNamesChar ~= nil then
                PlatesWithoutTheBloatChar = TafkatSimpleNamesChar
            end
            TafkatSimpleNamesDB, TafkatSimpleNamesChar = nil, nil
            PlatesWithoutTheBloatDB = PlatesWithoutTheBloatDB or {}
            local root = PlatesWithoutTheBloatDB
            -- Umstieg auf Profile: bisherige Einstellungen werden das Profil "Standard"
            if not root.profiles then
                local old = {}
                for k, v in pairs(root) do
                    if not META_KEYS[k] then old[k] = v; root[k] = nil end
                end
                root.profiles = { Standard = old }
            end
            root.profiles.Standard = root.profiles.Standard or {}
            UseProfile(ActiveProfileName())
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        pcall(RegisterSettingsCategory)
        pcall(UpdateMinimapButton)
        -- Frisch installiert: Fenster einmal von selbst öffnen, bis zum ersten Mal etwas eingestellt wurde
        -- nur ein einziges Mal nach der Installation
        if PlatesWithoutTheBloatDB and not PlatesWithoutTheBloatDB.edited
           and not PlatesWithoutTheBloatDB.welcomed then
            PlatesWithoutTheBloatDB.welcomed = true
            C_Timer.After(2, function()
                if not (panel and panel:IsShown()) then TogglePanel() end
            end)
        end
        return
    end
    if not db then return end
    if event:find("^UNIT_SPELLCAST") then
        if event == "UNIT_SPELLCAST_SUCCEEDED" and arg == "player" then OnPlayerCast(spellID) end
        if arg and arg:find("^nameplate") then
            local plate = C_NamePlate.GetNamePlateForUnit(arg)
            local uf = plate and plate.UnitFrame
            if uf then
                if CAST_START[event] then StartCast(uf, arg) else StopCast(uf) end
            end
        end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED"
        or event == "PLAYER_TARGET_CHANGED" or event:find("^PLAYER_SOFT_") then
        if event == "PLAYER_TARGET_CHANGED" then TSNUpdateEscape() end
        UpdateAll()
        return
    end
    if event == "NAME_PLATE_UNIT_REMOVED" then
        local plate = C_NamePlate.GetNamePlateForUnit(arg)
        local uf = plate and plate.UnitFrame
        if uf then
            uf.TSNDebuffUntil = nil
            DisableContainer(uf.TSNDebuffs)
            DisableContainer(uf.TSNBuffs)
            StopCast(uf)
        end
        return
    end
    if not db or not arg or not arg:find("^nameplate") then return end
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        local plate = C_NamePlate.GetNamePlateForUnit(arg)
        if plate and plate.UnitFrame then UpdateHealth(plate.UnitFrame, arg) end
    else
        Update(arg)
        -- Nameplate erscheint, während der Gegner schon zaubert
        if event == "NAME_PLATE_UNIT_ADDED" then
            local plate = C_NamePlate.GetNamePlateForUnit(arg)
            if plate and plate.UnitFrame then StartCast(plate.UnitFrame, arg) end
        end
    end
end)

local function HookAfter(funcName)
    if _G[funcName] then
        hooksecurefunc(funcName, function(frame)
            if frame and frame.unit then Update(frame.unit) end
        end)
    end
end
HookAfter("CompactUnitFrame_UpdateName")
HookAfter("CompactUnitFrame_UpdateAll")
HookAfter("DefaultCompactNamePlateFrameAnchorInternal")

------------------------------------------------------------------------
-- Slash-Befehle
------------------------------------------------------------------------

SLASH_PLATESWITHOUTTHEBLOAT1 = "/pwtb"
SLASH_PLATESWITHOUTTHEBLOAT2 = "/bloat"
-- Testet, welche Wege das Spiel zum Auslesen von Gegner-Buffs zulässt
local function TestAuras()
    local unit = "target"
    if not UnitExists(unit) then
        print(TITLE .. ": Erst einen Gegner mit Buffs anklicken.")
        return
    end
    local function short(e) return tostring(e):gsub("^.-:%d+: ", ""):sub(1, 70) end
    print("|cffffd200" .. TITLE .. " Auren-Test|r  Kampf: " .. tostring(InCombatLockdown()))
    print("  GetUnitAuraInstanceIDs: " .. tostring(C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs ~= nil)
        .. "  GetUnitAuras: " .. tostring(C_UnitAuras and C_UnitAuras.GetUnitAuras ~= nil))

    local filters = { "HELPFUL", "HELPFUL|RAID", "HELPFUL|RAID_PLAYER_DISPELLABLE",
                      "HELPFUL|INCLUDE_NAME_PLATE_ONLY", "HELPFUL|IMPORTANT" }
    for _, filter in ipairs(filters) do
        local ok, res = pcall(function()
            local count, firstIcon = 0, nil
            for i = 1, 40 do
                local a = C_UnitAuras.GetAuraDataByIndex(unit, i, filter)
                if not a then break end
                count = count + 1
                if i == 1 then firstIcon = a.icon end
            end
            local secret = firstIcon ~= nil and issecretvalue and issecretvalue(firstIcon)
            return count .. " Stück, Icon geheim: " .. tostring(secret)
        end)
        print("  " .. filter .. " -> " .. (ok and res or ("|cffff5555Fehler:|r " .. short(res))))
    end

    if C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs then
        local ok, res = pcall(function()
            local ids = C_UnitAuras.GetUnitAuraInstanceIDs(unit, "HELPFUL")
            return ids and #ids or "nil"
        end)
        print("  InstanceIDs HELPFUL -> " .. (ok and tostring(res) or ("|cffff5555Fehler:|r " .. short(res))))
    end
end

SlashCmdList.PLATESWITHOUTTHEBLOAT = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    if msg == "minimap" then
        MinimapSettings().hide = not MinimapSettings().hide
        UpdateMinimapButton()
        return
    end
    TogglePanel()
end
