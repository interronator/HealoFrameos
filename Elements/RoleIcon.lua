local AddonName, MUF = ...

local RoleIcon = {}
MUF.RoleIcon = RoleIcon

RoleIcon.GlobalEvents = { "PLAYER_ROLES_ASSIGNED", "GROUP_ROSTER_UPDATE" }

local ICON_SIZE = 14
local ICON_GAP = 2
local EDGE_PADDING = 4

function RoleIcon:IsActive(UnitFrame)
    return UnitFrame.Key == "Party"
end

function RoleIcon:Create(UnitFrame)
    if self:IsActive(UnitFrame) == false then
        return
    end
    UnitFrame.RoleIcon = UnitFrame.NameBar:CreateTexture(nil, "OVERLAY", nil, 2)
    UnitFrame.RoleIcon:SetSize(ICON_SIZE, ICON_SIZE)
    UnitFrame.RoleIcon:SetTexture("Interface\LFGFrame\UI-LFG-ICON-PORTRAITROLES")
    UnitFrame.RoleIcon:Hide()
end

function RoleIcon:Layout(UnitFrame)
    if self:IsActive(UnitFrame) == false then
        return
    end
    self:Anchor(UnitFrame)
end

-- Centered names are re-anchored to auto-size to their text, so the icon can sit right against the name's left edge.
function RoleIcon:Anchor(UnitFrame)
    local Icon = UnitFrame.RoleIcon
    local NameText = UnitFrame.NameText
    local NameBar = UnitFrame.NameBar
    local HasRole = Icon:IsShown()
    local Centered = NameText:GetJustifyH() == "CENTER"

    Icon:ClearAllPoints()
    if Centered == true then
        NameText:ClearAllPoints()
        NameText:SetWidth(0)
        local Shift = 0
        if HasRole == true then
            Shift = (ICON_SIZE + ICON_GAP) / 2
        end
        NameText:SetPoint("CENTER", NameBar, "CENTER", Shift, 0)
        Icon:SetPoint("RIGHT", NameText, "LEFT", -ICON_GAP, 0)
        return
    end

    Icon:SetPoint("LEFT", NameBar, "LEFT", EDGE_PADDING, 0)
    if HasRole == true then
        NameText:SetPoint("LEFT", Icon, "RIGHT", ICON_GAP, 0)
        return
    end
    NameText:SetPoint("LEFT", NameBar, "LEFT", EDGE_PADDING, 0)
end

function RoleIcon:Update(UnitFrame)
    if self:IsActive(UnitFrame) == false then
        return
    end
    local Role = MUF.RaidInfo.GetRole(UnitFrame.Unit)
    local Coords = nil
    if MUF.IsSecret(Role) == false then
        Coords = MUF.RaidInfo.RoleTexCoords[Role]
    end
    local Icon = UnitFrame.RoleIcon
    if Coords == nil then
        if Icon:IsShown() == true then
            Icon:Hide()
            self:Anchor(UnitFrame)
        end
        return
    end
    Icon:SetTexCoord(Coords[1], Coords[2], Coords[3], Coords[4])
    if Icon:IsShown() == false then
        Icon:Show()
        self:Anchor(UnitFrame)
    end
end
