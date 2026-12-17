local addonName, ns = ...

local TITLE = "SavedDungeons"
local PADDING = 10
local HEADER_HEIGHT = 30
local ROW_HEIGHT = 16
local LINE_HEIGHT = 14
local COLUMN_GAP = 14
local KILLS_COLUMN = 40
local REALS_COLUMN = 62
-- Long enough to move the mouse from the icon onto the list.
local HIDE_DELAY = 0.3
local DEFAULT_MINIMAP_ANGLE = 200

local KILLED_COLOR = { 1, 0.5, 0 }
local ALIVE_COLOR = { 0.1, 1, 0.1 }
local PLAIN_COLOR = { 1, 1, 1 }
local STARTED_COLOR = { 1, 1, 0 }
local COMPLETE_COLOR = { 0.5, 0.5, 0.5 }
local SKULL = "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:14:14|t"
local COIN = "|T" .. ns.REAL_ICON .. ":12:12|t"
local TICK = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t"

local popout, bossPanel, minimapButton, iconLibrary, minimapCheckbox, brokerObject
local rows, bossLines = {}, {}
local shownDungeon
local brokerRefreshScheduled

local function byName(a, b)
    return a.name:lower() < b.name:lower()
end

local function progressColor(looted, total)
    if total > 0 and looted >= total then
        return COMPLETE_COLOR
    elseif total > 0 and looted * 4 >= total * 3 then
        return KILLED_COLOR
    elseif looted > 1 then
        return STARTED_COLOR
    end
    return PLAIN_COLOR
end

local function createPanel(name, parent)
    local panel = CreateFrame("Frame", name, parent, "BackdropTemplate")
    panel:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    panel:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    panel:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    panel:SetFrameStrata("TOOLTIP")
    panel:SetClampedToScreen(true)
    panel:Hide()
    return panel
end

local function formatDuration(seconds)
    local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
    if hours > 0 then
        return hours .. "h " .. minutes .. "m"
    end
    return minutes .. "m"
end

local function bossLabel(boss)
    if boss.rare then
        return boss.name .. " |cff9d9d9d(rare)|r"
    elseif boss.optional then
        return boss.name .. " |cff9d9d9d(optional)|r"
    end
    return boss.name
end

local function realLabel(boss)
    local reals = ns.Reals(boss)
    if reals == 0 then
        return ""
    end
    local label = reals > 1 and (reals .. " " .. COIN) or COIN
    return ns.IsRealLooted(boss) and (label .. " " .. TICK) or label
end

local function acquireBossLine(index)
    local line = bossLines[index]
    if not line then
        line = {
            name = bossPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall"),
            real = bossPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall"),
        }
        local offset = -(HEADER_HEIGHT + 14 + (index - 1) * LINE_HEIGHT)
        line.name:SetPoint("TOPLEFT", PADDING, offset)
        line.real:SetPoint("TOPRIGHT", -PADDING, offset)
        bossLines[index] = line
    end
    return line
end

-- Beside the list, level with the hovered dungeon; on the left when the right has no room.
local function placeBossPanel(row, width)
    bossPanel:ClearAllPoints()
    local right = popout:GetRight()
    local screenRight = UIParent:GetRight() * UIParent:GetEffectiveScale() / popout:GetEffectiveScale()
    if right and right + width > screenRight then
        bossPanel:SetPoint("TOPRIGHT", row, "TOPLEFT", 2 - PADDING, PADDING)
    else
        bossPanel:SetPoint("TOPLEFT", row, "TOPRIGHT", PADDING - 2, PADDING)
    end
end

