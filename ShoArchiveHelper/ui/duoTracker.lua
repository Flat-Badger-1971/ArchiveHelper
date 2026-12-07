local AH = _G.ArchiveHelper

local trackerWindow
local progressLabel
local playerHeader, partnerHeader
local playerBody, partnerBody
local previewActive = false
local lastArc, lastCycle, lastStage
local syncGeneration = 0
local createTrackerWindow
local refreshWindow
local resolveBuffType
local upsertAbility

local function getTrackerData()
    if (not AH.Vars) then
        return {
            player = { name = "", verses = {}, visions = {} },
            partner = { name = "", verses = {}, visions = {} }
        }
    end

    if (not AH.Vars.DuoTrackerData) then
        AH.Vars.DuoTrackerData = {
            player = { name = "", verses = {}, visions = {} },
            partner = { name = "", verses = {}, visions = {} }
        }
    end

    return AH.Vars.DuoTrackerData
end

local function getDisplayName(unitTag, fallbackName)
    if (AH.Vars and AH.Vars.UseDisplayName) then
        local display = GetUnitDisplayName(unitTag or "player")
        if (display and display ~= "") then
            return display
        end
    end
    return AH.LC.Format(fallbackName or GetUnitName(unitTag or "player"))
end

local function getPartnerUnitTag()
    if (not IsUnitGrouped("player")) then
        return nil
    end

    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if (tag and DoesUnitExist(tag) and not AreUnitsEqual("player", tag)) then
            return tag
        end
    end

    return nil
end

function AH.UpdateDuoTrackerVisibility()
    if (not AH.Vars or not AH.Vars.ShowDuoTracker) then
        if (trackerWindow) then
            trackerWindow:SetHidden(true)
        end
        return
    end

    createTrackerWindow()

    if (IsInstanceEndlessDungeon() or previewActive) then
        refreshWindow()
        trackerWindow:SetHidden(false)
    else
        trackerWindow:SetHidden(true)
    end
end

local verseNameLookup
local visionNameLookup

local function buildAbilityNameLookups()
    if (verseNameLookup and visionNameLookup) then
        return
    end

    verseNameLookup = {}
    visionNameLookup = {}

    if (not AH.ABILITIES) then
        return
    end

    for id, info in pairs(AH.ABILITIES) do
        local rawName = GetAbilityName(id, "player")
        if (rawName and rawName ~= "") then
            local cleanName = zo_strlower(AH.LC.Format(rawName))
            local abilityType = info.type or AH.TYPES.VERSE
            if (abilityType == AH.TYPES.VERSE) then
                verseNameLookup[cleanName] = id
            else
                visionNameLookup[cleanName] = id
            end
        end
    end
end

local function getPlayerActiveBuffsByType(buffType)
    local results = {}
    if (not IsInstanceEndlessDungeon() or not _G.ENDLESS_DUNGEON_MANAGER) then
        return results
    end

    if (not _G.ENDLESS_DUNGEON_MANAGER.GetAbilityStackCountTable) then
        return results
    end

    local counts = _G.ENDLESS_DUNGEON_MANAGER:GetAbilityStackCountTable(buffType)
    if (counts) then
        for abilityId, stackCount in pairs(counts) do
            if (stackCount and stackCount > 0) then
                table.insert(results, {
                    id = abilityId,
                    count = stackCount
                })
            end
        end
    end

    return results
end

