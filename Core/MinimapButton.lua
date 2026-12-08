local AddonName, MUF = ...

local MinimapButton = {}
MUF.MinimapButton = MinimapButton

local BUTTON_SIZE = 31
local DEFAULT_ANGLE = 225
local ICON_TEXTURE = "Interface\\Icons\\INV_Misc_Gear_01"

function MinimapButton:GetAngle()
    if MyUnitFramesDB.MinimapAngle == nil then
        MyUnitFramesDB.MinimapAngle = DEFAULT_ANGLE
    end
    return MyUnitFramesDB.MinimapAngle
end

function MinimapButton:UpdatePosition()
    local Angle = math.rad(self:GetAngle())
    local Radius = (Minimap:GetWidth() / 2) + 5
    local DirectionX = math.cos(Angle)
    local DirectionY = math.sin(Angle)
    if GetMinimapShape ~= nil and GetMinimapShape() == "SQUARE" then
        local Longest = math.max(math.abs(DirectionX), math.abs(DirectionY))
        DirectionX = DirectionX / Longest
        DirectionY = DirectionY / Longest
    end
    self.Button:ClearAllPoints()
    self.Button:SetPoint("CENTER", Minimap, "CENTER", DirectionX * Radius, DirectionY * Radius)
end

function MinimapButton:UpdateFromCursor()
    local CenterX, CenterY = Minimap:GetCenter()
    local Scale = Minimap:GetEffectiveScale()
    local CursorX, CursorY = GetCursorPosition()
    local DeltaX = (CursorX / Scale) - CenterX
    local DeltaY = (CursorY / Scale) - CenterY
    MyUnitFramesDB.MinimapAngle = math.deg(math.atan2(DeltaY, DeltaX))
    self:UpdatePosition()
end

function MinimapButton:Create()
    local Button = CreateFrame("Button", "MyUnitFramesMinimapButton", Minimap)
    Button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    Button:SetFrameStrata("MEDIUM")
    Button:SetFrameLevel(8)
    Button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Button:RegisterForDrag("LeftButton")
    Button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local Icon = Button:CreateTexture(nil, "ARTWORK")
    Icon:SetSize(20, 20)
    Icon:SetPoint("CENTER", 0, 0)
    Icon:SetTexture(ICON_TEXTURE)
    Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local Border = Button:CreateTexture(nil, "OVERLAY")
    Border:SetSize(54, 54)
    Border:SetPoint("TOPLEFT", 0, 0)
    Border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    Button:SetScript("OnClick", function(_, MouseButton)
        if MouseButton == "RightButton" then
            MUF:SetLocked(MUF.DB.Locked == false)
            return
        end
        MUF.ConfigWindow:Toggle()
    end)
    Button:SetScript("OnDragStart", function(Self)
        Self:SetScript("OnUpdate", function()
            MinimapButton:UpdateFromCursor()
        end)
    end)
    Button:SetScript("OnDragStop", function(Self)
        Self:SetScript("OnUpdate", nil)
    end)
    Button:SetScript("OnEnter", function(Self)
        GameTooltip:SetOwner(Self, "ANCHOR_LEFT")
        GameTooltip:SetText("Healo Frameos")
        GameTooltip:AddLine("Click: open options", 1, 1, 1)
        GameTooltip:AddLine("Right-click: move / lock UI", 1, 1, 1)
        GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
        GameTooltip:Show()
    end)
    Button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.Button = Button
    self:UpdatePosition()
end

MUF:RegisterEvent("PLAYER_LOGIN", function()
    MinimapButton:Create()
end)
