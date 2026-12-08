local AddonName, MUF = ...

local RaidInfo = {}
MUF.RaidInfo = RaidInfo

RaidInfo.Events = { "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_HEALTH", "UNIT_MAXHEALTH" }
RaidInfo.GlobalEvents = { "PLAYER_ROLES_ASSIGNED", "GROUP_ROSTER_UPDATE", "RAID_TARGET_UPDATE" }

local ROLE_ICON_SIZE = 12
local DEAD_BAR_COLOR = 0.25
local TEXT_LEVEL_OFFSET = 3

local ROLE_TEX_COORDS =
{
    TANK = { 0, 19 / 64, 22 / 64, 41 / 64 },
    HEALER = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
    DAMAGER = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}
RaidInfo.RoleTexCoords = ROLE_TEX_COORDS

function RaidInfo:Create(UnitFrame)
    -- Texts and icons sit on their own layer above the heal prediction overlays.
    local TextLayer = CreateFrame("Frame", nil, UnitFrame.HealthBar)
    TextLayer:SetAllPoints(UnitFrame.HealthBar)
    TextLayer:SetFrameLevel(UnitFrame.HealthBar:GetFrameLevel() + TEXT_LEVEL_OFFSET)
    UnitFrame.TextLayer = TextLayer

    UnitFrame.NameText = TextLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UnitFrame.NameText:SetPoint("CENTER", 0, 3)
    UnitFrame.NameText:SetJustifyH("CENTER")
    UnitFrame.NameText:SetWordWrap(false)

    UnitFrame.StatusText = TextLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UnitFrame.StatusText:SetPoint("CENTER", 0, -7)
    UnitFrame.StatusText:SetFont(UnitFrame.StatusText:GetFont(), 9)

    UnitFrame.RoleIcon = TextLayer:CreateTexture(nil, "OVERLAY")
    UnitFrame.RoleIcon:SetSize(ROLE_ICON_SIZE, ROLE_ICON_SIZE)
    UnitFrame.RoleIcon:SetPoint("TOPLEFT", 1, -1)
    UnitFrame.RoleIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")

    UnitFrame.RaidIcon = TextLayer:CreateTexture(nil, "OVERLAY")
    UnitFrame.RaidIcon:SetSize(12, 12)
    UnitFrame.RaidIcon:SetPoint("TOPRIGHT", -1, -1)
    UnitFrame.RaidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
end

function RaidInfo:Layout(UnitFrame)
    UnitFrame.NameText:SetWidth(UnitFrame.Settings.Width - 8)
end

function RaidInfo.GetRole(Unit)
    if UnitGroupRolesAssigned == nil then
        return "NONE"
    end
    local Success, Role = pcall(UnitGroupRolesAssigned, Unit)
    if Success == false or Role == nil then
        return "NONE"
    end
    return Role
end

function RaidInfo:Update(UnitFrame)
    local Unit = UnitFrame.Unit

    UnitFrame.NameText:SetText(UnitName(Unit))

    local Coords = ROLE_TEX_COORDS[RaidInfo.GetRole(Unit)]
    if Coords ~= nil then
        UnitFrame.RoleIcon:SetTexCoord(Coords[1], Coords[2], Coords[3], Coords[4])
        UnitFrame.RoleIcon:Show()
    else
        UnitFrame.RoleIcon:Hide()
    end

    local RaidIndex = GetRaidTargetIndex(Unit)
    if RaidIndex ~= nil then
        SetRaidTargetIconTexture(UnitFrame.RaidIcon, RaidIndex)
        UnitFrame.RaidIcon:Show()
    else
        UnitFrame.RaidIcon:Hide()
    end

    if UnitIsConnected(Unit) == false then
        UnitFrame.StatusText:SetText("Offline")
        return
    end
    if UnitIsDeadOrGhost(Unit) == true then
        UnitFrame.HealthBar:SetStatusBarColor(DEAD_BAR_COLOR, DEAD_BAR_COLOR, DEAD_BAR_COLOR)
        UnitFrame.StatusText:SetText("Dead")
        return
    end
    UnitFrame.StatusText:SetText("")
end