local function formatColumnText(entry)
    local lines = {}
    local versesToShow = entry.verses or {}

    table.insert(lines, "|c00ccffActive Verses:|r")

    if (#versesToShow == 0) then
        table.insert(lines, "|c888888None|r")
    else
        for _, v in ipairs(versesToShow) do
            local icon = zo_iconFormat(GetAbilityIcon(v.id), 20, 20)
            local name = AH.LC.Format(GetAbilityName(v.id, "player"))
            local countStr = (v.count and v.count > 1 and v.count < 999) and string.format(" |cffff00(x%d)|r", v.count) or ""
            table.insert(lines, icon .. " " .. name .. countStr)
        end
    end

    table.insert(lines, "\n|cffaa00Visions:|r")

        if (not entry.visions or #entry.visions == 0) then
        table.insert(lines, "|c888888None|r")
    else
        -- Count how many pieces of each Avatar set are currently active
        local avatarCounts = {}
        for _, vis in ipairs(entry.visions) do
            local avatar = AH.IsAvatar(vis.id)
            if (avatar) then
                avatarCounts[avatar] = (avatarCounts[avatar] or 0) + 1
            end
        end

        for _, vis in ipairs(entry.visions) do
            local icon = zo_iconFormat(GetAbilityIcon(vis.id), 20, 20)
            local name = AH.LC.Format(GetAbilityName(vis.id, "player"))
            local countStr = ""

            if (vis.count and vis.count < 999) then
                local avatar = AH.IsAvatar(vis.id)
                if (avatar) then
                    local setCount = avatarCounts[avatar] or vis.count
                    countStr = string.format(" |cffff00(%d/3)|r", setCount)
                elseif (vis.count > 1) then
                    countStr = string.format(" |cffff00(x%d)|r", vis.count)
                end
            end

            table.insert(lines, icon .. " " .. name .. countStr)
        end
    end

    return table.concat(lines, "\n")
end

local function getPlayerActiveBuffsByType(buffType)
    local results = {}
    if (not IsInstanceEndlessDungeon() or not _G.ENDLESS_DUNGEON_MANAGER) then
        return results
    end

    if (type(_G.ENDLESS_DUNGEON_MANAGER.GetAbilityStackCountTable) ~= "function") then
        return results
    end

    local counts = _G.ENDLESS_DUNGEON_MANAGER:GetAbilityStackCountTable(buffType)
    if (type(counts) == "table") then
        for abilityId, stackCount in pairs(counts) do
            if (stackCount and stackCount > 0) then
                table.insert(results, {
                    id = abilityId,
                    count = stackCount
                })
            end
        end
    end

    return results
end

function refreshWindow()
    if (not trackerWindow) then
        return
    end

    local trackerData = getTrackerData()
    local partnerTag = getPartnerUnitTag and getPartnerUnitTag() or nil

    local pName = (trackerData.player.name and trackerData.player.name ~= "") and trackerData.player.name or getDisplayName("player")
    local oName = partnerTag and getDisplayName(partnerTag, trackerData.partner.name) or ((trackerData.partner.name and trackerData.partner.name ~= "") and trackerData.partner.name or "Partner")

    local stage, cycle, arc
    if (IsInstanceEndlessDungeon() and _G.ENDLESS_DUNGEON_MANAGER) then
        if (type(_G.GetEndlessDungeonProgression) == "function") then
            stage, cycle, arc = _G.GetEndlessDungeonProgression()
        elseif (type(_G.ENDLESS_DUNGEON_MANAGER.GetProgression) == "function") then
            stage, cycle, arc = _G.ENDLESS_DUNGEON_MANAGER:GetProgression()
        end

        trackerData.player.verses = getPlayerActiveBuffsByType(ENDLESS_DUNGEON_BUFF_TYPE_VERSE)
        local liveVisions = getPlayerActiveBuffsByType(ENDLESS_DUNGEON_BUFF_TYPE_VISION)
        if (#liveVisions > 0) then
            trackerData.player.visions = liveVisions
        end
    end

    if (progressLabel) then
        if (IsInstanceEndlessDungeon()) then
            progressLabel:SetText(string.format("|cddddddArc %d  •  Cycle %d  •  Stage %d|r", arc or 1, cycle or 1, stage or 1))
        else
            progressLabel:SetText("|c888888Arc 1  •  Cycle 1  •  Stage 1 (Preview)|r")
        end
    end

    playerHeader:SetText(pName)
    partnerHeader:SetText(oName)

    playerBody:SetText(formatColumnText(trackerData.player))
    partnerBody:SetText(formatColumnText(trackerData.partner))
end

local function updateLayoutDimensions()
    if (not trackerWindow) then
        return
    end

    local width = trackerWindow:GetWidth()
    local colWidth = math.max(80, (width - 30) / 2)

    playerHeader:SetWidth(colWidth)
    partnerHeader:SetWidth(colWidth)
    playerBody:SetWidth(colWidth)
    partnerBody:SetWidth(colWidth)
end

function createTrackerWindow()
    if (trackerWindow) then
        return
    end

    local pos = (AH.Vars and AH.Vars.DuoTrackerPosition) or { left = 120, top = 220, width = 380, height = 340 }

    trackerWindow = WINDOW_MANAGER:CreateTopLevelWindow("ArchiveHelperDuoTracker")
    trackerWindow:SetDimensions(pos.width or 380, pos.height or 340)
    trackerWindow:SetDimensionConstraints(260, 180, 900, 900)
    trackerWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.left or 120, pos.top or 220)
    trackerWindow:SetDrawTier(DT_HIGH)
    trackerWindow:SetMouseEnabled(true)
    trackerWindow:SetMovable(true)
    trackerWindow:SetResizeHandleSize(8)
    trackerWindow:SetClampedToScreen(true)
    trackerWindow:SetHidden(true)

    local bg = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_BACKDROP)
    bg:SetAnchorFill()
    bg:SetCenterColor(0.15, 0.15, 0.15, 0.82)
    bg:SetEdgeColor(0, 0, 0, 0)

    local border = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_BACKDROP)
    border:SetDrawTier(DT_MEDIUM)
    border:SetCenterTexture(0, 0, 0, 0)
    border:SetAnchorFill()
    border:SetEdgeTexture("/esoui/art/worldmap/worldmap_frame_edge.dds", 128, 16)

    local title = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_LABEL)
    title:SetAnchor(TOPLEFT, trackerWindow, TOPLEFT, 12, 8)
    title:SetFont("ZoFontWinH4")
    title:SetColor(1, 0.6, 0, 1)
    title:SetText("Archive Helper - Duo Picks")

    local clearBtn = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_BUTTON)
    clearBtn:SetDimensions(48, 22)
    clearBtn:SetAnchor(TOPRIGHT, trackerWindow, TOPRIGHT, -10, 7)
    clearBtn:SetDrawLayer(DL_OVERLAY)
    clearBtn:SetMouseEnabled(true)
    clearBtn:SetFont("ZoFontGameSmall")
    clearBtn:SetNormalFontColor(0.8, 0.8, 0.8, 1)
    clearBtn:SetMouseOverFontColor(1, 1, 0, 1)
    clearBtn:SetText("[Clear]")
    clearBtn:SetHandler("OnClicked", function()
        AH.ResetDuoTracker()
    end)

    local syncBtn = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_BUTTON)
    syncBtn:SetDimensions(45, 22)
    syncBtn:SetAnchor(TOPRIGHT, clearBtn, TOPLEFT, -4, 0)
    syncBtn:SetDrawLayer(DL_OVERLAY)
    syncBtn:SetMouseEnabled(true)
    syncBtn:SetFont("ZoFontGameSmall")
    syncBtn:SetNormalFontColor(0.6, 0.9, 1, 1)
    syncBtn:SetMouseOverFontColor(1, 1, 0, 1)
    syncBtn:SetText("[Sync]")
    syncBtn:SetHandler("OnClicked", function()
        refreshWindow()
        AH.BroadcastDuoTrackerState()
        if (AH.RequestDuoTrackerSync) then
            AH.RequestDuoTrackerSync()
        end
        d("|cff9900[Archive Helper]|r Syncing duo tracker...")
    end)

    local dividerTop = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_TEXTURE)
    dividerTop:SetHeight(1)
    dividerTop:SetAnchor(TOPLEFT, trackerWindow, TOPLEFT, 10, 32)
    dividerTop:SetAnchor(TOPRIGHT, trackerWindow, TOPRIGHT, -10, 32)
    dividerTop:SetColor(1, 1, 1, 0.25)

    progressLabel = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_LABEL)
    progressLabel:SetHeight(18)
    progressLabel:SetAnchor(TOPLEFT, trackerWindow, TOPLEFT, 12, 35)
    progressLabel:SetAnchor(TOPRIGHT, trackerWindow, TOPRIGHT, -12, 35)
    progressLabel:SetDrawLayer(DL_OVERLAY)
    progressLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    progressLabel:SetFont("ZoFontGameSmall")
    progressLabel:SetColor(0.95, 0.95, 0.95, 1)

    local dividerMid = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_TEXTURE)
    dividerMid:SetHeight(1)
    dividerMid:SetAnchor(TOPLEFT, trackerWindow, TOPLEFT, 10, 54)
    dividerMid:SetAnchor(TOPRIGHT, trackerWindow, TOPRIGHT, -10, 54)
    dividerMid:SetColor(1, 1, 1, 0.15)

    playerHeader = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_LABEL)
    playerHeader:SetAnchor(TOPLEFT, trackerWindow, TOPLEFT, 12, 58)
    playerHeader:SetFont("ZoFontGameBold")
    playerHeader:SetColor(0.4, 0.9, 0.4, 1)
    playerHeader:SetMaxLineCount(1)
    playerHeader:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    partnerHeader = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_LABEL)
    partnerHeader:SetAnchor(TOPRIGHT, trackerWindow, TOPRIGHT, -12, 58)
    partnerHeader:SetFont("ZoFontGameBold")
    partnerHeader:SetColor(0.4, 0.8, 1, 1)
    partnerHeader:SetMaxLineCount(1)
    partnerHeader:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    playerBody = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_LABEL)
    playerBody:SetAnchor(TOPLEFT, playerHeader, BOTTOMLEFT, 0, 6)
    playerBody:SetAnchor(BOTTOMLEFT, trackerWindow, BOTTOMLEFT, 12, -10)
    playerBody:SetFont("ZoFontGameSmall")
    playerBody:SetColor(0.95, 0.95, 0.95, 1)
    playerBody:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    partnerBody = WINDOW_MANAGER:CreateControl(nil, trackerWindow, CT_LABEL)
    partnerBody:SetAnchor(TOPLEFT, partnerHeader, BOTTOMLEFT, 0, 6)
    partnerBody:SetAnchor(BOTTOMRIGHT, trackerWindow, BOTTOMRIGHT, -12, -10)
    partnerBody:SetFont("ZoFontGameSmall")
    partnerBody:SetColor(0.95, 0.95, 0.95, 1)
    partnerBody:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    local saveBounds = function()
        if (AH.Vars) then
            AH.Vars.DuoTrackerPosition = {
                left = trackerWindow:GetLeft(),
                top = trackerWindow:GetTop(),
                width = trackerWindow:GetWidth(),
                height = trackerWindow:GetHeight()
            }
        end
        updateLayoutDimensions()
    end

    trackerWindow:SetHandler("OnMoveStop", saveBounds)
    trackerWindow:SetHandler("OnResizeStop", saveBounds)
    trackerWindow:SetHandler("OnResized", updateLayoutDimensions)

    updateLayoutDimensions()
    refreshWindow()
