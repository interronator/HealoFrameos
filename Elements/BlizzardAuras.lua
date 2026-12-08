local AddonName, MUF = ...

local BlizzardAuras = {}
MUF.BlizzardAuras = BlizzardAuras

local TOP_GAP = 2

function BlizzardAuras:Install(UnitFrame)
    local BlizzardFrame = _G.TargetFrame
    if BlizzardFrame == nil or BlizzardFrame.GetAuraContainer == nil then
        return false
    end
    local Success, Container = pcall(BlizzardFrame.GetAuraContainer, BlizzardFrame)
    if Success == false or Container == nil then
        return false
    end
    self.UnitFrame = UnitFrame
    self.Container = Container
    UnitFrame.BlizzardAuraContainer = Container

    local WaitFrame = CreateFrame("Frame")
    WaitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    WaitFrame:SetScript("OnEvent", function()
        if self.PendingPlace == true then
            self.PendingPlace = false
            self:Place()
        end
    end)

    for _, MethodName in ipairs({ "SetPoint", "ClearAllPoints" }) do
        hooksecurefunc(BlizzardFrame, MethodName, function()
            self:Place()
        end)
    end
    BlizzardFrame:RegisterUnitEvent("UNIT_AURA", "target")
    BlizzardFrame:RegisterEvent("PLAYER_TARGET_CHANGED")

    for _, MethodName in ipairs({ "AnchorAuraContainer", "UpdateAuraContainerAnchors", "ConfigureAuraContainer", "UpdateAuras" }) do
        if BlizzardFrame[MethodName] ~= nil then
            hooksecurefunc(BlizzardFrame, MethodName, function()
                self:Place()
            end)
        end
    end
    for _, MethodName in ipairs({ "SetPoint", "ClearAllPoints", "SetParent" }) do
        if Container[MethodName] ~= nil then
            hooksecurefunc(Container, MethodName, function()
                self:Place()
            end)
        end
    end
    self:Place()
    return true
end

function BlizzardAuras:SetVisible(Visible)
    if self.Visible == Visible or self.Container == nil then
        return
    end
    self.Visible = Visible
    if InCombatLockdown() == true and self:IsProtectedFrame(self.Container) == true then
        self.PendingPlace = true
        return
    end
    self.Container:SetShown(Visible)
end

function BlizzardAuras:IsProtectedFrame(Frame)
    local Protected = Frame:IsProtected()
    return MUF.IsSecret(Protected) == false and Protected == true
end

function BlizzardAuras:GetOffset()
    MUF.DB.BlizzardAuraOffset = MUF.DB.BlizzardAuraOffset or { 0, 0 }
    return MUF.DB.BlizzardAuraOffset[1], MUF.DB.BlizzardAuraOffset[2]
end

function BlizzardAuras:SetOffset(OffsetX, OffsetY)
    MUF.DB.BlizzardAuraOffset = { OffsetX, OffsetY }
    self:Place()
end

function BlizzardAuras:PlaceBlizzardFrame()
    local BlizzardFrame = _G.TargetFrame
    if BlizzardFrame == nil or self.UnitFrame == nil then
        return
    end
    local OffsetX, OffsetY = self:GetOffset()
    OffsetX = OffsetX + (self.AutoX or 0)
    OffsetY = OffsetY + (self.AutoY or 0)
    BlizzardFrame:SetMovable(true)
    BlizzardFrame:SetUserPlaced(false)
    BlizzardFrame:ClearAllPoints()
    BlizzardFrame:SetPoint("TOPLEFT", self.UnitFrame, "TOPLEFT", OffsetX, OffsetY)
end

function BlizzardAuras:MeasureError()
    local UnitFrame = self.UnitFrame
    local UnitScale = UnitFrame:GetEffectiveScale()
    local WantLeft = UnitFrame:GetLeft()
    local WantTop = UnitFrame:GetBottom()
    if WantLeft == nil or WantTop == nil or MUF.IsSecret(WantLeft) == true or MUF.IsSecret(WantTop) == true then
        return nil
    end
    WantLeft = WantLeft * UnitScale
    WantTop = (WantTop - TOP_GAP - MUF.ComboPoints.GetReservedHeight()) * UnitScale

    local FoundLeft, FoundTop
    for _, Child in ipairs({ self.Container:GetChildren() }) do
        local Shown = Child:IsShown()
        local Left, Top = Child:GetLeft(), Child:GetTop()
        if MUF.IsSecret(Shown) == false and Shown == true and Left ~= nil and Top ~= nil and MUF.IsSecret(Left) == false and MUF.IsSecret(Top) == false then
            local Scale = Child:GetEffectiveScale()
            Left, Top = Left * Scale, Top * Scale
            if FoundLeft == nil or Left < FoundLeft then
                FoundLeft = Left
            end
            if FoundTop == nil or Top > FoundTop then
                FoundTop = Top
            end
        end
    end
    if FoundLeft == nil then
        return nil
    end
    return WantLeft - FoundLeft, WantTop - FoundTop
