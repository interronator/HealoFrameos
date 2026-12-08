local AddonName, MUF = ...

local PartyHeader = {}

local ALL_SUBGROUPS = "1,2,3,4,5,6,7,8"
local ROLE_ORDER = "TANK,HEALER,DAMAGER,NONE"

local PARTY_OPTIONS =
{
    PollInterval = 0.5,
    GlobalEvents = { "GROUP_ROSTER_UPDATE" },
    FullRefreshEvents = { "GROUP_ROSTER_UPDATE" },
}

function MyUnitFramesSetupPartyButton(Button)
    Button.IsHeaderChild = true
    MUF:BuildUnitFrame(Button, nil, "Party", PARTY_OPTIONS)
    Button:CreateStandardHoverHighlight()
    Button:InstallPolling(PARTY_OPTIONS.PollInterval)

    Button:SetScript("OnAttributeChanged", function(Self, Name, Value)
        if Name ~= "unit" or Value == Self.Unit then
            return
        end
        Self.Unit = Value
        Self.AuraGuids = nil
        Self:RegisterEvents()
        Self:Refresh()
        MUF.PartyBlizzardAuras:QueueAssign()
    end)
end

function PartyHeader:ApplyLayout()
    local Settings = self.Settings
    self:SetScale(Settings.Scale)
    self:ClearAllPoints()
    local Point = Settings.Point
    self:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])
    self:SetAttribute("yOffset", -Settings.Spacing)
    self:SetAttribute("showPlayer", Settings.ShowPlayer == true)
    MUF:ApplyRoleSort(self, Settings.TanksFirst ~= false, nil)

    for _, Child in ipairs({ self:GetChildren() }) do
        if Child.ApplyLayout ~= nil then
            Child:ApplyLayout()
            Child:Refresh()
        end
    end

    self.Mover:SetSize(Settings.Width, 200)
    MUF.PartyBlizzardAuras:QueueAssign()

    if MUF.PartyExtras ~= nil then
        MUF.PartyExtras:Apply()
    end
end

function PartyHeader:Refresh()
end

-- The game's group header only orders by role when it also has a group filter. The
-- filter is by subgroup (which everyone matches) so nobody can drop out of the list.
function MUF:ApplyRoleSort(Header, Enabled, Subgroups)
    if Enabled == false then
        Header:SetAttribute("groupBy", nil)
        Header:SetAttribute("groupingOrder", nil)
        Header:SetAttribute("groupFilter", Subgroups)
        return
    end
    Header:SetAttribute("groupFilter", Subgroups or ALL_SUBGROUPS)
    Header:SetAttribute("groupingOrder", ROLE_ORDER)
    Header:SetAttribute("groupBy", "ASSIGNEDROLE")
end

-- In a raid the game still reports party1-4 (your own subgroup), so the party header
-- would fill up there too. It is hidden while the raid frames are in use.
function MUF:ApplyPartyVisibility(Frame)
    if self.DB.Frames.Raid.Enabled == false then
        Frame:Show()
        return
    end
    RegisterStateDriver(Frame, "visibility", "[group:raid] hide; show")
end

function PartyHeader:SetMoverShown(Shown)
    self.Mover:SetShown(Shown)
end

MUF:RegisterSpawner(function(Self)
    local Settings = Self.DB.Frames.Party
    if Settings.Enabled == false then
        return
    end

    local Header = CreateFrame("Frame", "MyUnitFramesPartyHeader", UIParent, "SecureGroupHeaderTemplate")
    Mixin(Header, PartyHeader)
    Header.Settings = Settings
    Header:SetMovable(true)
    Header:SetClampedToScreen(true)
    Header:SetSize(Settings.Width, 50)

    Header:SetAttribute("template", "MyUnitFramesPartyTemplate")
    Header:SetAttribute("templateType", "Button")
    Header:SetAttribute("showParty", true)
    Header:SetAttribute("showRaid", false)
    Header:SetAttribute("showPlayer", Settings.ShowPlayer == true)
    Header:SetAttribute("showSolo", false)
    Header:SetAttribute("sortMethod", "INDEX")
    Header:SetAttribute("point", "TOP")
    Header:SetAttribute("xOffset", 0)
    Header:SetAttribute("yOffset", -Settings.Spacing)

    Header.Mover = Self:CreateMoverOverlay(Header, "Party", Settings.Width, 200)
    Self.Frames.Party = Header

    Header:ApplyLayout()
    Self:ApplyPartyVisibility(Header)
end)