end

function AH.SetDuoTrackerPreview(enabled)
    previewActive = enabled
    AH.UpdateDuoTrackerVisibility()
end

function AH.ResetDuoTracker()
    syncGeneration = syncGeneration + 1
    lastArc, lastCycle, lastStage = nil, nil, nil
    local trackerData = getTrackerData()
    trackerData.player = { name = getDisplayName("player"), verses = {}, visions = {} }
    trackerData.partner = { name = "", verses = {}, visions = {} }
    refreshWindow()
    if (AH.BroadcastDuoTrackerState) then
        AH.BroadcastDuoTrackerState()
    end
end

function AH.ResetDuoTrackerPosition()
    if (AH.Vars) then
        AH.Vars.DuoTrackerPosition = { left = 120, top = 220, width = 380, height = 340 }
    end
    if (trackerWindow) then
        trackerWindow:ClearAnchors()
        trackerWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 120, 220)
        trackerWindow:SetDimensions(380, 340)
        updateLayoutDimensions()
    end
end

function AH.ClearPartnerDuoTracker()
    local trackerData = getTrackerData()
    trackerData.partner = {
        name = trackerData.partner.name or "",
        verses = {},
        visions = {}
    }
    refreshWindow()
end

function AH.ClearPartnerVerses()
    local trackerData = getTrackerData()
    trackerData.partner.verses = {}
    refreshWindow()
