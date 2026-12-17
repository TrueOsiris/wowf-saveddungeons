local addonName, ns = ...

local REAL_CURRENCY = 3469
local REAL_ITEM = 226404
local DAY = 86400
-- With auto loot the pickup can be reported just after the loot window has closed.
local LOOT_GRACE = 3
local WATCHED_UNITS = {
    "target", "mouseover", "focus",
    "boss1", "boss2", "boss3", "boss4", "boss5",
    "party1target", "party2target", "party3target", "party4target",
}

ns.REAL_ICON = "Interface\\AddOns\\" .. addonName .. "\\img\\tarnished-undermine-real.png"

local db, char
local bossByNpc, bossByEncounter, bossByName = {}, {}, {}
local raidBosses = {}
local realSlots = {}
local lootClosedAt
local realsOwned
local resyncScheduled

-- Inside instances the game hides some values from addons; a hidden value cannot be compared.
local function plain(value)
    if issecretvalue and issecretvalue(value) then
        return nil
    end
    return value
end

local function normalize(name)
    return type(name) == "string" and name:lower():gsub("[^%a]", "") or nil
end

for _, dungeon in ipairs(ns.dungeons) do
    for _, boss in ipairs(dungeon.bosses) do
        boss.id = boss.npcs[1]
        raidBosses[boss] = dungeon.raid == true
        for _, npc in ipairs(boss.npcs) do
            bossByNpc[npc] = boss
        end
        for _, encounter in ipairs(boss.enc or {}) do
            bossByEncounter[encounter] = boss
        end
        bossByName[normalize(boss.name)] = boss
        for _, alias in ipairs(boss.aliases or {}) do
            bossByName[normalize(alias)] = boss
        end
    end
end

function ns.SecondsUntilReset()
    local seconds = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset
        and C_DateAndTime.GetSecondsUntilDailyReset()
    if not seconds or seconds <= 0 then
        seconds = GetQuestResetTime and GetQuestResetTime()
    end
    if seconds and seconds > 0 and seconds <= DAY then
        return seconds
    end
end

local function nextReset()
    return GetServerTime() + (ns.SecondsUntilReset() or DAY)
end

local function stillValid(expiry)
    return expiry ~= nil and expiry > GetServerTime()
end

function ns.IsKilled(boss)
    return stillValid(char.kills[boss.id]) or stillValid(char.savedKills[boss.id])
end

function ns.IsRealLooted(boss)
    return stillValid(char.reals[boss.id])
end

function ns.Reals(boss)
    return db.learned[boss.id] or boss.reals or 0
end

function ns.IsCounted(boss)
    return not boss.rare and not boss.optional
end

function ns.Progress(dungeon)
    local killed, total, realsLooted, realsTotal = 0, 0, 0, 0
    for _, boss in ipairs(dungeon.bosses) do
        if ns.IsCounted(boss) then
            total = total + 1
            if ns.IsKilled(boss) then
                killed = killed + 1
            end
        end
        local reals = ns.Reals(boss)
        realsTotal = realsTotal + reals
        if ns.IsRealLooted(boss) then
            realsLooted = realsLooted + reals
        end
    end
    return killed, total, realsLooted, realsTotal
end

-- Every dungeon counts here, not only the ones listed for the character's level.
function ns.RealsCollectedToday()
    local collected = 0
    for _, dungeon in ipairs(ns.dungeons) do
        for _, boss in ipairs(dungeon.bosses) do
            if ns.IsRealLooted(boss) then
                collected = collected + ns.Reals(boss)
            end
        end
    end
    return collected
end

local function hasName(boss, name)
    if normalize(boss.name) == name then
        return true
    end
    for _, alias in ipairs(boss.aliases or {}) do
        if normalize(alias) == name then
            return true
        end
    end
    return false
end

