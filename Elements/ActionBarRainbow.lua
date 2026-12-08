local AddonName, MUF = ...

local ActionBarRainbow = {}
MUF.ActionBarRainbow = ActionBarRainbow

local EDGE_THICKNESS = 1
local EDGE_SPAN = 0.25
local CORNER_INSET = 2
local UPDATE_INTERVAL = 1 / 30
local HUE_STAGGER = 0.04

ActionBarRainbow.Borders = {}
ActionBarRainbow.Elapsed = 0
ActionBarRainbow.Phase = 0

function ActionBarRainbow:HueToColor(Hue)
    local Sector = (Hue % 1) * 6
    local Whole = math.floor(Sector)
    local Fraction = Sector - Whole
    local Rising = Fraction
    local Falling = 1 - Fraction
    if Whole == 0 then
        return 1, Rising, 0
    end
    if Whole == 1 then
        return Falling, 1, 0
    end
    if Whole == 2 then
        return 0, 1, Rising
    end
    if Whole == 3 then
        return 0, Falling, 1
    end
    if Whole == 4 then
        return Rising, 0, 1
    end
    return 1, 0, Falling
end

function ActionBarRainbow:CreateBorder(Button)
    local Frame = CreateFrame("Frame", nil, Button)
    Frame:SetAllPoints(Button)
    Frame:SetFrameLevel(Button:GetFrameLevel() + 6)
    local Inset = CORNER_INSET
    local Top = Frame:CreateTexture(nil, "OVERLAY")
    Top:SetPoint("TOPLEFT", Frame, "TOPLEFT", Inset, 0)
    Top:SetPoint("TOPRIGHT", Frame, "TOPRIGHT", -Inset, 0)
    Top:SetHeight(EDGE_THICKNESS)
    local Bottom = Frame:CreateTexture(nil, "OVERLAY")
    Bottom:SetPoint("BOTTOMLEFT", Frame, "BOTTOMLEFT", Inset, 0)
    Bottom:SetPoint("BOTTOMRIGHT", Frame, "BOTTOMRIGHT", -Inset, 0)
    Bottom:SetHeight(EDGE_THICKNESS)
    local Left = Frame:CreateTexture(nil, "OVERLAY")
    Left:SetPoint("TOPLEFT", Frame, "TOPLEFT", 0, -Inset)
    Left:SetPoint("BOTTOMLEFT", Frame, "BOTTOMLEFT", 0, Inset)
    Left:SetWidth(EDGE_THICKNESS)
    local Right = Frame:CreateTexture(nil, "OVERLAY")
    Right:SetPoint("TOPRIGHT", Frame, "TOPRIGHT", 0, -Inset)
    Right:SetPoint("BOTTOMRIGHT", Frame, "BOTTOMRIGHT", 0, Inset)
    Right:SetWidth(EDGE_THICKNESS)
    Frame.Edges = { Top, Bottom, Left, Right }
    for _, Edge in ipairs(Frame.Edges) do
        Edge:SetColorTexture(1, 1, 1, 1)
    end

    local function MakeDot(Point, OffsetX, OffsetY)
        local Dot = Frame:CreateTexture(nil, "OVERLAY")
        Dot:SetSize(EDGE_THICKNESS, EDGE_THICKNESS)
        Dot:SetPoint(Point, Frame, Point, OffsetX, OffsetY)
        return Dot
    end
    local Step = EDGE_THICKNESS
    Frame.Corners = { MakeDot("TOPLEFT", Step, -Step), MakeDot("TOPRIGHT", -Step, -Step), MakeDot("BOTTOMRIGHT", -Step, Step), MakeDot("BOTTOMLEFT", Step, Step) }
    return Frame
end

function ActionBarRainbow:SetDefaultOutlineShown(Button, Shown)
    local Alpha = (Shown == true) and 1 or 0
    local Normal = Button:GetNormalTexture()
    if Normal ~= nil then
        Normal:SetAlpha(Alpha)
    end
    for _, Key in ipairs({ "Border", "SlotArt", "SlotBackground" }) do
        local Region = Button[Key]
        if type(Region) == "table" and Region.SetAlpha ~= nil and (Shown == false or Key == "Border") then
            Region:SetAlpha(Alpha)
        end
    end
end

function ActionBarRainbow:Refresh(Buttons)
    local Settings = MUF.DB.ActionBars
    local Enabled = Settings.RainbowEnabled == true
    local Wanted = {}
    if Enabled == true then
        for Order, Button in ipairs(Buttons) do
            Wanted[Button] = Order
        end
    end

    for Button, Border in pairs(self.Borders) do
        if Wanted[Button] == nil then
            Border.Frame:Hide()
            self:SetDefaultOutlineShown(Button, true)
        end
    end

    local Count = 0
    for Button, Order in pairs(Wanted) do
        local Border = self.Borders[Button]
        if Border == nil then
            Border = { Frame = self:CreateBorder(Button) }
            self.Borders[Button] = Border
        end
        Border.Order = Order
        Border.Frame:Show()
        self:SetDefaultOutlineShown(Button, false)
        Count = Count + 1
    end

    self:SetRunning(Count > 0)
    self:Update()
end

function ActionBarRainbow:SetRunning(Running)
    if self.Driver == nil then
        self.Driver = CreateFrame("Frame")
    end
    if Running == false then
        self.Driver:SetScript("OnUpdate", nil)
        return
    end
    self.Driver:SetScript("OnUpdate", function(_, Delta)
        local Speed = MUF.DB.ActionBars.RainbowSpeed or 0.3
        self.Phase = (self.Phase + Delta * Speed) % 1
        self.Elapsed = self.Elapsed + Delta
        if self.Elapsed < UPDATE_INTERVAL then
            return
        end
        self.Elapsed = 0
        self:Update()
    end)
end

function ActionBarRainbow:MakeColor(Hue)
    local Red, Green, Blue = self:HueToColor(Hue)
    return CreateColor(Red, Green, Blue, 1)
end

function ActionBarRainbow:Update()
    for _, Border in pairs(self.Borders) do
        if Border.Frame:IsShown() == true then
            self:Paint(Border)
        end
    end
end

function ActionBarRainbow:Paint(Border)
    local Start = self.Phase + Border.Order * HUE_STAGGER
    local Top, Bottom, Left, Right = unpack(Border.Frame.Edges)
    Top:SetGradient("HORIZONTAL", self:MakeColor(Start), self:MakeColor(Start + EDGE_SPAN))
    Right:SetGradient("VERTICAL", self:MakeColor(Start + EDGE_SPAN * 2), self:MakeColor(Start + EDGE_SPAN))
    Bottom:SetGradient("HORIZONTAL", self:MakeColor(Start + EDGE_SPAN * 3), self:MakeColor(Start + EDGE_SPAN * 2))
    Left:SetGradient("VERTICAL", self:MakeColor(Start + EDGE_SPAN * 3), self:MakeColor(Start + EDGE_SPAN * 4))
    for Index, Dot in ipairs(Border.Frame.Corners) do
        local Red, Green, Blue = self:HueToColor(Start + EDGE_SPAN * (Index - 1) + EDGE_SPAN * 0)
        Dot:SetColorTexture(Red, Green, Blue, 1)
    end
end
