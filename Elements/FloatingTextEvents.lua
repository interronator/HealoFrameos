local AddonName, MUF = ...

local FloatingTextEvents = {}
MUF.FloatingTextEvents = FloatingTextEvents

local HEAL_GREEN = { 0.2, 1, 0.2 }
local DAMAGE_RED = { 1, 0.2, 0.2 }
local PREFIX_HEAL = "+"
local MELEE_ICON = "Interface\\Icons\\Ability_MeleeDamage"
local RANGED_ICON = "Interface\\Icons\\Ability_Marksmanship"
local PHYSICAL_SCHOOL = 1

FloatingTextEvents.LogWorks = false

function FloatingTextEvents:GetSpellIcon(SpellId)
    if C_Spell ~= nil and C_Spell.GetSpellTexture ~= nil then
        return C_Spell.GetSpellTexture(SpellId)
    end
    if GetSpellTexture ~= nil then
        return GetSpellTexture(SpellId)
    end
    return nil
end

function FloatingTextEvents:HandleLog()
    local Info = { CombatLogGetCurrentEventInfo() }
    local SubEvent = Info[2]
    if SubEvent == nil then
        return
    end
    local PlayerGuid = UnitGUID("player")
    local DestGuid = Info[8]
    local DestIsPlayer = (DestGuid == PlayerGuid)

    local Amount
    local Icon
    local Critical
    local Periodic = false
    local IsHeal = false

    if SubEvent == "SWING_DAMAGE" then
        Amount = Info[12]
        Critical = Info[18]
        Icon = MELEE_ICON
    elseif SubEvent == "RANGE_DAMAGE" or SubEvent == "SPELL_DAMAGE" or SubEvent == "SPELL_PERIODIC_DAMAGE" then
        Amount = Info[15]
        Critical = Info[21]
        Icon = self:GetSpellIcon(Info[12])
        Periodic = (SubEvent == "SPELL_PERIODIC_DAMAGE")
        if Info[14] == PHYSICAL_SCHOOL and Icon == nil then
            Icon = RANGED_ICON
        end
    elseif SubEvent == "ENVIRONMENTAL_DAMAGE" then
        Amount = Info[13]
        Critical = false
    elseif SubEvent == "SPELL_HEAL" or SubEvent == "SPELL_PERIODIC_HEAL" then
        Amount = Info[15]
        Critical = Info[18]
        IsHeal = true
    else
        return
    end

    if Amount == nil or Amount <= 0 then
        return
    end
    self.LogWorks = true

    if IsHeal == true then
        if DestIsPlayer == true then
            self:ShowHeal(Amount, Critical)
        end
        return
    end

    if DestIsPlayer == true then
        self:ShowDamageTaken(Amount, Critical, Icon)
    end
end

function FloatingTextEvents:HandleUnitCombat(Unit, Action, _, Amount, School)
    if self.LogWorks == true then
        return
    end
    if Unit ~= "player" then
        return
    end
    if Action == "HEAL" then
        self:ShowHeal(Amount, false)
    elseif Action == "WOUND" then
        self:ShowDamageTaken(Amount, false, nil)
    end
end

function FloatingTextEvents:ShowHeal(Amount, Critical)
    MUF.FloatingText:Add("Left", { Prefix = PREFIX_HEAL, Amount = Amount, Color = HEAL_GREEN, Critical = Critical == true })
end

function FloatingTextEvents:ShowDamageTaken(Amount, Critical, Icon)
    MUF.FloatingText:Add("Right", { Amount = Amount, Color = DAMAGE_RED, Icon = Icon, Critical = Critical == true })
end

function FloatingTextEvents:Guarded(Method, ...)
    pcall(Method, self, ...)
end

MUF:RegisterEvent("PLAYER_LOGIN", function(Self)
    if Self.DB.FloatingText.Enabled == false then
        return
    end
    if CombatLogGetCurrentEventInfo ~= nil then
        Self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", function()
            FloatingTextEvents:Guarded(FloatingTextEvents.HandleLog)
        end)
    end
    Self:RegisterEvent("UNIT_COMBAT", function(_, Unit, Action, Indicator, Amount, School)
        FloatingTextEvents:Guarded(FloatingTextEvents.HandleUnitCombat, Unit, Action, Indicator, Amount, School)
    end)
end)
