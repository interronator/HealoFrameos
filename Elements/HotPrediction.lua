local AddonName, MUF = ...

local HotPrediction = {}
MUF.HotPrediction = HotPrediction

HotPrediction.Events = { "UNIT_AURA", "UNIT_MAXHEALTH" }
HotPrediction.Frames = {}
HotPrediction.SpellInfo = {}
HotPrediction.NameInfo = {}

local HOT_COLOR = { 0.45, 1, 0.55, 0.3 }
local MINE_FILTER = "HELPFUL|PLAYER"
local TICK_SECONDS = 0.25
local NO_SETTINGS = {}
local GROUP_UNITS = { "player", "party1", "party2", "party3", "party4" }
local GROUP_SPELL_PATTERNS = { "up to %d+", "party or raid members", "allies" }
local GROUP_SPELL_NAMES = { ["Wild Growth"] = true }
local GROUP_LOG_LIMIT = 10
local AFTER_COMBAT_RESCAN = 0.5

function HotPrediction:Create(UnitFrame)
    local Parts = UnitFrame.HealPrediction
    local Bar = CreateFrame("StatusBar", nil, Parts.Clip)
    Bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    Bar:SetStatusBarColor(HOT_COLOR[1], HOT_COLOR[2], HOT_COLOR[3], HOT_COLOR[4])
    Bar:SetMinMaxValues(0, 1)
    Bar:SetValue(0)
    Bar:SetFrameLevel(Parts.Clip:GetFrameLevel() + 1)
    Parts.Hot = Bar
    UnitFrame.HotEntries = {}
    table.insert(self.Frames, UnitFrame)
end

function HotPrediction:Layout(UnitFrame)
    local Parts = UnitFrame.HealPrediction
    local Before = Parts.Heal:GetStatusBarTexture()
    Parts.Hot:ClearAllPoints()
    Parts.Hot:SetPoint("TOPLEFT", Before, "TOPRIGHT", 0, 0)
    Parts.Hot:SetPoint("BOTTOMLEFT", Before, "BOTTOMRIGHT", 0, 0)
    Parts.Hot:SetWidth(UnitFrame.HealthBar:GetWidth())
end

function HotPrediction.ReadDescription(SpellID)
    local Getter = GetSpellDescription
    if C_Spell ~= nil and C_Spell.GetSpellDescription ~= nil then
        Getter = C_Spell.GetSpellDescription
    end
    if Getter == nil then
        return nil
    end
    local Success, Text = pcall(Getter, SpellID)
    if Success == false or type(Text) ~= "string" or MUF.IsSecret(Text) == true then
        return nil
    end
    if Text == "" then
        if C_Spell ~= nil and C_Spell.RequestLoadSpellData ~= nil then
            pcall(C_Spell.RequestLoadSpellData, SpellID)
        end
        return nil
    end
    return Text
end

-- Spell text reads like "Heals the target for 1,040 over 12 sec"; the amount and the
-- time give the healing per second. Text that is not loaded yet is retried later.
function HotPrediction:GetSpellInfo(SpellID)
    if SpellID == nil or MUF.IsSecret(SpellID) == true then
        return nil
    end
    local Known = self.SpellInfo[SpellID]
    if Known ~= nil then
        return Known ~= false and Known or nil
    end
    local Text = HotPrediction.ReadDescription(SpellID)
    if Text == nil then
        return nil
    end
    local Clean = string.gsub(Text, "|c%x%x%x%x%x%x%x%x", "")
    Clean = string.gsub(Clean, "|r", "")
    Clean = string.gsub(Clean, ",", "")
    local Total, Seconds = string.match(Clean, "(%d+%.?%d*) over (%d+%.?%d*) sec")
    Total = tonumber(Total)
    Seconds = tonumber(Seconds)
    if Total == nil or Seconds == nil or Seconds <= 0 or string.find(string.lower(Clean), "heal", 1, true) == nil then
        self.SpellInfo[SpellID] = false
        return nil
    end
    local Info = { Rate = Total / Seconds, Seconds = Seconds, Group = HotPrediction.IsGroupText(Clean) }
    self.SpellInfo[SpellID] = Info
    return Info
