---@class EventManager : ZO_InitializingCallbackObject
local em = ZO_InitializingCallbackObject:Subclass()
local AH = ArchiveHelper
local buffchoice = GetEndlessDungeonBuffSelectorBucketTypeChoice

em.EVENT_BUFF_SELECTED = 1
em.EVENT_ITEM_DETECTED = 2
em.EVENT_MARAUDER_SPAWNED = 3
em.EVENT_MYSTERY_VERSE_USED = 4
em.EVENT_SWEETROLL_CONSUMED = 5
em.EVENT_TOMESHELL_DESTROYED = 6
em.EVENT_UNKNOWN_PORTAL_STATE_CHANGED = 7

em.PORTAL_ACHIEVEMENTS = {
    [3792] = { info = AH.MAPS.TREACHEROUS_CROSSING, currentLevel = select(2, GetAchievementCriterion(3792, 1)), complete = select(5, GetAchievementInfo(3792)) },
    [3791] = { info = AH.MAPS.HAEFALS_BUTCHERY, currentLevel = select(2, GetAchievementCriterion(3791, 1)), complete = select(5, GetAchievementInfo(3791)) },
    [3793] = { info = AH.MAPS.FILERS_WING, currentLevel = select(2, GetAchievementCriterion(3793, 1)), complete = select(5, GetAchievementInfo(3793)) },
    [3790] = { info = AH.MAPS.ECHOING_DEN, currentLevel = select(2, GetAchievementCriterion(3790, 1)), complete = select(5, GetAchievementInfo(3790)) },
    [3789] = { info = AH.MAPS.THEATRE_OF_WAR, currentLevel = select(2, GetAchievementCriterion(3789, 1)), complete = select(5, GetAchievementInfo(3789)) },
    [3787] = { info = AH.MAPS.DESTOZUNOS_LIBRARY, currentLevel = select(2, GetAchievementCriterion(3787, 1)), complete = select(5, GetAchievementInfo(3787)) }
}

--- @alias InfiniteArchiveEventType
--- | '"EVENT_BUFF_SELECTED"'
--- | '"EVENT_ITEM_DETECTED"'
--- | '"EVENT_MARAUDER_SPAWNED"'
--- | '"EVENT_MYSTERY_VERSE_USED"'
--- | '"EVENT_SWEETROLL_CONSUMED"'
--- | '"EVENT_TOMESHELL_DESTROYED"'
--- | '"EVENT_UNKNOWN_PORTAL_STATE_CHANGED"'
em.EVENTS = {
    [em.EVENT_BUFF_SELECTED] = "EVENT_BUFF_SELECTED",
    [em.EVENT_ITEM_DETECTED] = "EVENT_ITEM_DETECTED",
    [em.EVENT_MARAUDER_SPAWNED] = "EVENT_MARAUDER_SPAWNED",
    [em.EVENT_MYSTERY_VERSE_USED] = "EVENT_MYSTERY_VERSE_USED",
    [em.EVENT_SWEETROLL_CONSUMED] = "EVENT_SWEETROLL_CONSUMED",
    [em.EVENT_TOMESHELL_DESTROYED] = "EVENT_TOMESHELL_DESTROYED",
    [em.EVENT_UNKNOWN_PORTAL_STATE_CHANGED] = "EVENT_UNKNOWN_PORTAL_STATE_CHANGED"
}

em.ENUMS = {
    UNKNOWN_PORTAL_STATE_UNKNOWN = 0,
    UNKNOWN_PORTAL_STATE_EXITED = 1,
    UNKNOWN_PORTAL_STATE_ENTERED = 2,
    UNKNOWN_PORTAL_STATE_STARTED = 3,
    UNKNOWN_PORTAL_STATE_FAILED = 4,
    UNKNOWN_PORTAL_STATE_SUCCESS = 5
}

---@alias ItemInfo string

--- @class EventData
--- @field abilityId number|nil
--- @field consumed number|nil
--- @field destroyed number|nil
--- @field itemInfo ItemInfo|nil
--- @field mapId number|nil
--- @field mapName string|nil
--- @field name string|nil
--- @field remaining number|nil
--- @field state number|nil
--- @field unitName string|nil
--- @field unitTag string|nil

-- local event handlers

local function resetValues(self)
    self:d("reset")
    ZO_ClearNumericallyIndexedTable(self.Bosses)
    self.FoundQuestItem = false
    self.FoundGw = false
    self.started = false
