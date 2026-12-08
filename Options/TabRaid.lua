local AddonName, MUF = ...

local COLUMN_RIGHT = 250

local function BuildRaidTab(Content)
    local Widgets = MUF.Widgets
    local Created = {}
    local Stack = Widgets.CreateSectionStack(Content)

    local function GetSetting(Field)
        return function()
            return MUF.DB.Frames.Raid[Field]
        end
    end

    local function SetSetting(Field)
        return function(Value)
            MUF.DB.Frames.Raid[Field] = Value
            MUF:ApplyFrameSettings("Raid")
        end
    end

    local function AddCheckbox(Parent, Text, Field, OffsetY)
        table.insert(Created, Widgets.CreateCheckbox(Parent, Text, 0, OffsetY, GetSetting(Field), SetSetting(Field)))
    end

    local function AddSlider(Parent, Text, Field, Minimum, Maximum, Step, OffsetX, OffsetY)
        table.insert(Created, Widgets.CreateSlider(Parent, Text, OffsetX, OffsetY, Minimum, Maximum, Step, GetSetting(Field), SetSetting(Field)))
    end

    local General = Stack:AddSection("General", 220)
    table.insert(Created, Widgets.CreateCheckbox(General, "Enabled (needs /reload)", 0, 0,
        GetSetting("Enabled"),
        function(Value)
            MUF.DB.Frames.Raid.Enabled = Value
            MUF:Print("Type /reload for this to take effect.")
        end))
    AddCheckbox(General, "Show debuffs", "ShowDebuffs", -28)
    AddCheckbox(General, "Fade when out of range", "RangeFade", -56)
    AddCheckbox(General, "Show mana, rage and energy bar", "ShowPowerBar", -84)
    AddCheckbox(General, "Tanks first in each group, then healers", "TanksFirst", -112)
    AddCheckbox(General, "Show heal prediction", "ShowHealPrediction", -140)
    AddCheckbox(General, "Show heal over time", "ShowHotPrediction", -168)
    AddCheckbox(General, "Debuff color outline", "ShowDispelHighlight", -196)

    local Layout = Stack:AddSection("Layout", 214)
    AddSlider(Layout, "Scale", "Scale", 0.5, 2, 0.05, 0, 0)
    AddSlider(Layout, "Opacity", "Alpha", 0.2, 1, 0.05, 0, -44)
    AddSlider(Layout, "Button width", "Width", 50, 140, 1, 0, -88)
    AddSlider(Layout, "Button height", "Height", 20, 60, 1, 0, -132)
    AddSlider(Layout, "Row spacing", "Spacing", 0, 20, 1, COLUMN_RIGHT, 0)
    AddSlider(Layout, "Group spacing", "ColumnSpacing", 0, 40, 1, COLUMN_RIGHT, -44)
    AddSlider(Layout, "Debuff icon size", "AuraSize", 8, 24, 1, COLUMN_RIGHT, -88)
    AddSlider(Layout, "Max debuffs", "MaxAuras", 1, 5, 1, COLUMN_RIGHT, -132)
    AddSlider(Layout, "Power bar height", "PowerBarHeight", 2, 12, 1, 0, -176)

    return Created
end

MUF:RegisterConfigTab("Raid", BuildRaidTab)
