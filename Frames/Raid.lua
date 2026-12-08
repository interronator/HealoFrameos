local AddonName, MUF = ...

local RaidContainer = {}
local RaidButton = {}

local GROUP_COUNT = 8
local GROUP_SIZE = 5
local DEFAULT_POWER_HEIGHT = 5

local RAID_OPTIONS =
{
    PollInterval = 0.5,
    GlobalEvents = { "GROUP_ROSTER_UPDATE" },
    FullRefreshEvents = { "GROUP_ROSTER_UPDATE" },
}

local BACKDROP_INFO =
{
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
}

function RaidButton:ApplyLayout()
    local Settings = self.Settings
    self:SetSize(Settings.Width, Settings.Height)
    self:SetAlpha(Settings.Alpha)

    local ShowPower = Settings.ShowPowerBar ~= false
    local PowerHeight = Settings.PowerBarHeight or DEFAULT_POWER_HEIGHT
    local HealthBottom = 1
    if ShowPower == true then
        HealthBottom = 1 + PowerHeight + 1
    end

    self.HealthBar:ClearAllPoints()
    self.HealthBar:SetPoint("TOPLEFT", 1, -1)
    self.HealthBar:SetPoint("BOTTOMRIGHT", -1, HealthBottom)
    self.HealthBar:SetStatusBarTexture(MUF.DB.BarTexture)

    self.PowerBar:ClearAllPoints()
    self.PowerBar:SetPoint("BOTTOMLEFT", 1, 1)
    self.PowerBar:SetPoint("BOTTOMRIGHT", -1, 1)
    self.PowerBar:SetHeight(PowerHeight)
    self.PowerBar:SetStatusBarTexture(MUF.DB.BarTexture)
    self.PowerBar:SetShown(ShowPower)

    for _, Element in ipairs(self.Elements) do
        if Element.Layout ~= nil then
            Element:Layout(self)
        end
    end
end

function RaidButton:CreateHoverTooltip()
    self:HookScript("OnEnter", function(Self)
        if Self.Unit ~= nil then
            Self:ShowUnitTooltip()
        end
    end)
    self:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function MyUnitFramesSetupRaidButton(Button)
    Mixin(Button, MUF.UnitFrame, RaidButton)
    Button.IsHeaderChild = true
    Button.Key = "Raid"
    Button.Options = RAID_OPTIONS
    Button.Settings = MUF.DB.Frames.Raid

    Button:SetAttribute("*type1", "target")
    Button:SetAttribute("*type2", "togglemenu")
    Button:RegisterForClicks("AnyUp")

    Button:SetBackdrop(BACKDROP_INFO)
    Button:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    Button:SetBackdropBorderColor(0, 0, 0, 1)

    Button.Elements = {}
    for _, Element in ipairs({ MUF.HealthBar, MUF.HealPrediction, MUF.HotPrediction, MUF.PowerBar, MUF.RaidInfo, MUF.RaidDebuffs, MUF.DebuffOutline, MUF.Range }) do
        Element:Create(Button)
        table.insert(Button.Elements, Element)
    end

    Button:CreateHoverHighlight(BACKDROP_INFO)
    Button:CreateHoverTooltip()
    Button:ApplyLayout()
    Button:RegisterEvents()
    Button:InstallPolling(RAID_OPTIONS.PollInterval)

    Button:SetScript("OnAttributeChanged", function(Self, Name, Value)
        if Name ~= "unit" or Value == Self.Unit then
            return
        end
        Self.Unit = Value
        Self.AuraGuids = nil
        Self:RegisterEvents()
        Self:Refresh()
    end)
end

function RaidContainer:GetGridSize()
    local Settings = self.Settings
    local GridWidth = GROUP_COUNT * Settings.Width + (GROUP_COUNT - 1) * Settings.ColumnSpacing
    local GridHeight = GROUP_SIZE * Settings.Height + (GROUP_SIZE - 1) * Settings.Spacing
    return GridWidth, GridHeight
end

function RaidContainer:ApplyLayout()
    local Settings = self.Settings
    self:SetScale(Settings.Scale)
    self:ClearAllPoints()
    local Point = Settings.Point
    self:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])

    local GridWidth, GridHeight = self:GetGridSize()
    self:SetSize(GridWidth, GridHeight)
    self.Mover:SetSize(GridWidth, GridHeight)

    for Group, Header in ipairs(self.Headers) do
        Header:ClearAllPoints()
        Header:SetPoint("TOPLEFT", self, "TOPLEFT", (Group - 1) * (Settings.Width + Settings.ColumnSpacing), 0)
        Header:SetSize(Settings.Width, GridHeight)
        Header:SetAttribute("yOffset", -Settings.Spacing)
        MUF:ApplyRoleSort(Header, Settings.TanksFirst ~= false, tostring(Group))

        for _, Child in ipairs({ Header:GetChildren() }) do
            if Child.ApplyLayout ~= nil then
                Child:ApplyLayout()
                Child:Refresh()
            end
        end
    end
end

function RaidContainer:Refresh()
end

function RaidContainer:SetMoverShown(Shown)
    self.Mover:SetShown(Shown)
end

function RaidContainer:CreateHeader(Group)
    local Header = CreateFrame("Frame", "MyUnitFramesRaidHeader" .. Group, self, "SecureGroupHeaderTemplate")
    Header:SetAttribute("template", "MyUnitFramesRaidTemplate")
    Header:SetAttribute("templateType", "Button")
    Header:SetAttribute("showRaid", true)
    Header:SetAttribute("showParty", false)
    Header:SetAttribute("showPlayer", false)
    Header:SetAttribute("showSolo", false)
    Header:SetAttribute("groupFilter", tostring(Group))
    Header:SetAttribute("sortMethod", "INDEX")
    Header:SetAttribute("point", "TOP")
    Header:SetAttribute("xOffset", 0)
    Header:SetAttribute("yOffset", -self.Settings.Spacing)
    return Header
end

MUF:RegisterSpawner(function(Self)
    local Settings = Self.DB.Frames.Raid
    if Settings.Enabled == false then
        return
    end

    local Container = CreateFrame("Frame", "MyUnitFramesRaid", UIParent)
    Mixin(Container, RaidContainer)
    Container.Settings = Settings
    Container:SetMovable(true)
    Container:SetClampedToScreen(true)

    local GridWidth, GridHeight = Container:GetGridSize()
    Container.Mover = Self:CreateMoverOverlay(Container, "Raid", GridWidth, GridHeight)
    Container.Headers = {}
    Self.Frames.Raid = Container

    for Group = 1, GROUP_COUNT do
        Container.Headers[Group] = Container:CreateHeader(Group)
    end

    Container:ApplyLayout()
    for _, Header in ipairs(Container.Headers) do
        Header:Show()
    end
end)
