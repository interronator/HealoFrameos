local AddonName, MUF = ...

local HealthBar = {}
MUF.HealthBar = HealthBar

HealthBar.Events = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_CONNECTION", "UNIT_FLAGS" }

local PLAYER_GREEN = { 0.1, 0.75, 0.1 }

function HealthBar:Create(UnitFrame)
    local Bar = CreateFrame("StatusBar", nil, UnitFrame)
    Bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    Bar:SetMinMaxValues(0, 1)
    Bar:SetValue(1)

    local Background = Bar:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0, 0, 0, 0.6)

    MUF.BarStyle.AddGloss(Bar)
    UnitFrame.HealthBar = Bar
end

function HealthBar:Layout(UnitFrame)
    MUF.BarStyle.AnchorGloss(UnitFrame.HealthBar)
end

function HealthBar.GetColor(Unit)
    local Connected = UnitIsConnected(Unit)
    if MUF.IsSecret(Connected) == false and Connected == false then
        return 0.5, 0.5, 0.5
    end
    local IsPlayer = UnitIsPlayer(Unit)
    if MUF.IsSecret(IsPlayer) == false and IsPlayer == true then
        local _, ClassToken = UnitClass(Unit)
        if ClassToken ~= nil and MUF.IsSecret(ClassToken) == false then
            local ClassColor = RAID_CLASS_COLORS[ClassToken]
            if ClassColor ~= nil then
                return ClassColor.r, ClassColor.g, ClassColor.b
            end
        end
    end
    local Reaction = UnitReaction(Unit, "player")
    if Reaction ~= nil and MUF.IsSecret(Reaction) == false then
        local ReactionColor = FACTION_BAR_COLORS[Reaction]
        if ReactionColor ~= nil then
            return ReactionColor.r, ReactionColor.g, ReactionColor.b
        end
    end
    if UnitSelectionColor ~= nil then
        local Success, Red, Green, Blue = pcall(UnitSelectionColor, Unit)
        if Success == true and Red ~= nil then
            return Red, Green, Blue
        end
    end
    return 0, 0.8, 0
end

function HealthBar.GetGradientCurve()
    if HealthBar.GradientCurve ~= nil then
        return HealthBar.GradientCurve
    end
    if C_CurveUtil == nil or C_CurveUtil.CreateColorCurve == nil then
        return nil
    end
    local Curve = C_CurveUtil.CreateColorCurve()
    Curve:AddPoint(0, CreateColor(0.9, 0.1, 0.1, 1))
    Curve:AddPoint(0.5, CreateColor(0.95, 0.85, 0.1, 1))
    Curve:AddPoint(1, CreateColor(0.1, 0.75, 0.1, 1))
    HealthBar.GradientCurve = Curve
    return Curve
end

function HealthBar.GradientFromFraction(Fraction)
    local Red, Green
    if Fraction >= 0.5 then
        local Mix = (Fraction - 0.5) * 2
        Red = 0.95 + (0.1 - 0.95) * Mix
        Green = 0.85 + (0.75 - 0.85) * Mix
    else
        local Mix = Fraction * 2
        Red = 0.9 + (0.95 - 0.9) * Mix
        Green = 0.1 + (0.85 - 0.1) * Mix
    end
    return Red, Green, 0.1
end

function HealthBar.ApplyGradientColor(Bar, Unit)
    local Curve = HealthBar.GetGradientCurve()
    if Curve ~= nil and UnitHealthPercent ~= nil then
        local Success, Color = pcall(UnitHealthPercent, Unit, false, Curve)
        if Success == true and Color ~= nil and Color.GetRGB ~= nil then
            Bar:SetStatusBarColor(Color:GetRGB())
            return
        end
    end
    local Health = UnitHealth(Unit)
    local MaxHealth = UnitHealthMax(Unit)
    if MUF.IsSecret(Health) == false and MUF.IsSecret(MaxHealth) == false and MaxHealth > 0 then
        Bar:SetStatusBarColor(HealthBar.GradientFromFraction(Health / MaxHealth))
        return
    end
    Bar:SetStatusBarColor(PLAYER_GREEN[1], PLAYER_GREEN[2], PLAYER_GREEN[3])
end

function HealthBar:Update(UnitFrame)
    local Unit = UnitFrame.Unit
    local Bar = UnitFrame.HealthBar
    Bar:SetMinMaxValues(0, UnitHealthMax(Unit))
    MUF.BarStyle.SetValue(Bar, UnitHealth(Unit), MUF.BarStyle.UnitKey(Unit))
    if UnitFrame.Key == "Player" then
        HealthBar.ApplyGradientColor(Bar, Unit)
        return
    end
    Bar:SetStatusBarColor(HealthBar.GetColor(Unit))
end
