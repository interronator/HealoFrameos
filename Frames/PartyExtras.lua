local AddonName, MUF = ...

local PartyExtras = {}
MUF.PartyExtras = PartyExtras

local MEMBER_COUNT = 4
local MINI_HEIGHT = 20
local MINI_WIDTH_RATIO = 0.48
local MINI_GAP = 2
local POLL_INTERVAL = 0.3
local ANCHOR_DELAY = 0.5

local BACKDROP_INFO =
{
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local MiniFrame = {}

function MiniFrame:Refresh()
    if UnitExists(self.Unit) == false then
        return
    end
    self.HealthBar:SetMinMaxValues(0, UnitHealthMax(self.Unit))
    self.HealthBar:SetValue(UnitHealth(self.Unit))
    self.HealthBar:SetStatusBarColor(MUF.HealthBar.GetColor(self.Unit))
    self.NameText:SetText(UnitName(self.Unit))
end

function MiniFrame:OnEvent(Event, ...)
    self:Refresh()
    if self.ShowsHots == true then
        MUF.PartyPetHots:OnEvent(self, Event, ...)
    end
end

function MiniFrame:OnShow()
    self:Refresh()
    if self.ShowsHots == true then
        MUF.PartyPetHots:Update(self)
    end
end

function MiniFrame:SetAnchor(Parent, Side, Width)
    self.AnchorParent = Parent
    self:ClearAllPoints()
    self:SetWidth(Width)
    self:SetHeight(MINI_HEIGHT)
    -- Beside the frame, not under it: the space below holds the buff and debuff icons.
    if Side == "TOP" then
        self:SetPoint("TOPLEFT", Parent, "TOPRIGHT", MINI_GAP, 0)
    else
        self:SetPoint("BOTTOMLEFT", Parent, "BOTTOMRIGHT", MINI_GAP, 0)
    end
    if self.ShowsHots == true then
        MUF.PartyPetHots:Layout(self)
    end
end

function PartyExtras:CreateMini(Unit)
    local Frame = CreateFrame("Button", "MyUnitFramesExtra" .. Unit, self.Holder, "SecureUnitButtonTemplate,BackdropTemplate")
    Mixin(Frame, MiniFrame)
    Frame.Unit = Unit
    Frame:SetAttribute("unit", Unit)
    Frame:SetAttribute("*type1", "target")
    Frame:SetAttribute("*type2", "togglemenu")
    Frame:RegisterForClicks("AnyUp")
    Frame:SetSize(80, MINI_HEIGHT)
    Frame:SetBackdrop(BACKDROP_INFO)
    Frame:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    Frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)

    local Bar = CreateFrame("StatusBar", nil, Frame)
    Bar:SetPoint("TOPLEFT", 3, -3)
    Bar:SetPoint("BOTTOMRIGHT", -3, 3)
    Bar:SetStatusBarTexture(MUF.DB.BarTexture)
    Bar:SetMinMaxValues(0, 1)
    Bar:SetValue(1)
    local Background = Bar:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0, 0, 0, 0.6)
    Frame.HealthBar = Bar

    Frame.NameText = Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Frame.NameText:SetPoint("LEFT", 3, 0)
    Frame.NameText:SetPoint("RIGHT", -3, 0)
    Frame.NameText:SetJustifyH("LEFT")

    pcall(Frame.RegisterUnitEvent, Frame, "UNIT_HEALTH", Unit)
    pcall(Frame.RegisterUnitEvent, Frame, "UNIT_MAXHEALTH", Unit)
    pcall(Frame.RegisterUnitEvent, Frame, "UNIT_NAME_UPDATE", Unit)
    pcall(Frame.RegisterUnitEvent, Frame, "UNIT_CONNECTION", Unit)
    Frame:SetScript("OnEvent", Frame.OnEvent)
    Frame:SetScript("OnShow", Frame.OnShow)

    local OwnerUnit = string.gsub(Unit, "pet$", "")
    OwnerUnit = string.gsub(OwnerUnit, "target$", "")
    Frame:RegisterEvent("GROUP_ROSTER_UPDATE")
    if string.find(Unit, "pet$") ~= nil then
        pcall(Frame.RegisterUnitEvent, Frame, "UNIT_PET", OwnerUnit)
        MUF.PartyPetHots:Attach(Frame)
        return Frame
    end

    pcall(Frame.RegisterUnitEvent, Frame, "UNIT_TARGET", OwnerUnit)
    local Elapsed = 0
    Frame:SetScript("OnUpdate", function(Self, Delta)
        Elapsed = Elapsed + Delta
        if Elapsed < POLL_INTERVAL then
            return
        end
        Elapsed = 0
        Self:Refresh()
    end)
    return Frame
