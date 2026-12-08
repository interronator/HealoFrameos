local AddonName, MUF = ...

local PlayerCastBar = {}
MUF.PlayerCastBar = PlayerCastBar

local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local BORDER_COLOR = { 0.55, 0.6, 0.75, 1 }
local CAST_COLOR = { 0.18, 0.3, 0.75, 1 }
local CHANNEL_COLOR = { 0.2, 0.65, 0.35, 1 }
local FAILED_COLOR = { 0.75, 0.15, 0.15, 1 }
local FADE_SECONDS = 0.4

PlayerCastBar.Events =
{
    "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_SUCCEEDED",
}

function PlayerCastBar:CreateBorder(Parent)
    local Border = CreateFrame("Frame", nil, Parent, "BackdropTemplate")
    Border:SetPoint("TOPLEFT", -1, 1)
    Border:SetPoint("BOTTOMRIGHT", 1, -1)
    Border:SetBackdrop({ edgeFile = FLAT_TEXTURE, edgeSize = 1 })
    Border:SetBackdropBorderColor(unpack(BORDER_COLOR))
    return Border
end

function PlayerCastBar:Create()
    local Holder = CreateFrame("Frame", "MUFPlayerCastBar", UIParent)
    Holder:SetMovable(true)
    Holder:SetClampedToScreen(true)
    Holder:Hide()
    self.Holder = Holder

    local IconFrame = CreateFrame("Frame", nil, Holder)
    self.IconFrame = IconFrame
    IconFrame:SetPoint("LEFT")
    self:CreateBorder(IconFrame)
    self.Icon = IconFrame:CreateTexture(nil, "ARTWORK")
    self.Icon:SetAllPoints()
    self.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local Bar = CreateFrame("StatusBar", nil, Holder)
    Bar:SetPoint("TOPLEFT", IconFrame, "TOPRIGHT", 4, 0)
    Bar:SetPoint("BOTTOMRIGHT")
    Bar:SetStatusBarTexture(FLAT_TEXTURE)
    Bar:SetStatusBarColor(unpack(CAST_COLOR))
    self.Bar = Bar
    self:CreateBorder(Bar)

    local Background = Bar:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0.05, 0.06, 0.12, 0.85)

    local Gloss = Bar:CreateTexture(nil, "ARTWORK", nil, 1)
    Gloss:SetPoint("TOPLEFT")
    Gloss:SetPoint("TOPRIGHT")
    self.Gloss = Gloss
    Gloss:SetColorTexture(1, 1, 1, 0.08)

    local Shade = Bar:CreateTexture(nil, "ARTWORK", nil, 1)
    Shade:SetPoint("BOTTOMLEFT")
    Shade:SetPoint("BOTTOMRIGHT")
    Shade:SetHeight(1)
    Shade:SetColorTexture(0, 0, 0, 0.2)
    self.Shade = Shade

    self.Lag = Bar:CreateTexture(nil, "ARTWORK", nil, 2)
    self.Lag:SetColorTexture(0.9, 0.1, 0.1, 0.75)
    self.Lag:Hide()

    self.Spark = Bar:CreateTexture(nil, "OVERLAY")
    self.Spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    self.Spark:SetBlendMode("ADD")

    self.Text = Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.Text:SetPoint("LEFT", 8, 0)
    self.Text:SetPoint("RIGHT", -60, 0)
    self.Text:SetJustifyH("CENTER")
    self.Text:SetWordWrap(false)

    self.Time = Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.Time:SetPoint("RIGHT", -6, 0)
    self.Time:SetJustifyH("RIGHT")

    self.Mover = self:CreateMover()
    self:ApplyPosition()
    Holder:SetScript("OnUpdate", function(_, Elapsed)
        self:OnUpdate(Elapsed)
    end)
end

function PlayerCastBar:CreateMover()
    local Overlay = CreateFrame("Frame", nil, UIParent)
    Overlay:SetAllPoints(self.Holder)
    Overlay:SetFrameStrata("DIALOG")
    Overlay:EnableMouse(true)
    Overlay:RegisterForDrag("LeftButton")
    Overlay:Hide()

    local Background = Overlay:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0.1, 0.5, 1, 0.5)
    local Label = Overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Label:SetPoint("CENTER")
    Label:SetText("PlayerCastBar")

    Overlay:SetScript("OnDragStart", function()
        MUF.MoverGrid:BeginDrag(self.Holder)
    end)
    Overlay:SetScript("OnDragStop", function()
        local NewPoint = MUF.MoverGrid:EndDrag()
        if NewPoint ~= nil then
            MUF.DB.PlayerCastBar.Point = NewPoint
        end
    end)
    return Overlay
