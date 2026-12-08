local AddonName, MUF = ...

local COLUMN_RIGHT = 250

local function BuildUnitTooltipTab(Content)
    local Widgets = MUF.Widgets
    local Created = {}
    local Stack = Widgets.CreateSectionStack(Content)

    local function GetSetting(Field)
        return function()
            return MUF.DB.UnitTooltip[Field]
        end
    end

    local function SetSetting(Field)
        return function(Value)
            MUF.DB.UnitTooltip[Field] = Value
            if MUF.UnitTooltip.Holder ~= nil then
                MUF.UnitTooltip:ApplyPosition()
                MUF.UnitTooltip:Refresh()
            end
        end
    end

    local function AddCheckbox(Parent, Text, Field, OffsetX, OffsetY)
        table.insert(Created, Widgets.CreateCheckbox(Parent, Text, OffsetX, OffsetY, GetSetting(Field), SetSetting(Field)))
    end

    local General = Stack:AddSection("General", 88)
    AddCheckbox(General, "Use custom tooltip", "Enabled", 0, 0)
    AddCheckbox(General, "Show guild", "ShowGuild", 0, -28)
    AddCheckbox(General, "Show PvP flag", "ShowPvP", 0, -56)
    AddCheckbox(General, "Show unit's target", "ShowTarget", COLUMN_RIGHT, 0)
    AddCheckbox(General, "Show health bar", "ShowHealth", COLUMN_RIGHT, -28)

    local Size = Stack:AddSection("Size", 44)
    table.insert(Created, Widgets.CreateSlider(Size, "Scale", 0, 0, 0.5, 2, 0.05, GetSetting("Scale"), SetSetting("Scale")))

    return Created
end

MUF:RegisterConfigTab("Tooltip", BuildUnitTooltipTab)
