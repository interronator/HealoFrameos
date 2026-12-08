local AddonName, MUF = ...

function MUF:CreateMoverOverlay(UnitFrame, Key, FixedWidth, FixedHeight)
    local Overlay = CreateFrame("Frame", nil, UIParent)
    if FixedWidth ~= nil then
        Overlay:SetPoint("TOPLEFT", UnitFrame, "TOPLEFT")
        Overlay:SetSize(FixedWidth, FixedHeight)
    else
        Overlay:SetAllPoints(UnitFrame)
    end
    Overlay:SetFrameStrata("DIALOG")
    Overlay:EnableMouse(true)
    Overlay:RegisterForDrag("LeftButton")
    Overlay:Hide()

    local Background = Overlay:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0.1, 0.5, 1, 0.5)

    local Label = Overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Label:SetPoint("CENTER")
    Label:SetText(Key)

    Overlay:SetScript("OnDragStart", function()
        if InCombatLockdown() == true then
            return
        end
        MUF.MoverGrid:BeginDrag(UnitFrame)
    end)
    Overlay:SetScript("OnDragStop", function()
        local NewPoint = MUF.MoverGrid:EndDrag()
        if NewPoint ~= nil then
            MUF.DB.Frames[Key].Point = NewPoint
        end
    end)

    return Overlay
end

function MUF:SetLocked(Locked)
    if Locked == false and InCombatLockdown() == true then
        self:Print("Cannot unlock during combat.")
        return
    end
    self.DB.Locked = Locked
    self.MoverGrid:Refresh()
    for _, UnitFrame in pairs(self.Frames) do
        UnitFrame:SetMoverShown(Locked == false)
    end
    if self.PlayerCastBar ~= nil then
        self.PlayerCastBar:SetMoverShown(Locked == false)
    end
    if self.UnitTooltip ~= nil and self.UnitTooltip.Mover ~= nil then
        self.UnitTooltip:SetMoverShown(Locked == false)
    end
    if self.FloatingText ~= nil then
        self.FloatingText:SetMoverShown(Locked == false)
    end
    if self.ActionBars.Holder ~= nil then
        self.ActionBars:SetMoverShown(Locked == false)
    end
    if self.StanceBar ~= nil and self.StanceBar.Holder ~= nil then
        self.StanceBar:SetMoverShown(Locked == false)
    end
    self.BlizzardMovers:SetMoverShown(Locked == false)
    if self.ConfigWindow.Window ~= nil then
        self.ConfigWindow:RefreshCurrent()
    end
end

MUF:RegisterEvent("PLAYER_REGEN_DISABLED", function(Self)
    if Self.DB ~= nil and Self.DB.Locked == false then
        Self:SetLocked(true)
        Self:Print("Frames locked for combat.")
    end
end)