end

-- The buff on a unit often has a different spell ID than the spell that was cast, with
-- no readable heal amount of its own, so it is matched to my spell of the same name.
function HotPrediction:GetInfoByName(Name)
    if type(Name) ~= "string" or MUF.IsSecret(Name) == true or Name == "" then
        return nil
    end
    local Known = self.NameInfo[Name]
    if Known ~= nil then
        return Known
    end
    if C_Spell == nil or C_Spell.GetSpellInfo == nil then
        return nil
    end
    local Success, Found = pcall(C_Spell.GetSpellInfo, Name)
    if Success == false or type(Found) ~= "table" then
        return nil
    end
    local Info = self:GetSpellInfo(Found.spellID)
    if Info ~= nil then
        self.NameInfo[Name] = Info
    end
    return Info
end

function HotPrediction:LearnFromCast(SpellID)
    local Info = self:GetSpellInfo(SpellID)
    if Info == nil then
        return
    end
    local Name = MUF.Auras.GetSpellName(SpellID)
    if Name ~= nil then
        self.NameInfo[Name] = Info
    end
end

function HotPrediction.IsGroupText(Text)
    local Lower = string.lower(Text)
    for _, Pattern in ipairs(GROUP_SPELL_PATTERNS) do
        if string.find(Lower, Pattern) ~= nil then
            return true
        end
    end
    return false
end

function HotPrediction.IsKnownFalse(Value)
    return MUF.IsSecret(Value) == false and Value == false
end

-- Who a group heal (like Wild Growth) landed on cannot be read in combat, so every
-- living party member not known to be out of range is assumed to have it.
function HotPrediction.IsGroupReceiver(UnitFrame)
    local Unit = UnitFrame.Unit
    if Unit == nil then
        return false
    end
    for _, GroupUnit in ipairs(GROUP_UNITS) do
        local Same = Unit == GroupUnit
        if Same == false then
            local Success, Result = pcall(UnitIsUnit, Unit, GroupUnit)
            Same = Success == true and MUF.IsSecret(Result) == false and Result == true
        end
        if Same == true then
            if HotPrediction.IsKnownFalse(UnitExists(GroupUnit)) == true or MUF.IsSecret(UnitIsDeadOrGhost(GroupUnit)) == false and UnitIsDeadOrGhost(GroupUnit) == true then
                return false, "dead or missing"
            end
            if GroupUnit == "player" then
                return true
            end
            local Success, InRange, Checked = pcall(UnitInRange, GroupUnit)
            if Success == false or MUF.IsSecret(Checked) == true or Checked ~= true then
                return true
            end
            if HotPrediction.IsKnownFalse(InRange) == true then
                return false, "out of range"
            end
            return true
        end
    end
    return false, "not in group"
end

function HotPrediction:EntryFromAura(AuraData)
    local Known = MUF.AuraFilters.IsKnownValue
    local Duration = AuraData.duration
    local Expiration = AuraData.expirationTime
    if Known(AuraData.spellId) == false or Known(Duration) == false or Known(Expiration) == false or Duration <= 0 then
        return nil
    end
    local Info = self:GetSpellInfo(AuraData.spellId) or self:GetInfoByName(AuraData.name)
    if Info == nil then
        return nil
    end
    local Stacks = 1
    local Applications = AuraData.applications
    if Known(Applications) == true and type(Applications) == "number" and Applications > 1 then
        Stacks = Applications
    end
    local Name = nil
    if Known(AuraData.name) == true then
        Name = AuraData.name
    end
    return { SpellID = AuraData.spellId, Name = Name, Rate = Info.Rate * Stacks, Expiration = Expiration }
end

