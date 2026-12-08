local AddonName, MUF = ...

local ROW_STEP = 40
local COLUMN_RIGHT = 250

local function BuildActionBarsTab(Content)
    local Widgets = MUF.Widgets
    local Created = {}
    local Stack = Widgets.CreateSectionStack(Content)

    local function GetSetting(Field)
        return function()
            return MUF.DB.ActionBars[Field]
        end
    end

    local function SetSetting(Field)
        return function(Value)
            MUF.DB.ActionBars[Field] = Value
            MUF.ActionBars:Apply()
        end
    end

    local function AddSlider(Parent, Text, Field, Minimum, Maximum, Step, OffsetX, OffsetY)
        table.insert(Created, Widgets.CreateSlider(Parent, Text, OffsetX, OffsetY, Minimum, Maximum, Step, GetSetting(Field), SetSetting(Field)))
    end

    local General = Stack:AddSection("General", 52)
    table.insert(Created, Widgets.CreateCheckbox(General, "Enabled (needs /reload)", 0, 0,
        GetSetting("Enabled"),
        function(Value)
            MUF.DB.ActionBars.Enabled = Value
            MUF:Print("Type /reload for this to take effect.")
        end))
    table.insert(Created, Widgets.CreateCheckbox(General, "Show Blizzard art on main bar", 0, -28, GetSetting("ShowMainArt"), SetSetting("ShowMainArt")))

    local Rainbow = Stack:AddSection("Rainbow outline", 88)
    table.insert(Created, Widgets.CreateCheckbox(Rainbow, "Rainbow button outline", 0, 0, GetSetting("RainbowEnabled"), SetSetting("RainbowEnabled")))
    AddSlider(Rainbow, "Speed", "RainbowSpeed", 0.05, 2, 0.05, 0, -40)

    local Layout = Stack:AddSection("Layout", 88)
    AddSlider(Layout, "Button size", "ButtonSize", 20, 48, 1, 0, 0)
    AddSlider(Layout, "Scale", "Scale", 0.5, 2, 0.05, COLUMN_RIGHT, 0)
    AddSlider(Layout, "Horizontal spacing", "SpacingX", 0, 40, 1, 0, -44)
    AddSlider(Layout, "Row spacing", "SpacingY", 0, 30, 1, COLUMN_RIGHT, -44)

    local Stance = Stack:AddSection("Stance bar", 132)
    local function GetStance(Field)
        return function()
            return MUF.DB.StanceBar[Field]
        end
    end
    local function SetStance(Field)
        return function(Value)
            MUF.DB.StanceBar[Field] = Value
            MUF.StanceBar:Apply()
        end
    end
    table.insert(Created, Widgets.CreateCheckbox(Stance, "Own stance bar (needs /reload)", 0, 0,
        GetStance("Enabled"),
        function(Value)
            MUF.DB.StanceBar.Enabled = Value
            MUF:Print("Type /reload for this to take effect.")
        end))
    table.insert(Created, Widgets.CreateSlider(Stance, "Button size", 0, -40, 20, 48, 1, GetStance("ButtonSize"), SetStance("ButtonSize")))
    table.insert(Created, Widgets.CreateSlider(Stance, "Scale", COLUMN_RIGHT, -40, 0.5, 2, 0.05, GetStance("Scale"), SetStance("Scale")))
    table.insert(Created, Widgets.CreateSlider(Stance, "Spacing", 0, -84, 0, 20, 1, GetStance("Spacing"), SetStance("Spacing")))

    local RowCount = #MUF.DB.ActionBars.Rows
    local Rows = Stack:AddSection("Rows (top to bottom)", RowCount * ROW_STEP)
    for RowIndex = 1, RowCount do
        local OffsetY = -(RowIndex - 1) * ROW_STEP
        local function GetRow()
            return MUF.DB.ActionBars.Rows[RowIndex]
        end
        table.insert(Created, Widgets.CreateCycle(Rows, "Row " .. RowIndex, 0, OffsetY, MUF.ActionBars.BarChoices,
            function()
                return GetRow().Bar
            end,
            function(Value)
                GetRow().Bar = Value
                MUF.ActionBars:Apply()
            end))
        table.insert(Created, Widgets.CreateSlider(Rows, "Buttons in row " .. RowIndex, COLUMN_RIGHT, OffsetY + 6, 1, 12, 1,
            function()
                return GetRow().Count
            end,
            function(Value)
                GetRow().Count = Value
                MUF.ActionBars:Apply()
            end))
    end

    return Created
end

MUF:RegisterConfigTab("Action Bars", BuildActionBarsTab)