end

function BlizzardAuras:Calibrate(Attempt)
    if self.UnitFrame == nil or self.Container == nil or InCombatLockdown() == true then
        self.Calibrating = false
        return
    end
    local Success, ErrorX, ErrorY = pcall(self.MeasureError, self)
    if Success == false or ErrorX == nil then
        self.Calibrating = false
        return
    end
    if (math.abs(ErrorX) < 1 and math.abs(ErrorY) < 1) or Attempt >= 5 then
        self.Calibrating = false
        return
    end
    local Scale = _G.TargetFrame:GetEffectiveScale()
    self.AutoX = (self.AutoX or 0) + ErrorX / Scale
    self.AutoY = (self.AutoY or 0) + ErrorY / Scale
    self.Placing = true
    pcall(self.PlaceBlizzardFrame, self)
    self.Placing = false
    C_Timer.After(0.1, function()
        self:Calibrate(Attempt + 1)
    end)
end

function BlizzardAuras:StartCalibration()
    if self.Calibrating == true then
        return
    end
    self.Calibrating = true
    C_Timer.After(0.1, function()
        self:Calibrate(1)
    end)
end

function BlizzardAuras:Place()
    local UnitFrame = self.UnitFrame
    local Container = self.Container
    if UnitFrame == nil or Container == nil then
        return
    end
    if self.Placing == true then
        return
    end
    self.Placing = true
    pcall(function()
        local InCombat = InCombatLockdown() == true
        if InCombat == true and self:IsProtectedFrame(Container) == true then
            self.PendingPlace = true
            return
        end
        if Container:GetParent() ~= UnitFrame then
            Container:SetParent(UnitFrame)
        end
        Container:SetFrameLevel(UnitFrame:GetFrameLevel() + 5)
        Container:ClearAllPoints()
        Container:SetPoint("TOPLEFT", UnitFrame, "BOTTOMLEFT", 0, -(TOP_GAP + MUF.ComboPoints.GetReservedHeight()))
        Container:SetScale(1)
        Container:SetAlpha(1)
        Container:SetShown(self.Visible ~= false)
        if InCombat == true then
            self.PendingPlace = true
            return
        end
        self:PlaceBlizzardFrame()
    end)
    self.Placing = false
    self:StartCalibration()
end

function BlizzardAuras:Safe(Value)
    if MUF.IsSecret(Value) == true then
        return "SECRET"
    end
    return tostring(Value)
end

function BlizzardAuras:Describe()
    local Container = self.Container
    if Container == nil then
        return "container: not installed"
    end
    local Count = 0
    local Shown = 0
    local Names = ""
    for _, Child in ipairs({ Container:GetChildren() }) do
        Count = Count + 1
        local ChildShown = Child:IsShown()
        if MUF.IsSecret(ChildShown) == false and ChildShown == true then
            Shown = Shown + 1
        end
        if Count <= 6 then
            local ChildName = Child.GetName ~= nil and Child:GetName() or nil
            Names = Names .. self:Safe(ChildName or Child:GetObjectType()) .. ","
        end
    end
    local Parent = Container:GetParent()
    local ParentName = "?"
    if Parent ~= nil and Parent.GetName ~= nil then
        ParentName = self:Safe(Parent:GetName())
    end
    local OffsetX, OffsetY = 0, 0
    local PointCount = Container:GetNumPoints()
    if MUF.IsSecret(PointCount) == false and PointCount > 0 then
        local _, _, _, PointX, PointY = Container:GetPoint(1)
        OffsetX, OffsetY = PointX, PointY
    end
    local Left, Bottom = Container:GetLeft(), Container:GetBottom()
    return string.format("container parent=%s shown=%s visible=%s alpha=%s children=%d shownChildren=%d points=%s offset=%s,%s left=%s bottom=%s first=%s", ParentName, self:Safe(Container:IsShown()), self:Safe(Container:IsVisible()), self:Safe(Container:GetAlpha()), Count, Shown, self:Safe(Container:GetNumPoints()), self:Safe(OffsetX), self:Safe(OffsetY), self:Safe(Left), self:Safe(Bottom), Names)
