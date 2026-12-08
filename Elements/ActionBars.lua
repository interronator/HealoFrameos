local AddonName, MUF = ...

local ActionBars = {}
MUF.ActionBars = ActionBars

local BASE_BUTTON_SIZE = 36
local MAX_BUTTONS = 12

ActionBars.BarChoices =
{
    { Value = "MultiBarBottomRight", Text = "Bottom Right" },
    { Value = "MultiBarBottomLeft", Text = "Bottom Left" },
    { Value = "Main", Text = "Main bar" },
    { Value = "MultiBarRight", Text = "Right bar 1" },
    { Value = "MultiBarLeft", Text = "Right bar 2" },
    { Value = "None", Text = "None" },
}

ActionBars.ButtonPrefixes =
{
    Main = "ActionButton",
    MultiBarBottomLeft = "MultiBarBottomLeftButton",
    MultiBarBottomRight = "MultiBarBottomRightButton",
    MultiBarRight = "MultiBarRightButton",
    MultiBarLeft = "MultiBarLeftButton",
}

ActionBars.ArtNames =
{
    "MainMenuBarLeftEndCap", "MainMenuBarRightEndCap", "MainMenuBarPageNumber",
    "MainMenuBarTexture0", "MainMenuBarTexture1", "MainMenuBarTexture2", "MainMenuBarTexture3",
    "ActionBarUpButton", "ActionBarDownButton", "MainMenuBarArtFrameBackground",
}

ActionBars.ArtOwners = { "MainMenuBar", "MainActionBar", "MainMenuBarArtFrame" }
ActionBars.ArtKeys = { "BorderArt", "EndCaps", "Background", "LeftEndCap", "RightEndCap", "PageNumber", "ActionBarPageNumber" }
ActionBars.LayoutHooks = { "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft" }

function ActionBars:Create()
    local Holder = CreateFrame("Frame", "MyUnitFramesActionBars", UIParent)
    Holder:SetSize(10, 10)
    Holder:SetMovable(true)
    self.Holder = Holder
    self.Mover = self:CreateMover()
    self:InstallHooks()
    self:Apply()
end

function ActionBars:CreateMover()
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
    Label:SetText("ActionBars")

    Overlay:SetScript("OnDragStart", function()
        MUF.MoverGrid:BeginDrag(self.Holder)
    end)
    Overlay:SetScript("OnDragStop", function()
        local NewPoint = MUF.MoverGrid:EndDrag()
        if NewPoint ~= nil then
            MUF.DB.ActionBars.Point = NewPoint
        end
    end)
    return Overlay
end

function ActionBars:SetMoverShown(Shown)
    if self.Mover ~= nil then
        self.Mover:SetShown(Shown)
    end
end

function ActionBars:InstallHooks()
    for _, BarName in ipairs(self.LayoutHooks) do
        local Bar = _G[BarName]
        if Bar ~= nil and Bar.UpdateGridLayout ~= nil then
            hooksecurefunc(Bar, "UpdateGridLayout", function()
                self:RequestApply()
            end)
        end
    end
end

function ActionBars:RequestApply()
    if self.ApplyQueued == true then
        return
    end
    self.ApplyQueued = true
    C_Timer.After(0, function()
        self.ApplyQueued = false
        self:Apply()
    end)
end

ActionBars.ButtonArtKeys = { "SlotBackground", "SlotArt" }

function ActionBars:IsActionButton(Frame)
    if Frame.action ~= nil or Frame.icon ~= nil or Frame.Icon ~= nil then
        return true
    end
    local Name = Frame.GetName ~= nil and Frame:GetName() or nil
    return Name ~= nil and Name:find("Button%d+$") ~= nil
end

function ActionBars:SetChildMouse(Child, Alpha)
    if Child.EnableMouse == nil or Child.IsMouseEnabled == nil then
        return
    end
    if Alpha == 0 and Child:IsMouseEnabled() == true then
        Child.MufMouseDisabled = true
        pcall(Child.EnableMouse, Child, false)
        return
    end
    if Alpha ~= 0 and Child.MufMouseDisabled == true then
        Child.MufMouseDisabled = nil
        pcall(Child.EnableMouse, Child, true)
    end
end

function ActionBars:DisableBarMouse()
    local BarNames = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft" }
    for _, BarName in ipairs(BarNames) do
        local Bar = _G[BarName]
        if Bar ~= nil and Bar.EnableMouse ~= nil and Bar.IsMouseEnabled ~= nil and Bar:IsMouseEnabled() == true then
            pcall(Bar.EnableMouse, Bar, false)
        end
    end
