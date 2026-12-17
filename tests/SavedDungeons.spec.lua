-- Run from the addon folder with Lua 5.1: lua tests\SavedDungeons.spec.lua

local INCENDIUS = "Creature-0-1-230-0-9017-0000000001"
local THAURISSAN = "Creature-0-1-230-0-9019-0000000002"
local GERSTAHN = "Creature-0-1-230-0-9018-0000000003"
local PANZOR = "Creature-0-1-230-0-8923-0000000004"
local ANUBSHIAH = "Creature-0-1-230-0-9031-0000000005"
-- Stands for a value the game hides from addons inside an instance.
local SECRET = {}

local serverTime, uptime, untilReset, playerLevel, realsOwned
local units, loot, printed, titan, dataObjects
local frames
local savedInstances, raidRequests, settingsCategory

-- A stand-in for the game's frames. Calling a method it does not know fails the test.
local methods = {}
for _, name in ipairs({
    "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetFrameStrata", "SetFrameLevel",
    "SetClampedToScreen", "EnableMouse", "SetHighlightTexture", "SetJustifyH", "SetTexture",
    "RegisterForDrag", "SetFixedFrameStrata", "SetFixedFrameLevel",
}) do
    methods[name] = function() end
end
function methods:SetScript(name, handler) self.scripts[name] = handler end
function methods:GetScript(name) return self.scripts[name] end
function methods:RegisterEvent(event) self.events[event] = true end
function methods:UnregisterEvent(event) self.events[event] = nil end
function methods:Show()
    if not self.shown then
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
end
function methods:Hide()
    if self.shown then
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
end
function methods:SetShown(shown) if shown then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:IsMouseOver() return self.mouseOver end
function methods:SetText(text) self.text = text end
function methods:SetChecked(checked) self.checked = not not checked end
function methods:GetChecked() return self.checked end
function methods:GetStringWidth() return #(self.text or "") end
function methods:SetTextColor(r, g, b) self.color = { r, g, b } end
function methods:SetPoint(...) self.points[#self.points + 1] = { ... } end
function methods:ClearAllPoints() self.points = {} end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetRight() return self.right end
function methods:GetCenter() return self.centerX, self.centerY end
function methods:GetEffectiveScale() return 1 end
function methods:SetScale(scale) self.scale = scale end
local function widget(kind, name, parent)
    local result = setmetatable({
        kind = kind, name = name, parent = parent, shown = true,
        scripts = {}, events = {}, points = {}, texts = {},
    }, { __index = methods })
    frames[#frames + 1] = result
    return result
end
function methods:CreateTexture() return widget("Texture", nil, self) end
function methods:CreateFontString()
    local text = widget("FontString", nil, self)
    self.texts[#self.texts + 1] = text
    return text
end

function CreateFrame(kind, name, parent, template)
    local frame = widget(kind, name, parent)
    if name then _G[name] = frame end
    if template == "TitanPanelComboTemplate" then TitanPanelButton_OnLoad(frame) end
    return frame
end

function issecretvalue(value) return value == SECRET end
function GetServerTime() return serverTime end
function GetTime() return uptime end
C_DateAndTime = { GetSecondsUntilDailyReset = function() return untilReset end }
C_CurrencyInfo = {
    GetCurrencyInfo = function(id)
        assert(id == 3469)
        return { quantity = realsOwned, maxQuantity = 165 }
    end,
}
C_AddOns = { GetAddOnMetadata = function() return "0.1.2" end }
function UnitLevel() return playerLevel end
function UnitGUID(unit) return units[unit] and units[unit].guid end
function UnitIsDead(unit) return units[unit] and units[unit].dead end
function GetNumLootItems() return loot.count end
function GetLootSlotInfo(slot)
    local item = loot[slot]
    if item then return "icon", "name", item.quantity, item.currency end
end
function GetLootSlotLink(slot) return loot[slot] and loot[slot].link end
function GetLootSourceInfo(slot) return unpack(loot[slot].sources) end
function strsplit(separator, text)
    local parts = {}
    for part in (text .. separator):gmatch("(.-)%" .. separator) do parts[#parts + 1] = part end
    return unpack(parts)
end
function wipe(t)
    for key in pairs(t) do t[key] = nil end
    return t
end
local realPrint = print
function print(...)
    if printed then printed[#printed + 1] = ... else realPrint(...) end
end

local function fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] then frame.scripts.OnEvent(frame, event, ...) end
    end
end

function GetNumSavedInstances() return #savedInstances end
function GetSavedInstanceInfo(index)
    local entry = savedInstances[index]
    return entry.name, 123, entry.reset, 1, entry.locked, false, 0, entry.raid or false,
        5, "Normal", #entry.bosses, 0, false, entry.instance
end
function GetSavedInstanceEncounterInfo(index, encounter)
    local entry = savedInstances[index].bosses[encounter]
    return entry[1], nil, entry[2], false
end
function RequestRaidInfo()
    raidRequests = raidRequests + 1
end
local timers
C_Timer = {
    After = function(delay, callback)
        timers[#timers + 1] = { delay = delay, callback = callback }
    end,
}
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name)
        assert(name == "SavedDungeons")
        settingsCategory = { panel = panel, name = name }
        return settingsCategory
    end,
    RegisterAddOnCategory = function(category)
        assert(category == settingsCategory)
        category.registered = true
    end,
}

-- Start the addon as the game would at login. Saved data carries over unless cleared first.
local function start(options)
    options = options or {}
    serverTime, uptime, untilReset, playerLevel, realsOwned = 1000000, 500, 3600, options.level or 60, 10
    units, loot, printed, frames, titan, dataObjects = {}, { count = 0 }, {}, {}, nil, {}
    savedInstances, raidRequests, settingsCategory = options.savedInstances or {}, 0, nil
    timers = {}
    SlashCmdList = {}
    UIParent = widget("Frame", "UIParent")
    UIParent.width, UIParent.height, UIParent.right = 1920, 1080, 1920
    Minimap = widget("Frame", "Minimap", UIParent)
    Minimap.width, Minimap.centerX, Minimap.centerY = 140, 1800, 1000
    Titan_G, TitanUtils_ButtonName, TitanPanelButton_OnLoad = nil, nil, nil
    TitanPanelButton_OnEnter, TitanPanelButton_OnClick, Titan_Menu = nil, nil, nil
    TitanPanelSavedDungeonsButton = nil
    SavedDungeonsMinimapButton, LibDBIcon10_SavedDungeons, LibStub = nil, nil, nil
    if options.iconLibrary or options.libDataBroker then
        local iconLibrary, dataBroker
        if options.iconLibrary then
            -- LibDBIcon as far as the addon uses it: it makes the button and shows or hides it.
            iconLibrary = {}
            function iconLibrary:Register(name, object, db)
                assert(object.icon, "the library refuses a button without an icon")
                local button = CreateFrame("Button", "LibDBIcon10_" .. name, Minimap)
                button.dataObject = object
                -- Like the real library, a tooltip handler wins over OnEnter.
                button:SetScript("OnEnter", function(self)
                    if object.OnTooltipShow then
                        object.OnTooltipShow({ AddLine = function() end })
                    elseif object.OnEnter then
                        object.OnEnter(self)
                    end
                end)
                button:SetShown(not db.hide)
            end
            function iconLibrary:Show(name) _G["LibDBIcon10_" .. name]:Show() end
            function iconLibrary:Hide(name) _G["LibDBIcon10_" .. name]:Hide() end
        end
        if options.libDataBroker then
            dataBroker = {}
            function dataBroker:NewDataObject(name, object)
                assert(not dataObjects[name], "the data object is registered once")
                dataObjects[name] = object
                return object
            end
        end
        LibStub = function(name, silent)
            assert(silent, "a missing library must not raise an error")
            if name == "LibDBIcon-1.0" then return iconLibrary end
            if name == "LibDataBroker-1.1" then return dataBroker end
        end
    end
    if options.titan then
        titan = { queued = {} }
        Titan_G = { plugins = {} }
        TitanUtils_ButtonName = function(id) return "TitanPanel" .. id .. "Button" end
        TitanPanelButton_OnLoad = function(frame) titan.queued[#titan.queued + 1] = frame end
        -- What Titan does for a plugin that brings its own popup: place it, then show it.
        TitanPanelButton_OnEnter = function(frame)
            local display = frame.registry.tooltipDisplayFrame
            display:SetPoint("TOPLEFT", frame.name, "BOTTOMLEFT", 0, 0)
            display:SetScale(0.9)
            display:Show()
        end
        TitanPanelButton_OnClick = function(_, button) titan.clicked = button end
        Titan_Menu = {
            AddSelectorGeneric = function(_, label, isSelected, setSelected)
                titan.menu = { label = label, isSelected = isSelected, setSelected = setSelected }
            end,
        }
    end
    local ns = {}
    for _, file in ipairs({ "Data.lua", "Core.lua", "UI.lua" }) do
        assert(loadfile(file))("SavedDungeons", ns)
    end
    fire("ADDON_LOADED", "SavedDungeons")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD")
    fire("UPDATE_INSTANCE_INFO")
    -- The minimap sits in the top right corner of the screen.
    local button = SavedDungeonsMinimapButton or LibDBIcon10_SavedDungeons
    button.centerX, button.centerY = 1750, 950
    return ns
end

local function fresh(options)
    SavedDungeonsDB, SavedDungeonsCharDB = nil, nil
    return start(options)
end

local function dungeon(ns, name)
    for _, entry in ipairs(ns.dungeons) do
        if entry.name == name then return entry end
    end
    error("no dungeon named " .. name)
end

local function boss(ns, dungeonName, name)
    for _, entry in ipairs(dungeon(ns, dungeonName).bosses) do
        if entry.name == name then return entry end
    end
    error("no boss named " .. name)
end

local function names(dungeons)
    local found = {}
    for _, entry in ipairs(dungeons) do found[entry.name] = true end
    return found
end

local function realDrop(guid, quantity)
    return { currency = 3469, quantity = quantity, sources = { guid, quantity } }
end

local function openLoot(...)
    loot = { count = select("#", ...), ... }
    fire("LOOT_READY")
    fire("LOOT_OPENED")
end

local function hover(frame)
    frame.mouseOver = true
    frame.scripts.OnEnter(frame)
end

local function rowFor(name)
    for _, frame in ipairs(frames) do
        if frame.parent == SavedDungeonsPopout and frame.kind == "Button" and frame.shown
            and frame.dungeon and frame.dungeon.name == name then
            return frame
        end
    end
end

-- A boss's line in the side panel: its name, and what it says about the Real.
local function bossLine(name)
    local texts = SavedDungeonsBossPanel.texts
    for index, text in ipairs(texts) do
        if text.shown and text.text and text.text:sub(1, #name) == name then
            return text, texts[index + 1]
        end
    end
end

-- The data: the addon finds a boss by NPC or encounter, so neither may belong to two bosses.
do
    local ns = fresh()
    local npcs, encounters = {}, {}
    for _, entry in ipairs(ns.dungeons) do
        assert(entry.min <= entry.max, entry.name)
        for _, b in ipairs(entry.bosses) do
            assert(#b.npcs > 0, b.name .. " has no NPC")
            for _, npc in ipairs(b.npcs) do
                assert(not npcs[npc], "NPC " .. npc .. " is listed twice")
                npcs[npc] = true
            end
            for _, encounter in ipairs(b.enc or {}) do
                assert(not encounters[encounter], "encounter " .. encounter .. " is listed twice")
                encounters[encounter] = true
            end
        end
    end
end

-- Only the dungeons whose level range holds the character's level are listed.
do
    local ns = fresh()
    local at60, at20 = names(ns.DungeonsForLevel(60)), names(ns.DungeonsForLevel(20))
    assert(at60["Blackrock Depths"] and at60["Scholomance"] and not at60["The Deadmines"])
    assert(at20["The Deadmines"] and not at20["Blackrock Depths"])
    assert(not at20["Hyjal Summit"] and not at20["The Barrow Deeps"] and not at20["Onyxia's Lair"])
    assert(#ns.DungeonsForLevel(5) == 0)
end

-- Rare and optional bosses are left out of the count, and the Ring of Law is one fight.
do
    local ns = fresh()
    local killed, total, realsLooted, realsTotal = ns.Progress(dungeon(ns, "Blackrock Depths"))
    assert(killed == 0 and total == 19, "Blackrock Depths counts 19 bosses, got " .. total)
    assert(realsLooted == 0 and realsTotal == 11)

    units.target = { guid = PANZOR, dead = true }
    fire("PLAYER_TARGET_CHANGED")
    assert(ns.IsKilled(boss(ns, "Blackrock Depths", "Panzor the Invincible")))
    assert(ns.Progress(dungeon(ns, "Blackrock Depths")) == 0, "a rare boss must not be counted")

    units.target = { guid = ANUBSHIAH, dead = true }
    fire("PLAYER_TARGET_CHANGED")
    assert(ns.IsKilled(boss(ns, "Blackrock Depths", "Ring of Law")))
    assert(ns.Progress(dungeon(ns, "Blackrock Depths")) == 1)
end

-- A Real counts once it is taken from the boss's loot, and until the daily reset.
do
    local ns = fresh()
    local incendius = boss(ns, "Blackrock Depths", "Lord Incendius")
    openLoot({ link = "|Hitem:11766::|h[Flameweave Cuffs]|h", quantity = 1, sources = { INCENDIUS, 1 } },
        realDrop(INCENDIUS, 1))
    assert(not ns.IsRealLooted(incendius), "seeing the Real is not having it")
    fire("LOOT_SLOT_CLEARED", 1)
    assert(not ns.IsRealLooted(incendius), "taking another item is not taking the Real")
    fire("LOOT_SLOT_CLEARED", 2)
    assert(ns.IsRealLooted(incendius) and ns.IsKilled(incendius))
    local killed, _, realsLooted = ns.Progress(dungeon(ns, "Blackrock Depths"))
    assert(killed == 1 and realsLooted == 1)

    serverTime = serverTime + untilReset - 1
    assert(ns.IsRealLooted(incendius))
    serverTime = serverTime + 1
    assert(not ns.IsRealLooted(incendius) and not ns.IsKilled(incendius), "the daily reset clears it")
end

-- The Real as an item link, and a boss that gives more than one.
do
    local ns = fresh()
    openLoot({ link = "|Hitem:226404::|h[Tarnished Undermine Real]|h", quantity = 2, sources = { THAURISSAN, 2 } })
    fire("LOOT_SLOT_CLEARED", 1)
    local _, _, realsLooted = ns.Progress(dungeon(ns, "Blackrock Depths"))
    assert(realsLooted == 2)
end

-- Loot the game hides from addons is skipped, not read as a Real.
do
    local ns = fresh()
    openLoot({ currency = SECRET, link = SECRET, quantity = SECRET, sources = { INCENDIUS, 1 } })
    fire("LOOT_SLOT_CLEARED", 1)
    assert(not ns.IsRealLooted(boss(ns, "Blackrock Depths", "Lord Incendius")))
end

-- With auto loot the window can close first; the Real count going up then settles it.
do
    local ns = fresh()
    local thaurissan = boss(ns, "Blackrock Depths", "Emperor Dagran Thaurissan")
    openLoot(realDrop(THAURISSAN, 2))
    fire("LOOT_CLOSED")
    fire("CURRENCY_DISPLAY_UPDATE", 1166, 5, 1)
    assert(not ns.IsRealLooted(thaurissan), "another currency says nothing")
    uptime = uptime + 1
    realsOwned = realsOwned + 2
    fire("CURRENCY_DISPLAY_UPDATE", SECRET)
    assert(ns.IsRealLooted(thaurissan))
end

-- Reals gained long after the loot window closed belong to something else.
do
    local ns = fresh()
    openLoot(realDrop(THAURISSAN, 2))
    fire("LOOT_CLOSED")
    uptime = uptime + 10
    realsOwned = realsOwned + 5
    fire("CURRENCY_DISPLAY_UPDATE", 3469)
    assert(not ns.IsRealLooted(boss(ns, "Blackrock Depths", "Emperor Dagran Thaurissan")))
end

-- Boss kills: the game's own boss events, or seeing the boss dead.
do
    local ns = fresh()
    local gerstahn = boss(ns, "Blackrock Depths", "High Interrogator Gerstahn")
    local roccor = boss(ns, "Blackrock Depths", "Lord Roccor")
    local incendius = boss(ns, "Blackrock Depths", "Lord Incendius")

    fire("ENCOUNTER_END", 227, "High Interrogator Gerstahn", 1, 5, 0)
    assert(not ns.IsKilled(gerstahn), "a wipe is not a kill")
    fire("ENCOUNTER_END", 227, "High Interrogator Gerstahn", 1, 5, 1)
    assert(ns.IsKilled(gerstahn))
    fire("BOSS_KILL", 999999, "Lord Roccor")
    assert(ns.IsKilled(roccor), "an unknown encounter ID falls back to the boss's name")

    units.mouseover = { guid = INCENDIUS, dead = false }
    fire("UPDATE_MOUSEOVER_UNIT")
    assert(not ns.IsKilled(incendius))
    units.mouseover = { guid = SECRET, dead = SECRET }
    fire("UPDATE_MOUSEOVER_UNIT")
    units.mouseover = { guid = INCENDIUS, dead = SECRET }
    fire("UPDATE_MOUSEOVER_UNIT")
    assert(not ns.IsKilled(incendius), "hidden values are not read as a kill")
    units.mouseover = { guid = INCENDIUS, dead = true }
    fire("PLAYER_REGEN_ENABLED")
    assert(ns.IsKilled(incendius))
    assert(not ns.IsRealLooted(incendius), "a kill is not a looted Real")
end

-- A boss that turns out to give a Real is remembered as one, for every character.
do
    local ns = fresh()
    local gerstahn = boss(ns, "Blackrock Depths", "High Interrogator Gerstahn")
    assert(ns.Reals(gerstahn) == 0)
    openLoot(realDrop(GERSTAHN, 1))
    fire("LOOT_SLOT_CLEARED", 1)
    SavedDungeonsCharDB = nil
    ns = start()
    local _, _, realsLooted, realsTotal = ns.Progress(dungeon(ns, "Blackrock Depths"))
    assert(realsLooted == 0 and realsTotal == 12)
end

-- Saved kills survive a reload; expired or damaged ones do not.
do
    local ns = fresh()
    units.target = { guid = INCENDIUS, dead = true }
    fire("PLAYER_TARGET_CHANGED")
    SavedDungeonsCharDB.kills[9018] = 5
    SavedDungeonsCharDB.reals = "broken"
    ns = start()
    assert(ns.IsKilled(boss(ns, "Blackrock Depths", "Lord Incendius")))
    assert(SavedDungeonsCharDB.kills[9018] == nil and type(SavedDungeonsCharDB.reals) == "table")
end

-- Hovering the minimap button lists the dungeons; hovering one lists its bosses.
do
    local ns = fresh()
    assert(TitanPanelSavedDungeonsButton == nil, "no Titan plugin without Titan")
    openLoot(realDrop(INCENDIUS, 1))
    fire("LOOT_SLOT_CLEARED", 1)
    fire("BOSS_KILL", 227, "High Interrogator Gerstahn")

    assert(not SavedDungeonsPopout.shown)
    hover(SavedDungeonsMinimapButton)
    assert(SavedDungeonsPopout.shown and #SavedDungeonsPopout.points == 1)
    assert(SavedDungeonsPopout.points[1][1] == "TOPRIGHT", "below a button in the screen's top right corner")
    local row = rowFor("Blackrock Depths")
    assert(row.kills.text == "2/19" and row.reals.text:find("^1/11 "))
    assert(row.reals.text:find("tarnished%-undermine%-real%.png"), "the Real's own icon marks the Reals")
    assert(not rowFor("The Deadmines"))
    assert(SavedDungeonsPopout.footer.text:find("10/165") and SavedDungeonsPopout.footer.text:find("1h 0m"))
    assert(not SavedDungeonsPopout.footer.text:find("Pix Xizzix"))

    assert(not SavedDungeonsBossPanel.shown)
    SavedDungeonsPopout.right = 1500
    hover(row)
    assert(SavedDungeonsBossPanel.shown)
    assert(SavedDungeonsBossPanel.points[1][1] == "TOPLEFT", "beside the list, on its right")

    local name, real = bossLine("Lord Incendius")
    assert(name.text:find("UI%-TargetingFrame%-Skull"), "a killed boss gets a skull behind its name")
    assert(name.color[1] == 1 and name.color[2] == 0.5 and name.color[3] == 0, "killed is orange")
    assert(real.text:find("UI%-CheckBox%-Check"), "its Real gets the yellow tick")
    name, real = bossLine("Bael'Gar")
    assert(not name.text:find("Skull") and name.color[2] == 1 and name.color[1] < 0.5, "alive is green")
    assert(real.text:find("tarnished%-undermine%-real") and not real.text:find("CheckBox"))
    name, real = bossLine("High Interrogator Gerstahn")
    assert(name.text:find("Skull") and real.text == "")
    assert(bossLine("Panzor the Invincible").text:find("%(rare%)"))

    -- A kill while the list is open shows at once.
    fire("BOSS_KILL", 235, "Bael'Gar")
    assert(row.kills.text == "3/19" and bossLine("Bael'Gar").text:find("Skull"))

    -- Near the right edge of the screen the bosses go to the left of the list.
    SavedDungeonsPopout.right = 1900
    hover(row)
    assert(SavedDungeonsBossPanel.points[1][1] == "TOPRIGHT")

    -- The list stays while the mouse is on it or its button, and goes shortly after.
    local onUpdate = SavedDungeonsPopout.scripts.OnUpdate
    SavedDungeonsMinimapButton.mouseOver = false
    SavedDungeonsPopout.mouseOver = true
    onUpdate(SavedDungeonsPopout, 5)
    assert(SavedDungeonsPopout.shown)
    SavedDungeonsPopout.mouseOver = false
    onUpdate(SavedDungeonsPopout, 0.2)
    assert(SavedDungeonsPopout.shown, "a short gap between button and list does not close it")
    onUpdate(SavedDungeonsPopout, 0.2)
    assert(not SavedDungeonsPopout.shown and not SavedDungeonsBossPanel.shown)

    -- Holding the most Reals the game allows is pointed out, as further ones would be lost.
    realsOwned = 165
    hover(SavedDungeonsMinimapButton)
    assert(SavedDungeonsPopout.footer.text:find("Pix Xizzix"))
end

-- Both lists are alphabetical without rearranging the underlying dungeon data.
do
    local ns = fresh({ titan = true })
    local entry = dungeon(ns, "Stratholme: Living")
    local original = {}
    for index, b in ipairs(entry.bosses) do original[index] = b end
    hover(SavedDungeonsMinimapButton)

    local previousDungeon, previousRaid, count = "", "", 0
    for _, frame in ipairs(frames) do
        if frame.parent == SavedDungeonsPopout and frame.kind == "Button" and frame.shown and frame.dungeon then
            local current = frame.name.text:lower()
            if frame.dungeon.raid then
                assert(previousRaid <= current, "raid list is not alphabetical")
                previousRaid = current
            else
                assert(previousDungeon <= current, "dungeon list is not alphabetical")
                previousDungeon = current
            end
            count = count + 1
        end
    end
    assert(count == #ns.DungeonsForLevel(60))
    assert(SavedDungeonsPopout.dungeonsHeading.shown and SavedDungeonsPopout.raidsHeading.shown)

    hover(rowFor(entry.name))
    local texts = SavedDungeonsBossPanel.texts
    previous = ""
    for index, b in ipairs(entry.bosses) do
        assert(b == original[index], "display sorting must not reorder boss data")
        local label = texts[4 + (index - 1) * 2].text
        local name = label:match("^(.-) |cff") or label
        assert(previous <= name:lower(), "boss list is not alphabetical")
        previous = name:lower()
    end
    hover(TitanPanelSavedDungeonsButton)
    assert(rowFor("Stratholme: Living"), "Titan uses the same sorted list")
end

-- A dungeon is white initially, yellow after any kill, and grey at counted completion.
do
    local ns = fresh()
    hover(SavedDungeonsMinimapButton)
    local row = rowFor("Blackrock Depths")
    local function colorIs(r, g, b)
        local color = row.name.color
        return color[1] == r and color[2] == g and color[3] == b
    end
    assert(colorIs(1, 1, 1) and row.kills.text == "0/19")
    units.target = { guid = PANZOR, dead = true }
    fire("PLAYER_TARGET_CHANGED")
    assert(colorIs(1, 1, 0) and row.kills.text == "0/19", "rare kills start the dungeon")
    SlashCmdList.SAVEDDUNGEONS("reset")
    assert(colorIs(1, 1, 1), "reset restores white")
    fire("BOSS_KILL", 227, "High Interrogator Gerstahn")
    assert(colorIs(1, 1, 0) and row.kills.text == "1/19")
    for _, b in ipairs(dungeon(ns, "Blackrock Depths").bosses) do
        if ns.IsCounted(b) then SavedDungeonsCharDB.kills[b.id] = serverTime + untilReset end
    end
    ns.Refresh()
    assert(colorIs(0.5, 0.5, 0.5) and row.kills.text == "19/19",
        "completion does not require rare or optional bosses")
    SlashCmdList.SAVEDDUNGEONS("reset")
    assert(colorIs(1, 1, 1), "a completed row returns to white after reset")
end

-- Both numeric columns follow Real progress, independently of boss completion.
do
    local ns = fresh({ titan = true })
    local originalProgress = ns.Progress
    local looted, total = 0, 100
    ns.Progress = function(entry)
        if entry.name == "Blackrock Depths" then return 19, 19, looted, total end
        return originalProgress(entry)
    end
    hover(SavedDungeonsMinimapButton)
    local row = rowFor("Blackrock Depths")
    for _, case in ipairs({
        { 0, 100, 1, 1, 1 }, { 1, 100, 1, 1, 1 },
        { 2, 100, 1, 1, 0 }, { 74, 100, 1, 1, 0 },
        { 75, 100, 1, 0.5, 0 }, { 99, 100, 1, 0.5, 0 },
        { 100, 100, 0.5, 0.5, 0.5 }, { 1, 1, 0.5, 0.5, 0.5 },
        { 0, 0, 1, 1, 1 },
    }) do
        looted, total = case[1], case[2]
        ns.Refresh()
        for _, text in ipairs({ row.kills, row.reals }) do
            assert(text.color[1] == case[3] and text.color[2] == case[4] and text.color[3] == case[5],
                ("wrong number color at %d/%d"):format(looted, total))
        end
        assert(row.kills.text == "19/19", "boss count must not control the number colors")
    end
    looted, total = 75, 100
    hover(TitanPanelSavedDungeonsButton)
    assert(rowFor("Blackrock Depths").reals.color[2] == 0.5, "Titan uses the same progress colors")
end

-- Actual pickups update the number colors immediately.
do
    fresh()
    hover(SavedDungeonsMinimapButton)
    local row = rowFor("Blackrock Depths")
    openLoot(realDrop(INCENDIUS, 1))
    fire("LOOT_SLOT_CLEARED", 1)
    assert(row.reals.text:find("^1/11 ") and row.reals.color[3] == 1)
    openLoot(realDrop(THAURISSAN, 2))
    fire("LOOT_SLOT_CLEARED", 1)
    assert(row.reals.text:find("^3/11 ") and row.reals.color[1] == 1
        and row.reals.color[2] == 1 and row.reals.color[3] == 0)
    SlashCmdList.SAVEDDUNGEONS("reset")
    assert(row.reals.text:find("^0/11 ") and row.reals.color[3] == 1)
end

-- A character too low for any dungeon gets a message instead of an empty list.
do
    fresh({ level = 5 })
    hover(SavedDungeonsMinimapButton)
    assert(SavedDungeonsPopout.shown and SavedDungeonsPopout.empty.shown)
end

-- Where the usual minimap button library is loaded, the button is made through it, so that
-- minimap addons treat it like every other addon's button.
do
    fresh({ iconLibrary = true })
    local button = LibDBIcon10_SavedDungeons
    assert(button and not SavedDungeonsMinimapButton)
    assert(button.dataObject.icon:find("tarnished%-undermine%-real%.png"))
    hover(button)
    assert(SavedDungeonsPopout.shown and SavedDungeonsPopout.owner == button)
    assert(rowFor("Blackrock Depths"))

    SlashCmdList.SAVEDDUNGEONS("minimap")
    assert(not button.shown)
    start({ iconLibrary = true })
    assert(not LibDBIcon10_SavedDungeons.shown, "a hidden minimap button stays hidden after a reload")
    SlashCmdList.SAVEDDUNGEONS("minimap")
    assert(LibDBIcon10_SavedDungeons.shown)
end

-- Broker support does not depend on LibDBIcon.
do
    fresh({ libDataBroker = true })
    assert(dataObjects.SavedDungeons and SavedDungeonsMinimapButton,
        "broker support does not require LibDBIcon")
end

-- Broker displays receive a data source, and the same object powers the LibDBIcon button.
do
    local ns = fresh({ iconLibrary = true, libDataBroker = true })
    local object = dataObjects.SavedDungeons
    local total = 0
    for _, entry in ipairs(ns.DungeonsForLevel(playerLevel)) do
        local _, dungeonTotal = ns.Progress(entry)
        total = total + dungeonTotal
    end
    assert(object and object.type == "data source" and object.label == "SavedDungeons")
    assert(object.icon == ns.REAL_ICON and object.text == "0/" .. total)
    assert(LibDBIcon10_SavedDungeons.dataObject == object, "the minimap button uses the broker object")

    units.target = { guid = INCENDIUS, dead = true }
    fire("PLAYER_TARGET_CHANGED")
    assert(object.text == "1/" .. total, "kills update the broker text while the popup is closed")

    hover(LibDBIcon10_SavedDungeons)
    assert(SavedDungeonsPopout.shown and SavedDungeonsPopout.owner == LibDBIcon10_SavedDungeons,
        "hovering the minimap button opens the dungeon list")
    SavedDungeonsPopout:Hide()
    object.OnClick(LibDBIcon10_SavedDungeons, "LeftButton")
    assert(SavedDungeonsPopout.shown, "left-click opens the dungeon list")

    playerLevel = 20
    fire("PLAYER_LEVEL_UP")
    local level20Total = 0
    for _, entry in ipairs(ns.DungeonsForLevel(playerLevel)) do
        local _, dungeonTotal = ns.Progress(entry)
        level20Total = level20Total + dungeonTotal
    end
    assert(object.text == "0/" .. level20Total, "level changes update the broker text")

    playerLevel = 60
    fire("PLAYER_LEVEL_UP")
    assert(object.text == "1/" .. total, "returning to level 60 restores its progress count")
    serverTime = serverTime + untilReset + 1
    timers[1].callback()
    assert(object.text == "0/" .. total, "the daily reset refreshes the broker text")
end

-- Titan Panel: an icon with the title, and the same list on hover.
do
    local ns = fresh({ titan = true })
    local plugin = TitanPanelSavedDungeonsButton
    assert(plugin and titan.queued[1] == plugin, "the plugin is handed to Titan to register")
    local registry = plugin.registry
    assert(registry.id == "SavedDungeons" and registry.icon == ns.REAL_ICON)
    assert(registry.tooltipDisplayFrame == SavedDungeonsPopout)
    local label, value = registry.buttonTextFunction()
    assert(label == "SavedDungeons" and value == "")

    -- Shown once before, at the minimap: Titan must get it without that old position.
    hover(SavedDungeonsMinimapButton)
    SavedDungeonsMinimapButton.mouseOver = false
    hover(plugin)
    assert(SavedDungeonsPopout.shown and SavedDungeonsPopout.owner == plugin)
    assert(#SavedDungeonsPopout.points == 1 and SavedDungeonsPopout.points[1][2] == plugin.name)
    assert(rowFor("Blackrock Depths").kills.text == "0/19")

    plugin.scripts.OnClick(plugin, "RightButton")
    assert(not SavedDungeonsPopout.shown and titan.clicked == "RightButton")

    registry.menuContextFunction(plugin, {})
    assert(titan.menu.isSelected() == true and SavedDungeonsMinimapButton.shown)
    titan.menu.setSelected()
    assert(titan.menu.isSelected() == false and not SavedDungeonsMinimapButton.shown)
end

-- Slash commands.
do
    local ns = fresh()
    units.target = { guid = INCENDIUS, dead = true }
    fire("PLAYER_TARGET_CHANGED")
    SlashCmdList.SAVEDDUNGEONS(" MiniMap ")
    assert(SavedDungeonsDB.minimap.hide == true and not SavedDungeonsMinimapButton.shown)
    SlashCmdList.SAVEDDUNGEONS("reset")
    assert(not ns.IsKilled(boss(ns, "Blackrock Depths", "Lord Incendius")))
    start()
    assert(not SavedDungeonsMinimapButton.shown, "a hidden minimap button stays hidden after a reload")
end

-- Current server lockouts recover kills, never presumed coin pickups or anonymous kill counts.
do
    local ns = fresh({ savedInstances = {
        { name = "Blackrock Depths", instance = 230, locked = true, reset = 1800,
            bosses = { { "Lord Incendius", true }, { "Bael'Gar", false },
                { "Panzor the Invincible", true }, { "Unknown boss", true } } },
        { name = "Scholomance", instance = 289, locked = false, reset = 1800,
            bosses = { { "Darkmaster Gandling", true } } },
        { name = "Blackrock Depths", instance = 230, locked = true, reset = 0,
            bosses = { { "Bael'Gar", true } } },
        { name = "Unrelated raid", instance = 999, locked = true, raid = true, reset = 3600,
            bosses = { { "Bael'Gar", true } } },
        { name = "Unrelated dungeon", instance = 999, locked = true, reset = 3600,
            bosses = { { "Bael'Gar", true } } },
        { name = "Blackrock Depths", instance = 230, locked = true, reset = 60,
            bosses = { { "Lord Incendius", true } } },
    } })
    local incendius = boss(ns, "Blackrock Depths", "Lord Incendius")
    assert(raidRequests == 1, "entering the world asks the server for saves")
    assert(ns.IsKilled(incendius) and not ns.IsRealLooted(incendius))
    assert(SavedDungeonsCharDB.savedKills[incendius.id] == serverTime + 1800,
        "a shorter second lockout must not shorten a longer save")
    local killed, total, collected = ns.Progress(dungeon(ns, "Blackrock Depths"))
    assert(killed == 1 and total == 19 and collected == 0)
    assert(not ns.IsKilled(boss(ns, "Blackrock Depths", "Bael'Gar")))
    assert(not ns.IsKilled(boss(ns, "Scholomance", "Darkmaster Gandling")))
    hover(SavedDungeonsMinimapButton)
    assert(rowFor("Blackrock Depths").kills.text == "1/19")

    -- A new server snapshot refreshes the open display, and removing a save does not
    -- erase a boss kill that this addon witnessed itself.
    fire("BOSS_KILL", 235, "Bael'Gar")
    savedInstances = {}
    fire("UPDATE_INSTANCE_INFO")
    assert(not ns.IsKilled(incendius))
    assert(rowFor("Blackrock Depths").kills.text == "1/19")
    assert(ns.IsKilled(boss(ns, "Blackrock Depths", "Bael'Gar")))

    -- Witnessed kills and pickups retain their own daily lifetime even if a
    -- shorter server save for the same boss later disappears.
    savedInstances = {
        { name = "Blackrock Depths", instance = 230, locked = true, reset = 60,
            bosses = { { "Lord Incendius", true }, { "High Interrogator Gerstahn", true } } },
    }
    fire("UPDATE_INSTANCE_INFO")
    fire("BOSS_KILL", 227, "High Interrogator Gerstahn")
    openLoot(realDrop(INCENDIUS, 1))
    fire("LOOT_SLOT_CLEARED", 1)
    savedInstances = {}
    fire("UPDATE_INSTANCE_INFO")
    assert(ns.IsKilled(incendius) and ns.IsRealLooted(incendius))
    assert(ns.IsKilled(boss(ns, "Blackrock Depths", "High Interrogator Gerstahn")))
end

-- Winged instances use their shared map ID; imports expire at the earlier reset.
do
    local ns = fresh({ savedInstances = {
        { name = "Dire Maul", instance = 429, locked = true, reset = 7200,
            bosses = { { "Alzzin the Wildshaper", true }, { "King Gordok", true },
                { "Immol'thar", false }, { SECRET, true }, { "Zevrim Thornhoof", SECRET } } },
        { name = "Blackrock Depths", locked = true, reset = 60,
            bosses = { { "Lord Incendius", true } } },
    } })
    assert(ns.Progress(dungeon(ns, "Dire Maul: East")) == 1)
    assert(ns.Progress(dungeon(ns, "Dire Maul: North")) == 1)
    assert(ns.Progress(dungeon(ns, "Dire Maul: West")) == 0)
    serverTime = serverTime + 60
    assert(ns.Progress(dungeon(ns, "Blackrock Depths")) == 0)
    serverTime = serverTime + untilReset - 60
    assert(ns.Progress(dungeon(ns, "Dire Maul: East")) == 0, "imports do not outlive the daily reset")
end

-- Raid saves come from the game under their encounter names and last their whole lockout.
do
    local week = 7 * 86400
    local ns = fresh({ savedInstances = {
        { name = "Hyjal Summit", instance = 2981, locked = true, raid = true, reset = week,
            bosses = { { "Bandalar, Summit Guardian", true }, { "Priestess of the Eclipse", true },
                { "The Wild King", false } } },
        { name = "Onyxia's Lair", instance = 249, locked = true, reset = week,
            bosses = { { "Onyxia", true } } },
    } })
    assert(names(ns.DungeonsForLevel(60))["The Barrow Deeps"] and not names(ns.DungeonsForLevel(59))["Hyjal Summit"])
    local bandalar = boss(ns, "Hyjal Summit", "Bandalar")
    assert(ns.IsKilled(bandalar) and ns.IsKilled(boss(ns, "Hyjal Summit", "Anara Chillwind")))
    assert(not ns.IsKilled(boss(ns, "Hyjal Summit", "The Wild King")))
    assert(not ns.IsKilled(boss(ns, "Onyxia's Lair", "Onyxia")), "a dungeon save is not a raid save")
    serverTime = serverTime + untilReset + 1
    assert(ns.IsKilled(bandalar), "a raid save outlives the daily reset")
    serverTime = serverTime + week
    assert(not ns.IsKilled(bandalar))

    hover(SavedDungeonsMinimapButton)
    local row = rowFor("Hyjal Summit")
    assert(SavedDungeonsPopout.dungeonsHeading.text == "Dungeons"
        and SavedDungeonsPopout.raidsHeading.text == "Raids")
    assert(row.name.text == "Hyjal Summit" and row.kills.text == "0/13" and row.reals.text == "")
    local lastDungeon = rowFor("Upper Blackrock Spire")
    assert(row.points[1][3] < lastDungeon.points[1][3],
        "raid rows appear below the separately headed dungeon section")
    hover(row)
    assert(SavedDungeonsBossPanel.summary.text:find("^Raid, level 60%-60"))

    local requests = raidRequests
    fire("ENCOUNTER_END", 3491, "Chillhowl", 1, 10, 1)
    assert(ns.IsKilled(boss(ns, "The Barrow Deeps", "Chillhowl")))
    assert(raidRequests == requests + 1, "a raid kill asks the game for the raid save")
    fire("BOSS_KILL", 227, "High Interrogator Gerstahn")
    assert(raidRequests == requests + 1, "a dungeon kill does not")
end

-- Saves name some fights differently from the boss list, and The Barrow Deeps has a hidden ninth boss.
do
    local ns = fresh({ savedInstances = {
        { name = "The Barrow Deeps", instance = 3052, locked = true, raid = true, reset = 86400,
            bosses = { { "Torment of the Sayaad", true }, { "Umbrinoth", false } } },
        { name = "Hall of Thanes", instance = 3065, locked = true, reset = 1800,
            bosses = { { "Infurnus", true } } },
        { name = "Sunken Temple", instance = 109, locked = true, reset = 1800,
            bosses = { { "Hazzas", true }, { "Jammal'an the Prophet", true } } },
    } })
    assert(ns.IsKilled(boss(ns, "The Barrow Deeps", "Ravus and Darlissa")))
    assert(ns.IsKilled(boss(ns, "Hall of Thanes", "Magmatus")))
    assert(ns.IsKilled(boss(ns, "Sunken Temple", "Morphaz & Hazzas"))
        and ns.IsKilled(boss(ns, "Sunken Temple", "Jammal'an & Ogom")))
    local umbrinoth = boss(ns, "The Barrow Deeps", "Umbrinoth")
    assert(ns.IsCounted(umbrinoth) and not ns.IsKilled(umbrinoth))
    assert(select(2, ns.Progress(dungeon(ns, "The Barrow Deeps"))) == 9)
    fire("ENCOUNTER_END", 3488, "Umbrinoth", 1, 10, 1)
    assert(ns.IsKilled(umbrinoth))
end

-- A Hardcore dungeon save outlasts the daily reset; the addon reads it again right after the reset.
do
    local ns = fresh({ level = 30, savedInstances = {
        { name = "Gnomeregan", instance = 90, locked = true, reset = 86400,
            bosses = { { "Grubbis", true } } },
    } })
    local grubbis = boss(ns, "Gnomeregan", "Grubbis")
    assert(ns.IsKilled(grubbis) and #timers == 1 and timers[1].delay == untilReset + 1)
    fire("UPDATE_INSTANCE_INFO")
    assert(#timers == 1, "one pending read is enough")
    local passed = untilReset + 1
    serverTime = serverTime + passed
    assert(not ns.IsKilled(grubbis))
    local requests = raidRequests
    untilReset = 86400 - 1
    timers[1].callback()
    assert(raidRequests == requests + 1)
    savedInstances[1].reset = 86400 - passed
    fire("UPDATE_INSTANCE_INFO")
    assert(ns.IsKilled(grubbis), "the boss stays dead while the dungeon is still locked")
    assert(#timers == 1, "a save ending before the next reset needs no further read")
    serverTime = serverTime + savedInstances[1].reset
    assert(not ns.IsKilled(grubbis))
end

-- Today's total counts every Real collected today, whatever the dungeon's level.
do
    local ns = fresh()
    hover(SavedDungeonsMinimapButton)
    assert(ns.RealsCollectedToday() == 0 and SavedDungeonsPopout.footer.text:find("Reals collected today: 0 "))
    openLoot(realDrop(INCENDIUS, 1))
    fire("LOOT_SLOT_CLEARED", 1)
    openLoot(realDrop(THAURISSAN, 2))
    fire("LOOT_SLOT_CLEARED", 1)
    assert(SavedDungeonsPopout.footer.text:find("Reals collected today: 3 "), "the open list updates at once")
    playerLevel = 20
    hover(SavedDungeonsMinimapButton)
    assert(not rowFor("Blackrock Depths") and SavedDungeonsPopout.footer.text:find("Reals collected today: 3 "))
    serverTime = serverTime + untilReset
    assert(ns.RealsCollectedToday() == 0, "the daily reset starts the total over")
end

-- The balance changes color exactly at 100 and above 125, even while already hovering.
do
    fresh()
    hover(SavedDungeonsMinimapButton)
    for _, case in ipairs({
        { 0, "|cff19ff19" }, { 99, "|cff19ff19" },
        { 100, "|cffffff00" }, { 125, "|cffffff00" }, { 126, "|cffff4040" },
    }) do
        realsOwned = case[1]
        fire("CURRENCY_DISPLAY_UPDATE", 3469)
        assert(SavedDungeonsPopout.footer.text:find(case[2] .. case[1] .. "/165|r", 1, true),
            "wrong balance color at " .. case[1])
    end
end

-- Options default to on, change the actual button, persist, and agree with other controls.
do
    for _, library in ipairs({ false, true }) do
        fresh({ iconLibrary = library, titan = true })
        assert(settingsCategory.registered and settingsCategory.panel == SavedDungeonsOptions)
        local checkbox = SavedDungeonsMinimapCheckbox
        local button = SavedDungeonsMinimapButton or LibDBIcon10_SavedDungeons
        assert(checkbox:GetChecked() and button.shown)
        checkbox:SetChecked(false)
        checkbox.scripts.OnClick(checkbox)
        assert(not button.shown and SavedDungeonsDB.minimap.hide)
        start({ iconLibrary = library, titan = true })
        checkbox = SavedDungeonsMinimapCheckbox
        button = SavedDungeonsMinimapButton or LibDBIcon10_SavedDungeons
        assert(not checkbox:GetChecked() and not button.shown)
        SlashCmdList.SAVEDDUNGEONS("minimap")
        assert(checkbox:GetChecked() and button.shown)
        TitanPanelSavedDungeonsButton.registry.menuContextFunction(nil, {})
        titan.menu.setSelected()
        assert(not checkbox:GetChecked() and not button.shown)
        checkbox:SetChecked(true)
        checkbox.scripts.OnClick(checkbox)
        assert(button.shown and titan.menu.isSelected())
    end
end

printed = nil
print("SavedDungeons tests passed")