local function showBosses(row)
    local dungeon = row.dungeon
    shownDungeon = dungeon
    local killed, total, _, realsTotal = ns.Progress(dungeon)
    bossPanel.title:SetText(dungeon.name)
    bossPanel.summary:SetText(("%s %d-%d, %d/%d bosses"):format(dungeon.raid and "Raid, level" or "Level",
        dungeon.min, dungeon.max, killed, total))

    local bosses = {}
    for index, boss in ipairs(dungeon.bosses) do
        bosses[index] = boss
    end
    table.sort(bosses, byName)

    local nameWidth, realWidth = 0, 0
    for index, boss in ipairs(bosses) do
        local line = acquireBossLine(index)
        local isKilled = ns.IsKilled(boss)
        line.name:SetText(isKilled and (bossLabel(boss) .. " " .. SKULL) or bossLabel(boss))
        line.name:SetTextColor(unpack(isKilled and KILLED_COLOR or ALIVE_COLOR))
        line.real:SetText(realLabel(boss))
        line.name:Show()
        line.real:Show()
        nameWidth = math.max(nameWidth, line.name:GetStringWidth())
        realWidth = math.max(realWidth, line.real:GetStringWidth())
    end
    for index = #dungeon.bosses + 1, #bossLines do
        bossLines[index].name:Hide()
        bossLines[index].real:Hide()
    end

    local height = HEADER_HEIGHT + 14 + #dungeon.bosses * LINE_HEIGHT + PADDING
    if realsTotal > 0 then
        bossPanel.legend:SetText(COIN .. " gives a Real    " .. TICK .. " collected today")
        bossPanel.legend:Show()
        height = height + LINE_HEIGHT + 4
    else
        bossPanel.legend:Hide()
    end
    local width = math.max(nameWidth + COLUMN_GAP + realWidth, bossPanel.title:GetStringWidth(),
        bossPanel.summary:GetStringWidth(), realsTotal > 0 and bossPanel.legend:GetStringWidth() or 0)
        + PADDING * 2
    bossPanel:SetSize(width, height)
    placeBossPanel(row, width)
    bossPanel:Show()
end

local function acquireRow(index)
    local row = rows[index]
    if not row then
        row = CreateFrame("Button", nil, popout)
        row:SetHeight(ROW_HEIGHT)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", 2, 0)
        row.kills = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.reals = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.reals:SetPoint("RIGHT", -2, 0)
        row:SetScript("OnEnter", showBosses)
        rows[index] = row
    end
    return row
end

local function renderSection(title, heading, entries, rowIndex, y, hasReals)
    if #entries == 0 then
        heading:Hide()
        return rowIndex, y, hasReals, 0
    end

    heading:SetText(title)
    heading:ClearAllPoints()
    heading:SetPoint("TOPLEFT", PADDING, -y)
    heading:Show()
    y = y + LINE_HEIGHT + 2
    local nameWidth = 0

    for _, dungeon in ipairs(entries) do
        rowIndex = rowIndex + 1
        local row = acquireRow(rowIndex)
        local killed, total, realsLooted, realsTotal = ns.Progress(dungeon)
        row.dungeon = dungeon
        row.name:SetText(dungeon.name)
        local color = PLAIN_COLOR
        if total > 0 and killed == total then
            color = COMPLETE_COLOR
        else
            for _, boss in ipairs(dungeon.bosses) do
                if ns.IsKilled(boss) then
                    color = STARTED_COLOR
                    break
                end
            end
        end
        row.name:SetTextColor(unpack(color))
        row.kills:SetText(killed .. "/" .. total)
        local numberColor = progressColor(realsLooted, realsTotal)
        row.kills:SetTextColor(unpack(numberColor))
        row.reals:SetText(realsTotal > 0 and (realsLooted .. "/" .. realsTotal .. " " .. COIN) or "")
        row.reals:SetTextColor(unpack(numberColor))
        hasReals = hasReals or realsTotal > 0
        nameWidth = math.max(nameWidth, row.name:GetStringWidth())
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PADDING, -y)
        row:Show()
        y = y + ROW_HEIGHT
    end

    return rowIndex, y + 4, hasReals, nameWidth
end

