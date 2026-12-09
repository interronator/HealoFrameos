local AddonName, MUF = ...

local Auras = {}
MUF.Auras = Auras

Auras.Events = { "UNIT_AURA" }
Auras.GlobalEvents = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }

local MAX_ICONS = 40
local ICON_GAP = 1
local DEBUFF_GROUP_GAP = 6

local DISPEL_COLORS =
{
    Magic = { r = 0.2, g = 0.6, b = 1 },
    Curse = { r = 0.6, g = 0, b = 1 },
    Disease = { r = 0.6, g = 0.4, b = 0 },
    Poison = { r = 0, g = 0.6, b = 0 },
    Bleed = { r = 0.8, g = 0.1, b = 0.1 },
}

local TIME_THRESHOLD = 60
local EXPIRY_GRACE = 0.3
local TRACE_LIMIT = 40
local AFTER_COMBAT_REFRESH = 0.5
local READ_RETRY_INTERVAL = 1
local BORROW_LOG_LIMIT = 20

Auras.SeenBuffs = {}

function Auras.GetTimeCurve()
    if Auras.TimeCurve ~= nil then
        return Auras.TimeCurve
    end
    if C_CurveUtil == nil or C_CurveUtil.CreateCurve == nil then
        return nil
    end
    local Curve = C_CurveUtil.CreateCurve()
    Curve:AddPoint(0, 1)
    Curve:AddPoint(TIME_THRESHOLD, 1)
    Curve:AddPoint(TIME_THRESHOLD + 0.01, 0)
    Auras.TimeCurve = Curve
    return Curve
end

function Auras.IsGone(Icon)
    if Icon.CastExpiration ~= nil then
        return GetTime() > Icon.CastExpiration + EXPIRY_GRACE
    end
    if Icon.Unit == nil or Icon.AuraInstanceID == nil or C_UnitAuras.GetAuraDataByAuraInstanceID == nil then
        return false
    end
    if UnitExists(Icon.Unit) == false then
        return true
    end
    local Success, AuraData = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, Icon.Unit, Icon.AuraInstanceID)
    if Success == true then
        return AuraData == nil
    end
    if Auras.IsProbedGone(Icon, Icon.Unit, Icon.AuraInstanceID, Icon.Filter) == true then
        return true
    end
    -- Reads are refused in combat, so fall back to the end time we saw before combat,
    -- unless the aura was refreshed since (then the real end time is unknown).
    return Icon.ExpirationStale ~= true and Icon.KnownExpiration ~= nil and GetTime() > Icon.KnownExpiration + EXPIRY_GRACE
end

function Auras.FindIcon(UnitFrame, AuraInstanceID)
    if AuraInstanceID == nil or MUF.IsSecret(AuraInstanceID) == true then
        return nil
    end
    for _, Icons in ipairs({ UnitFrame.BuffIcons, UnitFrame.DebuffIcons }) do
        for _, Icon in ipairs(Icons) do
            local Known = Icon.AuraInstanceID
            if Icon:IsShown() == true and Known ~= nil and MUF.IsSecret(Known) == false and Known == AuraInstanceID then
                return Icon
            end
        end
    end
    return nil
end

function Auras.MarkAllStale(UnitFrame)
    for _, Icons in ipairs({ UnitFrame.BuffIcons, UnitFrame.DebuffIcons }) do
        for _, Icon in ipairs(Icons) do
            Icon.ExpirationStale = true
        end
    end
end

-- The aura event itself lists which auras ended or were refreshed, and that list stays
-- readable in combat when the aura lookups do not.
function Auras.NoteChanges(UnitFrame, UpdateInfo)
    if type(UpdateInfo) ~= "table" or MUF.IsSecret(UpdateInfo) == true or UnitFrame.BuffIcons == nil then
        return
    end
    local Added = UpdateInfo.addedAuras
    if type(Added) == "table" and MUF.IsSecret(Added) == false then
        UnitFrame.PendingAdded = Added
    end
    local Removed = UpdateInfo.removedAuraInstanceIDs
    if type(Removed) == "table" then
        for _, AuraInstanceID in ipairs(Removed) do
            local Icon = Auras.FindIcon(UnitFrame, AuraInstanceID)
            if Icon ~= nil then
                Icon:Hide()
            end
        end
    end
    local Updated = UpdateInfo.updatedAuraInstanceIDs
    if type(Updated) ~= "table" then
        return
    end
    for _, AuraInstanceID in ipairs(Updated) do
        if MUF.IsSecret(AuraInstanceID) == true then
            Auras.MarkAllStale(UnitFrame)
            return
        end
        local Icon = Auras.FindIcon(UnitFrame, AuraInstanceID)
        if Icon ~= nil then
            Auras.MarkRefreshed(Icon)
        end
    end
end

function Auras.MarkRefreshed(Icon)
    Icon.ExpirationStale = true
    if Icon.KnownDuration == nil then
        return
    end
    local Now = GetTime()
    Icon.KnownExpiration = Now + Icon.KnownDuration
    Icon.Cooldown:SetCooldown(Now, Icon.KnownDuration)
end

function Auras.GetSpellName(SpellID)
    if SpellID == nil or MUF.IsSecret(SpellID) == true then
        return nil
    end
    local Getter = GetSpellInfo
    if C_Spell ~= nil and C_Spell.GetSpellName ~= nil then
        Getter = C_Spell.GetSpellName
    end
    if Getter == nil then
        return nil
    end
    local Success, Name = pcall(Getter, SpellID)
    if Success == false or type(Name) ~= "string" or MUF.IsSecret(Name) == true then
        return nil
    end
    return Name
end

