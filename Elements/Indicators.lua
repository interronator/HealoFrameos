local AddonName, MUF = ...

local Indicators = {}
MUF.Indicators = Indicators

Indicators.Events = { "UNIT_FLAGS", "UNIT_CLASSIFICATION_CHANGED", "PARTY_LEADER_CHANGED" }
Indicators.GlobalEvents = { "RAID_TARGET_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "GROUP_ROSTER_UPDATE" }

function Indicators:Create(UnitFrame)
    UnitFrame.RaidIcon = UnitFrame:CreateTexture(nil, "OVERLAY")
    UnitFrame.RaidIcon:SetSize(16, 16)
    UnitFrame.RaidIcon:SetPoint("CENTER", UnitFrame, "TOPLEFT", 8, 0)
    UnitFrame.RaidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")

    UnitFrame.LeaderIcon = UnitFrame:CreateTexture(nil, "OVERLAY")
    UnitFrame.LeaderIcon:SetSize(14, 14)
    UnitFrame.LeaderIcon:SetPoint("CENTER", UnitFrame, "TOPRIGHT", -8, 0)
    UnitFrame.LeaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")

    UnitFrame.CombatIcon = UnitFrame.NameBar:CreateTexture(nil, "OVERLAY", nil, 3)
    UnitFrame.CombatIcon:SetSize(16, 16)
    if UnitFrame.Unit == "targettarget" then
        UnitFrame.CombatIcon:SetPoint("CENTER", UnitFrame.NameBar, "CENTER", 0, 0)
    else
        UnitFrame.CombatIcon:SetPoint("RIGHT", UnitFrame.NameBar, "RIGHT", -3, 0)
    end
    UnitFrame.CombatIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    UnitFrame.CombatIcon:SetTexCoord(0.5, 1, 0, 0.49)
end

function Indicators:IsSecret(Value)
    return issecretvalue ~= nil and issecretvalue(Value) == true
end

function Indicators:IsTrue(Value)
    if self:IsSecret(Value) == true then
        return false
    end
    return Value == true
end

function Indicators:Update(UnitFrame)
    local Unit = UnitFrame.Unit

    local RaidIndex = GetRaidTargetIndex(Unit)
    if RaidIndex ~= nil then
        SetRaidTargetIconTexture(UnitFrame.RaidIcon, RaidIndex)
        UnitFrame.RaidIcon:Show()
    else
        UnitFrame.RaidIcon:Hide()
    end

    UnitFrame.LeaderIcon:SetShown(self:IsTrue(UnitIsGroupLeader(Unit)))
    UnitFrame.CombatIcon:SetShown(self:IsTrue(UnitAffectingCombat(Unit)))

    local Classification = UnitClassification(Unit)
    if self:IsSecret(Classification) == true then
        UnitFrame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        return
    end
    if Classification == "elite" or Classification == "worldboss" then
        UnitFrame:SetBackdropBorderColor(1, 0.84, 0, 1)
    elseif Classification == "rare" or Classification == "rareelite" then
        UnitFrame:SetBackdropBorderColor(0.75, 0.75, 0.9, 1)
    else
        UnitFrame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    end
end