end

function BlizzardAuras:DescribeFrame(Frame, Label)
    local Name = "-"
    if Frame.GetName ~= nil and Frame:GetName() ~= nil then
        Name = self:Safe(Frame:GetName())
    end
    local PointText = "none"
    local PointCount = Frame:GetNumPoints()
    if MUF.IsSecret(PointCount) == true then
        PointText = "SECRET"
    elseif PointCount > 0 then
        local Point, Relative, RelativePoint, OffsetX, OffsetY = Frame:GetPoint(1)
        local RelativeName = "?"
        if Relative ~= nil and Relative.GetName ~= nil then
            RelativeName = self:Safe(Relative:GetName() or Relative:GetObjectType())
        end
        PointText = string.format("%s>%s:%s %s,%s", self:Safe(Point), RelativeName, self:Safe(RelativePoint), self:Safe(OffsetX), self:Safe(OffsetY))
    end
    return string.format("%s %s type=%s shown=%s w=%s h=%s left=%s bottom=%s point=%s", Label, Name, self:Safe(Frame:GetObjectType()), self:Safe(Frame:IsShown()), self:Safe(Frame:GetWidth()), self:Safe(Frame:GetHeight()), self:Safe(Frame:GetLeft()), self:Safe(Frame:GetBottom()), PointText)
end

function BlizzardAuras:DescribeAll()
    local Lines = {}
    local Success, Text = pcall(self.Describe, self)
    table.insert(Lines, Success == true and Text or ("describe failed: " .. tostring(Text)))
    local Container = self.Container
    if Container == nil then
        return Lines
    end
    table.insert(Lines, self:DescribeFrame(Container, "container"))
    local UnitFrame = self.UnitFrame
    if UnitFrame ~= nil then
        table.insert(Lines, self:DescribeFrame(UnitFrame, "ourTargetFrame"))
    end
    for _, Line in ipairs(self:FindStrayAuraFrames()) do
        table.insert(Lines, Line)
    end
    for Index, Child in ipairs({ Container:GetChildren() }) do
        if Index <= 8 then
            table.insert(Lines, self:DescribeFrame(Child, "child" .. Index))
            for SubIndex, SubChild in ipairs({ Child:GetChildren() }) do
                if SubIndex <= 3 then
                    table.insert(Lines, self:DescribeFrame(SubChild, "  sub" .. Index .. "." .. SubIndex))
                end
            end
        end
    end
    return Lines
end

function BlizzardAuras:GetChain(Frame)
    local Names = {}
    local Current = Frame
    for Depth = 1, 8 do
        if Current == nil then
            break
        end
        local Name = Current.GetName ~= nil and Current:GetName() or nil
        table.insert(Names, self:Safe(Name or Current:GetObjectType()))
        Current = Current:GetParent()
    end
    return table.concat(Names, " < ")
end

function BlizzardAuras:FindStrayAuraFrames()
    local Lines = {}
    local Frame = EnumerateFrames()
    local Checked = 0
    while Frame ~= nil do
        Checked = Checked + 1
        local Success = pcall(function()
            local IsCandidate = Frame.Cooldown ~= nil or Frame.cooldown ~= nil or Frame.Icon ~= nil or Frame.icon ~= nil
            if IsCandidate == false then
                return
            end
            if Frame:IsVisible() ~= true or Frame:IsForbidden() == true then
                return
            end
            local Width = Frame:GetWidth()
            if MUF.IsSecret(Width) == true or Width < 10 or Width > 60 then
                return
            end
            local Chain = self:GetChain(Frame)
            if string.find(Chain, "MyUnitFrames", 1, true) ~= nil and string.find(Chain, "Aura", 1, true) == nil then
                return
            end
            for _, Skip in ipairs({ "MultiBar", "Stance", "ActionButton", "MainActionBar", "PetAction", "Bag", "Micro", "Chat", "Minimap", "Character", "Spellbook", "ButtonContainer", "MyChat", "MyXPBar", "MyNameplates" }) do
                if string.find(Chain, Skip, 1, true) ~= nil then
                    return
                end
            end
            table.insert(Lines, self:DescribeFrame(Frame, "stray") .. " chain=" .. Chain)
        end)
        Frame = EnumerateFrames(Frame)
        if #Lines >= 30 then
            break
        end
    end
    table.insert(Lines, "stray scan: checked " .. Checked .. " frames")
    return Lines
end