function ns.SyncSavedInstances()
    wipe(char.savedKills)
    local reset = nextReset()
    local outlastsReset = false
    for index = 1, GetNumSavedInstances() do
        local name, _, seconds, _, locked, _, _, isRaid, _, _, encounters, _, _, instanceID =
            GetSavedInstanceInfo(index)
        seconds, encounters, isRaid = plain(seconds), plain(encounters), plain(isRaid) == true
        if plain(locked) == true
            and type(seconds) == "number" and seconds > 0 and type(encounters) == "number" then
            local candidates = {}
            for _, dungeon in ipairs(ns.dungeons) do
                if (dungeon.raid == true) == isRaid and ((dungeon.instance and dungeon.instance == plain(instanceID))
                    or normalize(dungeon.name) == normalize(plain(name))) then
                    candidates[#candidates + 1] = dungeon
                end
            end
            -- A dungeon save is only trusted until the daily reset; a raid save lasts its whole lockout.
            local expiry = GetServerTime() + seconds
            if not isRaid then
                outlastsReset = outlastsReset or expiry > reset
                expiry = math.min(expiry, reset)
            end
            for encounter = 1, encounters do
                local bossName, _, killed = GetSavedInstanceEncounterInfo(index, encounter)
                bossName = normalize(plain(bossName))
                if plain(killed) == true and bossName then
                    for _, dungeon in ipairs(candidates) do
                        for _, boss in ipairs(dungeon.bosses) do
                            if hasName(boss, bossName) then
                                char.savedKills[boss.id] = math.max(char.savedKills[boss.id] or 0, expiry)
                            end
                        end
                    end
                end
            end
        end
    end
    -- Hardcore locks dungeons for at least 24 hours, so a save can still hold its bosses after
    -- the daily reset; read it again then instead of waiting for the next login or zone change.
    if outlastsReset and not resyncScheduled then
        resyncScheduled = true
        C_Timer.After(reset - GetServerTime() + 1, function()
            resyncScheduled = false
            RequestRaidInfo()
        end)
    end
    ns.Refresh()
end

function ns.DungeonsForLevel(level)
    local dungeons = {}
    for _, dungeon in ipairs(ns.dungeons) do
        if level >= dungeon.min and level <= dungeon.max then
            dungeons[#dungeons + 1] = dungeon
        end
    end
    return dungeons
end

function ns.RealsOwned()
    local info = C_CurrencyInfo.GetCurrencyInfo(REAL_CURRENCY)
    if not info then
        return nil
    end
    local cap = plain(info.maxQuantity)
    return plain(info.quantity), cap and cap > 0 and cap or nil
end

-- Replaced by the display once it exists.
function ns.Refresh() end

local function markKilled(boss)
    if stillValid(char.kills[boss.id]) then
        return
    end
    char.kills[boss.id] = nextReset()
    -- The game keeps the raid save; asking for it again brings in its full lockout.
    if raidBosses[boss] then
        RequestRaidInfo()
    end
    ns.Refresh()
end

local function markRealLooted(boss, quantity)
    if ns.Reals(boss) == 0 then
        db.learned[boss.id] = quantity
    end
    local reset = nextReset()
    char.reals[boss.id] = reset
    if not stillValid(char.kills[boss.id]) then
        char.kills[boss.id] = reset
    end
    ns.Refresh()
end

local function bossFromGUID(guid)
    if type(guid) ~= "string" then
        return nil
    end
    local kind, _, _, _, _, npc = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then
        return bossByNpc[tonumber(npc)]
    end
end

local function checkUnit(unit)
    local boss = bossFromGUID(plain(UnitGUID(unit)))
    if boss and plain(UnitIsDead(unit)) == true then
        markKilled(boss)
    end
end

local function checkUnits()
    for _, unit in ipairs(WATCHED_UNITS) do
        checkUnit(unit)
    end
end

local function isReal(slot)
    local _, _, _, currencyID = GetLootSlotInfo(slot)
    if plain(currencyID) == REAL_CURRENCY then
        return true
    end
    local link = plain(GetLootSlotLink(slot))
    return link ~= nil and (tonumber(link:match("currency:(%d+)")) == REAL_CURRENCY
        or tonumber(link:match("item:(%d+)")) == REAL_ITEM)
end

-- Remember which bosses the Reals in the loot window come from, to credit them once picked up.
local function scanLoot()
    wipe(realSlots)
    lootClosedAt = nil
    for slot = 1, plain(GetNumLootItems()) or 0 do
        if isReal(slot) then
            local drops = {}
            local sources = { GetLootSourceInfo(slot) }
            for index = 1, #sources, 2 do
                local boss = bossFromGUID(plain(sources[index]))
                if boss then
                    drops[#drops + 1] = { boss = boss, quantity = plain(sources[index + 1]) or 1 }
                end
            end
            if #drops > 0 then
                realSlots[slot] = drops
            end
        end
    end
    realsOwned = ns.RealsOwned() or realsOwned
end

local function claim(drops)
    for _, drop in ipairs(drops) do
        markRealLooted(drop.boss, drop.quantity)
    end
end

local function ensureTable(parent, key)
    if type(parent[key]) ~= "table" then
        parent[key] = {}
    end
end

local function dropExpired(records)
    for id, expiry in pairs(records) do
        if type(expiry) ~= "number" or not stillValid(expiry) then
            records[id] = nil
        end
    end
end

local frame = CreateFrame("Frame")
local handlers = {}

function handlers.ADDON_LOADED(name)
    if name ~= addonName then
        return
    end
    frame:UnregisterEvent("ADDON_LOADED")
    if type(SavedDungeonsDB) ~= "table" then
        SavedDungeonsDB = {}
    end
    if type(SavedDungeonsCharDB) ~= "table" then
        SavedDungeonsCharDB = {}
    end
    db, char = SavedDungeonsDB, SavedDungeonsCharDB
    ensureTable(db, "learned")
    ensureTable(db, "minimap")
    ensureTable(char, "kills")
    ensureTable(char, "reals")
    ensureTable(char, "savedKills")
    dropExpired(char.kills)
    dropExpired(char.reals)
    ns.db = db
end

-- At login every addon is loaded, so a minimap button library another addon brings is there.
function handlers.PLAYER_LOGIN()
    ns.CreateMinimapButton()
    ns.RegisterOptions()
end

function handlers.PLAYER_ENTERING_WORLD()
    realsOwned = ns.RealsOwned() or realsOwned
    RequestRaidInfo()
end

function handlers.PLAYER_LEVEL_UP()
    ns.Refresh()
end

handlers.UPDATE_INSTANCE_INFO = ns.SyncSavedInstances

function handlers.ENCOUNTER_END(encounterID, name, _, _, success)
    success = plain(success)
    if success == 1 or success == true then
        handlers.BOSS_KILL(encounterID, name)
    end
end

function handlers.BOSS_KILL(encounterID, name)
    local boss = bossByEncounter[plain(encounterID)] or bossByName[normalize(plain(name))]
    if boss then
        markKilled(boss)
    end
end

function handlers.PLAYER_TARGET_CHANGED()
    checkUnit("target")
end

function handlers.UPDATE_MOUSEOVER_UNIT()
    checkUnit("mouseover")
end

handlers.PLAYER_REGEN_ENABLED = checkUnits
handlers.LOOT_READY = scanLoot

function handlers.LOOT_OPENED()
    scanLoot()
    checkUnits()
end

function handlers.LOOT_SLOT_CLEARED(slot)
    slot = plain(slot)
    local drops = slot and realSlots[slot]
    if drops then
        realSlots[slot] = nil
        claim(drops)
        realsOwned = ns.RealsOwned() or realsOwned
    end
end

function handlers.LOOT_CLOSED()
    lootClosedAt = GetTime()
end

-- Second way to notice a pickup, for when the loot window does not report its slot as taken.
function handlers.CURRENCY_DISPLAY_UPDATE(currencyID)
    currencyID = plain(currencyID)
    if currencyID and currencyID ~= REAL_CURRENCY then
        return
    end
    local before = realsOwned
    realsOwned = ns.RealsOwned() or realsOwned
    local lootIsRecent = not lootClosedAt or GetTime() - lootClosedAt <= LOOT_GRACE
    if lootIsRecent and before and realsOwned and realsOwned > before then
        for _, drops in pairs(realSlots) do
            claim(drops)
        end
        wipe(realSlots)
    end
    ns.Refresh()
end

frame:SetScript("OnEvent", function(_, event, ...)
    handlers[event](...)
end)
for event in pairs(handlers) do
    frame:RegisterEvent(event)
end

SLASH_SAVEDDUNGEONS1 = "/saveddungeons"
SLASH_SAVEDDUNGEONS2 = "/sdungeons"
SlashCmdList.SAVEDDUNGEONS = function(message)
    local command = message:lower():match("^%s*(%S*)")
    if command == "minimap" then
        db.minimap.hide = not db.minimap.hide
        ns.UpdateMinimapButton()
        print("SavedDungeons: minimap button " .. (db.minimap.hide and "hidden." or "shown."))
    elseif command == "reset" then
        wipe(char.kills)
        wipe(char.reals)
        wipe(char.savedKills)
        ns.Refresh()
        print("SavedDungeons: today's boss kills and Reals are forgotten for this character.")
    else
        print("SavedDungeons commands:")
        print("  /saveddungeons minimap - show or hide the minimap button")
        print("  /saveddungeons reset - forget today's boss kills and Reals for this character")
    end
end