end

function PartyExtras:FindPartyButton(Unit)
    local Header = MUF.Frames.Party
    if Header == nil then
        return nil
    end
    for _, Child in ipairs({ Header:GetChildren() }) do
        if Child.IsHeaderChild == true and Child:GetAttribute("unit") == Unit then
            return Child
        end
    end
    return nil
end

function PartyExtras:Anchor()
    if InCombatLockdown() == true then
        return
    end
    local PartySettings = MUF.DB.Frames.Party
    local Width = math.floor(PartySettings.Width * MINI_WIDTH_RATIO)

    for Index = 1, MEMBER_COUNT do
        local Button = self:FindPartyButton("party" .. Index)
        for _, Mini in ipairs({ self.Pets[Index], self.Targets[Index] }) do
            Mini:SetScale(PartySettings.Scale)
            Mini:SetAlpha(PartySettings.Alpha)
            if Button ~= nil and (Mini.AnchorParent ~= Button or Mini:GetWidth() ~= Width) then
                local Side = "BOTTOM"
                if Mini == self.Pets[Index] then
                    Side = "TOP"
                end
                Mini:SetAnchor(Button, Side, Width)
            end
        end
    end
end

function PartyExtras:SetShown(Mini, Shown)
    if Shown == true then
        if Mini.Watched ~= true then
            Mini.Watched = true
            RegisterUnitWatch(Mini)
        end
        return
    end
    if Mini.Watched == true then
        Mini.Watched = false
        UnregisterUnitWatch(Mini)
    end
    Mini:Hide()
end

function PartyExtras:Apply()
    if self.Pets == nil then
        return
    end
    MUF:RunWhenOutOfCombat(function()
        local PartySettings = MUF.DB.Frames.Party
        for Index = 1, MEMBER_COUNT do
            self:SetShown(self.Pets[Index], PartySettings.ShowPartyPets == true)
            self:SetShown(self.Targets[Index], PartySettings.ShowPartyTargets == true)
        end
        self:Anchor()
    end)
end

MUF:RegisterSpawner(function(Self)
    if Self.DB.Frames.Party.Enabled == false then
        return
    end
    PartyExtras.Holder = CreateFrame("Frame", "MyUnitFramesPartyExtras", UIParent)
    PartyExtras.Holder:SetAllPoints(UIParent)
    Self:ApplyPartyVisibility(PartyExtras.Holder)
    PartyExtras.Pets = {}
    PartyExtras.Targets = {}
    for Index = 1, MEMBER_COUNT do
        PartyExtras.Pets[Index] = PartyExtras:CreateMini("party" .. Index .. "pet")
        PartyExtras.Targets[Index] = PartyExtras:CreateMini("party" .. Index .. "target")
    end

    PartyExtras.Driver = CreateFrame("Frame")
    PartyExtras.Driver:RegisterEvent("GROUP_ROSTER_UPDATE")
    PartyExtras.Driver:RegisterEvent("PLAYER_REGEN_ENABLED")
    PartyExtras.Driver:SetScript("OnEvent", function()
        PartyExtras:Anchor()
        C_Timer.After(ANCHOR_DELAY, function()
            PartyExtras:Anchor()
        end)
    end)
    PartyExtras:Apply()
end)
