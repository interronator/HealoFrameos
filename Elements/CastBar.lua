local AddonName, MUF = ...

local CastBar = {}
MUF.CastBar = CastBar

CastBar.Events =
{
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
}

local CAST_BAR_HEIGHT = 12

function CastBar:Create(UnitFrame)
    local Bar = CreateFrame("StatusBar", nil, UnitFrame)
    Bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    Bar:SetStatusBarColor(1, 0.7, 0)
    Bar:SetHeight(CAST_BAR_HEIGHT)
    Bar:Hide()

    Bar.Background = Bar:CreateTexture(nil, "BACKGROUND")
    Bar.Background:SetAllPoints()
    Bar.Background:SetColorTexture(0, 0, 0, 0.7)

    Bar.Icon = Bar:CreateTexture(nil, "ARTWORK")
    Bar.Icon:SetSize(CAST_BAR_HEIGHT, CAST_BAR_HEIGHT)
    Bar.Icon:SetPoint("RIGHT", Bar, "LEFT", -2, 0)
    Bar.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    Bar.Text = Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Bar.Text:SetPoint("LEFT", 3, 0)
    Bar.Text:SetFont(Bar.Text:GetFont(), 9)

    Bar.Shield = Bar:CreateTexture(nil, "OVERLAY")
    Bar.Shield:SetAllPoints()
    Bar.Shield:SetColorTexture(0.5, 0.5, 0.5, 0.6)
    Bar.Shield:Hide()

    UnitFrame.CastBar = Bar
end

function CastBar:Layout(UnitFrame)
    local Bar = UnitFrame.CastBar
    Bar:ClearAllPoints()
    Bar:SetPoint("BOTTOMLEFT", UnitFrame, "TOPLEFT", CAST_BAR_HEIGHT + 2, 2)
    Bar:SetPoint("BOTTOMRIGHT", UnitFrame, "TOPRIGHT", 0, 2)
end

function CastBar.ReadCast(Unit)
    local Name, _, Texture, StartMs, EndMs, _, _, NotInterruptible = UnitCastingInfo(Unit)
    if Name ~= nil then
        local Duration = nil
        if UnitCastingDuration ~= nil then
            Duration = UnitCastingDuration(Unit)
        end
        return Name, Texture, StartMs, EndMs, NotInterruptible, Duration
    end
    local ChannelName, _, ChannelTexture, ChannelStart, ChannelEnd, _, ChannelNotInterruptible = UnitChannelInfo(Unit)
    if ChannelName ~= nil then
        local Duration = nil
        if UnitChannelDuration ~= nil then
            Duration = UnitChannelDuration(Unit)
        end
        return ChannelName, ChannelTexture, ChannelStart, ChannelEnd, ChannelNotInterruptible, Duration
    end
    return nil
end

function CastBar.StartTimer(Bar, StartMs, EndMs, Duration)
    Bar:SetScript("OnUpdate", nil)
    if Duration ~= nil and Bar.SetTimerDuration ~= nil then
        if pcall(Bar.SetTimerDuration, Bar, Duration) == true then
            return
        end
    end
    if StartMs == nil or EndMs == nil or MUF.IsSecret(StartMs) == true or MUF.IsSecret(EndMs) == true then
        Bar:SetMinMaxValues(0, 1)
        Bar:SetValue(1)
        return
    end
    Bar:SetMinMaxValues(StartMs / 1000, EndMs / 1000)
    Bar:SetScript("OnUpdate", function(Self)
        Self:SetValue(GetTime())
    end)
end

function CastBar:Update(UnitFrame)
    local Bar = UnitFrame.CastBar
    if UnitFrame.Settings.ShowCastBar ~= true then
        Bar:Hide()
        return
    end

    local Name, Texture, StartMs, EndMs, NotInterruptible, Duration = CastBar.ReadCast(UnitFrame.Unit)
    if Name == nil then
        Bar:SetScript("OnUpdate", nil)
        Bar:Hide()
        return
    end

    Bar.Text:SetText(Name)
    Bar.Icon:SetTexture(Texture)
    CastBar.StartTimer(Bar, StartMs, EndMs, Duration)

    if Bar.Shield.SetAlphaFromBoolean ~= nil then
        Bar.Shield:Show()
        pcall(Bar.Shield.SetAlphaFromBoolean, Bar.Shield, NotInterruptible, 0.6, 0)
    end
    Bar:Show()
end