function Auras.IsSameSpell(Icon, SpellID, SpellName)
    if Icon.SpellID == nil then
        return false
    end
    if Icon.SpellID == SpellID then
        return true
    end
    return SpellName ~= nil and Auras.GetSpellName(Icon.SpellID) == SpellName
end

-- In combat a refresh only arrives as a hidden aura ID, so the player's own recast of a
-- buff that is already shown restarts that icon's timer directly. Other ranks match by name.
function Auras.RefreshFromCast(UnitFrame, SpellID)
    local Icons = UnitFrame.BuffIcons
    if Icons == nil then
        return false
    end
    local SpellName = Auras.GetSpellName(SpellID)
    for _, Icon in ipairs(Icons) do
        if Icon:IsShown() == true and Icon.IsMine == true and Icon.CastExpiration == nil and Auras.IsSameSpell(Icon, SpellID, SpellName) == true and Icon.KnownDuration ~= nil then
            Auras.MarkRefreshed(Icon)
            Icon.ExpirationStale = nil
            Auras.UpdateTime(Icon)
            return true
        end
    end
    return false
end

function Auras.PassesInstanceFilter(Unit, AuraInstanceID, Filter)
    if C_UnitAuras.IsAuraFilteredOutByInstanceID == nil then
        return nil
    end
    local Success, FilteredOut = pcall(C_UnitAuras.IsAuraFilteredOutByInstanceID, Unit, AuraInstanceID, Filter)
    if Success == false or FilteredOut == nil or MUF.IsSecret(FilteredOut) == true then
        return nil
    end
    return FilteredOut == false
end

-- Asks whether an aura is still there through the lookups that keep answering while aura
-- reads are refused. Nil means none of them could tell.
function Auras.ProbeExists(Unit, AuraInstanceID, Filter)
    if AuraInstanceID == nil or MUF.IsSecret(AuraInstanceID) == true then
        return nil
    end
    local Passes = Auras.PassesInstanceFilter(Unit, AuraInstanceID, Filter)
    if Passes ~= nil then
        return Passes
    end
    local Outline = MUF.DebuffOutline
    if Outline == nil or C_UnitAuras.GetAuraDispelTypeColor == nil then
        return nil
    end
    local Curve = Outline:GetColorCurve()
    if Curve == nil then
        return nil
    end
    local Success, Color = pcall(C_UnitAuras.GetAuraDispelTypeColor, Unit, AuraInstanceID, Curve)
    if Success == false then
        return nil
    end
    if MUF.IsSecret(Color) == true then
        return true
    end
    return Color ~= nil
end

-- "Gone" is only believed after the same lookup has said this aura was there, in case it
-- answers "gone" for everything while reads are refused. Tracker holds that memory.
function Auras.IsProbedGone(Tracker, Unit, AuraInstanceID, Filter)
    local Exists = Auras.ProbeExists(Unit, AuraInstanceID, Filter)
    if Exists == true then
        Tracker.ProbeSawAura = true
        return false
    end
    return Exists == false and Tracker.ProbeSawAura == true
end

function Auras.IsAddedFor(UnitFrame, AuraData, IsDebuff)
    if type(AuraData) ~= "table" then
        return false
    end
    local AuraInstanceID = AuraData.auraInstanceID
    if AuraInstanceID == nil or MUF.IsSecret(AuraInstanceID) == true then
        return false
    end
    local Unit = UnitFrame.Unit
    local Harmful = AuraData.isHarmful
    if Harmful == nil or MUF.IsSecret(Harmful) == true then
        Harmful = Auras.PassesInstanceFilter(Unit, AuraInstanceID, "HARMFUL")
    end
    if Harmful == nil or Harmful ~= IsDebuff or Auras.FindIcon(UnitFrame, AuraInstanceID) ~= nil then
        return false
    end
    local Settings = UnitFrame.Settings
    local OnlyMine = (IsDebuff == true and Settings.OnlyMyDebuffs == true) or (IsDebuff == false and Settings.OnlyMyBuffs == true)
    if OnlyMine == true then
        local Source = AuraData.sourceUnit
        local Mine
        if Source ~= nil and MUF.IsSecret(Source) == false then
            Mine = MUF.AuraFilters.IsMine(AuraData)
        else
            Mine = Auras.PassesInstanceFilter(Unit, AuraInstanceID, IsDebuff == true and "HARMFUL|PLAYER" or "HELPFUL|PLAYER")
        end
        if Mine ~= true then
            return false
        end
    end
    return MUF.AuraFilters.PassesDispelFilter(Settings, AuraData, IsDebuff) == true and MUF.AuraFilters.PassesDurationFilter(Settings, AuraData, IsDebuff, Unit) == true
end

