local AddonName, MUF = ...

local Texts = {}
MUF.Texts = Texts

Texts.Events =
{
    "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT",
    "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CONNECTION",
}

function Texts:Create(UnitFrame)
    UnitFrame.NameText = UnitFrame.NameBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    UnitFrame.NameText:SetPoint("LEFT", 4, 0)
    UnitFrame.NameText:SetJustifyH("LEFT")

    UnitFrame.LevelText = UnitFrame.NameBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    UnitFrame.LevelText:SetPoint("RIGHT", -4, 0)
    UnitFrame.NameText:SetPoint("RIGHT", UnitFrame.LevelText, "LEFT", -4, 0)

    UnitFrame.HealthText = UnitFrame.HealthBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UnitFrame.HealthText:SetPoint("CENTER")

    UnitFrame.PowerText = UnitFrame.PowerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UnitFrame.PowerText:SetPoint("CENTER")
    UnitFrame.PowerText:SetFont(UnitFrame.PowerText:GetFont(), 9)

    UnitFrame.HealthPercentText = UnitFrame.HealthBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UnitFrame.HealthPercentText:SetPoint("RIGHT", -4, 0)

    UnitFrame.PowerPercentText = UnitFrame.PowerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UnitFrame.PowerPercentText:SetPoint("RIGHT", -4, 0)
    UnitFrame.PowerPercentText:SetFont(UnitFrame.PowerPercentText:GetFont(), 9)
end

function Texts.GetNameBarColor(Unit)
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
    if Reaction == nil or MUF.IsSecret(Reaction) == true then
        return 0.6, 0.15, 0.15
    end
    if Reaction <= 2 then
        return 0.7, 0.12, 0.12
    end
    if Reaction == 3 or Reaction == 4 then
        return 0.75, 0.6, 0.1
    end
    return 0.15, 0.6, 0.2
end

function Texts.ApplyNameBarColor(UnitFrame, Red, Green, Blue)
    local Background = UnitFrame.NameBackground
    local Success = pcall(Background.SetGradient, Background, "VERTICAL", CreateColor(Red * 0.45, Green * 0.45, Blue * 0.45, 0.95), CreateColor(Red, Green, Blue, 0.95))
    if Success == false then
        Background:SetColorTexture(Red * 0.7, Green * 0.7, Blue * 0.7, 0.95)
    end
end

function Texts.SetValueText(FontString, Mode, Current, Max, Percent)
    if Mode == "NONE" then
        FontString:SetText("")
        return
    end
    if Mode == "CURRENT" then
        MUF.SetFormatted(FontString, "%s", MUF.Abbreviate(Current))
        return
    end
    if Mode == "PERCENT" then
        if Percent == nil then
            FontString:SetText("")
            return
        end
        MUF.SetFormatted(FontString, "%.0f%%", Percent)
        return
    end
    MUF.SetFormatted(FontString, "%s/%s", MUF.Abbreviate(Current), MUF.Abbreviate(Max))
end

function Texts:Update(UnitFrame)
    local Unit = UnitFrame.Unit
    local Settings = UnitFrame.Settings

    UnitFrame.NameText:SetText(UnitName(Unit))
    Texts.ApplyNameBarColor(UnitFrame, Texts.GetNameBarColor(Unit))

    local Level = UnitLevel(Unit)
    if MUF.IsSecret(Level) == false and Level > 0 then
        local Color = GetQuestDifficultyColor(Level)
        UnitFrame.LevelText:SetTextColor(Color.r, Color.g, Color.b)
        UnitFrame.LevelText:SetText(Level)
    else
        UnitFrame.LevelText:SetTextColor(1, 0.1, 0.1)
        UnitFrame.LevelText:SetText("??")
    end

    if UnitIsConnected(Unit) == false then
        UnitFrame.HealthText:SetText("Offline")
        UnitFrame.PowerText:SetText("")
        UnitFrame.HealthPercentText:SetText("")
        UnitFrame.PowerPercentText:SetText("")
        return
    end
    if UnitIsDeadOrGhost(Unit) == true then
        UnitFrame.HealthText:SetText("Dead")
        UnitFrame.PowerText:SetText("")
        UnitFrame.HealthPercentText:SetText("")
        UnitFrame.PowerPercentText:SetText("")
        return
    end

    local HealthPercent = MUF.HealthPercent(Unit)
    Texts.SetValueText(UnitFrame.HealthText, Settings.HealthText, UnitHealth(Unit), UnitHealthMax(Unit), HealthPercent)
    if Settings.HealthText == "CURRENT_MAX" and HealthPercent ~= nil then
        MUF.SetFormatted(UnitFrame.HealthPercentText, "%.0f%%", HealthPercent)
    else
        UnitFrame.HealthPercentText:SetText("")
    end

    if Settings.ShowPower == false then
        return
    end
    local PowerType = UnitPowerType(Unit)
    local PowerPercent = MUF.PowerPercent(Unit, PowerType)
    Texts.SetValueText(UnitFrame.PowerText, Settings.PowerText, UnitPower(Unit, PowerType), UnitPowerMax(Unit, PowerType), PowerPercent)
    if Settings.PowerText == "CURRENT_MAX" and PowerPercent ~= nil then
        MUF.SetFormatted(UnitFrame.PowerPercentText, "%.0f", PowerPercent)
    else
        UnitFrame.PowerPercentText:SetText("")
    end
end
