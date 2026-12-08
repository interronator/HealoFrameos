local AddonName, MUF = ...

MUF:RegisterConfigTab("Floating Text", function(Content)
    local Widgets = MUF.Widgets
    local Created = {}
    local Stack = Widgets.CreateSectionStack(Content)

    local function GetSetting(Field)
        return function()
            return MUF.DB.FloatingText[Field]
        end
    end

    local function SetSetting(Field)
        return function(Value)
            MUF.DB.FloatingText[Field] = Value
            if MUF.FloatingText.Driver ~= nil then
                MUF.FloatingText:ApplySettings()
            end
        end
    end

    local General = Stack:AddSection("General", 52)
    table.insert(Created, Widgets.CreateCheckbox(General, "Enabled (needs /reload)", 0, 0,
        GetSetting("Enabled"),
        function(Value)
            MUF.DB.FloatingText.Enabled = Value
            MUF:Print("Type /reload for this to take effect.")
        end))
    table.insert(Created, Widgets.CreateCheckbox(General, "Show spell icons on damage", 0, -28, GetSetting("ShowIcons"), SetSetting("ShowIcons")))

    local Animation = Stack:AddSection("Size and Motion", 132)
    table.insert(Created, Widgets.CreateSlider(Animation, "Arc curve width (0 = straight)", 0, -88, 0, 120, 5, GetSetting("CurveWidth"), SetSetting("CurveWidth")))
    table.insert(Created, Widgets.CreateSlider(Animation, "Font size", 0, 0, 10, 40, 1, GetSetting("FontSize"), SetSetting("FontSize")))
    table.insert(Created, Widgets.CreateSlider(Animation, "Scale", 250, 0, 0.5, 2, 0.05, GetSetting("Scale"), SetSetting("Scale")))
    table.insert(Created, Widgets.CreateSlider(Animation, "Float speed", 0, -44, 10, 120, 5, GetSetting("Speed"), SetSetting("Speed")))
    table.insert(Created, Widgets.CreateSlider(Animation, "Duration (sec)", 250, -44, 0.5, 5, 0.1, GetSetting("Duration"), SetSetting("Duration")))

    local Preview = Stack:AddSection("Preview", 70)
    table.insert(Created, Widgets.CreateButton(Preview, "Preview", 0, 0, 120, function()
        MUF.FloatingText:Preview()
    end))
    local Hint = Widgets.CreateLabel(Preview, "Left: healing you receive. Right: damage you take. Use Edit Mode to reposition.", 0, -34)
    Hint:SetWidth(460)
    Hint:SetJustifyH("LEFT")

    return Created
end)