-- Returns nil when the game refuses aura reads (in combat), so the caller keeps what it had.
function HotPrediction:Scan(Unit)
    local AuraFilters = MUF.AuraFilters
    AuraFilters.ReadFailed = false
    local Success, List = pcall(AuraFilters.ScanFilter, Unit, NO_SETTINGS, false, MINE_FILTER)
    if Success == false or AuraFilters.ReadFailed == true then
        return nil
    end
    local Known = AuraFilters.IsKnownValue
    local Entries = {}
    local Hidden = 0
    local Unmatched = 0
    for _, AuraData in ipairs(List) do
        if Known(AuraData.spellId) == false or Known(AuraData.duration) == false or Known(AuraData.expirationTime) == false then
            Hidden = Hidden + 1
        else
            local Entry = self:EntryFromAura(AuraData)
            if Entry ~= nil then
                Entries[#Entries + 1] = Entry
            else
                Unmatched = Unmatched + 1
            end
        end
    end
    -- One unreadable buff used to throw the whole read away, even out of combat.
    if Hidden > 0 and (InCombatLockdown() == true or Hidden == #List) then
        return nil
    end
    return Entries, Unmatched + Hidden
end

function HotPrediction.HasEntry(Entries, Wanted)
    for _, Entry in ipairs(Entries) do
        if Entry.SpellID == Wanted.SpellID or (Wanted.Name ~= nil and Entry.Name == Wanted.Name) then
            return true
        end
    end
    return false
end

-- Returns false when the read was refused and the frame keeps what it had. A heal known
-- only from my cast is kept while some buff of mine on the unit could not be matched to
-- a heal, since that buff is most likely it.
function HotPrediction:ApplyScan(UnitFrame, KeepCasts)
    local Entries, Unmatched = self:Scan(UnitFrame.Unit)
    if Entries == nil then
        return false
    end
    if KeepCasts == true and Unmatched > 0 then
        local Now = GetTime()
        for _, Old in ipairs(UnitFrame.HotEntries) do
            if Old.FromCast == true and Old.Expiration > Now and HotPrediction.HasEntry(Entries, Old) == false then
                Entries[#Entries + 1] = Old
            end
        end
    end
    UnitFrame.HotEntries = Entries
    return true
end

function HotPrediction:RescanAll()
    for _, UnitFrame in ipairs(self.Frames) do
        local Unit = UnitFrame.Unit
        if Unit ~= nil and HotPrediction.IsKnownFalse(UnitExists(Unit)) == false then
            self:ApplyScan(UnitFrame, true)
            self:UpdateBar(UnitFrame)
        end
    end
end

-- When a unit cannot be read (combat), another of our frames showing the same unit,
-- such as its party frame, may already know its heals over time.
function HotPrediction:BorrowEntries(UnitFrame)
    for _, Other in ipairs(self.Frames) do
        if Other ~= UnitFrame and Other.Unit ~= nil and #Other.HotEntries > 0 then
            local Success, Same = pcall(UnitIsUnit, UnitFrame.Unit, Other.Unit)
            if Success == true and MUF.IsSecret(Same) == false and Same == true then
                local Entries = {}
                for Index, Entry in ipairs(Other.HotEntries) do
                    Entries[Index] = Entry
                end
                return Entries
            end
        end
    end
    return nil
end

function HotPrediction.GetRemaining(UnitFrame)
    local Entries = UnitFrame.HotEntries
    local Now = GetTime()
    local Total = 0
    for Index = #Entries, 1, -1 do
        local Entry = Entries[Index]
        local Left = Entry.Expiration - Now
        if Left <= 0 then
            table.remove(Entries, Index)
        else
            Total = Total + Entry.Rate * Left
        end
    end
    return Total
end

function HotPrediction:UpdateBar(UnitFrame)
    local Bar = UnitFrame.HealPrediction.Hot
    if UnitFrame.Settings.ShowHotPrediction == false then
        Bar:SetValue(0)
        return
    end
    pcall(Bar.SetMinMaxValues, Bar, 0, UnitHealthMax(UnitFrame.Unit))
    Bar:SetValue(HotPrediction.GetRemaining(UnitFrame))
end

-- Names can be hidden in combat, so the last readable one is kept for matching casts.
function HotPrediction.RememberName(UnitFrame, Event)
    local Success, Name = pcall(UnitName, UnitFrame.Unit)
    if Success == true and Name ~= nil and MUF.IsSecret(Name) == false then
        UnitFrame.HotName = Name
        return
    end
    if Event == nil and UnitFrame.IsHeaderChild ~= true then
        UnitFrame.HotName = nil
    end
end

function HotPrediction:Update(UnitFrame, Event)
    HotPrediction.RememberName(UnitFrame, Event)
    -- A full refresh (no event) can mean the frame shows someone new, so casts are dropped.
    local Applied = self:ApplyScan(UnitFrame, Event ~= nil)
    if Applied == true then
        self:UpdateBar(UnitFrame)
        return
    end
    if Event == nil and UnitFrame.IsHeaderChild ~= true and UnitFrame.RefreshEvent ~= "PLAYER_REGEN_DISABLED" and UnitFrame.RefreshEvent ~= "PLAYER_REGEN_ENABLED" then
        -- A full refresh while reads are refused usually means the frame shows someone new.
        UnitFrame.HotEntries = self:BorrowEntries(UnitFrame) or {}
    end
    self:UpdateBar(UnitFrame)
end

function HotPrediction.ShortName(Name)
    local Short = string.match(Name, "^([^%-%s]+)")
    return Short or Name
end

function HotPrediction.ShowsUnit(UnitFrame, TargetName, GuessUnit)
    local Unit = UnitFrame.Unit
    if Unit == nil then
        return false
    end
    local Exists = UnitExists(Unit)
    if MUF.IsSecret(Exists) == false and Exists == false then
        return false
    end
    if TargetName ~= nil then
        local Success, Name = pcall(UnitName, Unit)
        if Success == false or Name == nil or MUF.IsSecret(Name) == true then
            Name = UnitFrame.HotName
        end
        -- The cast reports players as "Name Realm" here, while unit names are just "Name".
        return Name ~= nil and (Name == TargetName or Name == HotPrediction.ShortName(TargetName))
    end
    if GuessUnit == nil then
        return false
    end
    local Success, Same = pcall(UnitIsUnit, Unit, GuessUnit)
    return Success == true and MUF.IsSecret(Same) == false and Same == true
end

function HotPrediction.GuessCastUnit()
    if UnitExists("target") == false then
        return "player"
    end
    local Success, CanAssist = pcall(UnitCanAssist, "player", "target")
    if Success == false or MUF.IsSecret(CanAssist) == true then
        return nil
    end
    if CanAssist == true then
        return "target"
    end
    return "player"
end

function HotPrediction:AddCastEntry(UnitFrame, SpellID, Info)
    local Entries = UnitFrame.HotEntries
    for Index = #Entries, 1, -1 do
        if Entries[Index].SpellID == SpellID then
            table.remove(Entries, Index)
        end
    end
    Entries[#Entries + 1] = { SpellID = SpellID, Name = MUF.Auras.GetSpellName(SpellID), Rate = Info.Rate, Expiration = GetTime() + Info.Seconds, FromCast = true }
    self:UpdateBar(UnitFrame)
end

-- In combat the auras themselves cannot be read, so a heal over time is only known
-- from the cast: which spell it was and who it was sent to.
function HotPrediction:OnCastSucceeded(SpellID)
    local TargetName = self.PendingTarget
    self.PendingTarget = nil
    self.LastCast = { SpellSecret = MUF.IsSecret(SpellID), TargetSecret = MUF.IsSecret(TargetName), Placed = 0, Combat = InCombatLockdown() }
    self:LearnFromCast(SpellID)
    local InCombat = InCombatLockdown() == true
    self.LastCast.SpellID = SpellID
    local GuessUnit = nil
    if TargetName == nil or MUF.IsSecret(TargetName) == true or TargetName == "" then
        TargetName = nil
        GuessUnit = HotPrediction.GuessCastUnit()
    end
    local Info = self:GetSpellInfo(SpellID)
    local SpellName = MUF.Auras.GetSpellName(SpellID)
    local IsGroup = (Info ~= nil and Info.Group == true) or (SpellName ~= nil and GROUP_SPELL_NAMES[SpellName] == true)
    if Info == nil and IsGroup == false then
        if InCombat == true then
            self:RefreshCastBuff(SpellID, TargetName, GuessUnit)
        end
        return
    end
    self.LastCast.Target = TargetName
    self.LastCast.Guess = GuessUnit
    self.LastCast.Icons = 0
    local Notes = {}
    for _, UnitFrame in ipairs(self.Frames) do
        local Receives = HotPrediction.ShowsUnit(UnitFrame, TargetName, GuessUnit)
        local Reason = "not target"
        if Receives == false and IsGroup == true then
            Receives, Reason = HotPrediction.IsGroupReceiver(UnitFrame)
        end
        if Receives == true then
            -- Out of combat the buff icons come from real reads; only the heal bar needs the cast.
            local IconShown = false
            if Info ~= nil then
                self:AddCastEntry(UnitFrame, SpellID, Info)
            end
            if InCombat == true and Info ~= nil then
                IconShown = MUF.Auras.ShowCastIcon(UnitFrame, SpellID, Info.Seconds)
            elseif InCombat == true then
                IconShown = MUF.Auras.ShowSeenCast(UnitFrame, SpellID, nil)
            end
            self.LastCast.Placed = self.LastCast.Placed + 1
            if IconShown == true then
                self.LastCast.Icons = self.LastCast.Icons + 1
            end
            Reason = IconShown == true and "icon" or "no icon"
        end
        Notes[#Notes + 1] = tostring(UnitFrame.Unit) .. "=" .. tostring(Reason)
    end
    if InCombat == false then
        self:RescanAll()
        return
    end
    if IsGroup == true and MyLog ~= nil and (self.GroupLogs or 0) < GROUP_LOG_LIMIT then
        self.GroupLogs = (self.GroupLogs or 0) + 1
        MyLog:Log("Hots", string.format("group cast %s (%s) text=%s target=%s guess=%s: %s", tostring(SpellName), tostring(SpellID), tostring(Info ~= nil), tostring(TargetName), tostring(GuessUnit), table.concat(Notes, " ")))
    end
    MUF.PartyBlizzardAuras:QueueChildProbe()
end

function HotPrediction:RefreshCastBuff(SpellID, TargetName, GuessUnit)
    if SpellID == nil or MUF.IsSecret(SpellID) == true then
        return
    end
    self.LastCast.Refreshed = 0
    for _, UnitFrame in ipairs(self.Frames) do
        if HotPrediction.ShowsUnit(UnitFrame, TargetName, GuessUnit) == true and (MUF.Auras.RefreshFromCast(UnitFrame, SpellID) == true or MUF.Auras.ShowSeenCast(UnitFrame, SpellID, TargetName == nil and GuessUnit or nil) == true) then
            self.LastCast.Refreshed = self.LastCast.Refreshed + 1
        end
    end
end

function HotPrediction:DescribeFrameNames()
    local Parts = {}
    for _, UnitFrame in ipairs(self.Frames) do
        local Success, Name = pcall(UnitName, UnitFrame.Unit)
        local Live = "error"
        if Success == true then
            Live = MUF.IsSecret(Name) == true and "SECRET" or tostring(Name)
        end
        Parts[#Parts + 1] = tostring(UnitFrame.Unit) .. "=" .. Live .. "/" .. tostring(UnitFrame.HotName)
    end
    return table.concat(Parts, " ")
end

function HotPrediction:DescribeMyBuffs(Unit)
    local AuraFilters = MUF.AuraFilters
    AuraFilters.ReadFailed = false
    local Success, List = pcall(AuraFilters.ScanFilter, Unit, NO_SETTINGS, false, MINE_FILTER)
    if Success == false or AuraFilters.ReadFailed == true then
        return "read refused"
    end
    local Parts = {}
    for _, AuraData in ipairs(List) do
        local SpellID = AuraData.spellId
        if AuraFilters.IsKnownValue(SpellID) == false then
            Parts[#Parts + 1] = "hidden"
        else
            local Text = HotPrediction.ReadDescription(SpellID)
            Parts[#Parts + 1] = string.format("%s(%s) heal=%s text=%s", AuraFilters.IsKnownValue(AuraData.name) == true and AuraData.name or "?", tostring(SpellID), tostring(self:EntryFromAura(AuraData) ~= nil), Text ~= nil and string.sub(Text, 1, 60) or "none")
        end
    end
    if #Parts == 0 then
        return "none"
    end
    return table.concat(Parts, "; ")
end

function HotPrediction:Tick()
    for _, UnitFrame in ipairs(self.Frames) do
        if #UnitFrame.HotEntries > 0 and UnitFrame:IsVisible() == true then
            self:UpdateBar(UnitFrame)
        end
    end
end

function HotPrediction:Report()
    local function Out(Text)
        print(Text)
        if MyLog ~= nil then
            MyLog:Log("Hots", Text)
        end
    end
    local Cast = self.LastCast
    if Cast == nil then
        Out("hots: no cast seen yet")
    else
        Out(string.format("hots last cast: spell=%s spellSecret=%s targetSecret=%s target=%s guess=%s combat=%s placedOnFrames=%d icons=%s error=%s", tostring(Cast.SpellID), tostring(Cast.SpellSecret), tostring(Cast.TargetSecret), tostring(Cast.Target), tostring(Cast.Guess), tostring(Cast.Combat), Cast.Placed, tostring(Cast.Icons), tostring(self.LastError)))
    end
    Out("hots frame names (live/remembered): " .. self:DescribeFrameNames())
    local Now = GetTime()
    for _, UnitFrame in ipairs(self.Frames) do
        for _, Entry in ipairs(UnitFrame.HotEntries) do
            Out(string.format("hots %s: spell=%s perSecond=%.1f secondsLeft=%.1f fromCast=%s", tostring(UnitFrame.Unit), tostring(Entry.SpellID), Entry.Rate, Entry.Expiration - Now, tostring(Entry.FromCast == true)))
        end
    end
    for Name, Info in pairs(self.NameInfo) do
        Out(string.format("hots known by name %s: %.1f per second for %s sec", Name, Info.Rate, tostring(Info.Seconds)))
    end
    for _, UnitFrame in ipairs(self.Frames) do
        if UnitFrame.Unit ~= nil and UnitFrame:IsVisible() == true then
            Out("hots my buffs on " .. tostring(UnitFrame.Unit) .. ": " .. self:DescribeMyBuffs(UnitFrame.Unit))
        end
    end
    for SpellID, Info in pairs(self.SpellInfo) do
        if Info ~= false then
            Out(string.format("hots known spell %s: %.1f per second for %s sec group=%s", tostring(SpellID), Info.Rate, tostring(Info.Seconds), tostring(Info.Group)))
        end
    end
end

local EventFrame = CreateFrame("Frame")
EventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
EventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
EventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
EventFrame.Elapsed = 0
EventFrame:SetScript("OnEvent", function(_, Event, _, Second, Third)
    if Event == "UNIT_SPELLCAST_SENT" then
        HotPrediction.PendingTarget = Second
        return
    end
    if Event == "PLAYER_REGEN_ENABLED" then
        C_Timer.After(AFTER_COMBAT_RESCAN, function()
            HotPrediction:RescanAll()
        end)
        return
    end
    local Success, Problem = pcall(HotPrediction.OnCastSucceeded, HotPrediction, Third)
    if Success == false then
        HotPrediction.LastError = tostring(Problem)
        if MyLog ~= nil and HotPrediction.ErrorLogged ~= true then
            HotPrediction.ErrorLogged = true
            MyLog:Log("Hots", "cast handling failed: " .. HotPrediction.LastError)
        end
    end
end)
EventFrame:SetScript("OnUpdate", function(Self, Elapsed)
    Self.Elapsed = Self.Elapsed + Elapsed
    if Self.Elapsed < TICK_SECONDS then
        return
    end
    Self.Elapsed = 0
    HotPrediction:Tick()
end)
