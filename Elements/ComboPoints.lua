local AddonName, MUF = ...

local ComboPoints = {}
MUF.ComboPoints = ComboPoints

local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local COMBO_POWER_TYPE = 4
local ENERGY_POWER_TYPE = 3
local DEFAULT_MAX_POINTS = 5
local PIP_HEIGHT = 8
local SIDE_PIP_WIDTH = 7
local SIDE_OFFSET = 3
local FRAME_OFFSET = 2
local PIP_GAP = 3
local RESERVED_GAP = 4
local NORMAL_COLOR = { 1, 0.78, 0.1 }
local FINAL_COLOR = { 1, 0.2, 0.15 }
local GLOW_SIZE = 2

ComboPoints.Layouts = {}

function ComboPoints.GetReservedHeight()
    local Settings = MUF.DB.Frames.Target
    if Settings == nil or Settings.ShowComboPoints == false then
        return 0
    end
    local _, ClassFile = UnitClass("player")
    if ClassFile ~= "ROGUE" and ClassFile ~= "DRUID" then
        return 0
    end
    return PIP_HEIGHT + RESERVED_GAP
end

function ComboPoints:Create(TargetFrame)
    self.TargetFrame = TargetFrame
    for _, Name in ipairs({ "Side", "Below" }) do
        local Holder = CreateFrame("Frame", nil, TargetFrame)
        Holder:SetFrameLevel(TargetFrame:GetFrameLevel() + 6)
        Holder:Hide()
        self.Layouts[Name] = { Name = Name, Holder = Holder, Pips = {} }
    end

    local EventFrame = CreateFrame("Frame")
    for _, Event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORM" }) do
        pcall(EventFrame.RegisterEvent, EventFrame, Event)
    end
    for _, Event in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_COMBO_POINTS" }) do
        pcall(EventFrame.RegisterUnitEvent, EventFrame, Event, "player")
    end
    EventFrame:SetScript("OnEvent", function()
        ComboPoints:Update()
    end)
    TargetFrame:HookScript("OnShow", function()
        ComboPoints:Update()
    end)
end

function ComboPoints:GetPip(Layout, Index)
    local Pip = Layout.Pips[Index]
    if Pip ~= nil then
        return Pip
    end
    Pip = CreateFrame("StatusBar", nil, Layout.Holder, "BackdropTemplate")
    Pip:SetStatusBarTexture(FLAT_TEXTURE)
    -- Each pip spans one point, so it fills by itself once the count reaches it. This
    -- works even when the game hides the count from addons as a secret value.
    Pip:SetMinMaxValues(Index - 1, Index)
    Pip:SetBackdrop({ bgFile = FLAT_TEXTURE, edgeFile = FLAT_TEXTURE, edgeSize = 1 })
    Pip:SetBackdropColor(0.04, 0.04, 0.05, 0.9)
    Pip:SetBackdropBorderColor(0, 0, 0, 1)
    MUF.BarStyle.AddGloss(Pip)

    Pip.Glow = Pip:CreateTexture(nil, "BACKGROUND", nil, -2)
    Pip.Glow:SetTexture(FLAT_TEXTURE)
    Pip.Glow:SetBlendMode("ADD")
    Pip.Glow:SetPoint("TOPLEFT", -GLOW_SIZE, GLOW_SIZE)
    Pip.Glow:SetPoint("BOTTOMRIGHT", GLOW_SIZE, -GLOW_SIZE)
    Pip.Glow:Hide()
    Pip.Pulse = Pip.Glow:CreateAnimationGroup()
    Pip.Pulse:SetLooping("BOUNCE")
    local Fade = Pip.Pulse:CreateAnimation("Alpha")
    Fade:SetFromAlpha(0.25)
    Fade:SetToAlpha(0.8)
    Fade:SetDuration(0.55)
    Layout.Pips[Index] = Pip
    return Pip
end

function ComboPoints:GetMaxPoints()
    local Maximum = UnitPowerMax("player", COMBO_POWER_TYPE)
    if type(Maximum) ~= "number" or MUF.IsSecret(Maximum) == true or Maximum <= 0 then
        return DEFAULT_MAX_POINTS
    end
    return Maximum
end

function ComboPoints:GetPoints()
    if GetComboPoints ~= nil then
        local Success, Points = pcall(GetComboPoints, "player", "target")
        if Success == true and Points ~= nil then
            return Points
        end
    end
    return UnitPower("player", COMBO_POWER_TYPE)
end

function ComboPoints:ShouldShow()
    local Settings = MUF.DB.Frames.Target
    if Settings == nil or Settings.ShowComboPoints == false then
        return false
    end
    local CanAttack = UnitCanAttack("player", "target")
    if UnitExists("target") == false or MUF.IsSecret(CanAttack) == true or CanAttack ~= true then
        return false
    end
    local _, ClassFile = UnitClass("player")
    if ClassFile == "ROGUE" then
        return true
    end
    return ClassFile == "DRUID" and UnitPowerType("player") == ENERGY_POWER_TYPE
