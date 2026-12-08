local AddonName, MUF = ...

local PowerBar = {}
MUF.PowerBar = PowerBar

PowerBar.Events = { "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }

function PowerBar:Create(UnitFrame)
    local Bar = CreateFrame("StatusBar", nil, UnitFrame)
    Bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    Bar:SetMinMaxValues(0, 1)
    Bar:SetValue(1)

    local Background = Bar:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0, 0, 0, 0.6)

    MUF.BarStyle.AddGloss(Bar)
    UnitFrame.PowerBar = Bar
end

function PowerBar:Layout(UnitFrame)
    MUF.BarStyle.AnchorGloss(UnitFrame.PowerBar)
end

function PowerBar:Update(UnitFrame)
    local Unit = UnitFrame.Unit
    local Bar = UnitFrame.PowerBar
    local PowerType, PowerToken = UnitPowerType(Unit)
    Bar:SetMinMaxValues(0, UnitPowerMax(Unit, PowerType))
    MUF.BarStyle.SetValue(Bar, UnitPower(Unit, PowerType), MUF.BarStyle.UnitKey(Unit) .. tostring(PowerType))

    local Color = PowerBarColor[PowerToken] or PowerBarColor[PowerType]
    if Color == nil then
        Color = { r = 0.5, g = 0.5, b = 0.5 }
    end
    Bar:SetStatusBarColor(Color.r, Color.g, Color.b)
end
