local AddonName, MUF = ...

local COLUMN_RIGHT = 250

local function BuildCastBarTab(Content)
    local Widgets = MUF.Widgets
    local Created = {}
    local Stack = Widgets.CreateSectionStack(Content)

    local function GetSetting(Field)
        return function()
            return MUF.DB.PlayerCastBar[Field]
        end
    end

    local function SetSetting(Field)
        return function(Value)
            MUF.DB.PlayerCastBar[Field] = Value
            if MUF.PlayerCastBar.Holder ~= nil then
                MUF.PlayerCastBar:ApplyPosition()
            end
        end
    end

    local function AddCheckbox(Parent, Text, Field, OffsetY)
        table.insert(Created, Widgets.CreateCheckbox(Parent, Text, 0, OffsetY, GetSetting(Field), SetSetting(Field)))
    end

    local function AddSlider(Parent, Text, Field, Minimum, Maximum, Step, OffsetX, OffsetY)
        table.insert(Created, Widgets.CreateSlider(Parent, Text, OffsetX, OffsetY, Minimum, Maximum, Step, GetSetting(Field), SetSetting(Field)))
    end

    local General = Stack:AddSection("General", 168)
    table.insert(Created, Widgets.CreateCheckbox(General, "Enabled (needs /reload)", 0, 0,
        GetSetting("Enabled"),
        function(Value)
            MUF.DB.PlayerCastBar.Enabled = Value
            MUF:Print("Type /reload for this to take effect.")
        end))
    AddCheckbox(General, "Show spell icon", "ShowIcon", -28)
    AddCheckbox(General, "Show spark", "ShowSpark", -56)
    AddCheckbox(General, "Show time (0.6/3.0)", "ShowTime", -84)
    AddCheckbox(General, "Show spell target", "ShowTarget", -112)
    AddCheckbox(General, "Show latency zone (red)", "ShowLatency", -140)

    local Size = Stack:AddSection("Size", 88)
    AddSlider(Size, "Width", "Width", 100, 600, 1, 0, 0)
    AddSlider(Size, "Height", "Height", 10, 50, 1, 0, -44)
    AddSlider(Size, "Scale", "Scale", 0.5, 2, 0.05, COLUMN_RIGHT, 0)
    AddSlider(Size, "Font size", "FontSize", 8, 20, 1, COLUMN_RIGHT, -44)

    local Preview = Stack:AddSection("Preview", 30)
    Widgets.CreateButton(Preview, "Preview cast", 0, 0, 120, function()
        MUF.PlayerCastBar:Preview()
    end)

    return Created
end

MUF:RegisterConfigTab("Cast Bar", BuildCastBarTab)
