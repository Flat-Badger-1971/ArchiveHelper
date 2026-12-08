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

        local liveVerses = getPlayerActiveBuffsByType(ENDLESS_DUNGEON_BUFF_TYPE_VERSE)
        local liveVisions = getPlayerActiveBuffsByType(ENDLESS_DUNGEON_BUFF_TYPE_VISION)

        -- Detect Reset Hourglass or timeout reset: progression is back at 1/1/1 with 0 live buffs,
        -- while our tracker still holds old visions/verses from a previous run
        if (arc == 1 and cycle == 1 and stage == 1 and #liveVisions == 0 and #liveVerses == 0) then
            local hadStoredData = (#(trackerData.player.visions or {}) > 0)
                or (#(trackerData.player.verses or {}) > 0)
                or (#(trackerData.partner.visions or {}) > 0)
                or (#(trackerData.partner.verses or {}) > 0)

            if (hadStoredData) then
                lastArc, lastCycle, lastStage = 1, 1, 1
                trackerData.player = { name = pName, verses = {}, visions = {} }
                trackerData.partner = { name = oName, verses = {}, visions = {} }
                if (AH.BroadcastDuoTrackerState) then
                    AH.BroadcastDuoTrackerState()
                end
            end
        else
            trackerData.player.verses = liveVerses
            if (#liveVisions > 0) then
                trackerData.player.visions = liveVisions
            end
        end

        if (arc and cycle and stage) then
            lastArc, lastCycle, lastStage = arc, cycle, stage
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
        -- Replace the previous stage verse immediately at the pedestal
        target.verses = {}
        upsertAbility(target.verses, abilityId, count, false)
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

function AH.BroadcastDuoTrackerState(skipRefresh)
    if (not IsUnitGrouped("player") or not AH.Share or not AH.SHARE.TRACKER_SYNC) then
        return
    end

    if (not skipRefresh) then
        refreshWindow()
    end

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
        AH.ShareData(AH.SHARE.TRACKER_SYNC, "0000000", true)
        zo_callLater(function()
            if (syncGeneration == currentGen and IsUnitGrouped("player")) then
                AH.ShareData(AH.SHARE.TRACKER_SYNC, "0000000", false)
            end
        end, 1500)
        return
    end

    -- Clear partner's verse list first, then queue each active item through AH.Share's built-in queue
    AH.ShareData(AH.SHARE.TRACKER_SYNC, "0000010", true)

    for _, item in ipairs(playerItems) do
        local safeCount = math.min(item.count or 1, 99)
        local payload = string.format("%06d%d", item.id, safeCount)
        AH.ShareData(AH.SHARE.TRACKER_SYNC, payload, false)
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
    end
end)

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerCycle", EVENT_ENDLESS_DUNGEON_CYCLE_STARTED, function()
    if (IsInstanceEndlessDungeon()) then
        AH.ClearPartnerVerses()
    end
end)

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerArc", EVENT_ENDLESS_DUNGEON_ARC_STARTED, onProgressionChanged)

local verseSyncGen = 0

local function serializeList(list)
    local parts = {}
    for _, item in ipairs(list or {}) do
        table.insert(parts, tostring(item.id) .. ":" .. tostring(item.count or 1))
    end
    return table.concat(parts, "|")
end

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerBuffs", EVENT_EFFECT_CHANGED, function(_, _, _, _, unitTag)
    if (not IsInstanceEndlessDungeon()) then
        return
    end

    if (unitTag == "player") then
        local trackerData = getTrackerData()
        local beforeVerses = serializeList(trackerData.player.verses)
        local beforeVisions = serializeList(trackerData.player.visions)

        local oldVisionCounts = {}
        for _, vis in ipairs(trackerData.player.visions or {}) do
            oldVisionCounts[vis.id] = vis.count or 1
        end

        refreshWindow()

        local afterVersesList = trackerData.player.verses or {}
        local afterVisionsList = trackerData.player.visions or {}
        local afterVerses = serializeList(afterVersesList)
        local afterVisions = serializeList(afterVisionsList)

        if (not IsUnitGrouped("player") or not AH.Share or not AH.SHARE.TRACKER_SYNC) then
            return
        end

        -- 1. Debounced verse sync: cancels any earlier queued send if multiple buff changes happen within 400ms
        if (beforeVerses ~= afterVerses) then
            verseSyncGen = verseSyncGen + 1
            local myGen = verseSyncGen

            zo_callLater(function()
                if (myGen ~= verseSyncGen) then
                    return
                end

                local currentVerses = getTrackerData().player.verses or {}
                local clearVersesPacket = tonumber(string.format("%s0000010", AH.SHARE.TRACKER_SYNC))
                if (clearVersesPacket and AH.Share) then
                    AH.Share:SendData(clearVersesPacket)
                end

                for idx, v in ipairs(currentVerses) do
                    zo_callLater(function()
                        if (myGen ~= verseSyncGen) then
                            return
                        end
                        local safeCount = math.min(v.count or 1, 99)
                        local encoded = tonumber(string.format("%s%06d%d", AH.SHARE.TRACKER_SYNC, v.id, safeCount))
                        if (encoded and AH.Share) then
                            AH.Share:SendData(encoded)
                        end
                    end, idx * 250)
                end
            end, 400)
        end

        -- 2. Vision sync: send only the specific vision that was added or incremented
        if (beforeVisions ~= afterVisions) then
            for _, vis in ipairs(afterVisionsList) do
                local prevCount = oldVisionCounts[vis.id] or 0
                if ((vis.count or 1) > prevCount) then
                    zo_callLater(function()
                        local safeCount = math.min(vis.count or 1, 99)
                        local encoded = tonumber(string.format("%s%06d%d", AH.SHARE.TRACKER_SYNC, vis.id, safeCount))
                        if (encoded and AH.Share) then
                            AH.Share:SendData(encoded)
                        end
                    end, 350)
                end
            end
        end
    elseif (string.sub(unitTag, 1, 5) == "group") then
        refreshWindow()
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

-- Fires when Threads of Fate reset (such as using the Reset Hourglass)
if (_G.EVENT_ENDLESS_DUNGEON_ATTEMPTS_REMAINING_CHANGED) then
    EVENT_MANAGER:RegisterForEvent(AH.Name .. "_DuoTrackerAttempts", _G.EVENT_ENDLESS_DUNGEON_ATTEMPTS_REMAINING_CHANGED, function()
        if (IsInstanceEndlessDungeon()) then
            zo_callLater(function()
                refreshWindow()
            end, 300)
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