end

function ComboPoints:PlacePip(Layout, Pip, Index, Maximum, Size)
    local Holder = Layout.Holder
    Pip:ClearAllPoints()
    if Layout.Name == "Side" then
        local PipHeight = (Size - PIP_GAP * (Maximum - 1)) / Maximum
        Pip:SetPoint("BOTTOMLEFT", Holder, "BOTTOMLEFT", 0, (Index - 1) * (PipHeight + PIP_GAP))
        Pip:SetSize(SIDE_PIP_WIDTH, PipHeight)
        return
    end
    local PipWidth = (Size - PIP_GAP * (Maximum - 1)) / Maximum
    Pip:SetPoint("TOPLEFT", Holder, "TOPLEFT", (Index - 1) * (PipWidth + PIP_GAP), 0)
    Pip:SetSize(PipWidth, PIP_HEIGHT)
end

function ComboPoints:AnchorHolder(Layout)
    local TargetFrame = self.TargetFrame
    local Holder = Layout.Holder
    Holder:ClearAllPoints()
    if Layout.Name == "Side" then
        Holder:SetWidth(SIDE_PIP_WIDTH)
        Holder:SetPoint("TOPLEFT", TargetFrame, "TOPRIGHT", SIDE_OFFSET, 0)
        Holder:SetPoint("BOTTOMLEFT", TargetFrame, "BOTTOMRIGHT", SIDE_OFFSET, 0)
        local Height = Holder:GetHeight()
        if Height == nil or Height <= 0 then
            return 44
        end
        return Height
    end
    Holder:SetHeight(PIP_HEIGHT)
    Holder:SetPoint("TOPLEFT", TargetFrame, "BOTTOMLEFT", 0, -FRAME_OFFSET)
    Holder:SetPoint("TOPRIGHT", TargetFrame, "BOTTOMRIGHT", 0, -FRAME_OFFSET)
    return MUF.DB.Frames.Target.Width
end

function ComboPoints:Layout(Layout, Maximum)
    local Size = self:AnchorHolder(Layout)
    for Index = 1, math.max(Maximum, #Layout.Pips) do
        local Pip = self:GetPip(Layout, Index)
        if Index > Maximum then
            Pip:Hide()
        else
            local Mix = 0
            if Maximum > 1 then
                Mix = (Index - 1) / (Maximum - 1)
            end
            local Red = NORMAL_COLOR[1] + (FINAL_COLOR[1] - NORMAL_COLOR[1]) * Mix
            local Green = NORMAL_COLOR[2] + (FINAL_COLOR[2] - NORMAL_COLOR[2]) * Mix
            local Blue = NORMAL_COLOR[3] + (FINAL_COLOR[3] - NORMAL_COLOR[3]) * Mix
            Pip:SetStatusBarTexture(MUF.DB.BarTexture or FLAT_TEXTURE)
            Pip:SetStatusBarColor(Red, Green, Blue)
            Pip.Glow:SetVertexColor(Red, Green, Blue)
            MUF.BarStyle.AnchorGloss(Pip)
            self:PlacePip(Layout, Pip, Index, Maximum, Size)
            Pip:Show()
        end
    end
end

function ComboPoints:UpdateGlow(Layout, Maximum, Points)
    local Full = type(Points) == "number" and MUF.IsSecret(Points) == false and Points >= Maximum
    for Index = 1, #Layout.Pips do
        local Pip = Layout.Pips[Index]
        if Full == true and Index <= Maximum then
            Pip.Glow:Show()
            if Pip.Pulse:IsPlaying() == false then
                Pip.Pulse:Play()
            end
        else
            Pip.Pulse:Stop()
            Pip.Glow:Hide()
        end
    end
end

function ComboPoints:Update()
    if self.TargetFrame == nil then
        return
    end
    if self:ShouldShow() == false then
        for _, Layout in pairs(self.Layouts) do
            Layout.Holder:Hide()
            self:UpdateGlow(Layout, 0, 0)
        end
        return
    end
    local Maximum = self:GetMaxPoints()
    local Points = self:GetPoints()
    for _, Layout in pairs(self.Layouts) do
        Layout.Holder:Show()
        self:Layout(Layout, Maximum)
        for Index = 1, Maximum do
            pcall(Layout.Pips[Index].SetValue, Layout.Pips[Index], Points)
        end
        self:UpdateGlow(Layout, Maximum, Points)
    end
end

MUF:RegisterSpawner(function(Self)
    local TargetFrame = Self.Frames.Target
    if TargetFrame == nil then
        return
    end
    ComboPoints:Create(TargetFrame)
    ComboPoints:Update()
end)
