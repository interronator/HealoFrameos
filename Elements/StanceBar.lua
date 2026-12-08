local AddonName, MUF = ...

local StanceBar = {}
MUF.StanceBar = StanceBar

local BASE_BUTTON_SIZE = 30
local MAX_BUTTONS = 10

function StanceBar:Create()
    if _G.StanceButton1 == nil then
        return false
    end
    self:MigrateSavedPoint()
    local Holder = CreateFrame("Frame", "MyUnitFramesStanceBar", UIParent)
    Holder:SetSize(10, 10)
    Holder:SetMovable(true)
    self.Holder = Holder
    self.Mover = self:CreateMover()
    self:InstallHooks()
    self:Apply()
    return true
end

function StanceBar:MigrateSavedPoint()
    local OldPoint = MUF.DB.BlizzardMovers.StanceBar
    if OldPoint == nil then
        return
    end
    MUF.DB.StanceBar.Point = OldPoint
    MUF.DB.BlizzardMovers.StanceBar = nil
end

function StanceBar:CreateMover()
    local Overlay = CreateFrame("Frame", nil, UIParent)
    Overlay:SetAllPoints(self.Holder)
    Overlay:SetFrameStrata("DIALOG")
    Overlay:EnableMouse(true)
    Overlay:RegisterForDrag("LeftButton")
    Overlay:Hide()

    local Background = Overlay:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0.1, 0.5, 1, 0.5)
    local Label = Overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    Label:SetPoint("CENTER")
    Label:SetText("Stance bar")

    Overlay:SetScript("OnDragStart", function()
        MUF.MoverGrid:BeginDrag(self.Holder)
    end)
    Overlay:SetScript("OnDragStop", function()
        local NewPoint = MUF.MoverGrid:EndDrag()
        if NewPoint ~= nil then
            MUF.DB.StanceBar.Point = NewPoint
        end
    end)
    return Overlay
end

function StanceBar:SetMoverShown(Shown)
    if self.Mover ~= nil then
        self.Mover:SetShown(Shown)
    end
end

function StanceBar:InstallHooks()
    local BlizzardBar = _G.StanceBar
    if BlizzardBar == nil then
        return
    end
    for _, MethodName in ipairs({ "UpdateGridLayout", "UpdateState" }) do
        if BlizzardBar[MethodName] ~= nil then
            hooksecurefunc(BlizzardBar, MethodName, function()
                self:RequestApply()
            end)
        end
    end
end

function StanceBar:RequestApply()
    if self.ApplyQueued == true then
        return
    end
    self.ApplyQueued = true
    C_Timer.After(0, function()
        self.ApplyQueued = false
        self:Apply()
    end)
end

function StanceBar:GetFormCount(FallbackCount)
    if GetNumShapeshiftForms == nil then
        return FallbackCount
    end
    local Success, Count = pcall(GetNumShapeshiftForms)
    if Success == false or MUF.IsSecret(Count) == true or type(Count) ~= "number" then
        return FallbackCount
    end
    return math.max(Count, 1)
end

function StanceBar:Apply()
    if self.Holder == nil then
        return
    end
    if InCombatLockdown() == true then
        if self.WaitingForCombatEnd == true then
            return
        end
        self.WaitingForCombatEnd = true
        MUF:RunWhenOutOfCombat(function()
            self.WaitingForCombatEnd = false
            self:Apply()
        end)
        return
    end
    local Settings = MUF.DB.StanceBar
    local Point = Settings.Point
    self.Holder:SetScale(Settings.Scale)
    self.Holder:ClearAllPoints()
    self.Holder:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])

    local ButtonScale = Settings.ButtonSize / BASE_BUTTON_SIZE
    local Step = Settings.ButtonSize + Settings.Spacing
    local ButtonCount = 0
    for Index = 1, MAX_BUTTONS do
        local Button = _G["StanceButton" .. Index]
        if Button == nil then
            break
        end
        ButtonCount = ButtonCount + 1
        if Button:GetParent() ~= self.Holder then
            Button:SetParent(self.Holder)
        end
        Button:SetScale(ButtonScale)
        Button:ClearAllPoints()
        Button:SetPoint("BOTTOMLEFT", self.Holder, "BOTTOMLEFT", (Index - 1) * Step / ButtonScale, 0)
    end

    local VisibleCount = math.min(self:GetFormCount(ButtonCount), math.max(ButtonCount, 1))
    self.Holder:SetSize(VisibleCount * Settings.ButtonSize + (VisibleCount - 1) * Settings.Spacing, Settings.ButtonSize)
end

MUF:RegisterSpawner(function(Self)
    if Self.DB.StanceBar.Enabled == false then
        return
    end
    if StanceBar:Create() == false then
        return
    end
    if Self.DB.Locked == false then
        StanceBar:SetMoverShown(true)
    end
end)

MUF:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if StanceBar.Holder ~= nil then
        StanceBar:RequestApply()
    end
end)

MUF:RegisterEvent("UPDATE_SHAPESHIFT_FORMS", function()
    if StanceBar.Holder ~= nil then
        StanceBar:RequestApply()
    end
end)