local function footerText()
    local lines = {}
    local owned, cap = ns.RealsOwned()
    if owned then
        local color = owned > 125 and "|cffff4040" or owned >= 100 and "|cffffff00" or "|cff19ff19"
        lines[#lines + 1] = "Tarnished Undermine Reals: " .. color .. owned .. (cap and ("/" .. cap) or "") .. "|r"
        if cap and owned >= cap then
            lines[#lines + 1] = "|cffff4040You cannot carry more. Spend some at Pix Xizzix in Booty Bay.|r"
        end
    end
    lines[#lines + 1] = "Reals collected today: " .. ns.RealsCollectedToday() .. " " .. COIN
    local seconds = ns.SecondsUntilReset()
    if seconds then
        lines[#lines + 1] = "Daily reset in " .. formatDuration(seconds)
    end
    return table.concat(lines, "\n"), #lines
end

local function refreshPopout()
    local level = UnitLevel("player")
    local dungeons, raids = {}, {}
    for _, entry in ipairs(ns.DungeonsForLevel(level)) do
        local section = entry.raid and raids or dungeons
        section[#section + 1] = entry
    end
    table.sort(dungeons, byName)
    table.sort(raids, byName)
    popout.level:SetText("Level " .. level)

    local nameWidth, hasReals = 0, false
    local rowIndex = 0
    local y = HEADER_HEIGHT
    local sectionWidth
    rowIndex, y, hasReals, sectionWidth =
        renderSection("Dungeons", popout.dungeonsHeading, dungeons, rowIndex, y, hasReals)
    nameWidth = math.max(nameWidth, sectionWidth)
    rowIndex, y, hasReals, sectionWidth =
        renderSection("Raids", popout.raidsHeading, raids, rowIndex, y, hasReals)
    nameWidth = math.max(nameWidth, sectionWidth)
    for index = rowIndex + 1, #rows do
        rows[index]:Hide()
    end
    popout.empty:SetShown(rowIndex == 0)

    local footer, footerLines = footerText()
    popout.footer:SetText(footer)
    local realsColumn = hasReals and REALS_COLUMN or 0
    local width = math.max(nameWidth + COLUMN_GAP + KILLS_COLUMN + realsColumn,
        popout.title:GetStringWidth() + COLUMN_GAP + popout.level:GetStringWidth(),
        popout.empty:GetStringWidth(), popout.dungeonsHeading:GetStringWidth(),
        popout.raidsHeading:GetStringWidth(), popout.footer:GetStringWidth())
    for index = 1, rowIndex do
        rows[index]:SetWidth(width)
        rows[index].kills:ClearAllPoints()
        rows[index].kills:SetPoint("RIGHT", -2 - realsColumn, 0)
    end
    popout:SetSize(width + PADDING * 2,
        math.max(y, HEADER_HEIGHT + ROW_HEIGHT) + footerLines * 12 + PADDING + 8)
end

-- Fill the list for a new owner. Whoever calls this places and shows it.
local function preparePopout(owner)
    popout:Hide()
    popout:ClearAllPoints()
    popout.owner = owner
    refreshPopout()
end

local function showPopoutAt(owner)
    preparePopout(owner)
    popout:SetScale(1)
    local x, y = owner:GetCenter()
    local scale = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local vertical = y * scale > UIParent:GetHeight() / 2 and "TOP" or "BOTTOM"
    local horizontal = x * scale > UIParent:GetWidth() / 2 and "RIGHT" or "LEFT"
    popout:SetPoint(vertical .. horizontal, owner, (vertical == "TOP" and "BOTTOM" or "TOP") .. horizontal)
    popout:Show()
end

local function createPopout()
    popout = createPanel("SavedDungeonsPopout", UIParent)
    popout:EnableMouse(true)
    popout.title = popout:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    popout.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    popout.title:SetText(TITLE)
    popout.level = popout:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    popout.level:SetPoint("TOPRIGHT", -PADDING, -PADDING - 1)
    popout.empty = popout:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    popout.empty:SetPoint("TOPLEFT", PADDING, -HEADER_HEIGHT)
    popout.empty:SetText("No dungeons or raids for your level yet.")
    popout.dungeonsHeading = popout:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    popout.raidsHeading = popout:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    popout.footer = popout:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    popout.footer:SetPoint("BOTTOMLEFT", PADDING, PADDING)
    popout.footer:SetJustifyH("LEFT")

    popout:SetScript("OnUpdate", function(self, elapsed)
        local owner = self.owner
        if owner:IsVisible() and (owner:IsMouseOver() or self:IsMouseOver()) then
            self.away = 0
            return
        end
        self.away = self.away + elapsed
        if self.away > HIDE_DELAY then
            self:Hide()
        end
    end)
    popout:SetScript("OnShow", function(self)
        self.away = 0
    end)
    popout:SetScript("OnHide", function()
        bossPanel:Hide()
    end)

    bossPanel = createPanel("SavedDungeonsBossPanel", popout)
    bossPanel.title = bossPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    bossPanel.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    bossPanel.summary = bossPanel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    bossPanel.summary:SetPoint("TOPLEFT", PADDING, -PADDING - 15)
    bossPanel.legend = bossPanel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    bossPanel.legend:SetPoint("BOTTOMLEFT", PADDING, PADDING)
end

local function brokerProgress()
    local killed, total = 0, 0
    for _, dungeon in ipairs(ns.DungeonsForLevel(UnitLevel("player"))) do
        local dungeonKilled, dungeonTotal = ns.Progress(dungeon)
        killed = killed + dungeonKilled
        total = total + dungeonTotal
    end
    return killed, total
end

local function scheduleBrokerRefresh()
    if not brokerObject or brokerRefreshScheduled then
        return
    end
    local seconds = ns.SecondsUntilReset()
    if seconds then
        brokerRefreshScheduled = true
        C_Timer.After(seconds + 1, function()
            brokerRefreshScheduled = false
            ns.Refresh()
            scheduleBrokerRefresh()
        end)
    end
end

function ns.Refresh()
    if brokerObject then
        local killed, total = brokerProgress()
        brokerObject.text = ("%d/%d"):format(killed, total)
    end
    if not popout:IsShown() then
        return
    end
    refreshPopout()
    if bossPanel:IsShown() then
        for _, row in ipairs(rows) do
            if row:IsShown() and row.dungeon == shownDungeon then
                showBosses(row)
            end
        end
    end
end

local function placeMinimapButton()
    local angle = math.rad(ns.db.minimap.angle or DEFAULT_MINIMAP_ANGLE)
    local x, y = math.cos(angle), math.sin(angle)
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        x = math.max(-1, math.min(x * 1.42, 1))
        y = math.max(-1, math.min(y * 1.42, 1))
    end
    local radius = Minimap:GetWidth() / 2 + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end

local function dragMinimapButton()
    local centerX, centerY = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    ns.db.minimap.angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
    placeMinimapButton()
end

function ns.UpdateMinimapButton()
    local hide = ns.db.minimap.hide
    if minimapCheckbox then
        minimapCheckbox:SetChecked(not hide)
    end
    if not iconLibrary then
        if minimapButton then
            minimapButton:SetShown(not hide)
        end
    elseif hide then
        iconLibrary:Hide(TITLE)
    else
        iconLibrary:Show(TITLE)
    end
end

function ns.RegisterOptions()
    local panel = CreateFrame("Frame", "SavedDungeonsOptions")
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(TITLE)
    minimapCheckbox = CreateFrame("CheckButton", "SavedDungeonsMinimapCheckbox", panel, "UICheckButtonTemplate")
    minimapCheckbox:SetPoint("TOPLEFT", 16, -54)
    minimapCheckbox:SetSize(24, 24)
    minimapCheckbox:SetChecked(not ns.db.minimap.hide)
    local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", minimapCheckbox, "RIGHT", 4, 0)
    label:SetText("Show minimap icon")
    minimapCheckbox:SetScript("OnClick", function(self)
        ns.db.minimap.hide = not self:GetChecked()
        ns.UpdateMinimapButton()
    end)
    panel:SetScript("OnShow", function()
        minimapCheckbox:SetChecked(not ns.db.minimap.hide)
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
    Settings.RegisterAddOnCategory(category)
end

local function createOwnMinimapButton()
    minimapButton = CreateFrame("Button", "SavedDungeonsMinimapButton", Minimap)
    minimapButton:SetSize(31, 31)
    -- Fixed, or the button can end up behind the minimap when another addon moves the minimap.
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetFixedFrameStrata(true)
    minimapButton:SetFrameLevel(8)
    minimapButton:SetFixedFrameLevel(true)
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture(ns.REAL_ICON)
    local border = minimapButton:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetScript("OnDragStart", function(self)
        popout:Hide()
        self:SetScript("OnUpdate", dragMinimapButton)
    end)
    minimapButton:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    minimapButton:SetScript("OnEnter", function(self)
        if not self:GetScript("OnUpdate") then
            showPopoutAt(self)
        end
    end)
    placeMinimapButton()
end

-- Most setups have LibDBIcon, the library nearly every addon makes its minimap button with.
-- A button made by it is one that minimap addons such as SexyMap know how to place and show.
function ns.CreateMinimapButton()
    local dataBroker = LibStub and LibStub("LibDataBroker-1.1", true)
    if dataBroker and not brokerObject then
        brokerObject = {
            type = "data source",
            label = TITLE,
            text = "0/0",
            icon = ns.REAL_ICON,
            OnEnter = showPopoutAt,
            OnClick = function(frame, button)
                if button == "LeftButton" then
                    showPopoutAt(frame)
                end
            end,
            OnTooltipShow = function(tooltip)
                local killed, total = brokerProgress()
                tooltip:AddLine(TITLE)
                tooltip:AddLine(("%d/%d bosses completed for your level"):format(killed, total))
            end,
        }
        dataBroker:NewDataObject(TITLE, brokerObject)
    end

    iconLibrary = LibStub and LibStub("LibDBIcon-1.0", true)
    if iconLibrary then
        iconLibrary:Register(TITLE, brokerObject or { icon = ns.REAL_ICON, OnEnter = showPopoutAt }, ns.db.minimap)
    else
        createOwnMinimapButton()
    end
    ns.UpdateMinimapButton()
    ns.Refresh()
    scheduleBrokerRefresh()
end

-- Titan Panel shows the list for us: it decides when a plugin may show its popup and where.
local function createTitanPlugin()
    local button = CreateFrame("Button", TitanUtils_ButtonName(TITLE), CreateFrame("Frame", nil, UIParent),
        "TitanPanelComboTemplate")
    button:SetFrameStrata("FULLSCREEN")
    button.registry = {
        id = TITLE,
        category = "Information",
        version = C_AddOns.GetAddOnMetadata(addonName, "Version"),
        menuText = TITLE,
        notes = "Lists the dungeons for your level, the bosses you killed today and the "
            .. "Tarnished Undermine Reals you collected.",
        icon = ns.REAL_ICON,
        iconWidth = 16,
        tooltipDisplayFrame = popout,
        -- An empty value makes Titan treat the title as a label, which its menu can hide.
        buttonTextFunction = function()
            return TITLE, ""
        end,
        menuContextFunction = function(_, root)
            Titan_Menu.AddSelectorGeneric(root, "Show minimap button", function()
                return not ns.db.minimap.hide
            end, function()
                ns.db.minimap.hide = not ns.db.minimap.hide
                ns.UpdateMinimapButton()
            end, {})
        end,
        controlVariables = { ShowIcon = true, ShowLabelText = true, DisplayOnRightSide = true },
        savedVariables = { ShowIcon = 1, ShowLabelText = 1, DisplayOnRightSide = false },
    }
    button:SetScript("OnEnter", function(self)
        preparePopout(self)
        TitanPanelButton_OnEnter(self)
    end)
    button:SetScript("OnClick", function(self, mouseButton)
        popout:Hide()
        TitanPanelButton_OnClick(self, mouseButton)
    end)
end

createPopout()
if Titan_G and Titan_G.plugins and TitanPanelButton_OnEnter then
    createTitanPlugin()
end
