local AddonName, MUF = ...

local AuraFilters = {}
MUF.AuraFilters = AuraFilters

local MAX_SCAN = 40
local PERMANENT_TIME = math.huge

AuraFilters.SortModes =
{
    { Value = "DEFAULT", Text = "Default" },
    { Value = "SHORTEST", Text = "Shortest first" },
    { Value = "LONGEST", Text = "Longest first" },
    { Value = "NAME", Text = "Name" },
}

function AuraFilters.GetFilter(Settings, IsDebuff)
    if IsDebuff == true then
        if Settings.OnlyMyDebuffs == true then
            return "HARMFUL|PLAYER"
        end
        return "HARMFUL"
    end
    if Settings.OnlyMyBuffs == true then
        return "HELPFUL|PLAYER"
    end
    return "HELPFUL"
end

function AuraFilters.IsKnownValue(Value)
    return Value ~= nil and MUF.IsSecret(Value) == false
end

function AuraFilters.PassesDispelFilter(Settings, AuraData, IsDebuff)
    if IsDebuff == true or Settings.OnlyDispellableBuffs ~= true then
        return true
    end
    local Stealable = AuraData.isStealable
    if AuraFilters.IsKnownValue(Stealable) == false then
        return true
    end
    if Stealable == true then
        return true
    end
    local DispelName = AuraData.dispelName
    if AuraFilters.IsKnownValue(DispelName) == false then
        return true
    end
    return false
end

function AuraFilters.GetHiddenDuration(Unit, AuraData)
    local InstanceId = AuraData.auraInstanceID
    if InstanceId == nil or MUF.IsSecret(InstanceId) == true then
        return nil
    end
    if C_UnitAuras.DoesAuraHaveExpirationTime ~= nil then
        local Success, HasExpiration = pcall(C_UnitAuras.DoesAuraHaveExpirationTime, Unit, InstanceId)
        if Success == true and MUF.IsSecret(HasExpiration) == false and HasExpiration == false then
            return 0
        end
    end
    if C_UnitAuras.GetAuraDuration == nil then
        return nil
    end
    local Success, DurationObject = pcall(C_UnitAuras.GetAuraDuration, Unit, InstanceId)
    if Success == false or DurationObject == nil or DurationObject.GetTotalDuration == nil then
        return nil
    end
    local TotalSuccess, Total = pcall(DurationObject.GetTotalDuration, DurationObject)
    if TotalSuccess == true and AuraFilters.IsKnownValue(Total) == true and type(Total) == "number" then
        return Total
    end
    return nil
end

function AuraFilters.PassesDurationFilter(Settings, AuraData, IsDebuff, Unit)
    if IsDebuff == true or Settings.HideLongBuffs ~= true then
        return true
    end
    local Duration = AuraData.duration
    if AuraFilters.IsKnownValue(Duration) == false then
        Duration = AuraFilters.GetHiddenDuration(Unit, AuraData)
        if Duration == nil then
            return true
        end
    end
    local MaxSeconds = (Settings.MaxBuffMinutes or 5) * 60
    if Duration == 0 or Duration > MaxSeconds then
        return false
    end
    return true
end

function AuraFilters.GetSortKey(AuraData, Mode)
    if Mode == "NAME" then
        local Name = AuraData.name
        if AuraFilters.IsKnownValue(Name) == false then
            return nil
        end
        return string.lower(Name)
    end
    local Expiration = AuraData.expirationTime
    local Duration = AuraData.duration
    if AuraFilters.IsKnownValue(Expiration) == false or AuraFilters.IsKnownValue(Duration) == false then
        return nil
    end
    if Duration == 0 or Expiration == 0 then
        return PERMANENT_TIME
    end
    return Expiration
end

function AuraFilters.Sort(List, Mode)
    if Mode == nil or Mode == "DEFAULT" then
        return
    end
    for Index, AuraData in ipairs(List) do
        local Key = AuraFilters.GetSortKey(AuraData, Mode)
        if Key == nil then
            return
        end
        AuraData.MufSortKey = Key
        AuraData.MufSortIndex = Index
    end
    local Descending = Mode == "LONGEST"
    table.sort(List, function(Left, Right)
        if Left.MufSortKey == Right.MufSortKey then
            return Left.MufSortIndex < Right.MufSortIndex
        end
        if Descending == true then
            return Left.MufSortKey > Right.MufSortKey
        end
        return Left.MufSortKey < Right.MufSortKey
    end)
end

function AuraFilters.GetInstanceIDs(Unit, Filter)
    if C_UnitAuras.GetUnitAuraInstanceIDs == nil then
        return nil
    end
    local Success, IDs = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, Unit, Filter, MAX_SCAN)
    if Success == false then
        AuraFilters.ReadFailed = true
    end
    if Success == true and type(IDs) == "table" and #IDs > 0 then
        return IDs
    end
    return nil
end