end

local function getMap(self, mapId)
    for _, data in pairs(AH.MAPS) do
        if (data.id == mapId) then
            return data
        end
    end
end

local function hasText(msg, textid)
    local text = zo_strformat(textid)
    local found = zo_strfind(zo_strlower(msg), zo_strlower(text), 1, true) ~= nil

    return found
end

local function sendStateChange(self, state)
    self:d("State change")
    d(state)
    d(self.UnknownPortal)

    self:Fire(self.EVENT_UNKNOWN_PORTAL_STATE_CHANGED,
        { mapId = self.UnknownPortal.id or 0, mapName = self.UnknownPortal.name, state = state or self.UNKNOWN_PORTAL_STATE_UNKNOWN })

    local debugState = state == self.UNKNOWN_PORTAL_STATE_FAILED and "FAILED" or state == self.UNKNOWN_PORTAL_STATE_SUCCESS and "SUCCESS" or "STARTED"
    self:d(debugState, self.UnknownPortal.name)
end

local function bossHandled(self, unitTag, name)
    if (self.Bosses[unitTag] == name) then
        return true
    end

    self.Bosses[unitTag] = name

    return false
end

local function isMarauder(self, name)
    local bossName = name:lower()

    for _, marauder in ipairs(AH.Marauders) do
        if (zo_strfind(bossName, marauder, 1, true)) then
            return true
        end
    end

    return false
end

local function tomeCheck(self, ...)
    local result = select(2, ...)
    local sourceName, _, targetName = select(7, ...)

    if (result == ACTION_RESULT_DIED or result == ACTION_RESULT_DIED_XP) then
        targetName = zo_strlower(zo_strformat(targetName))
        sourceName = zo_strlower(zo_strformat(sourceName))

        if (zo_strfind(targetName, self.tomeName, 1, true) or zo_strfind(sourceName, self.tomeName, 1, true)) then
            self.TomesFound = self.TomesFound + 1

            local tomesLeft = self.MaxTomes - self.TomesFound

            tomesLeft = (tomesLeft < 0) and 0 or tomesLeft

            self:Fire(self.EVENT_TOMESHELL_DESTROYED, { destroyed = self.TomesFound, remaining = tomesLeft })
        end
    end
end

local function startTomeCheck(self)
    self.MaxTomes = self:GetMaxTomes()
    self.TomesFound = 0

    EVENT_MANAGER:RegisterForEvent(self.Name .. "_Tome", EVENT_COMBAT_EVENT, function(...) tomeCheck(self, ...) end)
end

local function stopTomeCheck(self)
    EVENT_MANAGER:UnregisterForEvent(self.Name .. "_Tome", EVENT_COMBAT_EVENT)
end

local function onHiding(self)
    zo_callLater(function()
        self.ShowingBuffs = false
    end, 800)
end

local function onChoiceCommitted(self)
    if (self.SelectedBuff) then
        local selectedBuff = self.SelectedBuff
        local name = GetAbilityName(selectedBuff, "player")

        self:Fire(self.EVENT_BUFF_SELECTED, { abilityId = selectedBuff, name = name, unitName = self.player })
        self.SelectedBuff = 0
    end
end

local function onCompassUpdate(self)
    if (self:IsInsideArchive() and AH.Vars.CheckQuestItems and (self.InCombat or self.debug) and not self.FoundQuestItem) then
        --- @diagnostic disable-next-line undefined-field
        local numPins = COMPASS.container:GetNumCenterOveredPins()

        if (numPins > 0) then
            for pin = 1, numPins do
                --- @diagnostic disable-next-line undefined-field
                if (COMPASS.container:GetCenterOveredPinType(pin) == MAP_PIN_TYPE_QUEST_INTERACT) then
                    self.FoundQuestItem = true
                    self:Fire(self.EVENT_ITEM_DETECTED, { itemInfo = "QuestItem" })
                    self:d("Quest item detected")
                    break
                end
            end
        end
    end
end