end

function PlayerCastBar:ApplyPosition()
    local Settings = MUF.DB.PlayerCastBar
    local Point = Settings.Point
    local Height = Settings.Height
    self.Holder:SetScale(Settings.Scale)
    self.Holder:SetSize(Settings.Width + Height + 4, Height)
    self.IconFrame:SetSize(Height, Height)
    self.IconFrame:SetShown(Settings.ShowIcon)
    self.Bar:SetPoint("TOPLEFT", self.IconFrame, "TOPRIGHT", Settings.ShowIcon == true and 4 or -Height, 0)
    self.Gloss:SetHeight(Height / 2)
    self.Shade:SetHeight(Height / 2)
    self.Lag:SetHeight(Height)
    self.Spark:SetSize(16, Height * 2)
    self.Text:SetFont(STANDARD_TEXT_FONT, Settings.FontSize, "OUTLINE")
    self.Time:SetFont(STANDARD_TEXT_FONT, Settings.FontSize, "OUTLINE")
    self.Time:SetShown(Settings.ShowTime)
    self.Text:SetPoint("RIGHT", Settings.ShowTime == true and -60 or -8, 0)
    self.Holder:ClearAllPoints()
    self.Holder:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])
end

function PlayerCastBar:SetMoverShown(Shown)
    if self.Mover == nil then
        return
    end
    if Shown == true then
        self.Mover:Show()
        self.Holder:Show()
        return
    end
    self.Mover:Hide()
    if self.State == nil then
        self.Holder:Hide()
    end
end

function PlayerCastBar:HideBlizzardBar()
    local BlizzardBar = PlayerCastingBarFrame or CastingBarFrame
    if BlizzardBar == nil then
        return
    end
    pcall(function()
        BlizzardBar:UnregisterAllEvents()
        BlizzardBar:SetParent(CreateFrame("Frame"))
        BlizzardBar:Hide()
    end)
end

function PlayerCastBar:Begin(Channeling)
    local Name, _, Texture, StartMs, EndMs
    if Channeling == true then
        Name, _, Texture, StartMs, EndMs = UnitChannelInfo("player")
    else
        Name, _, Texture, StartMs, EndMs = UnitCastingInfo("player")
    end
    if Name == nil then
        return
    end

    local Lag = nil
    if self.State ~= nil and self.State.Channeling == Channeling and self.State.Name == Name and self.Holder:GetAlpha() == 1 and self.Fading == nil then
        Lag = self.State.Lag
    end
    if Lag == nil then
        Lag = self:MeasureLatency()
    end
    self.State = { Channeling = Channeling, Start = StartMs / 1000, End = EndMs / 1000, Name = Name, Lag = Lag }
    self.Fading = nil
    self.Holder:SetAlpha(1)
    self.Icon:SetTexture(Texture)
    self.Bar:SetStatusBarColor(unpack(Channeling == true and CHANNEL_COLOR or CAST_COLOR))
    self.Bar:SetMinMaxValues(self.State.Start, self.State.End)
    self.Text:SetText(self:BuildLabel(Name))
    self.Holder:Show()
end

function PlayerCastBar:MeasureLatency()
    local Measured = nil
    if self.SentTime ~= nil then
        Measured = GetTime() - self.SentTime
        self.SentTime = nil
    end
    local _, _, HomeLatency, WorldLatency = GetNetStats()
    local Reported = math.max(HomeLatency or 0, WorldLatency or 0) / 1000
    if Measured ~= nil and Measured > 0 and Measured < 1 then
        return Measured
    end
    return Reported
end

function PlayerCastBar:UpdateLag(State, Total)
    local Lag = self.Lag
    if MUF.DB.PlayerCastBar.ShowLatency == false or State.Lag == nil or State.Lag <= 0 then
        Lag:Hide()
        return
    end
    local Width = self.Bar:GetWidth() * math.min(State.Lag / Total, 1)
    Lag:ClearAllPoints()
    if State.Channeling == true then
        Lag:SetPoint("LEFT", self.Bar, "LEFT")
    else
        Lag:SetPoint("RIGHT", self.Bar, "RIGHT")
    end
    Lag:SetWidth(math.max(Width, 1))
    Lag:Show()
end