function AuraFilters.FetchAura(Unit, Index, Filter, IDs)
    local Success, AuraData
    if IDs ~= nil then
        if IDs[Index] == nil then
            return nil
        end
        Success, AuraData = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, Unit, IDs[Index])
    else
        Success, AuraData = pcall(C_UnitAuras.GetAuraDataByIndex, Unit, Index, Filter)
    end
    if Success == false then
        AuraFilters.ReadFailed = true
        return nil
    end
    if AuraData ~= nil then
        return AuraData
    end
    return AuraFilters.FetchLegacyAura(Unit, Index, Filter)
end

function AuraFilters.FetchLegacyAura(Unit, Index, Filter)
    local IsDebuff = string.find(Filter, "HARMFUL", 1, true) ~= nil
    local OnlyMine = string.find(Filter, "PLAYER", 1, true) ~= nil
    local Getter = C_UnitAuras.GetBuffDataByIndex
    if IsDebuff == true then
        Getter = C_UnitAuras.GetDebuffDataByIndex
    end
    if Getter ~= nil then
        local Success, AuraData = pcall(Getter, Unit, Index, OnlyMine and "PLAYER" or nil)
        if Success == true and AuraData ~= nil then
            return AuraData
        end
    end
    local Legacy = UnitBuff
    if IsDebuff == true then
        Legacy = UnitDebuff
    end
    if Legacy == nil then
        return nil
    end
    local Success, Name, Icon, Count, DebuffType, Duration, Expiration, Source, Stealable, _, SpellID = pcall(Legacy, Unit, Index, OnlyMine and "PLAYER" or nil)
    if Success == false or Name == nil then
        return nil
    end
    return { name = Name, icon = Icon, applications = Count, dispelName = DebuffType, duration = Duration, expirationTime = Expiration, isStealable = Stealable, spellId = SpellID, sourceUnit = Source }
end

function AuraFilters.ScanFilter(Unit, Settings, IsDebuff, Filter)
    local List = {}
    local IDs = AuraFilters.GetInstanceIDs(Unit, Filter)
    for Index = 1, MAX_SCAN do
        local AuraData = AuraFilters.FetchAura(Unit, Index, Filter, IDs)
        if AuraData == nil then
            break
        end
        if AuraFilters.PassesDispelFilter(Settings, AuraData, IsDebuff) == true and AuraFilters.PassesDurationFilter(Settings, AuraData, IsDebuff, Unit) == true then
            table.insert(List, AuraData)
        end
    end
    return List
end

function AuraFilters.GetAuraKey(AuraData)
    if AuraData.auraInstanceID ~= nil then
        return AuraData.auraInstanceID
    end
    return tostring(AuraData.spellId) .. ":" .. tostring(AuraData.icon)
end

function AuraFilters.IsMine(AuraData)
    local Source = AuraData.sourceUnit
    if Source ~= nil and MUF.IsSecret(Source) == false and (Source == "player" or Source == "pet" or Source == "vehicle") then
        return true
    end
    return false
end

function AuraFilters.PutMineFirst(List)
    local Ordered = {}
    for _, AuraData in ipairs(List) do
        if AuraFilters.IsMine(AuraData) == true then
            table.insert(Ordered, AuraData)
        end
    end
    for _, AuraData in ipairs(List) do
        if AuraFilters.IsMine(AuraData) == false then
            table.insert(Ordered, AuraData)
        end
    end
    return Ordered
end

function AuraFilters.Collect(Unit, Settings, IsDebuff, Limit)
    AuraFilters.ReadFailed = false
    local Filter = AuraFilters.GetFilter(Settings, IsDebuff)
    local List = AuraFilters.ScanFilter(Unit, Settings, IsDebuff, Filter)
    local OnlyMine = Settings.OnlyMyBuffs == true
    local MineFilter = "HELPFUL|PLAYER"
    if IsDebuff == true then
        OnlyMine = Settings.OnlyMyDebuffs == true
        MineFilter = "HARMFUL|PLAYER"
    end
    if OnlyMine == false then
        local Mine = AuraFilters.ScanFilter(Unit, Settings, IsDebuff, MineFilter)
        if #Mine > 0 then
            local Seen = {}
            local Merged = {}
            for _, AuraData in ipairs(Mine) do
                AuraData.MufMine = true
                Seen[AuraFilters.GetAuraKey(AuraData)] = true
                table.insert(Merged, AuraData)
            end
            for _, AuraData in ipairs(List) do
                if Seen[AuraFilters.GetAuraKey(AuraData)] == nil then
                    table.insert(Merged, AuraData)
                end
            end
            List = Merged
        end
    end
    if OnlyMine == true then
        for _, AuraData in ipairs(List) do
            AuraData.MufMine = true
        end
    end
    if OnlyMine == false then
        List = AuraFilters.PutMineFirst(List)
    end
    AuraFilters.Sort(List, Settings.AuraSort)
    for Index = #List, Limit + 1, -1 do
        List[Index] = nil
    end
    return List, AuraFilters.ReadFailed
end