local function onPlayerActivated(self)
    if (not IsInstanceEndlessDungeon()) then return end

    local wasInPortal = self.UnknownPortal ~= nil
    local inUnknown, mapId = self:IsInUnknown()

    if (inUnknown) then
        self.UnknownPortal = getMap(self, mapId)
    else
        self.UnknownPortal = nil
    end

    if (wasInPortal and not inUnknown) then
        self:Fire(self.EVENT_UNKNOWN_PORTAL_STATE_CHANGED, { mapId = 0, mapName = "", state = self.UNKNOWN_PORTAL_STATE_EXITED })
    elseif (inUnknown) then
        self:Fire(self.EVENT_UNKNOWN_PORTAL_STATE_CHANGED, { mapId = mapId, mapName = self.UnknownPortal.name, state = self.UNKNOWN_PORTAL_STATE_ENTERED })
    end

    local groupType = self:GetEffectiveGroupType()

    if (self.CurrentGroupType ~= groupType) then
        self.CurrentGroupType = groupType
    end
end

local function checkMessage(self, messageParams)
    if (not self.UnknownPortal) then
        onPlayerActivated(self)
    end

    if (not self.UnknownPortal) then
        return
    end

    local message = zo_strformat(messageParams:GetMainText())
    local secondaryMessage = zo_strformat(messageParams:GetSecondaryText() or "")
    local both = zo_strlower(message .. " " .. secondaryMessage)
    local start, fail, success

    -- Echoing Den
    if (self.UnknownPortal.id == AH.MAPS.ECHOING_DEN.id) then
        start = hasText(both, ARCHIVEHELPER_HERD)
        fail = hasText(both, ARCHIVEHELPER_HERD_FAIL)
        success = hasText(both, ARCHIVEHELPER_HERD_SUCCESS)
    end

    -- Filer's Wing
    if (self.UnknownPortal.id == AH.MAPS.FILERS_WING.id) then
        start = hasText(both, AH.MAPS.FILERS_WING.name)
        fail = hasText(both, ARCHIVEHELPER_FILERS_WING_FAIL)
        success = hasText(both, ARCHIVEHELPER_FILERS_WING_SUCCESS)
    end

    -- Treacherous crossing
    if (self.UnknownPortal.id == AH.MAPS.TREACHEROUS_CROSSING.id) then
        start = hasText(both, AH.MAPS.TREACHEROUS_CROSSING.name)
        fail = hasText(both, ARCHIVEHELPER_CROSSING_FAIL)
        success = hasText(both, ARCHIVEHELPER_CROSSING_SUCCESS)
    end

    -- Haefal's Butchery
    if (self.UnknownPortal.id == AH.MAPS.HAEFALS_BUTCHERY.id) then
        start = hasText(both, ARCHIVEHELPER_HAEFAL_START)
        fail = hasText(both, ARCHIVEHELPER_HAEFAL_FAIL)
        success = hasText(both, ARCHIVEHELPER_HAEFAL_SUCCESS)
    end

    -- Theatre of War
    if (self.UnknownPortal.id == AH.MAPS.THEATRE_OF_WAR.id) then
        fail = hasText(both, ARCHIVEHELPER_THEATRE_FAIL)
        success = hasText(both, ARCHIVEHELPER_THEATRE_SUCCESS)
    end

    -- Destozuno's Library
    if (self.UnknownPortal.id == AH.MAPS.DESTOZUNOS_LIBRARY.id) then
        -- no events
    end

    self.started = false

    if (fail) then
        sendStateChange(self, self.UNKNOWN_PORTAL_STATE_FAILED)
    elseif (success) then
        sendStateChange(self, self.UNKNOWN_PORTAL_STATE_SUCCESS)
    elseif (start) then
        self.started = true
        sendStateChange(self, self.UNKNOWN_PORTAL_STATE_STARTED)
    end
end

local function onMessage(self, _, messageParams)
    if (not messageParams or not IsInstanceEndlessDungeon()) then
        return
    end

    checkMessage(self, messageParams)
end

local function onNewBoss(self, _, unitTag)
    if (not IsInstanceEndlessDungeon() or unitTag == "") then
        return
    end

    local bossName = GetUnitName(unitTag)

    if (bossHandled(self, unitTag, bossName)) then
        return
    end

    if (isMarauder(self, bossName)) then
        self:Fire(self.EVENT_MARAUDER_SPAWNED, { name = bossName })
    end
end

local function onQuestCounterChanged(self, _, journalIndex)
    if (IsInstanceEndlessDungeon()) then
        local indices = self:GetArchiveQuestIndices(true)

        if (ZO_IsElementInNumericallyIndexedTable(indices, journalIndex)) then
            self.FoundQuestItem = false
            AH.FoundQuestItem = false
        end
    end
end

