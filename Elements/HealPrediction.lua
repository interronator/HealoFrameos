local AddonName, MUF = ...

local HealPrediction = {}
MUF.HealPrediction = HealPrediction

HealPrediction.Events = { "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_MAXHEALTH" }

local HEAL_COLOR = { 0.1, 0.9, 0.3, 0.55 }
local ABSORB_COLOR = { 0.9, 0.9, 1, 0.55 }
local HEAL_ABSORB_COLOR = { 0.6, 0.1, 0.1, 0.75 }

local function CreateOverlay(Clip, Color)
    local Bar = CreateFrame("StatusBar", nil, Clip)
    Bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    Bar:SetStatusBarColor(Color[1], Color[2], Color[3], Color[4])
    Bar:SetMinMaxValues(0, 1)
    Bar:SetValue(0)
    Bar:SetFrameLevel(Clip:GetFrameLevel() + 1)
    return Bar
end

function HealPrediction:Create(UnitFrame)
    local Health = UnitFrame.HealthBar
    local Clip = CreateFrame("Frame", nil, Health)
    Clip:SetAllPoints(Health)
    Clip:SetClipsChildren(true)
    Clip:SetFrameLevel(Health:GetFrameLevel() + 1)

    local Heal = CreateOverlay(Clip, HEAL_COLOR)
    local Absorb = CreateOverlay(Clip, ABSORB_COLOR)
    local HealAbsorb = CreateOverlay(Clip, HEAL_ABSORB_COLOR)
    HealAbsorb:SetReverseFill(true)

    UnitFrame.HealPrediction = { Clip = Clip, Heal = Heal, Absorb = Absorb, HealAbsorb = HealAbsorb }

    if CreateUnitHealPredictionCalculator ~= nil then
        local Success, Calculator = pcall(CreateUnitHealPredictionCalculator)
        if Success == true then
            UnitFrame.HealCalculator = Calculator
        end
    end
end

function HealPrediction:Layout(UnitFrame)
    local Parts = UnitFrame.HealPrediction
    local Health = UnitFrame.HealthBar
    local Edge = Health:GetStatusBarTexture()
    local Width = Health:GetWidth()
    local Height = Health:GetHeight()

    Parts.Heal:ClearAllPoints()
    Parts.Heal:SetPoint("TOPLEFT", Edge, "TOPRIGHT", 0, 0)
    Parts.Heal:SetPoint("BOTTOMLEFT", Edge, "BOTTOMRIGHT", 0, 0)
    Parts.Heal:SetWidth(Width)

    local BeforeAbsorb = (Parts.Hot or Parts.Heal):GetStatusBarTexture()
    Parts.Absorb:ClearAllPoints()
    Parts.Absorb:SetPoint("TOPLEFT", BeforeAbsorb, "TOPRIGHT", 0, 0)
    Parts.Absorb:SetPoint("BOTTOMLEFT", BeforeAbsorb, "BOTTOMRIGHT", 0, 0)
    Parts.Absorb:SetWidth(Width)

    Parts.HealAbsorb:ClearAllPoints()
    Parts.HealAbsorb:SetPoint("TOPRIGHT", Edge, "TOPRIGHT", 0, 0)
    Parts.HealAbsorb:SetPoint("BOTTOMRIGHT", Edge, "BOTTOMRIGHT", 0, 0)
    Parts.HealAbsorb:SetWidth(Width)

    Parts.Clip:SetShown(UnitFrame.Settings.ShowHealPrediction ~= false and Height > 0)
end

local function SafeCall(Func, ...)
    if Func == nil then
        return nil
    end
    local Success, Value = pcall(Func, ...)
    if Success == false then
        return nil
    end
    return Value
end

function HealPrediction.GetIncoming(UnitFrame, Unit)
    local Calculator = UnitFrame.HealCalculator
    if Calculator ~= nil and UnitGetDetailedHealPrediction ~= nil then
        local Success = pcall(UnitGetDetailedHealPrediction, Unit, nil, Calculator)
        if Success == true then
            local Value = SafeCall(Calculator.GetIncomingHeals, Calculator)
            if Value ~= nil then
                return Value
            end
        end
    end
    return SafeCall(UnitGetIncomingHeals, Unit)
end

function HealPrediction:Update(UnitFrame)
    local Parts = UnitFrame.HealPrediction
    if UnitFrame.Settings.ShowHealPrediction == false then
        Parts.Clip:Hide()
        return
    end
    Parts.Clip:Show()

    local BarWidth = UnitFrame.HealthBar:GetWidth()
    if BarWidth ~= nil and MUF.IsSecret(BarWidth) == false and BarWidth > 0 and Parts.AppliedWidth ~= BarWidth then
        Parts.AppliedWidth = BarWidth
        Parts.Heal:SetWidth(BarWidth)
        if Parts.Hot ~= nil then
            Parts.Hot:SetWidth(BarWidth)
        end
        Parts.Absorb:SetWidth(BarWidth)
        Parts.HealAbsorb:SetWidth(BarWidth)
    end

    local Unit = UnitFrame.Unit
    local MaxHealth = UnitHealthMax(Unit)
    local Incoming = HealPrediction.GetIncoming(UnitFrame, Unit)
    local Absorbs = SafeCall(UnitGetTotalAbsorbs, Unit)
    local HealAbsorbs = SafeCall(UnitGetTotalHealAbsorbs, Unit)

    for _, Bar in ipairs({ Parts.Heal, Parts.Absorb, Parts.HealAbsorb }) do
        pcall(Bar.SetMinMaxValues, Bar, 0, MaxHealth)
    end
    pcall(Parts.Heal.SetValue, Parts.Heal, Incoming or 0)
    pcall(Parts.Absorb.SetValue, Parts.Absorb, Absorbs or 0)
    pcall(Parts.HealAbsorb.SetValue, Parts.HealAbsorb, HealAbsorbs or 0)
end
