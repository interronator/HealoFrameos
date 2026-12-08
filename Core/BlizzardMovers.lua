local AddonName, MUF = ...

local BlizzardMovers = {}
MUF.BlizzardMovers = BlizzardMovers

BlizzardMovers.Frames =
{
    { Name = "MinimapCluster", Label = "Minimap" },
    { Name = "BuffFrame", Label = "Player buffs" },
    { Name = "DebuffFrame", Label = "Player debuffs" },
    { Name = "StatusTrackingBarManager", Label = "XP bar" },
    { Name = "MicroMenuContainer", Label = "Menu buttons" },
    { Name = "MicroButtonAndBagsBar", Label = "Menu buttons" },
    { Name = "BagsBar", Label = "Bags" },
    { Name = "PetActionBar", Label = "Pet bar" },
    { Name = "PetActionBarFrame", Label = "Pet bar" },
    { Name = "MultiCastActionBarFrame", Label = "Totem bar" },
    { Name = "TotemFrame", Label = "Totems" },
    { Name = "ObjectiveTrackerFrame", Label = "Quest tracker" },
    { Name = "QuestWatchFrame", Label = "Quest tracker" },
    { Name = "DurabilityFrame", Label = "Durability" },
    { Name = "VehicleSeatIndicator", Label = "Vehicle seats" },
    { Name = "ExtraAbilityContainer", Label = "Extra abilities" },
}

BlizzardMovers.Overlays = {}
BlizzardMovers.Applying = false
BlizzardMovers.Hooked = {}
BlizzardMovers.Pending = {}
BlizzardMovers.WaitingForCombatEnd = {}

function BlizzardMovers:GetSavedPoint(Name)
    return MUF.DB.BlizzardMovers[Name]
end

function BlizzardMovers:IsProtectedFrame(BlizzardFrame)
    local Success, Protected = pcall(BlizzardFrame.IsProtected, BlizzardFrame)
    if Success == false or MUF.IsSecret(Protected) == true then
        return true
    end
    return Protected == true
end

function BlizzardMovers:Log(Text)
    if MyLog ~= nil then
        MyLog:Log("Movers", Text)
    end
end

function BlizzardMovers:DescribeFrame(BlizzardFrame, Name)
    local Success, Protected, Explicit = pcall(BlizzardFrame.IsProtected, BlizzardFrame)
    local Managed = UIPARENT_MANAGED_FRAME_POSITIONS ~= nil and UIPARENT_MANAGED_FRAME_POSITIONS[Name] ~= nil
    local DefaultPosition = "-"
    if BlizzardFrame.IsInDefaultPosition ~= nil then
        local DefaultSuccess, Value = pcall(BlizzardFrame.IsInDefaultPosition, BlizzardFrame)
        DefaultPosition = tostring(DefaultSuccess == true and Value or "err")
    end
    local Parent = BlizzardFrame:GetParent()
    local ParentName = Parent ~= nil and Parent.GetName ~= nil and tostring(Parent:GetName()) or "?"
    return string.format("%s protected=%s/%s managedList=%s inDefaultPosition=%s editMode=%s parent=%s layoutParent=%s ignoreManager=%s",
        Name, tostring(Success == true and Protected or "err"), tostring(Explicit), tostring(Managed), DefaultPosition,
        tostring(EditModeManagerFrame ~= nil), ParentName, tostring(BlizzardFrame.layoutParent ~= nil), tostring(BlizzardFrame.ignoreFramePositionManager))
end

function BlizzardMovers:ApplySaved(BlizzardFrame, Name)
    local Point = self:GetSavedPoint(Name)
    if Point == nil then
        return
    end
    if InCombatLockdown() == true and self:IsProtectedFrame(BlizzardFrame) == true then
        if self.WaitingForCombatEnd[Name] == true then
            return
        end
        self.WaitingForCombatEnd[Name] = true
        self:Log(Name .. " is protected, re-anchoring after combat")
        MUF:RunWhenOutOfCombat(function()
            self.WaitingForCombatEnd[Name] = nil
            self:ApplySaved(BlizzardFrame, Name)
        end)
        return
    end
    self.Applying = true
    local Success, Error = pcall(function()
        BlizzardFrame:SetMovable(true)
        BlizzardFrame:ClearAllPoints()
        BlizzardFrame:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])
    end)
    self.Applying = false
    if Success == false then
        self:Log(Name .. " re-anchor failed: " .. tostring(Error))
        return
    end
    self:Log(string.format("%s re-anchored combat=%s left=%s bottom=%s", Name, tostring(InCombatLockdown()), tostring(BlizzardFrame:GetLeft()), tostring(BlizzardFrame:GetBottom())))
end

BlizzardMovers.HookLogCount = 0
local MAX_HOOK_LOGS = 60