local function onStunned(self, _, stunned)
    if (not IsInstanceEndlessDungeon()) then return end
    if (stunned and not IsUnitInCombat("player")) then
        local now = GetTimeStamp()

        if ((now - (self.LastStun or 0)) > 1) then
            zo_callLater(function()
                if (not self.ShowingBuffs) then
                    resetValues(self)
                end
            end, 1000)

            self.LastStun = now
        end
    end
end

local function onHotBarChange(self, _, changed, shouldUpdate, category)
    if (not IsInstanceEndlessDungeon()) then return end

    if (GetCurrentMapId() == AH.MAPS.FILERS_WING.id) then
        if (category == HOTBAR_CATEGORY_TEMPORARY and shouldUpdate and changed) then
            self:Fire(self.EVENT_UNKNOWN_PORTAL_STATE_CHANGED,
                { mapId = AH.MAPS.FILERS_WING.id, mapName = AH.MAPS.FILERS_WING.name, state = self.UNKNOWN_PORTAL_STATE_STARTED })
            startTomeCheck(self)
        end

        if (category == HOTBAR_CATEGORY_PRIMARY and changed and not shouldUpdate) then
            stopTomeCheck(self)
        end
    end
end

local function onCombatStateChanged(self, _, inCombat)
    if (not IsInstanceEndlessDungeon()) then return end

    self.InCombat = inCombat

    if (self.UnknownPortal) then
        if (self.UnknownPortal.id == AH.MAPS.THEATRE_OF_WAR.id) then
            if (self.InCombat) then
                self:Fire(self.EVENT_UNKNOWN_PORTAL_STATE_CHANGED,
                    { mapId = AH.MAPS.THEATRE_OF_WAR.id, mapName = AH.MAPS.THEATRE_OF_WAR.name, state = self.UNKNOWN_PORTAL_STATE_STARTED })
            end
        end
    end
end

local function onSingleSlotUpdate(self, _, _, previousSlotData)
    if (not IsInstanceEndlessDungeon()) then return end

    if (previousSlotData) then
        local icon = previousSlotData.iconFile

        for _, iconname in pairs(AH.MYSTERY) do
            if (icon:find(iconname)) then
                self.MysteryVerse = true
                return
            end
        end

        self.MysteryVerse = false
    end
end

local function onBuffStackCountChanged(self, _, abilityId)
    if (not IsInstanceEndlessDungeon()) then return end

    zo_callLater(function()
        if (self.MysteryVerse) then
            self:Fire(self.EVENT_MYSTERY_VERSE_USED, { abilityId = abilityId, name = GetAbilityName(abilityId, "player") })
            self.MysteryVerse = false
        end
    end, 1000)
end

local function onPowerUpdate(self, _, unitTag, _, powerType, powerValue)
    if (self:IsInsideArchive() and AreUnitsEqual(unitTag, "player") and powerType == POWERTYPE_ULTIMATE) then
        local unk, mapId = self:IsInUnknown()

        if (unk and mapId == AH.MAPS.HAEFALS_BUTCHERY.id and powerValue > 0 and self.started) then
            self:Fire(self.EVENT_SWEETROLL_CONSUMED, { unitName = self.player })
        end
    end
end

local function onAchievementUpdated(_, id)
    local iaAchievement = em.PORTAL_ACHIEVEMENTS[id]

    if (iaAchievement) then
        iaAchievement.complete = select(5, GetAchievementInfo(id))
        iaAchievement.currentLevel = select(2, GetAchievementCriterion(id, 1))
    end
end

-- EventManager class definition

