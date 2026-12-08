local AddonName, MUF = ...

function MUF.IsSecret(Value)
    if issecretvalue == nil then
        return false
    end
    return issecretvalue(Value)
end

function MUF.Abbreviate(Value)
    if AbbreviateNumbers == nil then
        return Value
    end
    local Success, Text = pcall(AbbreviateNumbers, Value)
    if Success == false then
        return Value
    end
    return Text
end

function MUF.HealthPercent(Unit)
    if UnitHealthPercent == nil then
        return nil
    end
    local Scale = nil
    if CurveConstants ~= nil then
        Scale = CurveConstants.ScaleTo100
    end
    local Success, Percent = pcall(UnitHealthPercent, Unit, true, Scale)
    if Success == false then
        return nil
    end
    return Percent
end

function MUF.PowerPercent(Unit, PowerType)
    if UnitPowerPercent == nil then
        return nil
    end
    local Scale = nil
    if CurveConstants ~= nil then
        Scale = CurveConstants.ScaleTo100
    end
    local Success, Percent = pcall(UnitPowerPercent, Unit, PowerType, false, Scale)
    if Success == false then
        return nil
    end
    return Percent
end

function MUF.SetFormatted(FontString, Format, ...)
    local Success = pcall(FontString.SetFormattedText, FontString, Format, ...)
    if Success == false then
        FontString:SetText("")
    end
end
