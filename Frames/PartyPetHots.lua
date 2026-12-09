local AddonName, MUF = ...

local PartyPetHots = {}
MUF.PartyPetHots = PartyPetHots

local MAX_ICONS = 4
local ICON_SIZE = 16
local ICON_GAP = 1
local ICON_SIDE_GAP = 2
-- The fixed gap the aura code leaves between a frame and its first icon row.
local AURA_TOP_GAP = 2
local TEXT_LEVEL_OFFSET = 3

local UNIT_EVENTS = { "UNIT_AURA", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" }
local GLOBAL_EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
local FORWARDED_EVENTS = { UNIT_MAXHEALTH = true }
for _, Event in ipairs(UNIT_EVENTS) do
    FORWARDED_EVENTS[Event] = true
end
for _, Event in ipairs(GLOBAL_EVENTS) do
    FORWARDED_EVENTS[Event] = true
end

-- A pet frame follows the party settings, except that it only shows my own buffs in one
-- short row beside the frame.
function PartyPetHots.CreateSettings()
    local Settings =
    {
        ShowDebuffs = false,
        OnlyMyBuffs = true,
        MaxAuras = MAX_ICONS,
        AuraSize = ICON_SIZE,
        AuraSort = "DEFAULT",
        Width = MAX_ICONS * (ICON_SIZE + ICON_GAP),
        BuffOffsetX = 0,
        BuffOffsetY = 0,
    }
    return setmetatable(Settings,
    {
        __index = function(_, Key)
            return MUF.DB.Frames.Party[Key]
        end,
    })
end

function PartyPetHots:Attach(Mini)
    Mini.ShowsHots = true
    Mini.Key = "PartyPet"
    Mini.Settings = PartyPetHots.CreateSettings()

    MUF.HealPrediction:Create(Mini)
    MUF.HotPrediction:Create(Mini)
    MUF.Auras:Create(Mini)

    local TextHolder = CreateFrame("Frame", nil, Mini.HealthBar)
    TextHolder:SetAllPoints()
    TextHolder:SetFrameLevel(Mini.HealthBar:GetFrameLevel() + TEXT_LEVEL_OFFSET)
    Mini.NameText:SetParent(TextHolder)

    for _, Event in ipairs(UNIT_EVENTS) do
        pcall(Mini.RegisterUnitEvent, Mini, Event, Mini.Unit)
    end
    for _, Event in ipairs(GLOBAL_EVENTS) do
        Mini:RegisterEvent(Event)
    end
    self:Layout(Mini)
end

-- The aura code places icons under a frame from these offsets, so they are set to put
-- the row to the right of the pet frame, centered on it, instead.
function PartyPetHots:Layout(Mini)
    local Settings = Mini.Settings
    Settings.BuffOffsetX = Mini:GetWidth() + ICON_SIDE_GAP
    Settings.BuffOffsetY = AURA_TOP_GAP + (Mini:GetHeight() + ICON_SIZE) / 2
    MUF.HealPrediction:Layout(Mini)
    MUF.HotPrediction:Layout(Mini)
    MUF.Auras:Layout(Mini)
end

function PartyPetHots:Update(Mini, Event, ...)
    if UnitExists(Mini.Unit) == false then
        return
    end
    MUF.HealPrediction:Update(Mini)
    MUF.HotPrediction:Update(Mini, Event)
    MUF.Auras:Update(Mini, Event, ...)
end

function PartyPetHots:OnEvent(Mini, Event, ...)
    if Event == "UNIT_PET" then
        Mini.AuraGuids = nil
        self:Update(Mini)
        return
    end
    if FORWARDED_EVENTS[Event] ~= true then
        return
    end
    self:Update(Mini, Event, ...)
end