end

function resolveBuffType(abilityId)
    if (_G.GetAbilityEndlessDungeonBuffType) then
        local buffType = _G.GetAbilityEndlessDungeonBuffType(abilityId)
        if (buffType == ENDLESS_DUNGEON_BUFF_TYPE_VERSE) then
            return AH.TYPES.VERSE
        elseif (buffType == ENDLESS_DUNGEON_BUFF_TYPE_VISION) then
            return AH.TYPES.VISION
        end
    end

    local info = AH.ABILITIES and AH.ABILITIES[abilityId]
    if (info) then
        return info.type or AH.TYPES.VERSE
    end

    return nil
end

function upsertAbility(list, abilityId, count, isSync)
    for _, item in ipairs(list) do
        if (item.id == abilityId) then
            if (isSync) then
                item.count = (count and count < 999) and math.max(item.count or 1, count) or (item.count or 1)
            else
                item.count = (count and count < 999) and count or ((item.count or 1) + 1)
            end
            return
        end
    end

    table.insert(list, {
        id = abilityId,
        count = (count and count < 999) and count or 1
    })
end

local function isMysteriousVerse(abilityId)
    local info = AH.ABILITIES and AH.ABILITIES[abilityId]
    if (info and (info.mysterious or info.isMysterious or info.category == "mysterious")) then
        return true
    end
    return false
