local AddonName, MUF = ...

local UnitFrame = {}
MUF.UnitFrame = UnitFrame

local NAME_BAR_HEIGHT = 14
local HEALTH_BAR_HEIGHT = 17
local POWER_BAR_HEIGHT = 10
local FRAME_INSET = 3
local BAR_GAP = 2
local HOVER_LEVEL_OFFSET = 10
local HOVER_FILL_ALPHA = 0.18
local HOVER_EDGE_ALPHA = 0.9

local BACKDROP_INFO =
{
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

function UnitFrame:ApplyLayout()
    local Settings = self.Settings

    local BodyHeight = HEALTH_BAR_HEIGHT
    if Settings.ShowPower == true then
        BodyHeight = BodyHeight + 1 + POWER_BAR_HEIGHT
    end
    self:SetSize(Settings.Width, FRAME_INSET * 2 + NAME_BAR_HEIGHT + BAR_GAP + BodyHeight)
    self:SetAlpha(Settings.Alpha)

    if self.IsHeaderChild ~= true then
        self:SetScale(Settings.Scale)
        self:ClearAllPoints()
        local Point = Settings.Point
        self:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])
    end

    local ContentHeight = NAME_BAR_HEIGHT + BAR_GAP + BodyHeight

    self.Portrait:ClearAllPoints()
    self.NameBar:ClearAllPoints()
    if Settings.ShowPortrait == true then
        self.Portrait:SetSize(ContentHeight, ContentHeight)
        self.Portrait:SetPoint("TOPLEFT", FRAME_INSET, -FRAME_INSET)
        self.Portrait:Show()
        self.NameBar:SetPoint("TOPLEFT", self.Portrait, "TOPRIGHT", BAR_GAP, 0)
    else
        self.Portrait:Hide()
        self.NameBar:SetPoint("TOPLEFT", FRAME_INSET, -FRAME_INSET)
    end
    self.NameBar:SetPoint("TOPRIGHT", -FRAME_INSET, -FRAME_INSET)
    self.NameBar:SetHeight(NAME_BAR_HEIGHT)

    self.HealthBar:ClearAllPoints()
    self.HealthBar:SetPoint("TOPLEFT", self.NameBar, "BOTTOMLEFT", 0, -BAR_GAP)
    self.HealthBar:SetPoint("TOPRIGHT", self.NameBar, "BOTTOMRIGHT", 0, -BAR_GAP)
    self.HealthBar:SetHeight(HEALTH_BAR_HEIGHT)

    self.PowerBar:ClearAllPoints()
    self.PowerBar:SetPoint("TOPLEFT", self.HealthBar, "BOTTOMLEFT", 0, -1)
    self.PowerBar:SetPoint("TOPRIGHT", self.HealthBar, "BOTTOMRIGHT", 0, -1)
    self.PowerBar:SetHeight(POWER_BAR_HEIGHT)
    self.PowerBar:SetShown(Settings.ShowPower)
    self.PowerText:SetShown(Settings.ShowPower)
    self.PowerPercentText:SetShown(Settings.ShowPower)

    self.HealthBar:SetStatusBarTexture(MUF.DB.BarTexture)
    self.PowerBar:SetStatusBarTexture(MUF.DB.BarTexture)

    for _, Element in ipairs(self.Elements) do
        if Element.Layout ~= nil then
            Element:Layout(self)
        end
    end
end

-- The bars are child frames that cover the button, so a normal highlight texture on the
-- button would be hidden behind them; the highlight is its own frame on top.
function UnitFrame:CreateHoverHighlight(BackdropInfo)
    local Highlight = CreateFrame("Frame", nil, self, "BackdropTemplate")
    Highlight:SetAllPoints(self)
    Highlight:SetFrameLevel(self:GetFrameLevel() + HOVER_LEVEL_OFFSET)
    Highlight:SetBackdrop(BackdropInfo)
    Highlight:SetBackdropColor(1, 1, 1, HOVER_FILL_ALPHA)
    Highlight:SetBackdropBorderColor(1, 1, 1, HOVER_EDGE_ALPHA)
    Highlight:Hide()
    self.HoverHighlight = Highlight

    self:HookScript("OnEnter", function(Self)
        Self.HoverHighlight:Show()
    end)
    self:HookScript("OnLeave", function(Self)
        Self.HoverHighlight:Hide()
    end)
    self:HookScript("OnHide", function(Self)
        Self.HoverHighlight:Hide()
    end)
