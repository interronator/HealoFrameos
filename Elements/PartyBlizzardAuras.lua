local AddonName, MUF = ...

local PartyBlizzardAuras = {}
MUF.PartyBlizzardAuras = PartyBlizzardAuras

local ICON_GAP = 1
local TOP_GAP = 2
local COMPACT_MEMBER_COUNT = 5
local ASSIGN_DELAY = 0.2
local COMPACT_RAID_FRAME_COUNT = 10
local AUTO_REPORT_LIMIT = 1
local CHILD_PROBE_LIMIT = 30
local CHILD_PROBE_RUNS = 1
local CHILD_PROBE_DELAY = 1.5

PartyBlizzardAuras.Hooked = {}

local HiddenParent = CreateFrame("Frame")
HiddenParent:Hide()

function PartyBlizzardAuras:Log(Text)
    if MyLog ~= nil then
        MyLog:Log("PartyBorrow", Text)
    end
end

function PartyBlizzardAuras:GetMemberUnit(Member)
    local Unit = Member.displayedUnit or Member.unit
    if type(Unit) ~= "string" or MUF.IsSecret(Unit) == true then
        return nil
    end
    return Unit
end

function PartyBlizzardAuras:GetCandidateNames()
    if self.CandidateNames ~= nil then
        return self.CandidateNames
    end
    local Names = {}
    for Index = 1, COMPACT_MEMBER_COUNT do
        Names[#Names + 1] = "CompactPartyFrameMember" .. Index
    end
    for Index = 1, COMPACT_MEMBER_COUNT do
        Names[#Names + 1] = "CompactRaidGroup1Member" .. Index
    end
    for Index = 1, COMPACT_RAID_FRAME_COUNT do
        Names[#Names + 1] = "CompactRaidFrame" .. Index
    end
    self.CandidateNames = Names
    return Names
end

function PartyBlizzardAuras:CollectSources()
    local Sources = {}
    for _, Name in ipairs(self:GetCandidateNames()) do
        local Member = _G[Name]
        if Member ~= nil then
            local Unit = self:GetMemberUnit(Member)
            if Unit ~= nil and Sources[Unit] == nil and type(Member.buffFrames) == "table" and #Member.buffFrames > 0 then
                Sources[Unit] = Member.buffFrames
            end
        end
    end
    return Sources
end

-- Classic-style clients only build the raid-style party frames when this setting is on,
-- and only Blizzard's own code may build them, so it takes effect on the next reload.
function PartyBlizzardAuras:EnsureCompactFrames()
    if _G.CompactPartyFrame ~= nil or self.TriedEnable == true or InCombatLockdown() == true then
        return
    end
    if MUF.DB.HideBlizzard == false or type(_G.CompactPartyFrame_Generate) ~= "function" then
        return
    end
    self.TriedEnable = true
    if GetCVar("useCompactPartyFrames") == "1" then
        return
    end
    local Success = pcall(SetCVar, "useCompactPartyFrames", "1")
    self:Log("raid-style party frames were off, switched on (ok=" .. tostring(Success) .. "); needs /reload")
    if Success == true then
        print("|cff33ff99Healo Frameos|r: turned on raid-style party frames so party buffs can show in combat. Type /reload once.")
    end
end

function PartyBlizzardAuras:GetHolder(UnitFrame)
    local Holder = UnitFrame.BlizzardBuffHolder
    if Holder ~= nil then
        return Holder
    end
    Holder = CreateFrame("Frame", nil, UnitFrame)
    Holder:SetFrameLevel(UnitFrame:GetFrameLevel() + 5)
    Holder:Hide()
    UnitFrame.BlizzardBuffHolder = Holder
    return Holder
end

function PartyBlizzardAuras:HookFrame(Frame)
    if self.Hooked[Frame] == true then
        return
    end
    self.Hooked[Frame] = true
    hooksecurefunc(Frame, "SetPoint", function()
        if self.Placing ~= true then
            self:QueueAssign()
        end
    end)
end

function PartyBlizzardAuras:PlaceFrame(Frame, Holder, Index, Size)
    if InCombatLockdown() == true and MUF.BlizzardAuras:IsProtectedFrame(Frame) == true then
        self.Pending = true
        return false
    end
    if Frame:GetParent() ~= Holder then
        Frame:SetParent(Holder)
    end
    Frame:ClearAllPoints()
    Frame:SetPoint("TOPLEFT", Holder, "TOPLEFT", (Index - 1) * (Size + ICON_GAP), 0)
    Frame:SetSize(Size, Size)
    -- Blizzard's hover tooltip reads the unit from the icon's parent, which is now ours.
    Frame:EnableMouse(false)
    self:HookFrame(Frame)
    return true
end

function PartyBlizzardAuras:Attach(UnitFrame, BuffFrames)
    local Holder = self:GetHolder(UnitFrame)
    local Settings = UnitFrame.Settings
    local Size = Settings.AuraSize
    local Limit = math.min(#BuffFrames, Settings.MaxAuras)
    Holder:ClearAllPoints()
    Holder:SetPoint("TOPLEFT", UnitFrame, "BOTTOMLEFT", Settings.BuffOffsetX or 0, (Settings.BuffOffsetY or 0) - TOP_GAP)
    Holder:SetSize(Settings.Width, Size)

    local Placed = 0
    self.Placing = true
    for Index = 1, Limit do
        local Success, Done = pcall(self.PlaceFrame, self, BuffFrames[Index], Holder, Index, Size)
        if Success == true and Done == true then
            Placed = Placed + 1
        end
    end
    self.Placing = false
    UnitFrame.BlizzardBuffsAttached = Placed > 0
    return Placed
end

function PartyBlizzardAuras:HideCompactPartyFrame()
    local Compact = _G.CompactPartyFrame
    if Compact == nil or MUF.DB.HideBlizzard == false or InCombatLockdown() == true then
        return
    end
    if Compact:GetParent() ~= HiddenParent then
        pcall(Compact.SetParent, Compact, HiddenParent)
    end
end

function PartyBlizzardAuras:Assign()
    self.Queued = false
    local Header = MUF.Frames.Party
    if Header == nil then
        return
    end
    self.Pending = false
    self:EnsureCompactFrames()
    self:HideCompactPartyFrame()
    local Sources = self:CollectSources()
    local Summary = {}
    local Missing = false
    for _, Child in ipairs({ Header:GetChildren() }) do
        if Child.BuffIcons ~= nil and Child.Unit ~= nil then
            local BuffFrames = Sources[Child.Unit]
            local Placed = 0
            if BuffFrames ~= nil then
                Placed = self:Attach(Child, BuffFrames)
            else
                Child.BlizzardBuffsAttached = false
            end
            if Placed == 0 and UnitExists(Child.Unit) == true then
                Missing = true
            end
            Summary[#Summary + 1] = Child.Unit .. "=" .. Placed
            MUF.Auras:Update(Child)
        end
    end
    local Text = "borrowed buff icons per unit: " .. table.concat(Summary, " ")
    if Text ~= self.LastSummary then
        self.LastSummary = Text
        self:Log(Text)
    end
    if Missing == true and (self.AutoReports or 0) < AUTO_REPORT_LIMIT then
        self.AutoReports = (self.AutoReports or 0) + 1
        for _, Line in ipairs(self:BuildReport()) do
            self:Log(Line)
        end
    end
end

function PartyBlizzardAuras:QueueAssign()
    if self.Queued == true then
        return
    end
    self.Queued = true
    C_Timer.After(ASSIGN_DELAY, function()
        self:Assign()
    end)
end

-- The combat lockdown flag only flips after the regen events have been handled.
function PartyBlizzardAuras:IsInCombat(Event)
    if Event == "PLAYER_REGEN_DISABLED" then
        return true
    end
    if Event == "PLAYER_REGEN_ENABLED" then
        return false
    end
    return InCombatLockdown() == true
end

function PartyBlizzardAuras:UpdateVisibility(UnitFrame, Event)
    local Holder = UnitFrame.BlizzardBuffHolder
    if Holder == nil then
        return false
    end
    local Active = UnitFrame.BlizzardBuffsAttached == true and UnitFrame.Settings.ShowBuffs == true and self:IsInCombat(Event) == true
    Holder:SetShown(Active)
    return Active
end

function PartyBlizzardAuras:Describe(Value)
    if MUF.IsSecret(Value) == true then
        return "SECRET"
    end
    return tostring(Value)
end

function PartyBlizzardAuras:DescribeParent(Frame)
    local Success, Parent = pcall(Frame.GetParent, Frame)
    if Success == false or Parent == nil then
        return "none"
    end
    if Parent == HiddenParent then
        return "ours-hidden"
    end
    local Name = Parent.GetName ~= nil and Parent:GetName() or nil
    return Name or "unnamed"
end

-- Lists every field that looks aura related, to spot renamed icon lists.
function PartyBlizzardAuras:ListAuraFields(Member)
    local Names = {}
    for Key, Value in pairs(Member) do
        if type(Key) == "string" then
            local Lower = string.lower(Key)
            if string.find(Lower, "buff", 1, true) ~= nil or string.find(Lower, "aura", 1, true) ~= nil then
                local Detail = type(Value)
                if Detail == "table" and MUF.IsSecret(Value) == false then
                    Detail = "table#" .. #Value
                end
                Names[#Names + 1] = Key .. ":" .. Detail
            end
        end
    end
    table.sort(Names)
    return table.concat(Names, ",")
end

function PartyBlizzardAuras:DescribeMember(Name, Member)
    local BuffFrames = Member.buffFrames
    local Count = type(BuffFrames) == "table" and #BuffFrames or 0
    local Shown = 0
    for BuffIndex = 1, Count do
        local IsShown = BuffFrames[BuffIndex]:IsShown()
        if MUF.IsSecret(IsShown) == false and IsShown == true then
            Shown = Shown + 1
        end
    end
    return string.format("%s: unit=%s displayedUnit=%s buffFrames=%d shown=%d parent=%s fields=%s", Name, self:Describe(Member.unit), self:Describe(Member.displayedUnit), Count, Shown, self:DescribeParent(Member), self:ListAuraFields(Member))
end

function PartyBlizzardAuras:BuildReport()
    local Lines = {}
    local Compact = _G.CompactPartyFrame
    local RaidStyle = "?"
    if EditModeManagerFrame ~= nil and EditModeManagerFrame.UseRaidStylePartyFrames ~= nil then
        local Success, Value = pcall(EditModeManagerFrame.UseRaidStylePartyFrames, EditModeManagerFrame)
        RaidStyle = Success == true and self:Describe(Value) or "error"
    end
    Lines[#Lines + 1] = string.format("partyborrow: CompactPartyFrame=%s parent=%s generateFn=%s raidContainer=%s raidStyle=%s cvar=%s combat=%s", tostring(Compact ~= nil), Compact ~= nil and self:DescribeParent(Compact) or "-", tostring(type(_G.CompactPartyFrame_Generate) == "function"), tostring(_G.CompactRaidFrameContainer ~= nil), RaidStyle, self:Describe(GetCVar("useCompactPartyFrames")), tostring(InCombatLockdown()))
    local Found = 0
    for _, Name in ipairs(self:GetCandidateNames()) do
        local Member = _G[Name]
        if Member ~= nil then
            Found = Found + 1
            local Success, Line = pcall(self.DescribeMember, self, Name, Member)
            Lines[#Lines + 1] = Success == true and Line or (Name .. ": error " .. tostring(Line))
        end
    end
    if Found == 0 then
        Lines[#Lines + 1] = "no Blizzard compact party or raid member frames exist"
    end
    local Header = MUF.Frames.Party
    if Header == nil then
        return Lines
    end
    for _, Child in ipairs({ Header:GetChildren() }) do
        if Child.BuffIcons ~= nil and Child.Unit ~= nil then
            local Holder = Child.BlizzardBuffHolder
            Lines[#Lines + 1] = string.format("ours %s: attached=%s holderShown=%s", Child.Unit, tostring(Child.BlizzardBuffsAttached), tostring(Holder ~= nil and Holder:IsShown()))
        end
    end
    return Lines
end

function PartyBlizzardAuras:FindKey(Owner, Value)
    for Key, Candidate in pairs(Owner) do
        if Candidate == Value and type(Key) == "string" then
            return Key
        end
    end
    return "-"
end

function PartyBlizzardAuras:DescribeChild(Member, Child)
    local Name = Child.GetName ~= nil and Child:GetName() or nil
    local Marks = {}
    for _, Field in ipairs({ "icon", "Icon", "cooldown", "Cooldown", "count", "auraInstanceID" }) do
        if Child[Field] ~= nil then
            Marks[#Marks + 1] = Field
        end
    end
    return string.format("%s key=%s name=%s shown=%s size=%sx%s kids=%s has=%s", tostring(Child:GetObjectType()), self:FindKey(Member, Child), tostring(Name), self:Describe(Child:IsShown()), self:Describe(Child:GetWidth()), self:Describe(Child:GetHeight()), self:Describe(Child:GetNumChildren()), table.concat(Marks, "+"))
end

-- Lists what Blizzard's party member frames contain right after one of our heals
-- landed, to find where this client keeps its buff icons.
function PartyBlizzardAuras:ProbeChildren()
    for Index = 1, COMPACT_MEMBER_COUNT do
        local Name = "CompactPartyFrameMember" .. Index
        local Member = _G[Name]
        if Member ~= nil then
            local Children = { Member:GetChildren() }
            self:Log(string.format("probe %s unit=%s shown=%s visible=%s children=%d combat=%s", Name, self:Describe(Member.unit), self:Describe(Member:IsShown()), self:Describe(Member:IsVisible()), #Children, tostring(InCombatLockdown())))
            for ChildIndex = 1, math.min(#Children, CHILD_PROBE_LIMIT) do
                local Success, Line = pcall(self.DescribeChild, self, Member, Children[ChildIndex])
                self:Log("probe   " .. ChildIndex .. ": " .. (Success == true and Line or ("error " .. tostring(Line))))
            end
        end
    end
end

function PartyBlizzardAuras:QueueChildProbe()
    if MyLog == nil or (self.ChildProbes or 0) >= CHILD_PROBE_RUNS then
        return
    end
    self.ChildProbes = (self.ChildProbes or 0) + 1
    C_Timer.After(CHILD_PROBE_DELAY, function()
        pcall(self.ProbeChildren, self)
    end)
end

function PartyBlizzardAuras:Report()
    for _, Line in ipairs(self:BuildReport()) do
        print(Line)
        self:Log(Line)
    end
end

local EventFrame = CreateFrame("Frame")
EventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
EventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
EventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
EventFrame:SetScript("OnEvent", function(_, Event)
    if Event == "PLAYER_REGEN_ENABLED" and PartyBlizzardAuras.Pending ~= true then
        return
    end
    PartyBlizzardAuras:QueueAssign()
end)
