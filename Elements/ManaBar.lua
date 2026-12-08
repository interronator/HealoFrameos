local AddonName, MUF = ...

local ManaBar = {}
MUF.ManaBar = ManaBar

ManaBar.Events = { "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }

local MANA_POWER_TYPE = 0
local BAR_HEIGHT = 10
local BAR_GAP = 1

function ManaBar:Create(UnitFrame)
    local _, ClassFile = UnitClass("player")
    if UnitFrame.Key ~= "Player" or ClassFile ~= "DRUID" then
        return
    end

    local Bar = CreateFrame("StatusBar", nil, UnitFrame)
    Bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    Bar:SetMinMaxValues(0, 1)
    Bar:SetValue(1)
    Bar:SetHeight(BAR_HEIGHT)

    local Background = Bar:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0, 0, 0, 0.6)

    Bar.Text = Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Bar.Text:SetPoint("CENTER")
    Bar.Text:SetFont(Bar.Text:GetFont(), 9)

    MUF.BarStyle.AddGloss(Bar)
    Bar:Hide()
    UnitFrame.ManaBar = Bar
end

function ManaBar:Layout(UnitFrame)
    local Bar = UnitFrame.ManaBar
    if Bar == nil then
        return
    end
    Bar:ClearAllPoints()
    Bar:SetPoint("TOP", UnitFrame, "BOTTOM", 0, -BAR_GAP)
    Bar:SetPoint("LEFT", UnitFrame.PowerBar, "LEFT", 0, 0)
    Bar:SetPoint("RIGHT", UnitFrame.PowerBar, "RIGHT", 0, 0)
    Bar:SetHeight(BAR_HEIGHT)
    Bar:SetStatusBarTexture(MUF.DB.BarTexture)
    MUF.BarStyle.AnchorGloss(Bar)
end

function ManaBar:Update(UnitFrame)
    local Bar = UnitFrame.ManaBar
    if Bar == nil then
        return
    end
    local PowerType = UnitPowerType("player")
    if UnitFrame.Settings.ShowManaBar == false or MUF.IsSecret(PowerType) == true or PowerType == MANA_POWER_TYPE then
        Bar:Hide()
        return
    end

    local Maximum = UnitPowerMax("player", MANA_POWER_TYPE)
    local Current = UnitPower("player", MANA_POWER_TYPE)
    Bar:SetMinMaxValues(0, Maximum)
    MUF.BarStyle.SetValue(Bar, Current, "ManaBar")

    local Color = PowerBarColor[MANA_POWER_TYPE] or { r = 0, g = 0, b = 1 }
    Bar:SetStatusBarColor(Color.r, Color.g, Color.b)
    MUF.SetFormatted(Bar.Text, "%s/%s", MUF.Abbreviate(Current), MUF.Abbreviate(Maximum))
    Bar:Show()
end