end

local function getCurrentStageKey()
    local stage, cycle, arc
    if (type(_G.GetEndlessDungeonProgression) == "function") then
        stage, cycle, arc = _G.GetEndlessDungeonProgression()
    elseif (_G.ENDLESS_DUNGEON_MANAGER and type(_G.ENDLESS_DUNGEON_MANAGER.GetProgression) == "function") then
        stage, cycle, arc = _G.ENDLESS_DUNGEON_MANAGER:GetProgression()
    end
    return string.format("%d_%d_%d", arc or 1, cycle or 1, stage or 1)
end

function AH.RecordDuoSelection(abilityId, count, name, unitTag)
    if (not abilityId) then
        return
    end

    local abilityType = resolveBuffType(abilityId)
    if (not abilityType) then
        return
    end

    local trackerData = getTrackerData()
    local isSelf = (not unitTag) or AreUnitsEqual("player", unitTag)
    local target = isSelf and trackerData.player or trackerData.partner
    target.name = getDisplayName(unitTag, name)

    if (abilityType == AH.TYPES.VERSE) then
        target.verses = target.verses or {}
        local stageKey = getCurrentStageKey()

        -- Remove verses from previous stages, but keep any verse already picked during this same stage (side portal)
        for i = #target.verses, 1, -1 do
            if (target.verses[i].stageKey and target.verses[i].stageKey ~= stageKey) then
                table.remove(target.verses, i)
            end
        end

        upsertAbility(target.verses, abilityId, count, false)
        -- Stamp the newly added/updated verse with the current stage key
        for _, v in ipairs(target.verses) do
            if (v.id == abilityId) then
                v.stageKey = stageKey
            end
        end
    else
        -- Visions are only picked after Cycle bosses, when all active verses have expired
        target.verses = {}
        target.visions = target.visions or {}
        upsertAbility(target.visions, abilityId, count, false)
    end

    if (type(AH.UpdateDuoTrackerVisibility) == "function") then
        AH.UpdateDuoTrackerVisibility()
    elseif (type(refreshWindow) == "function") then
        refreshWindow()
    end
end