function PlayerCastBar:BuildLabel(SpellName)
    local TargetName = self.PendingTarget
    if MUF.DB.PlayerCastBar.ShowTarget == false or TargetName == nil then
        return SpellName
    end
    if MUF.IsSecret(TargetName) == false and MUF.IsSecret(SpellName) == false and (TargetName == "" or TargetName == SpellName) then
        return SpellName
    end
    return SpellName .. " (" .. TargetName .. ")"
end

function PlayerCastBar:Preview()
    if self.Holder == nil then
        MUF:Print("Cast bar is disabled.")
        return
    end
    local Now = GetTime()
    self.PendingTarget = "Decrepit Darkhound"
    self.State = { Channeling = false, Start = Now, End = Now + 3, Name = "Shadow Bolt", Lag = 0.35 }
    self.Fading = nil
    self.Holder:SetAlpha(1)
    self.Icon:SetTexture(136197)
    self.Bar:SetStatusBarColor(unpack(CAST_COLOR))
    self.Bar:SetMinMaxValues(Now, Now + 3)
    self.Text:SetText(self:BuildLabel("Shadow Bolt"))
    self.Holder:Show()
end

function PlayerCastBar:Finish(Failed, Text)
    if self.State == nil then
        return
    end
    self.State = nil
    self.Fading = FADE_SECONDS
    if Failed == true then
        self.Bar:SetStatusBarColor(unpack(FAILED_COLOR))
        self.Text:SetText(Text)
        return
    end
    self.Bar:SetValue(select(2, self.Bar:GetMinMaxValues()))
end

function PlayerCastBar:OnUpdate(Elapsed)
    local State = self.State
    if State ~= nil then
        local Now = GetTime()
        if Now >= State.End and State.Channeling == false then
            self.Bar:SetValue(State.End)
        else
            self.Bar:SetValue(Now)
        end
        local Total = State.End - State.Start
        local Progress = math.min(math.max(Now - State.Start, 0), Total)
        if State.Channeling == true then
            Progress = Total - Progress
        end
        self.Time:SetFormattedText("%.1f/%.1f", Progress, Total)
        self:UpdateLag(State, Total)
        local BarValue = Progress / Total
        if State.Channeling == true then
            BarValue = 1 - BarValue
        end
        self.Spark:ClearAllPoints()
        self.Spark:SetPoint("CENTER", self.Bar, "LEFT", self.Bar:GetWidth() * BarValue, 0)
        self.Spark:SetShown(MUF.DB.PlayerCastBar.ShowSpark)
        return
    end

    self.Spark:Hide()
    self.Lag:Hide()
    if self.Fading == nil then
        return
    end
    self.Fading = self.Fading - Elapsed
    if self.Fading <= 0 then
        self.Fading = nil
        if self.Mover:IsShown() == false then
            self.Holder:Hide()
        end
        return
    end
    self.Holder:SetAlpha(self.Fading / FADE_SECONDS)
end

function PlayerCastBar:OnEvent(Event, Unit, ...)
    if Unit ~= "player" then
        return
    end
    if Event == "UNIT_SPELLCAST_SENT" then
        local TargetName = ...
        self.PendingTarget = TargetName
        self.SentTime = GetTime()
        return
    end
    if Event == "UNIT_SPELLCAST_START" or Event == "UNIT_SPELLCAST_DELAYED" then
        self:Begin(false)
        return
    end
    if Event == "UNIT_SPELLCAST_CHANNEL_START" or Event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
        self:Begin(true)
        return
    end
    if Event == "UNIT_SPELLCAST_FAILED" then
        if self.State ~= nil and self.State.Channeling == false and UnitCastingInfo("player") == nil then
            self:Finish(true, FAILED)
        end
        return
    end
    if Event == "UNIT_SPELLCAST_INTERRUPTED" then
        self:Finish(true, INTERRUPTED)
        return
    end
    if Event == "UNIT_SPELLCAST_STOP" then
        if self.State ~= nil and self.State.Channeling == false and UnitCastingInfo("player") == nil then
            self:Finish(false)
        end
        return
    end
    if Event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        self:Finish(false)
    end
end

MUF:RegisterSpawner(function(Self)
    if Self.DB.PlayerCastBar.Enabled == false then
        return
    end
    PlayerCastBar:Create()
    PlayerCastBar:HideBlizzardBar()
    for _, Event in ipairs(PlayerCastBar.Events) do
        Self:RegisterEvent(Event, function(_, ...)
            PlayerCastBar:OnEvent(Event, ...)
        end)
    end
    if Self.DB.Locked == false then
        PlayerCastBar:SetMoverShown(true)
    end
end)
