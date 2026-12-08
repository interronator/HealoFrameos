local AddonName, MUF = ...

MUF:RegisterConfigTab("General", function(Content)
    local Widgets = MUF.Widgets
    local Created = {}
    local Stack = Widgets.CreateSectionStack(Content)

    local Movement = Stack:AddSection("Movement", 100)
    table.insert(Created, Widgets.CreateCheckbox(Movement, "Move UI (drag frames; locks in combat)", 0, 0,
        function()
            return MUF.DB.Locked == false
        end,
        function(Value)
            MUF:SetLocked(Value == false)
        end))

    table.insert(Created, Widgets.CreateCheckbox(Movement, "Snap to grid (shows grid while unlocked)", 0, -28,
        function()
            return MUF.DB.Grid.Enabled
        end,
        function(Value)
            MUF.MoverGrid:SetEnabled(Value)
        end))

    table.insert(Created, Widgets.CreateSlider(Movement, "Grid size", 0, -60, 5, 100, 5,
        function()
            return MUF.DB.Grid.Size
        end,
        function(Value)
            MUF.MoverGrid:SetSize(Value)
        end))

    local Appearance = Stack:AddSection("Appearance", 60)
    table.insert(Created, Widgets.CreateCheckbox(Appearance, "Hide Blizzard frames (needs /reload)", 0, 0,
        function()
            return MUF.DB.HideBlizzard
        end,
        function(Value)
            MUF.DB.HideBlizzard = Value
            MUF:Print("Type /reload for this to take effect.")
        end))

    table.insert(Created, Widgets.CreateCycle(Appearance, "Bar texture", 0, -34, MUF.BarTextures,
        function()
            return MUF.DB.BarTexture
        end,
        function(Value)
            MUF.DB.BarTexture = Value
            MUF:ApplyAllSettings()
        end))

    local Characters = Stack:AddSection("Main character", 70)
    local MainCycle = Widgets.CreateCycle(Characters, "Main (all characters use its settings)", 0, 0, MUF:GetMainOptions(),
        function()
            return MUF.PendingMain or MUF:GetMain()
        end,
        function(Value)
            MUF.PendingMain = Value
        end)
    MainCycle:SetWidth(460)
    table.insert(Created, MainCycle)

    table.insert(Created, Widgets.CreateButton(Characters, "Apply main (reloads UI)", 0, -40, 180, function()
        MUF:SetMain(MUF.PendingMain or MUF:GetMain())
    end))

    local Maintenance = Stack:AddSection("Maintenance", 30)
    table.insert(Created, Widgets.CreateButton(Maintenance, "Reload UI", 0, 0, 120, function()
        ReloadUI()
    end))

    table.insert(Created, Widgets.CreateButton(Maintenance, "Reset all settings", 130, 0, 150, function()
        MUF:ResetDatabase()
    end))

    return Created
end)