end

function UnitFrame:CreateStandardHoverHighlight()
    self:CreateHoverHighlight(BACKDROP_INFO)
end

function UnitFrame:ShowUnitTooltip()
    GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
    GameTooltip:SetUnit(self.Unit)
    GameTooltip:Show()
end

function UnitFrame:Refresh()
    if self.Unit == nil or UnitExists(self.Unit) == false then
        return
    end
    for _, Element in ipairs(self.Elements) do
        Element:Update(self)
    end
end

-- A group slot keeps its unit name (party2) when someone leaves and the next member
-- moves into it, so the member is told apart by GUID. Unreadable counts as changed.
function UnitFrame:IsNewOccupant()
    local Success, Guid = pcall(UnitGUID, self.Unit)
    if Success == false or Guid == nil or MUF.IsSecret(Guid) == true then
        return true
    end
    local Changed = self.OccupantGuid ~= Guid
    self.OccupantGuid = Guid
    return Changed
end

function UnitFrame:OnEvent(Event, ...)
    if self.FullRefreshEvents[Event] == true and self.Unit ~= nil and self:IsNewOccupant() == true then
        self.RefreshEvent = Event
        self:Refresh()
        self.RefreshEvent = nil
        return
    end
    local EventElements = self.EventMap[Event]
    if EventElements == nil then
        self.RefreshEvent = Event
        self:Refresh()
        self.RefreshEvent = nil
        return
    end
    if self.Unit == nil or UnitExists(self.Unit) == false then
        return
    end
    for _, Element in ipairs(EventElements) do
        Element:Update(self, Event, ...)
    end
end

function UnitFrame:RegisterEvents()
    self:UnregisterAllEvents()
    self.EventMap = {}
    self.FullRefreshEvents = {}
    if self.Unit == nil then
        return
    end
    for _, Event in ipairs(self.Options.FullRefreshEvents or {}) do
        self.FullRefreshEvents[Event] = true
    end

    local Options = self.Options

    for _, Element in ipairs(self.Elements) do
        for _, Event in ipairs(Element.Events or {}) do
            if self.EventMap[Event] == nil then
                self.EventMap[Event] = {}
                pcall(self.RegisterUnitEvent, self, Event, self.Unit)
            end
            table.insert(self.EventMap[Event], Element)
        end
        for _, Event in ipairs(Element.GlobalEvents or {}) do
            if self.EventMap[Event] == nil then
                self.EventMap[Event] = {}
                pcall(self.RegisterEvent, self, Event)
            end
            table.insert(self.EventMap[Event], Element)
        end
    end

    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    for _, Event in ipairs(Options.GlobalEvents or {}) do
        self:RegisterEvent(Event)
    end
    for _, UnitEvent in ipairs(Options.UnitEvents or {}) do
        self:RegisterUnitEvent(UnitEvent.Event, UnitEvent.Unit)
    end

    self:SetScript("OnEvent", self.OnEvent)
    self:SetScript("OnShow", self.Refresh)
end

function UnitFrame:InstallPolling(Interval)
    local Elapsed = 0
    self:SetScript("OnUpdate", function(Frame, Delta)
        Elapsed = Elapsed + Delta
        if Elapsed < Interval then
            return
        end
        Elapsed = 0
        if Frame.Options.PollAll == true then
            Frame:Refresh()
            return
        end
        Frame:PollRefresh()
    end)
end