function em:Initialize()
    self.auditor = GetString(ARCHIVEHELPER_AUDITOR_NAME)
    self.gw = zo_strlower(GetString(ARCHIVEHELPER_GW))
    self.player = zo_strformat(GetUnitName("player"))
    self.solo = ENDLESS_DUNGEON_GROUP_TYPE_SOLO --[[@as EndlessDungeonGroupType]]
    self.tomeName = zo_strlower(GetString(ARCHIVEHELPER_TOMESHELL))

    self.Name = AH.Name .. "EventManager"
    self.ArchiveQuestIndices = {}
    self.Bosses = {}
    self.FoundGw = false
    self.LastStun = 0
    self.SelectedBuff = 0
    self.ShowingBuffs = false
    self.TomesFound = 0
    self.TomeTotal = 0
    self.SweetrollsConsumed = 0
    self.debug = AH.DEBUG and (GetDisplayName() == "@Flat-Badger")

    -- buff selector references
    local selector_short = "ZO_EndDunBuffSelector_%s"
    local selector = "ZO_EndlessDungeonBuffSelector_%s"
    local selectorObject = "ENDLESS_DUNGEON_BUFF_SELECTOR_%s"

    if (IsInGamepadPreferredMode()) then
        self.SELECTOR_SHORT = string.format(selector_short, "Gamepad")
        self.SELECTOR = string.format(selector, "Gamepad")
        self.SELECTOR_OBJECT = string.format(selectorObject, "GAMEPAD")
    else
        self.SELECTOR_SHORT = string.format(selector_short, "Keyboard")
        self.SELECTOR = string.format(selector, "Keyboard")
        self.SELECTOR_OBJECT = string.format(selectorObject, "KEYBOARD")
    end

    -- add constants
    for state, value in pairs(self.ENUMS) do
        self[state] = value
    end

    -- add event ids
    for id, eventInfo in pairs(self.EVENTS) do
        self[eventInfo] = id
    end

    -- hooks
    SecurePostHook(CENTER_SCREEN_ANNOUNCE, "AddMessageWithParams", function(...) onMessage(self, ...) end)
    SecurePostHook(_G[self.SELECTOR], "CommitChoice", function() onChoiceCommitted(self) end)
    SecurePostHook(_G[self.SELECTOR], "OnHiding", function() onHiding(self) end)
    SecurePostHook(_G[self.SELECTOR], "OnShowing", function() self.ShowingBuffs = true end)
    SecurePostHook(COMPASS, "OnUpdate", function() onCompassUpdate(self) end)
    SecurePostHook(_G[self.SELECTOR], "SelectBuff", function(_, buffControl) self.SelectedBuff = buffchoice(buffControl.bucketType) end)
    ZO_PreHook(BOSS_BAR, "AddBoss", function(...) onNewBoss(self, ...) end)

    -- events
    EVENT_MANAGER:RegisterForEvent(self.Name, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, function(...) onHotBarChange(self, ...) end)
    EVENT_MANAGER:RegisterForEvent(self.Name, EVENT_PLAYER_ACTIVATED, function() onPlayerActivated(self) end)
    EVENT_MANAGER:RegisterForEvent(self.Name, EVENT_PLAYER_COMBAT_STATE, function(...) onCombatStateChanged(self, ...) end)
    EVENT_MANAGER:RegisterForEvent(self.Name, EVENT_PLAYER_STUNNED_STATE_CHANGED, function(...) onStunned(self, ...) end)
    EVENT_MANAGER:RegisterForEvent(self.Name, EVENT_POWER_UPDATE, function(...) onPowerUpdate(self, ...) end)
    EVENT_MANAGER:RegisterForEvent(self.Name, EVENT_QUEST_CONDITION_COUNTER_CHANGED, function(...) onQuestCounterChanged(self, ...) end)
    EVENT_MANAGER:RegisterForEvent(self.Name, EVENT_ACHIEVEMENT_UPDATED, onAchievementUpdated)

    -- callbacks
    SHARED_INVENTORY:RegisterCallback("SingleSlotInventoryUpdate", function(...) onSingleSlotUpdate(self, ...) end)
    ENDLESS_DUNGEON_MANAGER:RegisterCallback("BuffStackCountChanged", function(...) onBuffStackCountChanged(self, ...) end)
end

--- Register for a ARCHIVEHELPER event
--- @param event InfiniteArchiveEventType|number|string
--- @param callback function
function em:RegisterForEvent(event, callback)
    if (type(event) == "string") then
        event = self[event]
    end

    assert(self.EVENTS[event], "Invalid event " .. (event or "nil"))
    assert(callback and type(callback) == "function", "Callback function is mandatory")
    --- @diagnostic disable-next-line undefined-field
    self:RegisterCallback(self.EVENTS[event], callback, event)
end

--- Unregister for a ARCHIVEHELPER event
--- @param event InfiniteArchiveEventType|number|string
--- @param callback function
function em:UnregisterForEvent(event, callback)
    if (type(event) == "string") then
        event = self[event]
    end

    assert(self.EVENTS[event], "Invalid event")
    assert(callback and type(callback) == "function", "Callback function is mandatory")
    --- @diagnostic disable-next-line undefined-field
    self:UnregisterCallback(self.EVENTS[event], callback, event)
end

