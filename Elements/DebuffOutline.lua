local AddonName, MUF = ...

local DebuffOutline = {}
MUF.DebuffOutline = DebuffOutline

DebuffOutline.Events = { "UNIT_AURA" }
DebuffOutline.GlobalEvents = { "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }

local MAX_SCAN = 40
local MAX_SEGMENTS = 5
local EDGE_SIZE = 2
local FRAME_OUTSET = 1
local RAID_OUTSET = 0
local OUTLINE_ALPHA = 0.7
local LEVEL_OFFSET = 4
local SECRET_FILTERS = { "HARMFUL|RAID", "HARMFUL" }
local AFTER_COMBAT_REFRESH = 0.5
local PROBE_LIMIT = 6
local PROBE_TEXT_LENGTH = 90

local TYPE_PRIORITY = { "Magic", "Curse", "Poison", "Disease", "Bleed" }

local TYPE_COLORS =
{
    Magic = CreateColor(0.2, 0.6, 1, 1),
    Curse = CreateColor(0.6, 0, 1, 1),
    Disease = CreateColor(0.6, 0.4, 0, 1),
    Poison = CreateColor(0, 0.6, 0, 1),
    Bleed = CreateColor(0.8, 0.1, 0.1, 1),
}

-- Enum values the game uses for aura dispel types when it hands colors back through a
-- curve. The values in between belong to types we do not color and stay transparent.
local TYPE_ENUM =
{
    Magic = 1,
    Curse = 2,
    Disease = 3,
    Poison = 4,
    Bleed = 11,
}
local UNCOLORED_ENUMS = { 0, 5, 12 }

function DebuffOutline.CreateStrip(Holder)
    local Strip = Holder:CreateTexture(nil, "OVERLAY")
    Strip:SetColorTexture(1, 1, 1, 1)
    Strip:Hide()
    return Strip
end

function DebuffOutline:Create(UnitFrame)
    local Holder = CreateFrame("Frame", nil, UnitFrame)
    Holder:SetFrameLevel(UnitFrame:GetFrameLevel() + LEVEL_OFFSET)
    Holder:SetAlpha(OUTLINE_ALPHA)
    Holder:Hide()

    local Parts = { Holder = Holder, Top = {}, Bottom = {} }
    for Index = 1, MAX_SEGMENTS do
        Parts.Top[Index] = DebuffOutline.CreateStrip(Holder)
        Parts.Bottom[Index] = DebuffOutline.CreateStrip(Holder)
    end
    Parts.Left = DebuffOutline.CreateStrip(Holder)
    Parts.Left:SetPoint("TOPLEFT", Holder, "TOPLEFT", 0, 0)
    Parts.Left:SetPoint("BOTTOMLEFT", Holder, "BOTTOMLEFT", 0, 0)
    Parts.Left:SetWidth(EDGE_SIZE)
    Parts.Left:Show()
    Parts.Right = DebuffOutline.CreateStrip(Holder)
    Parts.Right:SetPoint("TOPRIGHT", Holder, "TOPRIGHT", 0, 0)
    Parts.Right:SetPoint("BOTTOMRIGHT", Holder, "BOTTOMRIGHT", 0, 0)
    Parts.Right:SetWidth(EDGE_SIZE)
    Parts.Right:Show()

    UnitFrame.DebuffOutline = Parts
end

function DebuffOutline:IsWanted(UnitFrame)
    return UnitFrame.Settings.ShowDispelHighlight ~= false
end

function DebuffOutline:Layout(UnitFrame)
    local Parts = UnitFrame.DebuffOutline
    local Outset = FRAME_OUTSET
    if UnitFrame.Key == "Raid" then
        Outset = RAID_OUTSET
    end
    Parts.Holder:ClearAllPoints()
    Parts.Holder:SetPoint("TOPLEFT", UnitFrame, "TOPLEFT", -Outset, Outset)
    Parts.Holder:SetPoint("BOTTOMRIGHT", UnitFrame, "BOTTOMRIGHT", Outset, -Outset)
    -- From the setting, not GetWidth(), which the game can hide in combat.
    Parts.Width = UnitFrame.Settings.Width + Outset * 2
    Parts.ShownCount = nil

    if UnitFrame.Unit == nil or self:IsWanted(UnitFrame) == false then
        Parts.Holder:Hide()
        return
    end
    self:Update(UnitFrame)
end

function DebuffOutline:GetColorCurve()
    if self.ColorCurve ~= nil then
        return self.ColorCurve
    end
    if C_CurveUtil == nil or C_CurveUtil.CreateColorCurve == nil then
        return nil
    end
    local Curve = C_CurveUtil.CreateColorCurve()
    if Enum.LuaCurveType ~= nil and Enum.LuaCurveType.Step ~= nil then
        pcall(Curve.SetType, Curve, Enum.LuaCurveType.Step)
    end
    for _, EnumValue in ipairs(UNCOLORED_ENUMS) do
        Curve:AddPoint(EnumValue, CreateColor(0, 0, 0, 0))
    end
    for TypeName, EnumValue in pairs(TYPE_ENUM) do
        Curve:AddPoint(EnumValue, TYPE_COLORS[TypeName])
    end
    self.ColorCurve = Curve
    return Curve
end

-- The second result is true when the game refused the read (in combat).
function DebuffOutline:ReadDebuffs(Unit, Filter)
    local Found = {}
    for Index = 1, MAX_SCAN do
        local Success, AuraData = pcall(C_UnitAuras.GetAuraDataByIndex, Unit, Index, Filter)
        if Success == false then
            return Found, true
        end
        if AuraData == nil then
            break
        end
        Found[#Found + 1] = AuraData
    end
    return Found, false
end

-- One color per debuff type present. The second result is true when some type is hidden,
-- so the list cannot be trusted.
function DebuffOutline:GetKnownColors(Debuffs)
    local Present = {}
    for _, AuraData in ipairs(Debuffs) do
        local DispelName = AuraData.dispelName
        if MUF.IsSecret(DispelName) == true then
            return nil, true
        end
        if DispelName ~= nil and TYPE_COLORS[DispelName] ~= nil then
            Present[DispelName] = true
        end
    end
    local Colors = {}
    for _, TypeName in ipairs(TYPE_PRIORITY) do
        if Present[TypeName] == true then
            Colors[#Colors + 1] = TYPE_COLORS[TypeName]
        end
    end
    return Colors, false
end

-- The debuffs seen in the last full read are remembered by ID, so they can still be
-- colored when listing a unit's debuffs is refused.
function DebuffOutline:RememberInstances(UnitFrame, Debuffs)
    local InstanceIDs = {}
    for _, AuraData in ipairs(Debuffs) do
        local DispelName = AuraData.dispelName
        local InstanceID = AuraData.auraInstanceID
        if InstanceID ~= nil and MUF.IsSecret(InstanceID) == false and DispelName ~= nil and TYPE_COLORS[DispelName] ~= nil then
            InstanceIDs[#InstanceIDs + 1] = InstanceID
        end
    end
    UnitFrame.DebuffOutline.KnownInstances = InstanceIDs
end

-- Other ways the game may still list a unit's debuffs when the usual read is refused.
function DebuffOutline:ListInstances(Unit, Filter)
    if C_UnitAuras.GetUnitAuraInstanceIDs ~= nil then
        local Success, InstanceIDs = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, Unit, Filter, MAX_SCAN)
        if Success == true and type(InstanceIDs) == "table" and MUF.IsSecret(InstanceIDs) == false then
            return InstanceIDs
        end
    end
    if C_UnitAuras.GetAuraSlots == nil or C_UnitAuras.GetAuraDataBySlot == nil then
        return nil
    end
    local Slots = { pcall(C_UnitAuras.GetAuraSlots, Unit, Filter, MAX_SCAN) }
    if Slots[1] == false then
        return nil
    end
    local InstanceIDs = {}
    for Index = 3, #Slots do
        local Success, AuraData = pcall(C_UnitAuras.GetAuraDataBySlot, Unit, Slots[Index])
        if Success == false then
            return nil
        end
        if type(AuraData) == "table" and AuraData.auraInstanceID ~= nil then
            InstanceIDs[#InstanceIDs + 1] = AuraData.auraInstanceID
        end
    end
    return InstanceIDs
end

function DebuffOutline:GetColorsForInstances(Unit, InstanceIDs, Curve)
    local Colors = {}
    for _, InstanceID in ipairs(InstanceIDs) do
        if #Colors >= MAX_SEGMENTS then
            break
        end
        local Success, Color = pcall(C_UnitAuras.GetAuraDispelTypeColor, Unit, InstanceID, Curve)
        if Success == true and Color ~= nil and Color.GetRGBA ~= nil then
            Colors[#Colors + 1] = Color
        end
    end
    return Colors
end

function DebuffOutline:GetShownIconInstances(UnitFrame)
    local InstanceIDs = {}
    for _, InstanceID in ipairs(UnitFrame.DebuffOutline.KnownInstances or {}) do
        InstanceIDs[#InstanceIDs + 1] = InstanceID
    end
    if #InstanceIDs > 0 then
        return InstanceIDs
    end
    for _, Icon in ipairs(UnitFrame.DebuffIcons or {}) do
        if Icon:IsShown() == true and Icon.AuraInstanceID ~= nil then
            InstanceIDs[#InstanceIDs + 1] = Icon.AuraInstanceID
        end
    end
    return InstanceIDs
end

-- In combat the game hides debuff types but can still color each debuff through a curve,
-- so there the outline gets one piece per debuff, debuffs I can dispel first. Returns nil
-- when nothing could be read at all.
function DebuffOutline:GetHiddenColors(UnitFrame)
    local Curve = self:GetColorCurve()
    if Curve == nil or C_UnitAuras.GetAuraDispelTypeColor == nil then
        return nil
    end
    local Unit = UnitFrame.Unit
    for _, Filter in ipairs(SECRET_FILTERS) do
        local Debuffs, Refused = self:ReadDebuffs(Unit, Filter)
        if Refused == false then
            local InstanceIDs = {}
            for _, AuraData in ipairs(Debuffs) do
                if AuraData.auraInstanceID ~= nil then
                    InstanceIDs[#InstanceIDs + 1] = AuraData.auraInstanceID
                end
            end
            local Colors = self:GetColorsForInstances(Unit, InstanceIDs, Curve)
            if #Colors > 0 or Filter == "HARMFUL" then
                return Colors
            end
        end
    end
    for _, Filter in ipairs(SECRET_FILTERS) do
        local Listed = self:ListInstances(Unit, Filter)
        if Listed ~= nil then
            local Colors = self:GetColorsForInstances(Unit, Listed, Curve)
            if #Colors > 0 or Filter == "HARMFUL" then
                return Colors
            end
        end
    end
    local InstanceIDs = self:GetShownIconInstances(UnitFrame)
    if #InstanceIDs == 0 then
        return nil
    end
    local Colors = self:GetColorsForInstances(Unit, InstanceIDs, Curve)
    if #Colors == 0 then
        return nil
    end
    return Colors
end

function DebuffOutline.Paint(Strip, Color)
    pcall(Strip.SetColorTexture, Strip, Color:GetRGBA())
end

function DebuffOutline:PlaceSlices(Parts, Count)
    if Parts.ShownCount == Count then
        return
    end
    Parts.ShownCount = Count
    local SliceWidth = Parts.Width / Count
    for Index = 1, MAX_SEGMENTS do
        local Top = Parts.Top[Index]
        local Bottom = Parts.Bottom[Index]
        Top:SetShown(Index <= Count)
        Bottom:SetShown(Index <= Count)
        if Index <= Count then
            local OffsetX = (Index - 1) * SliceWidth
            Top:ClearAllPoints()
            Top:SetPoint("TOPLEFT", Parts.Holder, "TOPLEFT", OffsetX, 0)
            Top:SetSize(SliceWidth, EDGE_SIZE)
            Bottom:ClearAllPoints()
            Bottom:SetPoint("BOTTOMLEFT", Parts.Holder, "BOTTOMLEFT", OffsetX, 0)
            Bottom:SetSize(SliceWidth, EDGE_SIZE)
        end
    end
end

-- The frame is cut into as many equal slices as there are colors; each slice colors its
-- part of the top and bottom edge, and the two sides take the first and last color.
function DebuffOutline:ShowColors(UnitFrame, Colors)
    local Parts = UnitFrame.DebuffOutline
    local Count = math.min(#Colors, MAX_SEGMENTS)
    if Count == 0 then
        Parts.Holder:Hide()
        return
    end
    self:PlaceSlices(Parts, Count)
    for Index = 1, Count do
        DebuffOutline.Paint(Parts.Top[Index], Colors[Index])
        DebuffOutline.Paint(Parts.Bottom[Index], Colors[Index])
    end
    DebuffOutline.Paint(Parts.Left, Colors[1])
    DebuffOutline.Paint(Parts.Right, Colors[Count])
    Parts.Holder:Show()
end

function DebuffOutline:Update(UnitFrame, Event)
    local Parts = UnitFrame.DebuffOutline
    if self:IsWanted(UnitFrame) == false then
        Parts.Holder:Hide()
        return
    end
    if Event == "PLAYER_REGEN_ENABLED" then
        -- Reads can still be refused while this event runs, so it is read again shortly.
        C_Timer.After(AFTER_COMBAT_REFRESH, function()
            if UnitFrame.Unit ~= nil and UnitExists(UnitFrame.Unit) == true then
                DebuffOutline:Update(UnitFrame, "AFTER_COMBAT")
            end
        end)
    end
    if Event == nil then
        Parts.KnownInstances = nil
    end
    local Debuffs, Refused = self:ReadDebuffs(UnitFrame.Unit, "HARMFUL")
    if Refused == false then
        local Colors, Hidden = self:GetKnownColors(Debuffs)
        if Hidden == false then
            self:RememberInstances(UnitFrame, Debuffs)
            self:ShowColors(UnitFrame, Colors)
            return
        end
    end
    local Colors = self:GetHiddenColors(UnitFrame)
    if Colors ~= nil then
        self:ShowColors(UnitFrame, Colors)
        return
    end
    self:Probe(UnitFrame, Event)
    -- Nothing readable: an aura change keeps the outline as it was, but a full refresh
    -- can mean the frame shows someone else, so the outline is cleared.
    if Event == nil then
        Parts.Holder:Hide()
    end
end

function DebuffOutline.Describe(Value)
    if MUF.IsSecret(Value) == true then
        return "SECRET"
    end
    if type(Value) == "table" then
        return "table#" .. tostring(#Value)
    end
    return string.sub(tostring(Value), 1, PROBE_TEXT_LENGTH)
end

function DebuffOutline:ProbeCall(Label, Func, ...)
    if Func == nil then
        return Label .. "=missing"
    end
    local Success, First, Second = pcall(Func, ...)
    if Success == false then
        return Label .. "=ERR(" .. DebuffOutline.Describe(First) .. ")"
    end
    return Label .. "=" .. DebuffOutline.Describe(First) .. "," .. DebuffOutline.Describe(Second)
end

function DebuffOutline:ListAuraFunctions()
    local Names = {}
    for Name, Value in pairs(C_UnitAuras) do
        if type(Value) == "function" then
            Names[#Names + 1] = Name
        end
    end
    table.sort(Names)
    return table.concat(Names, ",")
end

-- Writes to MyLog what the game answers when a unit's debuffs cannot be read, so the
-- next fix can use a route that really works in combat.
function DebuffOutline:Probe(UnitFrame, Event)
    if MyLog == nil or Event == nil or InCombatLockdown() == false or (self.ProbeCount or 0) >= PROBE_LIMIT then
        return
    end
    self.ProbeCount = (self.ProbeCount or 0) + 1
    if self.ProbeCount == 1 then
        MyLog:Log("Outline", "C_UnitAuras functions: " .. self:ListAuraFunctions())
    end
    local Unit = UnitFrame.Unit
    local Known = UnitFrame.DebuffOutline.KnownInstances or {}
    local KnownID = Known[1]
    local Curve = self:GetColorCurve()
    local Results =
    {
        self:ProbeCall("byIndex", C_UnitAuras.GetAuraDataByIndex, Unit, 1, "HARMFUL"),
        self:ProbeCall("byIndexRaid", C_UnitAuras.GetAuraDataByIndex, Unit, 1, "HARMFUL|RAID"),
        self:ProbeCall("instanceIDs", C_UnitAuras.GetUnitAuraInstanceIDs, Unit, "HARMFUL", MAX_SCAN),
        self:ProbeCall("unitAuras", C_UnitAuras.GetUnitAuras, Unit, "HARMFUL", MAX_SCAN),
        self:ProbeCall("slots", C_UnitAuras.GetAuraSlots, Unit, "HARMFUL", MAX_SCAN),
        self:ProbeCall("debuffByIndex", C_UnitAuras.GetDebuffDataByIndex, Unit, 1),
    }
    if KnownID ~= nil then
        Results[#Results + 1] = self:ProbeCall("byKnownID", C_UnitAuras.GetAuraDataByAuraInstanceID, Unit, KnownID)
        Results[#Results + 1] = self:ProbeCall("colorKnownID", C_UnitAuras.GetAuraDispelTypeColor, Unit, KnownID, Curve)
        Results[#Results + 1] = self:ProbeCall("durationKnownID", C_UnitAuras.GetAuraDuration, Unit, KnownID)
        Results[#Results + 1] = self:ProbeCall("filteredKnownID", C_UnitAuras.IsAuraFilteredOutByInstanceID, Unit, KnownID, "HARMFUL")
    end
    MyLog:Log("Outline", string.format("unreadable unit=%s event=%s combat=%s known=%d %s", tostring(Unit), tostring(Event), tostring(InCombatLockdown()), #Known, table.concat(Results, " ")))
end