function UnitFrame:PollRefresh()
    if self.Unit == nil or UnitExists(self.Unit) == false then
        return
    end
    for _, Element in ipairs(self.Elements) do
        if Element.Polled == true then
            Element:Update(self)
        end
    end
end

function UnitFrame:SetMoverShown(Shown)
    MUF:RunWhenOutOfCombat(function()
        if Shown == true then
            UnregisterUnitWatch(self)
            self:Show()
            self.Mover:Show()
            self:Refresh()
            MUF.Auras:Layout(self)
            return
        end
        self.Mover:Hide()
        MUF.Auras:Layout(self)
        RegisterUnitWatch(self)
    end)
end

function MUF:BuildUnitFrame(Frame, Unit, Key, Options)
    Mixin(Frame, UnitFrame)
    Frame.Unit = Unit
    Frame.Key = Key
    Frame.Options = Options
    Frame.Settings = self.DB.Frames[Key]

    Frame:SetAttribute("*type1", "target")
    Frame:SetAttribute("*type2", "togglemenu")
    Frame:RegisterForClicks("AnyUp")
    Frame:HookScript("OnEnter", function(Self)
        Self:ShowUnitTooltip()
    end)
    Frame:HookScript("PostClick", function(Self, Button)
        if Button ~= "LeftButton" or Self:IsMouseOver() == false then
            return
        end
        Self:ShowUnitTooltip()
    end)
    Frame:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    Frame:SetBackdrop(BACKDROP_INFO)
    Frame:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    Frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)

    Frame.NameBar = CreateFrame("Frame", nil, Frame)
    local NameBackground = Frame.NameBar:CreateTexture(nil, "BACKGROUND")
    NameBackground:SetAllPoints()
    NameBackground:SetColorTexture(1, 1, 1, 1)
    Frame.NameBackground = NameBackground
    local GradientSuccess = pcall(NameBackground.SetGradient, NameBackground, "VERTICAL", CreateColor(0.1, 0.1, 0.16, 0.95), CreateColor(0.26, 0.26, 0.36, 0.95))
    if GradientSuccess == false then
        NameBackground:SetColorTexture(0.15, 0.15, 0.2, 0.9)
    end

    Frame.Elements = {}
    local ElementOrder = { MUF.HealthBar, MUF.HealPrediction, MUF.HotPrediction, MUF.PowerBar, MUF.PowerPrediction, MUF.ManaBar, MUF.Portrait, MUF.DebuffOutline, MUF.Texts, MUF.Indicators, MUF.RoleIcon, MUF.Auras, MUF.CastBar, MUF.Range }
    for _, Element in ipairs(ElementOrder) do
        Element:Create(Frame)
        table.insert(Frame.Elements, Element)
    end

    Frame:ApplyLayout()
    Frame:RegisterEvents()
end

function MUF:SpawnUnitFrame(Unit, Key, Options)
    local Settings = self.DB.Frames[Key]
    if Settings.Enabled == false then
        return
    end

    local Frame = CreateFrame("Button", "MyUnitFrames" .. Key, UIParent, "SecureUnitButtonTemplate,BackdropTemplate")
    Frame:SetAttribute("unit", Unit)
    Frame:SetMovable(true)
    Frame:SetClampedToScreen(true)

    self:BuildUnitFrame(Frame, Unit, Key, Options)
    if Options.PollInterval ~= nil then
        Frame:InstallPolling(Options.PollInterval)
    end
    Frame.Mover = self:CreateMoverOverlay(Frame, Key)

    self.Frames[Key] = Frame

    if self.DB.Locked == false then
        Frame:SetMoverShown(true)
        return
    end
    RegisterUnitWatch(Frame)
end

function MUF:ApplyFrameSettings(Key)
    self:RunWhenOutOfCombat(function()
        local Frame = self.Frames[Key]
        if Frame == nil then
            return
        end
        Frame:ApplyLayout()
        Frame:Refresh()
    end)
end

function MUF:ApplyAllSettings()
    for Key in pairs(self.Frames) do
        self:ApplyFrameSettings(Key)
    end
end