function AH.SyncDuoSelection(abilityId, count, name, unitTag)
    if (not abilityId) then
        return
    end

    local abilityType = resolveBuffType(abilityId)
    if (not abilityType) then
        return
    end

    local trackerData = getTrackerData()
    local isSelf = (not unitTag) or AreUnitsEqual("player", unitTag)
    local target = isSelf and trackerData.player or trackerData.partner
    target.name = getDisplayName(unitTag, name)

    if (abilityType == AH.TYPES.VERSE) then
        target.verses = target.verses or {}
        upsertAbility(target.verses, abilityId, count, true)
    else
        target.visions = target.visions or {}
        upsertAbility(target.visions, abilityId, count, true)
    end

    if (type(AH.UpdateDuoTrackerVisibility) == "function") then
        AH.UpdateDuoTrackerVisibility()
    elseif (type(refreshWindow) == "function") then
        refreshWindow()
    end
end

function AH.BroadcastDuoTrackerState()
    if (not IsUnitGrouped("player") or not AH.Share or not AH.SHARE.TRACKER_SYNC) then
        return
    end

    refreshWindow()

    syncGeneration = syncGeneration + 1
    local currentGen = syncGeneration

    local trackerData = getTrackerData()
    local verses = trackerData.player.verses or {}
    local visions = trackerData.player.visions or {}
    local playerItems = {}

    for _, v in ipairs(verses) do
        table.insert(playerItems, v)
    end
    for _, vis in ipairs(visions) do
        table.insert(playerItems, vis)
    end

    -- If we have nothing active at all, send full clear packet (000000, count 0)
    if (#playerItems == 0) then
        local clearPacket = tonumber(string.format("%s0000000", AH.SHARE.TRACKER_SYNC))
        if (clearPacket and AH.Share) then
            AH.Share:SendData(clearPacket)
        end
        return
    end

    -- Always clear partner's verse list before sending our exact active verses (handles 0 verses, replaced verses, and side-portal bonus verses)
    local startDelay = 0
    local clearVersesPacket = tonumber(string.format("%s0000010", AH.SHARE.TRACKER_SYNC))
    if (clearVersesPacket and AH.Share) then
        AH.Share:SendData(clearVersesPacket)
        startDelay = 150
    end

    for idx, item in ipairs(playerItems) do
        zo_callLater(function()
            -- Abort if a newer broadcast or reset happened while this callback was waiting
            if (currentGen ~= syncGeneration) then
                return
            end
            local safeCount = math.min(item.count or 1, 99)
            local encoded = tonumber(string.format("%s%06d%d", AH.SHARE.TRACKER_SYNC, item.id, safeCount))
            if (encoded and AH.Share) then
                AH.Share:SendData(encoded)
            end
        end, startDelay + (idx - 1) * 150)
    end
end

function AH.RequestDuoTrackerSync()
    if (not IsUnitGrouped("player") or not AH.Share or not AH.SHARE.TRACKER_REQUEST) then
        return
    end

    zo_callLater(function()
        local encoded = tonumber(string.format("%s1", AH.SHARE.TRACKER_REQUEST))
        if (encoded and AH.Share) then
            AH.Share:SendData(encoded)
        end
    end, 250)
end

local function onProgressionChanged()
    if (IsInstanceEndlessDungeon()) then
        refreshWindow()
    end
end

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerStage", EVENT_ENDLESS_DUNGEON_STAGE_STARTED, function()
    if (IsInstanceEndlessDungeon()) then
        refreshWindow()
        zo_callLater(function()
            AH.BroadcastDuoTrackerState()
        end, 1500)
    end
end)

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerCycle", EVENT_ENDLESS_DUNGEON_CYCLE_STARTED, function()
    if (IsInstanceEndlessDungeon()) then
        AH.ClearPartnerVerses()
    end
end)

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerArc", EVENT_ENDLESS_DUNGEON_ARC_STARTED, onProgressionChanged)

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerBuffs", EVENT_EFFECT_CHANGED, function(_, changeType, _, _, unitTag, _, _, _, _, _, _, _, _, _, _, abilityId)
    if (not IsInstanceEndlessDungeon()) then
        return
    end

    if (abilityId and resolveBuffType(abilityId)) then
        if (unitTag == "player") then
            refreshWindow()
            if ((changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_FADED) and IsUnitGrouped("player")) then
                zo_callLater(function()
                    AH.BroadcastDuoTrackerState()
                end, 500)
            end
        elseif (string.sub(unitTag, 1, 5) == "group") then
            refreshWindow()
        end
    end
