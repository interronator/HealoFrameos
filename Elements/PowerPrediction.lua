local AddonName, MUF = ...

local PowerPrediction = {}
MUF.PowerPrediction = PowerPrediction

PowerPrediction.Events =
{
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
}

local COST_ALPHA = 0.85
local LIGHTEN_AMOUNT = 0.45

function PowerPrediction:Create(UnitFrame)
    local Power = UnitFrame.PowerBar
    local Clip = CreateFrame("Frame", nil, Power)
    Clip:SetAllPoints(Power)
    Clip:SetClipsChildren(true)
    Clip:SetFrameLevel(Power:GetFrameLevel() + 10)

    local Cost = Clip:CreateTexture(nil, "OVERLAY", nil, 7)
    Cost:SetColorTexture(1, 1, 1, COST_ALPHA)

    UnitFrame.PowerPrediction = { Clip = Clip, Cost = Cost }
end

function PowerPrediction:Layout(UnitFrame)
end

function PowerPrediction.GetCastSpellId(Unit)
    local Success, Name, _, _, _, _, _, _, _, SpellId = pcall(UnitCastingInfo, Unit)
    if MUF.PowerDebug == true then
        MUF:Print("cast: ok=" .. tostring(Success) .. " name=" .. tostring(Name) .. " spellId=" .. tostring(SpellId))
    end
    if Success == false or Name == nil then
        return nil
    end
    if type(SpellId) == "number" and MUF.IsSecret(SpellId) == false then
        return SpellId
    end
    return Name
end

function PowerPrediction.GetCost(SpellId, PowerType)
    local GetCosts = GetSpellPowerCost
    if C_Spell ~= nil and C_Spell.GetSpellPowerCost ~= nil then
        GetCosts = C_Spell.GetSpellPowerCost
    end
    if GetCosts == nil then
        if MUF.PowerDebug == true then
            MUF:Print("cost: no GetSpellPowerCost API")
        end
        return 0
    end
    local Success, Costs = pcall(GetCosts, SpellId)
    if Success == false or type(Costs) ~= "table" then
        if MUF.PowerDebug == true then
            MUF:Print("cost: lookup failed " .. tostring(Success) .. " " .. tostring(Costs))
        end
        return 0
    end
    local Total = 0
    for _, Entry in ipairs(Costs) do
        if Entry.type == PowerType and MUF.IsSecret(Entry.cost) == false then
            Total = Total + Entry.cost
        end
    end
    if MUF.PowerDebug == true then
        MUF:Print("cost: spell=" .. tostring(SpellId) .. " type=" .. tostring(PowerType) .. " entries=" .. tostring(type(Costs) == "table" and #Costs or Costs) .. " total=" .. Total)
    end
    return Total
end

function PowerPrediction.ApplyColor(Cost, Unit, PowerType, Short)
    if Short == true then
        Cost:SetColorTexture(1, 0.1, 0.1, 0.6)
        return
    end
    local PowerToken = select(2, UnitPowerType(Unit))
    local Base = PowerBarColor[PowerToken] or PowerBarColor[PowerType] or { r = 0.5, g = 0.5, b = 0.5 }
    Cost:SetColorTexture(
        Base.r + (1 - Base.r) * LIGHTEN_AMOUNT,
        Base.g + (1 - Base.g) * LIGHTEN_AMOUNT,
        Base.b + (1 - Base.b) * LIGHTEN_AMOUNT,
        COST_ALPHA)
end

function PowerPrediction:Update(UnitFrame)
    local Parts = UnitFrame.PowerPrediction
    local Unit = UnitFrame.Unit
    local IsPlayer = UnitIsUnit(Unit, "player")
    if UnitFrame.Settings.ShowPowerPrediction == false or UnitFrame.Settings.ShowPower == false or MUF.IsSecret(IsPlayer) == true or IsPlayer == false then
        Parts.Clip:Hide()
        return
    end

    local SpellId = PowerPrediction.GetCastSpellId(Unit)
    if SpellId == nil then
        Parts.Clip:Hide()
        return
    end

    local PowerType = UnitPowerType(Unit)
    local Cost = PowerPrediction.GetCost(SpellId, PowerType)
    if Cost <= 0 then
        Parts.Clip:Hide()
        return
    end

    Parts.Cost:SetWidth(UnitFrame.PowerBar:GetWidth())
    local MaxPower = UnitPowerMax(Unit, PowerType)
    local CurrentPower = UnitPower(Unit, PowerType)
    local Width = UnitFrame.PowerBar:GetWidth()
    if MUF.IsSecret(MaxPower) == false then
        Parts.LastMax = MaxPower
    end
    if MUF.IsSecret(CurrentPower) == true or MUF.IsSecret(MaxPower) == true then
        local FillTexture = UnitFrame.PowerBar:GetStatusBarTexture()
        Parts.Cost:ClearAllPoints()
        Parts.Cost:SetPoint("TOPRIGHT", FillTexture, "TOPRIGHT", 0, 0)
        Parts.Cost:SetPoint("BOTTOMRIGHT", FillTexture, "BOTTOMRIGHT", 0, 0)
        Parts.Cost:SetWidth(math.max(Width * Cost / math.max(Parts.LastMax or 100, 1), 1))
        PowerPrediction.ApplyColor(Parts.Cost, Unit, PowerType, false)
        Parts.Clip:Show()
        return
    end
    if MaxPower <= 0 or Width <= 0 then
        Parts.Clip:Hide()
        return
    end

    local RightEdge = Width * math.min(CurrentPower, MaxPower) / MaxPower
    local LeftEdge = math.max(RightEdge - Width * Cost / MaxPower, 0)
    Parts.Cost:ClearAllPoints()
    Parts.Cost:SetPoint("TOPLEFT", Parts.Clip, "TOPLEFT", LeftEdge, 0)
    Parts.Cost:SetPoint("BOTTOMRIGHT", Parts.Clip, "BOTTOMLEFT", RightEdge, 0)
    if Cost > CurrentPower then
        PowerPrediction.ApplyColor(Parts.Cost, Unit, PowerType, true)
    else
        PowerPrediction.ApplyColor(Parts.Cost, Unit, PowerType, false)
    end
    Parts.Clip:Show()
end