---@param event number
---@param eventData EventData
function em:Fire(event, eventData)
    local eventName = self.EVENTS[event]

    if (event == self.EVENT_BUFF_SELECTED) then
        self:d("Buff selected event fired", eventData.unitTag, eventData.abilityId, eventData.name, eventData.unitName)
        self:FireCallbacks(eventName, eventData.unitTag, eventData.abilityId, eventData.name, eventData.unitName)
    elseif (event == self.EVENT_MARAUDER_SPAWNED) then
        self:FireCallbacks(eventName, eventData.name)
    elseif (event == self.EVENT_MYSTERY_VERSE_USED) then
        self:FireCallbacks(eventName, eventData.unitTag, eventData.abilityId, eventData.name)
    elseif (event == self.EVENT_SWEETROLL_CONSUMED) then
        self:d("Sweetroll consumed by " .. tostring(eventData.unitName))
        self:FireCallbacks(eventName, eventData.unitName)
    elseif (event == self.EVENT_TOMESHELL_DESTROYED) then
        self:FireCallbacks(eventName, eventData.unitTag, eventData.destroyed, eventData.remaining)
    elseif (event == self.EVENT_ITEM_DETECTED) then
        self:FireCallbacks(eventName, eventData.itemInfo)
    elseif (event == self.EVENT_UNKNOWN_PORTAL_STATE_CHANGED) then
        self:FireCallbacks(eventName, eventData.mapId, eventData.state, eventData.mapName)
    end
end

-- NB remove archivequests from defaults
--- Get a table of each index corresponding to an Infinite Archive quest position in the player's quest journal
--- @param rebuild boolean|nil Force a rebuild of the cached data
--- @return table indices A numerically indexed table of quest indices
--- @-- GetJournalQuestId(index)
function em:GetArchiveQuestIndices(rebuild)
    if (#self.ArchiveQuestIndices == 0 or rebuild) then
        ZO_ClearNumericallyIndexedTable(self.ArchiveQuestIndices)

        for index = 1, GetNumJournalQuests() do
            local complete = select(6, GetJournalQuestInfo(index))
            local id = GetJournalQuestId(index)

            if (not complete and ZO_IsElementInNumericallyIndexedTable(AH.QuestIndices, id)) then
                table.insert(self.ArchiveQuestIndices, index)
            end
        end
    end

    return self.ArchiveQuestIndices
end

--- Get the number of tomeshells required for the current group type
--- @return integer maxTomes
function em:GetMaxTomes()
    local tomeGroupType = self:GetEffectiveGroupType()

    return tomeGroupType == self.solo and AH.Tomeshells.Solo or AH.Tomeshells.Duo
end

--- Get the effective group size accounting for offline members and companions
--- @return EndlessDungeonGroupType|nil groupSize
function em:GetEffectiveGroupType()
    if (IsInstanceEndlessDungeon()) then
        local groupType = GetEndlessDungeonGroupType()
        local groupSize = GetGroupSize()

        if (groupSize == 0 or groupType == self.solo) then
            groupType = self.solo
        else
            local size = 0

            for unit = 1, groupSize do
                if (IsUnitOnline(string.format("group%d", unit))) then
                    size = size + 1
                end
            end

            if (size == 1) then
                groupType = self.solo
            end
        end

        return groupType
    end

    return nil
end

--- Is the player currently inside the Infinite Archive and not just in the Index?
--- @return boolean isInsideArchive
function em:IsInsideArchive()
    return IsInstanceEndlessDungeon() and GetCurrentMapId() ~= AH.ArchiveIndex
end

--- Determine if the player is currently inside an Unknown Portal
--- @return boolean isInUnknown, number|nil mapId, string|nil mapName
function em:IsInUnknown()
    local id = GetCurrentMapId()

    for _, mapInfo in pairs(AH.MAPS) do
        if (mapInfo.id == id) then
            return true, mapInfo.id, mapInfo.name
        end
    end

    return false
end

function em:SetQuestItemFound(found)
    self.FoundQuestItem = found
end

function em:GetQuestItemFound()
    return self.FoundQuestItem
end

function em:d(...)
    if (self.debug) then
        local values = {}

        for index = 1, select("#", ...) do
            local value = select(index, ...)
            table.insert(values, value == nil and "nil" or tostring(value))
        end

        d("AHem: " .. table.concat(values, " "))
    end
end

ArchiveHelper.EventManager = em:New()