end)

local function isFreshRunState()
    if (not IsInstanceEndlessDungeon()) then
        return false
    end

    local stage, cycle, arc
    if (type(_G.GetEndlessDungeonProgression) == "function") then
        stage, cycle, arc = _G.GetEndlessDungeonProgression()
    elseif (_G.ENDLESS_DUNGEON_MANAGER and type(_G.ENDLESS_DUNGEON_MANAGER.GetProgression) == "function") then
        stage, cycle, arc = _G.ENDLESS_DUNGEON_MANAGER:GetProgression()
    end

    -- A brand new or reset run is always at 1/1/1 with 0 active visions and 0 active verses
    if (arc == 1 and cycle == 1 and stage == 1) then
        local liveVisions = getPlayerActiveBuffsByType(ENDLESS_DUNGEON_BUFF_TYPE_VISION)
        local liveVerses = getPlayerActiveBuffsByType(ENDLESS_DUNGEON_BUFF_TYPE_VERSE)
        if (#liveVisions == 0 and #liveVerses == 0) then
            return true
        end
    end

    return false
end

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerInit", EVENT_ENDLESS_DUNGEON_INITIALIZED, function(_, flags)
    if (IsInstanceEndlessDungeon()) then
        local stage, cycle, arc
        if (type(_G.GetEndlessDungeonProgression) == "function") then
            stage, cycle, arc = _G.GetEndlessDungeonProgression()
        elseif (_G.ENDLESS_DUNGEON_MANAGER and type(_G.ENDLESS_DUNGEON_MANAGER.GetProgression) == "function") then
            stage, cycle, arc = _G.ENDLESS_DUNGEON_MANAGER:GetProgression()
        end

        -- Hourglass reset or new run always initializes at 1/1/1
        if (flags == ENDLESS_DUNGEON_INITIALIZE_FLAGS_NEW_RUN or (arc == 1 and cycle == 1 and stage == 1)) then
            AH.ResetDuoTracker()
            -- Re-verify after 500ms once server finishes stripping old buffs
            zo_callLater(function()
                if (isFreshRunState()) then
                    AH.ResetDuoTracker()
                end
            end, 500)
        else
            refreshWindow()
        end
    end
    AH.UpdateDuoTrackerVisibility()
end)

-- Built-in ESO event that fires when an Endless Dungeon run ends (including abandoning via Reset Hourglass)
if (_G.EVENT_ENDLESS_DUNGEON_COMPLETED) then
    EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerCompleted", _G.EVENT_ENDLESS_DUNGEON_COMPLETED, function()
        if (IsInstanceEndlessDungeon()) then
            AH.ResetDuoTracker()
        end
    end)
end

-- Built-in ENDLESS_DUNGEON_MANAGER callback for in-place Hourglass resets
if (_G.ENDLESS_DUNGEON_MANAGER and type(_G.ENDLESS_DUNGEON_MANAGER.RegisterCallback) == "function") then
    _G.ENDLESS_DUNGEON_MANAGER:RegisterCallback("DungeonInitialized", function()
        if (IsInstanceEndlessDungeon()) then
            local stage, cycle, arc
            if (type(_G.GetEndlessDungeonProgression) == "function") then
                stage, cycle, arc = _G.GetEndlessDungeonProgression()
            elseif (type(_G.ENDLESS_DUNGEON_MANAGER.GetProgression) == "function") then
                stage, cycle, arc = _G.ENDLESS_DUNGEON_MANAGER:GetProgression()
            end

            if (arc == 1 and cycle == 1 and stage == 1) then
                AH.ResetDuoTracker()
            end
        end
    end)
end

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerActivated", EVENT_PLAYER_ACTIVATED, function()
    if (IsInstanceEndlessDungeon()) then
        if (isFreshRunState()) then
            AH.ResetDuoTracker()
        else
            refreshWindow()
            if (IsUnitGrouped("player")) then
                zo_callLater(function()
                    AH.BroadcastDuoTrackerState()
                end, 3000)
            end
        end
    end

    AH.UpdateDuoTrackerVisibility()
end)