end

function ActionBars:DumpHover()
    local Foci
    if GetMouseFoci ~= nil then
        Foci = GetMouseFoci()
    else
        Foci = { GetMouseFocus() }
    end
    local Lines = {}
    for _, Frame in ipairs(Foci) do
        local Name = "?"
        local ParentName = "?"
        if Frame.GetName ~= nil then
            Name = Frame:GetName() or "(unnamed)"
        end
        if Frame.GetParent ~= nil and Frame:GetParent() ~= nil and Frame:GetParent().GetName ~= nil then
            ParentName = Frame:GetParent():GetName() or "(unnamed)"
        end
        local Left, Bottom, Width, Height = 0, 0, 0, 0
        if Frame.GetRect ~= nil then
            Left, Bottom, Width, Height = Frame:GetRect()
        end
        table.insert(Lines, string.format("hover %s parent=%s strata=%s rect=%s,%s %sx%s", Name, ParentName, tostring(Frame.GetFrameStrata ~= nil and Frame:GetFrameStrata() or "-"), tostring(Left), tostring(Bottom), tostring(Width), tostring(Height)))
    end
    for _, Line in ipairs(Lines) do
        if MyLog ~= nil then
            MyLog:Log("ABHover", Line)
        end
        print(Line)
    end
end

function ActionBars:SetFrameArtAlpha(Owner, Alpha)
    if Owner.GetRegions ~= nil then
        for _, Region in ipairs({ Owner:GetRegions() }) do
            if Region.IsObjectType ~= nil and Region:IsObjectType("Texture") == true then
                Region:SetAlpha(Alpha)
            end
        end
    end
    if Owner.GetChildren ~= nil then
        for _, Child in ipairs({ Owner:GetChildren() }) do
            if self:IsActionButton(Child) == false then
                local Name = Child.GetName ~= nil and Child:GetName() or nil
                if Name ~= "MyUnitFramesActionBars" then
                    Child:SetAlpha(Alpha)
                    self:SetChildMouse(Child, Alpha)
                end
            end
        end
    end
end

function ActionBars:SetButtonArtAlpha(Alpha)
    for _, Prefix in pairs(self.ButtonPrefixes) do
        for Index = 1, MAX_BUTTONS do
            local Button = _G[Prefix .. Index]
            if Button ~= nil then
                for _, Key in ipairs(self.ButtonArtKeys) do
                    local Art = Button[Key]
                    if type(Art) == "table" and Art.SetAlpha ~= nil then
                        Art:SetAlpha(Alpha)
                    end
                end
                local Background = _G[Prefix .. Index .. "Background"]
                if Background ~= nil and Background.SetAlpha ~= nil then
                    Background:SetAlpha(Alpha)
                end
            end
        end
    end
end

function ActionBars:SetArtAlpha(Alpha)
    for _, ArtName in ipairs(self.ArtNames) do
        local Art = _G[ArtName]
        if Art ~= nil and Art.SetAlpha ~= nil then
            Art:SetAlpha(Alpha)
        end
    end
    for _, OwnerName in ipairs(self.ArtOwners) do
        local Owner = _G[OwnerName]
        if Owner ~= nil then
            for _, Key in ipairs(self.ArtKeys) do
                local Art = Owner[Key]
                if type(Art) == "table" and Art.SetAlpha ~= nil then
                    Art:SetAlpha(Alpha)
                end
            end
            if Alpha == 0 then
                self:SetFrameArtAlpha(Owner, 0)
            end
        end
    end
    if Alpha == 0 then
        self:SetButtonArtAlpha(0)
    end
end

function ActionBars:Dump(Frame)
    if Frame == nil then
        return
    end
    local function Describe(Region, Label)
        local Texture = Region.GetTexture ~= nil and Region:GetTexture() or "-"
        local Atlas = Region.GetAtlas ~= nil and Region:GetAtlas() or "-"
        local Key = "?"
        for KeyName, Value in pairs(Frame) do
            if Value == Region then
                Key = tostring(KeyName)
            end
        end
        local Line = Label .. " key=" .. Key .. " atlas=" .. tostring(Atlas) .. " tex=" .. tostring(Texture) .. " alpha=" .. tostring(Region:GetAlpha()) .. " shown=" .. tostring(Region:IsShown())
        if MyLog ~= nil then
            MyLog:Log("ABDump", Line)
        else
            print(Line)
        end
    end
    for _, Region in ipairs({ Frame:GetRegions() }) do
        Describe(Region, "region")
    end
    for _, Child in ipairs({ Frame:GetChildren() }) do
        Describe(Child, "child")
        for _, Region in ipairs({ Child:GetRegions() }) do
            Describe(Region, "  sub")
        end
    end
