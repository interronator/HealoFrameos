local AddonName, MUF = ...

local MoverGrid = {}
MUF.MoverGrid = MoverGrid

MoverGrid.Lines = {}
MoverGrid.Driver = CreateFrame("Frame")

function MoverGrid:GetFrame()
    if self.Frame ~= nil then
        return self.Frame
    end
    self.Frame = CreateFrame("Frame", nil, UIParent)
    self.Frame:SetAllPoints(UIParent)
    self.Frame:SetFrameStrata("DIALOG")
    self.Frame:SetFrameLevel(1)
    self.Frame:Hide()
    return self.Frame
end

function MoverGrid:GetLine(Index)
    if self.Lines[Index] == nil then
        self.Lines[Index] = self:GetFrame():CreateTexture(nil, "BACKGROUND")
    end
    return self.Lines[Index]
end

function MoverGrid:IsActive()
    return MUF.DB.Locked == false and MUF.DB.Grid.Enabled == true
end

function MoverGrid:Rebuild()
    local Parent = self:GetFrame()
    local Size = MUF.DB.Grid.Size
    local Width = UIParent:GetWidth()
    local Height = UIParent:GetHeight()
    local Used = 0

    local function Place(Horizontal, Position, IsCenter)
        Used = Used + 1
        local Line = self:GetLine(Used)
        Line:ClearAllPoints()
        if IsCenter == true then
            Line:SetColorTexture(1, 0.3, 0.3, 0.6)
        else
            Line:SetColorTexture(1, 1, 1, 0.15)
        end
        if Horizontal == true then
            Line:SetPoint("LEFT", Parent, "BOTTOMLEFT", 0, Position)
            Line:SetPoint("RIGHT", Parent, "BOTTOMRIGHT", 0, Position)
            Line:SetHeight(1)
        else
            Line:SetPoint("TOP", Parent, "TOPLEFT", Position, 0)
            Line:SetPoint("BOTTOM", Parent, "BOTTOMLEFT", Position, 0)
            Line:SetWidth(1)
        end
        Line:Show()
    end

    Place(false, Width / 2, true)
    Place(true, Height / 2, true)
    for Offset = Size, Width / 2, Size do
        Place(false, Width / 2 + Offset, false)
        Place(false, Width / 2 - Offset, false)
    end
    for Offset = Size, Height / 2, Size do
        Place(true, Height / 2 + Offset, false)
        Place(true, Height / 2 - Offset, false)
    end
    for Index = Used + 1, #self.Lines do
        self.Lines[Index]:Hide()
    end
end

function MoverGrid:Refresh()
    if self:IsActive() == false then
        if self.Frame ~= nil then
            self.Frame:Hide()
        end
        return
    end
    self:Rebuild()
    self.Frame:Show()
end

function MoverGrid:SnapOrigin(Value)
    local Size = MUF.DB.Grid.Size
    return math.floor(Value / Size + 0.5) * Size
end

function MoverGrid:BeginDrag(Target)
    local Point, Relative, RelativePoint, OffsetX, OffsetY = Target:GetPoint()
    local Scale = UIParent:GetEffectiveScale()
    local CursorX, CursorY = GetCursorPosition()
    self.Drag =
    {
        Target = Target,
        Point = Point,
        RelativePoint = RelativePoint,
        OffsetX = OffsetX,
        OffsetY = OffsetY,
        StartCursorX = CursorX / Scale,
        StartCursorY = CursorY / Scale,
        StartLeft = Target:GetLeft() * Target:GetScale(),
        StartTop = Target:GetTop() * Target:GetScale(),
    }
    self.Driver:SetScript("OnUpdate", function()
        self:UpdateDrag()
    end)
end

function MoverGrid:UpdateDrag()
    local Drag = self.Drag
    if Drag == nil then
        return
    end
    local Scale = UIParent:GetEffectiveScale()
    local CursorX, CursorY = GetCursorPosition()
    local DeltaX = CursorX / Scale - Drag.StartCursorX
    local DeltaY = CursorY / Scale - Drag.StartCursorY
    if MUF.DB.Grid.Enabled == true then
        DeltaX = self:SnapOrigin(Drag.StartLeft + DeltaX) - Drag.StartLeft
        DeltaY = self:SnapOrigin(Drag.StartTop + DeltaY) - Drag.StartTop
    end
    local TargetScale = Drag.Target:GetScale()
    Drag.Target:ClearAllPoints()
    Drag.Target:SetPoint(Drag.Point, UIParent, Drag.RelativePoint, Drag.OffsetX + DeltaX / TargetScale, Drag.OffsetY + DeltaY / TargetScale)
end

function MoverGrid:EndDrag()
    local Drag = self.Drag
    if Drag == nil then
        return nil
    end
    self:UpdateDrag()
    self.Drag = nil
    self.Driver:SetScript("OnUpdate", nil)
    local Point, _, RelativePoint, OffsetX, OffsetY = Drag.Target:GetPoint()
    return { Point, RelativePoint, OffsetX, OffsetY }
end

function MoverGrid:SetEnabled(Enabled)
    MUF.DB.Grid.Enabled = Enabled
    self:Refresh()
end

function MoverGrid:SetSize(Size)
    MUF.DB.Grid.Size = Size
    self:Refresh()
end
