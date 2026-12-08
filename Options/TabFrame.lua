local AddonName, MUF = ...

local TEXT_MODES =
{
    { Value = "CURRENT_MAX", Text = "Current / Max" },
    { Value = "CURRENT", Text = "Current" },
    { Value = "PERCENT", Text = "Percent" },
    { Value = "NONE", Text = "None" },
}

local COLUMN_RIGHT = 250

local FRAME_TABS =
{
    { Key = "Player", Title = "Player" },
    { Key = "Pet", Title = "Pet" },
    { Key = "Target", Title = "Target" },
    { Key = "TargetTarget", Title = "Target's Target" },
    { Key = "Focus", Title = "Focus" },
    { Key = "Party", Title = "Party", IsParty = true },
}

local function BuildFrameTab(Content, Key, IsParty)
    local Widgets = MUF.Widgets
    local Created = {}
    local Stack = Widgets.CreateSectionStack(Content)

    local function GetSetting(Field)
        return function()
            return MUF.DB.Frames[Key][Field]
        end
    end

    local function SetSetting(Field)
        return function(Value)
            MUF.DB.Frames[Key][Field] = Value
            MUF:ApplyFrameSettings(Key)
        end
    end

    local function AddCheckbox(Parent, Text, Field, OffsetX, OffsetY)
        table.insert(Created, Widgets.CreateCheckbox(Parent, Text, OffsetX, OffsetY, GetSetting(Field), SetSetting(Field)))
    end

    local function AddSlider(Parent, Text, Field, Minimum, Maximum, Step, OffsetX, OffsetY)
        table.insert(Created, Widgets.CreateSlider(Parent, Text, OffsetX, OffsetY, Minimum, Maximum, Step, GetSetting(Field), SetSetting(Field)))
    end

    local function AddCycle(Parent, Text, Field, Options, OffsetX, OffsetY)
        table.insert(Created, Widgets.CreateCycle(Parent, Text, OffsetX, OffsetY, Options, GetSetting(Field), SetSetting(Field)))
    end

    local Display = Stack:AddSection("Display", 196)
    table.insert(Created, Widgets.CreateCheckbox(Display, "Enabled (needs /reload)", 0, 0,
        GetSetting("Enabled"),
        function(Value)
            MUF.DB.Frames[Key].Enabled = Value
            MUF:Print("Type /reload for this to take effect.")
        end))
    AddCheckbox(Display, "Show portrait", "ShowPortrait", 0, -28)
    AddCheckbox(Display, "3D portrait", "Portrait3D", 16, -56)
    AddCheckbox(Display, "Show power bar", "ShowPower", 0, -84)
    AddCheckbox(Display, "Show cast bar", "ShowCastBar", 0, -112)
    AddCheckbox(Display, "Show heal prediction", "ShowHealPrediction", 0, -140)
    AddCheckbox(Display, "Show spell mana cost", "ShowPowerPrediction", 0, -168)
    AddCheckbox(Display, "Show heal over time", "ShowHotPrediction", COLUMN_RIGHT, -140)
    AddCheckbox(Display, "Debuff color outline", "ShowDispelHighlight", COLUMN_RIGHT, -168)
    AddCycle(Display, "Health text", "HealthText", TEXT_MODES, COLUMN_RIGHT, 0)
    AddCycle(Display, "Power text", "PowerText", TEXT_MODES, COLUMN_RIGHT, -30)
    if Key == "Player" then
        AddCheckbox(Display, "Show druid mana bar", "ShowManaBar", COLUMN_RIGHT, -84)
    end
    if Key == "Target" then
        table.insert(Created, Widgets.CreateCheckbox(Display, "Show combo points", COLUMN_RIGHT, -84,
            function()
                return MUF.DB.Frames.Target.ShowComboPoints ~= false
            end,
            function(Value)
                MUF.DB.Frames.Target.ShowComboPoints = Value
                MUF.ComboPoints:Update()
                MUF:ApplyFrameSettings("Target")
                MUF.BlizzardAuras:Place()
            end))
    end

    local Placement = Stack:AddSection("Buff and Debuff Position", 88)
    AddSlider(Placement, "Buffs left/right", "BuffOffsetX", -300, 300, 1, 0, 0)
    AddSlider(Placement, "Buffs up/down", "BuffOffsetY", -300, 300, 1, COLUMN_RIGHT, 0)
    AddSlider(Placement, "Debuffs left/right", "DebuffOffsetX", -300, 300, 1, 0, -44)
    AddSlider(Placement, "Debuffs up/down", "DebuffOffsetY", -300, 300, 1, COLUMN_RIGHT, -44)

    local Auras = Stack:AddSection("Buffs and Debuffs", 196)
    AddCheckbox(Auras, "Short buffs only (hide long buffs)", "HideLongBuffs", 0, -168)
    AddSlider(Auras, "Short buff limit (minutes)", "MaxBuffMinutes", 1, 60, 1, COLUMN_RIGHT, -128)
    AddCheckbox(Auras, "Show buffs", "ShowBuffs", 0, 0)
    AddCheckbox(Auras, "Show debuffs", "ShowDebuffs", 0, -28)
    AddCheckbox(Auras, "Only my buffs", "OnlyMyBuffs", 0, -56)
    AddCheckbox(Auras, "Only my debuffs", "OnlyMyDebuffs", 0, -84)
    AddCheckbox(Auras, "Dispellable buffs only", "OnlyDispellableBuffs", 0, -112)
    AddCheckbox(Auras, "Debuff type border colors", "DebuffTypeBorder", 0, -140)
    AddCycle(Auras, "Aura sort", "AuraSort", MUF.AuraFilters.SortModes, COLUMN_RIGHT, 0)
    AddSlider(Auras, "Aura icon size", "AuraSize", 10, 32, 1, COLUMN_RIGHT, -40)
    AddSlider(Auras, "Max auras", "MaxAuras", 1, 40, 1, COLUMN_RIGHT, -84)

    local Size = Stack:AddSection("Size", 88)
    AddSlider(Size, "Scale", "Scale", 0.5, 2, 0.05, 0, 0)
    AddSlider(Size, "Opacity", "Alpha", 0.2, 1, 0.05, COLUMN_RIGHT, 0)
    AddSlider(Size, "Width", "Width", 100, 320, 5, 0, -44)

    if IsParty == true then
        AddSlider(Size, "Spacing between members", "Spacing", 0, 150, 1, COLUMN_RIGHT, -44)
        local Party = Stack:AddSection("Party Options", 84)
        AddCheckbox(Party, "Fade when out of range", "RangeFade", 0, 0)
        AddCheckbox(Party, "Show myself in party", "ShowPlayer", COLUMN_RIGHT, 0)
        AddCheckbox(Party, "Show party pets", "ShowPartyPets", 0, -28)
        AddCheckbox(Party, "Show party targets", "ShowPartyTargets", 0, -56)
        AddCheckbox(Party, "Tanks first, then healers", "TanksFirst", COLUMN_RIGHT, -28)
    end

    return Created
end

for _, TabInfo in ipairs(FRAME_TABS) do
    MUF:RegisterConfigTab(TabInfo.Title, function(Content)
        return BuildFrameTab(Content, TabInfo.Key, TabInfo.IsParty == true)
    end)
end