end

function ActionBars:ApplyPosition()
    local Settings = MUF.DB.ActionBars
    local Point = Settings.Point
    self.Holder:SetScale(Settings.Scale)
    self.Holder:ClearAllPoints()
    self.Holder:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])
end

function ActionBars:MatchStyle(Button, Prefix)
    if Prefix ~= self.ButtonPrefixes.Main then
        return
    end
    local Reference = _G[self.ButtonPrefixes.MultiBarBottomLeft .. "1"]
    if Reference == nil then
        return
    end
    pcall(function()
        local ReferenceNormal = Reference:GetNormalTexture()
        local Normal = Button:GetNormalTexture()
        if ReferenceNormal ~= nil and Normal ~= nil then
            local ReferenceAtlas = ReferenceNormal:GetAtlas()
            if ReferenceAtlas ~= nil then
                Normal:SetAtlas(ReferenceAtlas)
            end
            Normal:SetVertexColor(ReferenceNormal:GetVertexColor())
            Normal:SetSize(ReferenceNormal:GetSize())
            Normal:SetAlpha(ReferenceNormal:GetAlpha())
        end
        Button:SetFrameStrata(Reference:GetFrameStrata())
        Button:SetAlpha(Reference:GetAlpha())
    end)
end

function ActionBars:GetRowWidth(Settings, Count)
    return Count * Settings.ButtonSize + (Count - 1) * Settings.SpacingX
end

function ActionBars:Apply()
    if self.Holder == nil then
        return
    end
    if InCombatLockdown() == true then
        MUF:RunWhenOutOfCombat(function()
            self:Apply()
        end)
        return
    end
    local Settings = MUF.DB.ActionBars
    self:ApplyPosition()
    self:SetArtAlpha(Settings.ShowMainArt == true and 1 or 0)
    self:DisableBarMouse()

    local ButtonScale = Settings.ButtonSize / BASE_BUTTON_SIZE
    local Used = {}
    local VisibleButtons = {}
    local ActiveRows = {}
    local MaxWidth = 0
    for _, Row in ipairs(Settings.Rows) do
        local Prefix = self.ButtonPrefixes[Row.Bar]
        if Prefix ~= nil and Used[Row.Bar] == nil then
            Used[Row.Bar] = true
            local Count = math.max(1, math.min(Row.Count, MAX_BUTTONS))
            table.insert(ActiveRows, { Prefix = Prefix, Count = Count })
            MaxWidth = math.max(MaxWidth, self:GetRowWidth(Settings, Count))
        end
    end

    for RowIndex, Row in ipairs(ActiveRows) do
        local RowOffsetX = (MaxWidth - self:GetRowWidth(Settings, Row.Count)) / 2
        local RowOffsetY = (RowIndex - 1) * (Settings.ButtonSize + Settings.SpacingY)
        for Index = 1, MAX_BUTTONS do
            local Button = _G[Row.Prefix .. Index]
            if Button ~= nil then
                if Index > Row.Count then
                    Button:Hide()
                else
                    local OffsetX = RowOffsetX + (Index - 1) * (Settings.ButtonSize + Settings.SpacingX)
                    Button:SetParent(self.Holder)
                    Button:SetScale(ButtonScale)
                    Button:ClearAllPoints()
                    Button:SetPoint("TOPLEFT", self.Holder, "TOPLEFT", OffsetX / ButtonScale, -RowOffsetY / ButtonScale)
                    Button:Show()
                    table.insert(VisibleButtons, Button)
                    self:MatchStyle(Button, Row.Prefix)
                end
            end
        end
    end

    local TotalHeight = #ActiveRows * Settings.ButtonSize + math.max(#ActiveRows - 1, 0) * Settings.SpacingY
    self.Holder:SetSize(math.max(MaxWidth, 10), math.max(TotalHeight, 10))
    MUF.ActionBarRainbow:Refresh(VisibleButtons)
end

MUF:RegisterSpawner(function(Self)
    if Self.DB.ActionBars.Enabled == false then
        return
    end
    ActionBars:Create()
    if Self.DB.Locked == false then
        ActionBars:SetMoverShown(true)
    end
end)

MUF:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if ActionBars.Holder ~= nil then
        ActionBars:RequestApply()
    end
end)