-- Auras gained while lookups are refused only reach us through the aura event, so they
-- are placed into the first free icon slot from there.
function Auras.ShowAdded(UnitFrame, Icons, Filter, Limit)
    local Added = UnitFrame.PendingAdded
    if type(Added) ~= "table" then
        return 0
    end
    local IsDebuff = Filter == "HARMFUL"
    local Placed = 0
    for _, AuraData in ipairs(Added) do
        if Auras.IsAddedFor(UnitFrame, AuraData, IsDebuff) == true then
            for Index = 1, math.min(Limit, #Icons) do
                local Icon = Icons[Index]
                if Icon:IsShown() == false then
                    Auras.AssignIcon(Icon, UnitFrame.Unit, Filter, AuraData, UnitFrame.Settings)
                    Placed = Placed + 1
                    break
                end
            end
        end
    end
    return Placed
end

function Auras.AssignIcon(Icon, Unit, Filter, AuraData, Settings)
    Icon.Unit = Unit
    Icon.Filter = Filter
    Icon.AuraInstanceID = AuraData.auraInstanceID
    Icon.ProbeSawAura = nil
    Icon.CastExpiration = nil
    Icon.SpellID = nil
    if MUF.AuraFilters.IsKnownValue(AuraData.spellId) == true then
        Icon.SpellID = AuraData.spellId
    end
    Icon.IsMine = AuraData.MufMine == true or MUF.AuraFilters.IsMine(AuraData) == true
    Icon.Texture:SetTexture(AuraData.icon)
    Auras.ApplyCooldown(Icon, Unit, AuraData)
    Auras.ApplyCount(Icon, Unit, AuraData)
    Auras.ApplyBorder(Icon, AuraData, Filter == "HARMFUL", Settings.DebuffTypeBorder)
    Auras.RememberBuff(Icon, Unit)
    Icon:Show()
end

-- The real length of each of my buffs is remembered while it can be read, so an icon
-- made from a cast in combat runs for the same time as the real one.
function Auras.RememberBuff(Icon, Unit)
    if Icon.IsMine ~= true or Icon.Filter ~= "HELPFUL" or Icon.KnownDuration == nil then
        return
    end
    local Name = Auras.GetSpellName(Icon.SpellID)
    if Name == nil then
        return
    end
    local Seen = Auras.SeenBuffs[Name] or {}
    Seen.Seconds = Icon.KnownDuration
    if Unit ~= "player" then
        Seen.OnOthers = true
    end
    Auras.SeenBuffs[Name] = Seen
end

function Auras.GetSeenBuff(SpellID)
    local Name = Auras.GetSpellName(SpellID)
    if Name == nil then
        return nil
    end
    return Auras.SeenBuffs[Name]
end

-- My own cast always gets a slot: the same spell's icon, a free one, or failing that
-- the last icon that is not mine.
function Auras.FindCastSlot(Icons, SpellID, Limit)
    local Count = math.min(Limit, #Icons)
    local SpellName = Auras.GetSpellName(SpellID)
    for Index = 1, Count do
        local Icon = Icons[Index]
        if Icon:IsShown() == true and Icon.IsMine == true and Auras.IsSameSpell(Icon, SpellID, SpellName) == true then
            return Icon
        end
    end
    for Index = 1, Count do
        if Icons[Index]:IsShown() == false then
            return Icons[Index]
        end
    end
    for Index = Count, 1, -1 do
        if Icons[Index].IsMine ~= true then
            return Icons[Index]
        end
    end
    return nil
end

-- Shown buff icons are packed with no gaps, mine first, so the row looks the same in
-- and out of combat.
function Auras.ArrangeBuffs(UnitFrame)
    local Icons = UnitFrame.BuffIcons
    local Settings = UnitFrame.Settings
    if Icons == nil or Settings == nil then
        return
    end
    local MineFirst = Settings.AuraSort == nil or Settings.AuraSort == "DEFAULT"
    local Ordered = {}
    if MineFirst == true then
        for _, Icon in ipairs(Icons) do
            if Icon:IsShown() == true and Icon.IsMine == true then
                Ordered[#Ordered + 1] = Icon
            end
        end
    end
    for _, Icon in ipairs(Icons) do
        if Icon:IsShown() == true and (MineFirst == false or Icon.IsMine ~= true) then
            Ordered[#Ordered + 1] = Icon
        end
    end
    local Size = Settings.AuraSize
    local PerRow = math.max(1, math.floor((Settings.Width + ICON_GAP) / (Size + ICON_GAP)))
    local TopOffset = 2 + Auras.GetExtraGap(UnitFrame)
    local OffsetX = Settings.BuffOffsetX or 0
    local OffsetY = Settings.BuffOffsetY or 0
    for Position, Icon in ipairs(Ordered) do
        local Row = math.floor((Position - 1) / PerRow)
        local Column = (Position - 1) % PerRow
        Icon:ClearAllPoints()
        Icon:SetPoint("TOPLEFT", UnitFrame, "BOTTOMLEFT", OffsetX + Column * (Size + ICON_GAP), OffsetY - (TopOffset + Row * (Size + ICON_GAP)))
    end
end

-- A buff of mine that is not a heal over time is still known from earlier, so casting
-- it in combat can show its icon too.
function Auras.ShowSeenCast(UnitFrame, SpellID, GuessUnit)
    local Seen = Auras.GetSeenBuff(SpellID)
    if Seen == nil then
        return false
    end
    -- A self-only buff cast while a friend is targeted must not land on the friend's frame.
    if GuessUnit == "target" and Seen.OnOthers ~= true then
        return false
    end
    return Auras.ShowCastIcon(UnitFrame, SpellID, Seen.Seconds)
end

-- Buffs gained in combat cannot be read, but the player's own cast can: this shows an
-- icon for a spell we just cast on the unit, timed from the cast, until reads work again.
function Auras.ShowCastIcon(UnitFrame, SpellID, Seconds)
    local Settings = UnitFrame.Settings
    local Icons = UnitFrame.BuffIcons
    if Icons == nil or Settings.ShowBuffs ~= true or UnitFrame.UseBlizzardAuras == true then
        return false
    end
    local Seen = Auras.GetSeenBuff(SpellID)
    if Seen ~= nil then
        Seconds = Seen.Seconds
    end
    if Settings.HideLongBuffs == true and Seconds > (Settings.MaxBuffMinutes or 5) * 60 then
        return false
    end
    local Icon = Auras.FindCastSlot(Icons, SpellID, math.min(Settings.MaxAuras, MAX_ICONS))
    if Icon == nil then
        return false
    end
    local Texture = nil
    if C_Spell ~= nil and C_Spell.GetSpellTexture ~= nil then
        local Success, Found = pcall(C_Spell.GetSpellTexture, SpellID)
        if Success == true then
            Texture = Found
        end
    end
    local Now = GetTime()
    Icon.Unit = UnitFrame.Unit
    Icon.Filter = "HELPFUL"
    Icon.AuraInstanceID = nil
    Icon.SpellID = SpellID
    Icon.DurationObject = nil
    Icon.ExpirationStale = nil
    Icon.KnownDuration = Seconds
    Icon.KnownExpiration = Now + Seconds
    Icon.CastExpiration = Now + Seconds
    Icon.IsMine = true
    Icon.Texture:SetTexture(Texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    Icon.Cooldown:SetCooldown(Now, Seconds)
    Icon.Count:SetText("")
    Icon.Border:SetColorTexture(0, 0, 0, 1)
    Icon:Show()
    Auras.UpdateTime(Icon)
    Auras.ArrangeBuffs(UnitFrame)
    return true
end

function Auras.DescribeField(Value)
    if Value == nil then
        return "nil"
    end
    if MUF.IsSecret(Value) == true then
        return "secret"
    end
    if type(Value) == "table" then
        return "table#" .. #Value
    end
    return tostring(Value)
end

function Auras.Trace(UnitFrame, UpdateInfo)
    if MyLog == nil or InCombatLockdown() == false or (Auras.TraceCount or 0) >= TRACE_LIMIT then
        return
    end
    if UnitFrame.Unit ~= "player" and UnitFrame.Unit ~= "target" then
        return
    end
    Auras.TraceCount = (Auras.TraceCount or 0) + 1
    local Describe = Auras.DescribeField
    local Line = "event unit=" .. tostring(UnitFrame.Unit) .. " info=" .. Describe(UpdateInfo)
    if type(UpdateInfo) == "table" and MUF.IsSecret(UpdateInfo) == false then
        local Added = UpdateInfo.addedAuras
        local Removed = UpdateInfo.removedAuraInstanceIDs
        local Updated = UpdateInfo.updatedAuraInstanceIDs
        Line = Line .. " full=" .. Describe(UpdateInfo.isFullUpdate) .. " added=" .. Describe(Added) .. " removed=" .. Describe(Removed) .. " updated=" .. Describe(Updated)
        if type(Removed) == "table" and MUF.IsSecret(Removed) == false then
            Line = Line .. " removed1=" .. Describe(Removed[1])
        end
        if type(Updated) == "table" and MUF.IsSecret(Updated) == false then
            Line = Line .. " updated1=" .. Describe(Updated[1])
        end
        if type(Added) == "table" and MUF.IsSecret(Added) == false and type(Added[1]) == "table" then
            local First = Added[1]
            Line = Line .. " added1: id=" .. Describe(First.auraInstanceID) .. " name=" .. Describe(First.name) .. " icon=" .. Describe(First.icon) .. " harmful=" .. Describe(First.isHarmful) .. " duration=" .. Describe(First.duration) .. " expires=" .. Describe(First.expirationTime)
        end
    end
    local Shown = {}
    for _, Icon in ipairs(UnitFrame.BuffIcons or {}) do
        if Icon:IsShown() == true then
            local SecondsLeft = nil
            if Icon.KnownExpiration ~= nil then
                SecondsLeft = math.floor(Icon.KnownExpiration - GetTime())
            end
            Shown[#Shown + 1] = Describe(Icon.AuraInstanceID) .. "/" .. Describe(SecondsLeft) .. (Icon.ExpirationStale == true and "s" or "")
        end
    end
    local ReadOk = pcall(C_UnitAuras.GetAuraDataByIndex, UnitFrame.Unit, 1, "HELPFUL")
    MyLog:Log("Auras", Line .. " readOk=" .. tostring(ReadOk) .. " buffIcons(id/secondsLeft)=" .. table.concat(Shown, ","))
end

function Auras.UpdateTime(Icon)
    if Icon:IsShown() == false then
        return
    end
    if Auras.IsGone(Icon) == true then
        Icon:Hide()
        if Icon.Filter == "HELPFUL" and Icon.Owner ~= nil then
            Auras.ArrangeBuffs(Icon.Owner)
        end
        return
    end
    local Time = Icon.Time
    if Icon.KnownExpiration ~= nil then
        local Remaining = Icon.KnownExpiration - GetTime()
        if Remaining <= 0 or Remaining > TIME_THRESHOLD then
            Time:Hide()
            return
        end
        Time:SetAlpha(1)
        Time:SetFormattedText("%d", math.ceil(Remaining))
        Time:Show()
        return
    end
    local DurationObject = Icon.DurationObject
    local Curve = Auras.GetTimeCurve()
    if DurationObject == nil or Curve == nil then
        Time:Hide()
        return
    end
    local AlphaOk, Alpha = pcall(DurationObject.EvaluateRemainingDuration, DurationObject, Curve)
    local RemainOk, Remaining = pcall(DurationObject.GetRemainingDuration, DurationObject)
    if AlphaOk == false or RemainOk == false then
        Time:Hide()
        return
    end
    pcall(Time.SetFormattedText, Time, "%d", Remaining)
    Time:SetAlpha(Alpha)
    Time:Show()
end

function Auras.CreateIcon(Parent)
    local Icon = CreateFrame("Frame", nil, Parent)
    Icon.Owner = Parent
    Icon:EnableMouse(true)

    Icon.Border = Icon:CreateTexture(nil, "BACKGROUND")
    Icon.Border:SetPoint("TOPLEFT", -1, 1)
    Icon.Border:SetPoint("BOTTOMRIGHT", 1, -1)
    Icon.Border:SetColorTexture(0, 0, 0, 1)

    Icon.Texture = Icon:CreateTexture(nil, "ARTWORK")
    Icon.Texture:SetAllPoints()
    Icon.Texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    Icon.Cooldown = CreateFrame("Cooldown", nil, Icon, "CooldownFrameTemplate")
    Icon.Cooldown:SetAllPoints()
    Icon.Cooldown:SetDrawEdge(false)
    Icon.Cooldown:SetHideCountdownNumbers(true)
    Icon.Cooldown:SetReverse(true)

    Icon.TimeHolder = CreateFrame("Frame", nil, Icon)
    Icon.TimeHolder:SetAllPoints()
    Icon.TimeHolder:SetFrameLevel(Icon.Cooldown:GetFrameLevel() + 2)
    Icon.Time = Icon.TimeHolder:CreateFontString(nil, "OVERLAY")
    Icon.Time:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    Icon.Time:SetPoint("CENTER", 0, 0)
    Icon.Time:Hide()
    Icon.TimeElapsed = 0
    Icon:SetScript("OnUpdate", function(Self, Elapsed)
        Self.TimeElapsed = Self.TimeElapsed + Elapsed
        if Self.TimeElapsed < 0.2 then
            return
        end
        Self.TimeElapsed = 0
        Auras.UpdateTime(Self)
    end)

    Icon.Count = Icon:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    Icon.Count:SetPoint("BOTTOMRIGHT", 1, 0)

    Icon:SetScript("OnEnter", function(Self)
        if Self.AuraInstanceID == nil then
            return
        end
        GameTooltip:SetOwner(Self, "ANCHOR_BOTTOMRIGHT")
        if Self.Filter == "HELPFUL" then
            pcall(GameTooltip.SetUnitBuffByAuraInstanceID, GameTooltip, Self.Unit, Self.AuraInstanceID)
        else
            pcall(GameTooltip.SetUnitDebuffByAuraInstanceID, GameTooltip, Self.Unit, Self.AuraInstanceID)
        end
        GameTooltip:Show()
    end)
    Icon:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    Icon:Hide()
    return Icon
end

function Auras.EnsureIcons(Icons, Parent, Count)
    for Index = #Icons + 1, Count do
        Icons[Index] = Auras.CreateIcon(Parent)
    end
end

function Auras:Create(UnitFrame)
    UnitFrame.BuffIcons = {}
    UnitFrame.DebuffIcons = {}
end

function Auras.UpdatePreview(UnitFrame, Name, Count, TopOffset, OffsetX, OffsetY, Red, Green, Blue)
    local Preview = UnitFrame["AuraPreview" .. Name]
    if Preview == nil then
        Preview = CreateFrame("Frame", nil, UnitFrame)
        Preview:SetFrameLevel(UnitFrame:GetFrameLevel() + 5)
        Preview.Background = Preview:CreateTexture(nil, "BACKGROUND")
        Preview.Background:SetAllPoints()
        Preview.Label = Preview:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        Preview.Label:SetPoint("CENTER")
        Preview.Label:SetText(Name)
        Preview:Hide()
        UnitFrame["AuraPreview" .. Name] = Preview
    end
    if MUF.DB.Locked ~= false or Count <= 0 then
        Preview:Hide()
        return
    end
    local Settings = UnitFrame.Settings
    local Size = Settings.AuraSize
    local PerRow = math.max(1, math.floor((Settings.Width + ICON_GAP) / (Size + ICON_GAP)))
    local Columns = math.min(Count, PerRow)
    local Rows = math.ceil(Count / PerRow)
    Preview.Background:SetColorTexture(Red, Green, Blue, 0.45)
    Preview.Label:SetText(string.format("%s %dpx x %d", Name, Size, Count))
    if Preview.Tiles == nil then
        Preview.Tiles = {}
    end
    for Index = 1, math.max(#Preview.Tiles, Count) do
        local Tile = Preview.Tiles[Index]
        if Tile == nil then
            Tile = Preview:CreateTexture(nil, "ARTWORK")
            Preview.Tiles[Index] = Tile
        end
        if Index > Count then
            Tile:Hide()
        else
            local Row = math.floor((Index - 1) / PerRow)
            local Column = (Index - 1) % PerRow
            Tile:ClearAllPoints()
            Tile:SetPoint("TOPLEFT", Preview, "TOPLEFT", Column * (Size + ICON_GAP), -Row * (Size + ICON_GAP))
            Tile:SetSize(Size, Size)
            Tile:SetColorTexture(Red, Green, Blue, 0.6)
            Tile:Show()
        end
    end
    Preview:ClearAllPoints()
    Preview:SetPoint("TOPLEFT", UnitFrame, "BOTTOMLEFT", OffsetX, OffsetY - TopOffset)
    Preview:SetSize(Columns * (Size + ICON_GAP) - ICON_GAP, Rows * (Size + ICON_GAP) - ICON_GAP)
    Preview:Show()
end

function Auras.GetExtraGap(UnitFrame)
    if UnitFrame.Key ~= "Target" then
        return 0
    end
    return MUF.ComboPoints.GetReservedHeight()
end

function Auras.PlaceIcons(Icons, UnitFrame, Count, TopOffset, OffsetX, OffsetY, PreviewName)
    local Settings = UnitFrame.Settings
    OffsetX = OffsetX or 0
    OffsetY = OffsetY or 0
    if PreviewName == "Buffs" then
        Auras.UpdatePreview(UnitFrame, "Buffs", Count, TopOffset, OffsetX, OffsetY, 0.1, 0.8, 0.2)
    elseif PreviewName == "Debuffs" then
        Auras.UpdatePreview(UnitFrame, "Debuffs", Count, TopOffset, OffsetX, OffsetY, 0.9, 0.15, 0.15)
    end
    local Size = Settings.AuraSize
    local PerRow = math.max(1, math.floor((Settings.Width + ICON_GAP) / (Size + ICON_GAP)))

    Auras.EnsureIcons(Icons, UnitFrame, Count)
    for Index, Icon in ipairs(Icons) do
        Icon:ClearAllPoints()
        Icon:SetSize(Size, Size)
        local Row = math.floor((Index - 1) / PerRow)
        local Column = (Index - 1) % PerRow
        Icon:SetPoint("TOPLEFT", UnitFrame, "BOTTOMLEFT", OffsetX + Column * (Size + ICON_GAP), OffsetY - (TopOffset + Row * (Size + ICON_GAP)))
        if Index > Count then
            Icon:Hide()
        end
    end
end

function Auras:Layout(UnitFrame)
    local Settings = UnitFrame.Settings
    local Max = math.min(Settings.MaxAuras, MAX_ICONS)
    local TopOffset = 2 + Auras.GetExtraGap(UnitFrame)

    local BuffCount = 0
    if Settings.ShowBuffs == true then
        BuffCount = Max
    end
    Auras.PlaceIcons(UnitFrame.BuffIcons, UnitFrame, BuffCount, TopOffset, Settings.BuffOffsetX, Settings.BuffOffsetY, "Buffs")

    local PerRow = math.max(1, math.floor((Settings.Width + ICON_GAP) / (Settings.AuraSize + ICON_GAP)))
    local BuffRows = math.ceil(BuffCount / PerRow)
    local DebuffOffset = TopOffset + BuffRows * (Settings.AuraSize + ICON_GAP) + DEBUFF_GROUP_GAP

    local DebuffCount = 0
    if Settings.ShowDebuffs == true then
        DebuffCount = Max
    end
    Auras.PlaceIcons(UnitFrame.DebuffIcons, UnitFrame, DebuffCount, DebuffOffset, Settings.DebuffOffsetX, Settings.DebuffOffsetY, "Debuffs")
    Auras.ArrangeBuffs(UnitFrame)
end

function Auras.ApplyCooldown(Icon, Unit, AuraData)
    local Cooldown = Icon.Cooldown
    Icon.DurationObject = nil
    Icon.KnownExpiration = nil
    Icon.KnownDuration = nil
    Icon.ExpirationStale = nil
    local KnownDuration = AuraData.duration
    local KnownExpiration = AuraData.expirationTime
    if KnownDuration ~= nil and KnownExpiration ~= nil and MUF.IsSecret(KnownDuration) == false and MUF.IsSecret(KnownExpiration) == false and KnownDuration > 0 then
        Icon.KnownExpiration = KnownExpiration
        Icon.KnownDuration = KnownDuration
    end
    if C_UnitAuras.GetAuraDuration ~= nil and Cooldown.SetCooldownFromDurationObject ~= nil then
        local Success, DurationObject = pcall(C_UnitAuras.GetAuraDuration, Unit, AuraData.auraInstanceID)
        if Success == true and DurationObject ~= nil then
            if pcall(Cooldown.SetCooldownFromDurationObject, Cooldown, DurationObject) == true then
                Icon.DurationObject = DurationObject
                Auras.UpdateTime(Icon)
                return
            end
        end
    end
    if Icon.KnownExpiration ~= nil then
        Cooldown:SetCooldown(KnownExpiration - KnownDuration, KnownDuration)
        Auras.UpdateTime(Icon)
        return
    end
    Cooldown:Clear()
    Icon.Time:Hide()
end

function Auras.ApplyCount(Icon, Unit, AuraData)
    if C_UnitAuras.GetAuraApplicationDisplayCount ~= nil then
        local Success, Text = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, Unit, AuraData.auraInstanceID, 2)
        if Success == true then
            Icon.Count:SetText(Text)
            return
        end
    end
    local Applications = AuraData.applications
    if Applications ~= nil and MUF.IsSecret(Applications) == false and Applications > 1 then
        Icon.Count:SetText(Applications)
        return
    end
    Icon.Count:SetText("")
end

function Auras.ApplyBorder(Icon, AuraData, IsDebuff, ShowTypeBorder)
    if IsDebuff == false or ShowTypeBorder == false then
        Icon.Border:SetColorTexture(0, 0, 0, 1)
        return
    end
    local DispelName = AuraData.dispelName
    if DispelName ~= nil and MUF.IsSecret(DispelName) == false and DISPEL_COLORS[DispelName] ~= nil then
        local Color = DISPEL_COLORS[DispelName]
        Icon.Border:SetColorTexture(Color.r, Color.g, Color.b, 1)
        return
    end
    Icon.Border:SetColorTexture(0.8, 0, 0, 1)
end

function Auras.UpdateGroup(UnitFrame, Icons, Filter, Enabled)
    local Unit = UnitFrame.Unit
    local Settings = UnitFrame.Settings
    local IsDebuff = Filter == "HARMFUL"
    local Limit = math.min(Settings.MaxAuras, MAX_ICONS)
    local List = {}
    if Enabled == true then
        local Failed
        List, Failed = MUF.AuraFilters.Collect(Unit, Settings, IsDebuff, Limit)
        if Failed == true then
            UnitFrame.AuraReadFailed = true
        end
        UnitFrame.AuraCounts = UnitFrame.AuraCounts or {}
        local Guid = UnitGUID(Unit)
        UnitFrame.AuraGuids = UnitFrame.AuraGuids or {}
        -- The GUID turns secret in combat; group frames change unit through their header
        -- (which clears AuraGuids), so a hidden GUID there means the same member as before.
        if Guid == nil or MUF.IsSecret(Guid) == true then
            Guid = "token:" .. tostring(Unit)
            if UnitFrame.IsHeaderChild == true and UnitFrame.AuraGuids[Filter] ~= nil then
                Guid = UnitFrame.AuraGuids[Filter]
            end
        end
        if Failed == true and UnitFrame.AuraGuids[Filter] == Guid then
            local Remaining = 0
            for _, Icon in ipairs(Icons) do
                if Icon:IsShown() == true and Auras.IsGone(Icon) == true then
                    Icon:Hide()
                elseif Icon:IsShown() == true then
                    Remaining = Remaining + 1
                end
            end
            Remaining = Remaining + Auras.ShowAdded(UnitFrame, Icons, Filter, Limit)
            UnitFrame.AuraCounts[Filter] = Remaining
            return Remaining
        end
        if Failed == true then
            List = {}
        end
        UnitFrame.AuraGuids[Filter] = Guid
        UnitFrame.AuraCounts[Filter] = #List
    end
    for Index, Icon in ipairs(Icons) do
        local AuraData = List[Index]
        if AuraData == nil then
            Icon:Hide()
        else
            Auras.AssignIcon(Icon, Unit, Filter, AuraData, Settings)
        end
    end
    return #List
end

-- The game can refuse aura reads outside combat too (just after a fight, or between
-- pulls in a dungeon), so readability is tested instead of assumed from combat state.
function Auras.CanReadAuras(Unit)
    if C_Secrets ~= nil and C_Secrets.ShouldAurasBeSecret ~= nil then
        local Success, Secret = pcall(C_Secrets.ShouldAurasBeSecret)
        if Success == true and MUF.IsSecret(Secret) == false and Secret == true then
            return false
        end
    end
    for _, Filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        local Success, AuraData = pcall(C_UnitAuras.GetAuraDataByIndex, Unit, 1, Filter)
        if Success == false or MUF.IsSecret(AuraData) == true then
            return false
        end
        if type(AuraData) == "table" and MUF.IsSecret(AuraData.auraInstanceID) == true then
            return false
        end
    end
    return true
end

function Auras.ShouldBorrow(UnitFrame, Event)
    if Event == "PLAYER_REGEN_DISABLED" or InCombatLockdown() == true then
        return true
    end
    return Auras.CanReadAuras(UnitFrame.Unit) == false
end

function Auras.ScheduleReadRetry(UnitFrame)
    if UnitFrame.ReadRetryPending == true then
        return
    end
    UnitFrame.ReadRetryPending = true
    C_Timer.After(READ_RETRY_INTERVAL, function()
        UnitFrame.ReadRetryPending = false
        if InCombatLockdown() == true or UnitFrame.Unit == nil or UnitExists(UnitFrame.Unit) == false then
            return
        end
        Auras:Update(UnitFrame)
    end)
end

function Auras.LogBorrow(UnitFrame, Borrow, Event)
    if UnitFrame.LastBorrow == Borrow then
        return
    end
    UnitFrame.LastBorrow = Borrow
    if MyLog == nil or (Auras.BorrowLogCount or 0) >= BORROW_LOG_LIMIT then
        return
    end
    Auras.BorrowLogCount = (Auras.BorrowLogCount or 0) + 1
    MyLog:Log("Auras", string.format("unit=%s icons=%s combat=%s event=%s", tostring(UnitFrame.Unit), Borrow == true and "blizzard" or "own", tostring(InCombatLockdown()), tostring(Event)))
end

-- Frames with no game icons to fall back on keep their last icons while reads are
-- refused. Outside combat nothing else would refresh them until the unit's next aura
-- change, so they keep retrying until a read works.
function Auras.HandleReadFailure(UnitFrame, Event)
    local Refused = UnitFrame.AuraReadFailed == true and Event ~= "PLAYER_REGEN_DISABLED" and InCombatLockdown() == false
    if Refused == true then
        Auras.ScheduleReadRetry(UnitFrame)
    end
    if (UnitFrame.LastRefused == true) == Refused then
        return
    end
    UnitFrame.LastRefused = Refused
    if MyLog == nil or (Auras.RefusedLogCount or 0) >= BORROW_LOG_LIMIT then
        return
    end
    Auras.RefusedLogCount = (Auras.RefusedLogCount or 0) + 1
    MyLog:Log("Auras", string.format("unit=%s reads %s out of combat event=%s", tostring(UnitFrame.Unit), Refused == true and "refused" or "working", tostring(Event)))
end

function Auras:Update(UnitFrame, Event, _, UpdateInfo)
    UnitFrame.PendingAdded = nil
    UnitFrame.AuraReadFailed = false
    if Event == "UNIT_AURA" then
        pcall(Auras.NoteChanges, UnitFrame, UpdateInfo)
        pcall(Auras.Trace, UnitFrame, UpdateInfo)
    end
    if UnitFrame.UseBlizzardAuras == true then
        local Borrow = Auras.ShouldBorrow(UnitFrame, Event)
        Auras.LogBorrow(UnitFrame, Borrow, Event)
        MUF.BlizzardAuras:SetVisible(Borrow)
        if Borrow == true then
            for _, Icon in ipairs(UnitFrame.BuffIcons) do
                Icon:Hide()
            end
            for _, Icon in ipairs(UnitFrame.DebuffIcons) do
                Icon:Hide()
            end
            if InCombatLockdown() == false then
                Auras.ScheduleReadRetry(UnitFrame)
            end
            return
        end
    end
    local Settings = UnitFrame.Settings
    local BuffsShown = 1
    if MUF.PartyBlizzardAuras:UpdateVisibility(UnitFrame, Event) == true then
        for _, Icon in ipairs(UnitFrame.BuffIcons) do
            Icon:Hide()
        end
    else
        BuffsShown = Auras.UpdateGroup(UnitFrame, UnitFrame.BuffIcons, "HELPFUL", Settings.ShowBuffs)
    end
    Auras.ArrangeBuffs(UnitFrame)
    if Event == "PLAYER_REGEN_ENABLED" then
        -- Reads can still be refused while this event runs, which left some frames on
        -- their combat icons until their next aura change.
        C_Timer.After(AFTER_COMBAT_REFRESH, function()
            if UnitFrame.Unit ~= nil and UnitExists(UnitFrame.Unit) == true then
                Auras:Update(UnitFrame)
            end
        end)
    end
    local PerRow = math.max(1, math.floor((Settings.Width + ICON_GAP) / (Settings.AuraSize + ICON_GAP)))
    local TopGap = 2 + Auras.GetExtraGap(UnitFrame)
    local DebuffOffset = TopGap
    if MUF.DB.Locked == false and Settings.ShowBuffs == true then
        BuffsShown = math.min(Settings.MaxAuras, MAX_ICONS)
    end
    if BuffsShown > 0 then
        DebuffOffset = TopGap + math.ceil(BuffsShown / PerRow) * (Settings.AuraSize + ICON_GAP) + DEBUFF_GROUP_GAP
    end
    local DebuffCount = 0
    if Settings.ShowDebuffs == true then
        DebuffCount = math.min(Settings.MaxAuras, MAX_ICONS)
    end
    Auras.PlaceIcons(UnitFrame.DebuffIcons, UnitFrame, DebuffCount, DebuffOffset, Settings.DebuffOffsetX, Settings.DebuffOffsetY, "Debuffs")
    Auras.UpdateGroup(UnitFrame, UnitFrame.DebuffIcons, "HARMFUL", Settings.ShowDebuffs)
    Auras.HandleReadFailure(UnitFrame, Event)
end

function Auras:Debug(UnitFrame)
    local function Out(Text)
        print(Text)
        if MyLog ~= nil then
            MyLog:Log("Auras", Text)
        end
    end
    if UnitFrame == nil then
        Out("auras: no target frame")
        return
    end
    local Unit = UnitFrame.Unit
    for _, Line in ipairs(MUF.BlizzardAuras:DescribeAll()) do
        Out(Line)
    end
    Out(string.format("state combat=%s targetInCombat=%s instance=%s", tostring(InCombatLockdown()), tostring(UnitAffectingCombat(Unit)), tostring(select(2, IsInInstance()))))
    Out(string.format("icons readable=%s using=%s", tostring(Auras.CanReadAuras(Unit)), UnitFrame.LastBorrow == true and "blizzard" or "own"))
    Out(string.format("api ids=%s debuffIdx=%s buffIdx=%s UnitDebuff=%s exists=%s", tostring(C_UnitAuras.GetUnitAuraInstanceIDs ~= nil), tostring(C_UnitAuras.GetDebuffDataByIndex ~= nil), tostring(C_UnitAuras.GetBuffDataByIndex ~= nil), tostring(UnitDebuff ~= nil), tostring(UnitExists(Unit))))
    local Probes =
    {
        { "GetAuraDataByIndex HARMFUL", C_UnitAuras.GetAuraDataByIndex, Unit, 1, "HARMFUL" },
        { "GetAuraDataByIndex HELPFUL", C_UnitAuras.GetAuraDataByIndex, Unit, 1, "HELPFUL" },
        { "GetDebuffDataByIndex", C_UnitAuras.GetDebuffDataByIndex, Unit, 1 },
        { "GetBuffDataByIndex", C_UnitAuras.GetBuffDataByIndex, Unit, 1 },
        { "GetUnitAuraInstanceIDs HARMFUL", C_UnitAuras.GetUnitAuraInstanceIDs, Unit, "HARMFUL" },
        { "GetUnitAuras HARMFUL", C_UnitAuras.GetUnitAuras, Unit, "HARMFUL" },
    }
    for _, Probe in ipairs(Probes) do
        if Probe[2] == nil then
            Out(Probe[1] .. ": missing")
        else
            local Success, Result = pcall(Probe[2], Probe[3], Probe[4], Probe[5])
            local Count = "-"
            if Success == true and type(Result) == "table" then
                Count = tostring(#Result)
            end
            Out(string.format("%s: ok=%s type=%s count=%s result=%s", Probe[1], tostring(Success), type(Result), Count, Success == true and "value" or tostring(Result)))
        end
    end
    for Index = 1, 12 do
        local Success, AuraData = pcall(C_UnitAuras.GetAuraDataByIndex, Unit, Index, "HARMFUL")
        if Success == false or AuraData == nil then
            Out("byIndex HARMFUL " .. Index .. ": none (ok=" .. tostring(Success) .. ")")
            break
        end
        Out(string.format("byIndex HARMFUL %d: name=%s source=%s fromPlayer=%s secret=%s", Index, tostring(MUF.IsSecret(AuraData.name) and "SECRET" or AuraData.name), tostring(MUF.IsSecret(AuraData.sourceUnit) and "SECRET" or AuraData.sourceUnit), tostring(AuraData.isFromPlayerOrPlayerPet), tostring(MUF.IsSecret(AuraData.name))))
    end
    local Mine = MUF.AuraFilters.ScanFilter(Unit, UnitFrame.Settings, true, "HARMFUL|PLAYER")
    local All = MUF.AuraFilters.ScanFilter(Unit, UnitFrame.Settings, true, "HARMFUL")
    local Shown = 0
    for _, Icon in ipairs(UnitFrame.DebuffIcons) do
        if Icon:IsShown() == true then
            Shown = Shown + 1
        end
    end
    Out(string.format("mine=%d all=%d icons=%d shown=%d showDebuffs=%s", #Mine, #All, #UnitFrame.DebuffIcons, Shown, tostring(UnitFrame.Settings.ShowDebuffs)))
end