function BlizzardMovers:LogHookedSetPoint(BlizzardFrame, Name, Point, Relative, RelativePoint, OffsetX, OffsetY)
    if self.HookLogCount >= MAX_HOOK_LOGS then
        return
    end
    self.HookLogCount = self.HookLogCount + 1
    local RelativeName = "nil"
    if type(Relative) == "table" and Relative.GetName ~= nil then
        RelativeName = tostring(Relative:GetName())
    elseif Relative ~= nil then
        RelativeName = tostring(Relative)
    end
    local Stack = ""
    if debugstack ~= nil then
        Stack = string.gsub(string.sub(debugstack(3, 5, 0), 1, 500), "\n", " <- ")
    end
    self:Log(string.format("%s moved by Blizzard: %s>%s:%s %s,%s combat=%s | %s", Name, tostring(Point), RelativeName, tostring(RelativePoint), tostring(OffsetX), tostring(OffsetY), tostring(InCombatLockdown()), Stack))
end

function BlizzardMovers:InstallHook(BlizzardFrame, Name)
    self:Log(self:DescribeFrame(BlizzardFrame, Name))
    hooksecurefunc(BlizzardFrame, "SetPoint", function(_, Point, Relative, RelativePoint, OffsetX, OffsetY)
        if self.Applying == true or self:GetSavedPoint(Name) == nil then
            return
        end
        self:LogHookedSetPoint(BlizzardFrame, Name, Point, Relative, RelativePoint, OffsetX, OffsetY)
        if self.Pending[Name] == true then
            return
        end
        self.Pending[Name] = true
        C_Timer.After(0, function()
            self.Pending[Name] = nil
            self:ApplySaved(BlizzardFrame, Name)
        end)
    end)
end

function BlizzardMovers:CreateOverlay(BlizzardFrame, Name, Label)
    local Overlay = CreateFrame("Frame", nil, UIParent)
    Overlay:SetFrameStrata("DIALOG")
    Overlay:EnableMouse(true)
    Overlay:RegisterForDrag("LeftButton")
    Overlay:Hide()

    local Background = Overlay:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0.1, 0.5, 1, 0.5)
    local Text = Overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    Text:SetPoint("CENTER")
    Text:SetText(Label)

    Overlay:SetScript("OnDragStart", function()
        if InCombatLockdown() == true then
            return
        end
        BlizzardFrame:SetMovable(true)
        self.Applying = true
        MUF.MoverGrid:BeginDrag(BlizzardFrame)
    end)
    Overlay:SetScript("OnDragStop", function()
        local NewPoint = MUF.MoverGrid:EndDrag()
        self.Applying = false
        if NewPoint ~= nil then
            MUF.DB.BlizzardMovers[Name] = NewPoint
            if self.Hooked[Name] == nil then
                self.Hooked[Name] = true
                self:InstallHook(BlizzardFrame, Name)
            end
        end
    end)
    return Overlay
end

function BlizzardMovers:SetMoverShown(Shown)
    local Seen = {}
    for _, Info in ipairs(self.Frames) do
        local BlizzardFrame = _G[Info.Name]
        if BlizzardFrame ~= nil and Seen[Info.Label] == nil then
            Seen[Info.Label] = true
            local Overlay = self.Overlays[Info.Name]
            if Overlay == nil and Shown == true then
                Overlay = self:CreateOverlay(BlizzardFrame, Info.Name, Info.Label)
                self.Overlays[Info.Name] = Overlay
            end
            if Overlay ~= nil then
                local Visible = Shown == true and BlizzardFrame:IsShown() == true
                if Visible == true then
                    Overlay:ClearAllPoints()
                    Overlay:SetAllPoints(BlizzardFrame)
                    local Width, Height = Overlay:GetSize()
                    if Width < 24 or Height < 24 then
                        Overlay:ClearAllPoints()
                        Overlay:SetSize(math.max(Width, 24), math.max(Height, 24))
                        Overlay:SetPoint("TOPLEFT", BlizzardFrame, "TOPLEFT")
                    end
                end
                Overlay:SetShown(Visible)
            end
        end
    end
end

function BlizzardMovers:ApplyAllSaved()
    for _, Info in ipairs(self.Frames) do
        local BlizzardFrame = _G[Info.Name]
        if BlizzardFrame ~= nil and self:GetSavedPoint(Info.Name) ~= nil then
            self:ApplySaved(BlizzardFrame, Info.Name)
        end
    end
end

MUF:RegisterSpawner(function(Self)
    for _, Info in ipairs(BlizzardMovers.Frames) do
        local BlizzardFrame = _G[Info.Name]
        if BlizzardFrame ~= nil and Self.DB.BlizzardMovers[Info.Name] ~= nil then
            BlizzardMovers:ApplySaved(BlizzardFrame, Info.Name)
            BlizzardMovers.Hooked[Info.Name] = true
            BlizzardMovers:InstallHook(BlizzardFrame, Info.Name)
        end
    end
end)

MUF:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if MUF.DB ~= nil then
        BlizzardMovers:ApplyAllSaved()
    end
end)
