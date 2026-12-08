local AddonName, MUF = ...

local RaidDebuffs = {}
MUF.RaidDebuffs = RaidDebuffs

RaidDebuffs.Events = { "UNIT_AURA" }

local MAX_ICONS = 5
local ICON_GAP = 1
local ICON_LEVEL_OFFSET = 4

function RaidDebuffs:Create(UnitFrame)
    UnitFrame.BuffIcons = {}
    UnitFrame.DebuffIcons = {}
    for Index = 1, MAX_ICONS do
        local Icon = MUF.Auras.CreateIcon(UnitFrame)
        Icon:EnableMouse(false)
        UnitFrame.DebuffIcons[Index] = Icon
    end
end

function RaidDebuffs:Layout(UnitFrame)
    local Settings = UnitFrame.Settings
    for Index, Icon in ipairs(UnitFrame.DebuffIcons) do
        Icon:ClearAllPoints()
        Icon:SetSize(Settings.AuraSize, Settings.AuraSize)
        Icon:SetFrameLevel(UnitFrame.HealthBar:GetFrameLevel() + ICON_LEVEL_OFFSET)
        Icon:SetPoint("BOTTOMRIGHT", UnitFrame, "BOTTOMRIGHT", -2 - (Index - 1) * (Settings.AuraSize + ICON_GAP), 2)
    end
end

-- Goes through the shared aura code, which copes with the game refusing aura reads in
-- combat: the icons already shown are kept and only ended or newly gained ones change.
function RaidDebuffs:Update(UnitFrame, Event, _, UpdateInfo)
    UnitFrame.PendingAdded = nil
    if Event == "UNIT_AURA" then
        pcall(MUF.Auras.NoteChanges, UnitFrame, UpdateInfo)
    end
    MUF.Auras.UpdateGroup(UnitFrame, UnitFrame.DebuffIcons, "HARMFUL", UnitFrame.Settings.ShowDebuffs == true)
end
