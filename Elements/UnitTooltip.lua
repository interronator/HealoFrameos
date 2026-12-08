local AddonName, MUF = ...

local UnitTooltip = {}
MUF.UnitTooltip = UnitTooltip

local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local UPDATE_INTERVAL = 0.1
local LINE_COUNT = 14
local PADDING = 8
local SECRET_LINE_WIDTH = 180
local HEALTH_HEIGHT = 6
local FADE_SECONDS = 0.35
local HOSTILE_REACTION_MAX = 3
local NEUTRAL_REACTION = 4

function UnitTooltip:GetNameColor(Unit)
    if self:IsTrue(UnitIsPlayer(Unit)) == true then
        local _, ClassFile = UnitClass(Unit)
        local Color = nil
        if ClassFile ~= nil and MUF.IsSecret(ClassFile) == false then
            Color = RAID_CLASS_COLORS[ClassFile]
        end
        if Color ~= nil then
            return Color.r, Color.g, Color.b
        end
    end
    if UnitIsTapDenied ~= nil and self:IsTrue(UnitIsTapDenied(Unit)) == true then
        return 0.6, 0.6, 0.6
    end
    local Reaction = UnitReaction(Unit, "player")
    if type(Reaction) == "number" and MUF.IsSecret(Reaction) == false then
        if Reaction <= HOSTILE_REACTION_MAX then
            return 1, 0.2, 0.2
        end
        if Reaction == NEUTRAL_REACTION then
            return 1, 0.9, 0.2
        end
        return 0.2, 0.85, 0.2
    end
    if UnitSelectionColor ~= nil then
        local Success, Red, Green, Blue = pcall(UnitSelectionColor, Unit)
        if Success == true and Red ~= nil then
            return Red, Green, Blue
        end
    end
    if self:IsTrue(UnitCanAttack("player", Unit)) == true then
        return 1, 0.2, 0.2
    end
    return 0.2, 0.85, 0.2
end

function UnitTooltip:IsTrue(Value)
    if MUF.IsSecret(Value) == true then
        return false
    end
    return Value == true
end

function UnitTooltip:GetLevelText(Unit)
    local Level = UnitLevel(Unit)
    local LevelText = "Level ??"
    if Level ~= nil and MUF.IsSecret(Level) == false and Level > 0 then
        LevelText = "Level " .. tostring(Level)
    end
    if self:IsTrue(UnitIsPlayer(Unit)) == true then
        local Race = UnitRace(Unit)
        local ClassName = UnitClass(Unit)
        return LevelText .. " " .. (Race or "") .. " " .. (ClassName or "")
    end
    local Classification = UnitClassification(Unit)
    local Suffix = ""
    if MUF.IsSecret(Classification) == false then
        if Classification == "elite" then
            Suffix = " Elite"
        elseif Classification == "rare" then
            Suffix = " Rare"
        elseif Classification == "rareelite" then
            Suffix = " Rare Elite"
        elseif Classification == "worldboss" then
            Suffix = " Boss"
        end
    end
    local CreatureType = UnitCreatureType(Unit)
    if CreatureType ~= nil then
        return LevelText .. Suffix .. " " .. CreatureType
    end
    return LevelText .. Suffix
end

function UnitTooltip:IsObjectiveText(Text)
    if string.match(Text, "%d+%s*/%s*%d+") ~= nil then
        return true
    end
    return string.match(Text, "^%s*%-%s") ~= nil
end

function UnitTooltip:ReadGameTooltipLine(Index)
    local Left = _G["GameTooltipTextLeft" .. Index]
    if Left == nil then
        return nil
    end
    local Success, Text = pcall(Left.GetText, Left)
    if Success == false or Text == nil or MUF.IsSecret(Text) == true then
        return nil
    end
    local Red, Green, Blue = 1, 1, 1
    local ColorSuccess, LineRed, LineGreen, LineBlue = pcall(Left.GetTextColor, Left)
    if ColorSuccess == true and MUF.IsSecret(LineRed) == false and type(LineRed) == "number" then
        Red, Green, Blue = LineRed, LineGreen, LineBlue
    end
    return Text, Red, Green, Blue
end

function UnitTooltip:GetQuestLines()
    local Found = {}
    if GameTooltip:IsShown() == false then
        return Found
    end
    local Marked = {}
    local Total = GameTooltip:NumLines()
    for Index = 2, Total do
        local Text = self:ReadGameTooltipLine(Index)
        if Text ~= nil and self:IsObjectiveText(Text) == true then
            local Previous = Index - 1
            if Previous >= 2 and Marked[Previous] == nil and self:IsObjectiveText(self:ReadGameTooltipLine(Previous) or "") == false then
                Marked[Previous] = true
            end
            Marked[Index] = true
        end
    end
    for Index = 2, Total do
        if Marked[Index] == true then
            local Text, Red, Green, Blue = self:ReadGameTooltipLine(Index)
            if Text ~= nil and string.match(Text, "^Level ") == nil then
                table.insert(Found, { Text = Text, Red = Red, Green = Green, Blue = Blue })
            end
        end
    end
    return Found
end

function UnitTooltip:Create()
    local Holder = CreateFrame("Frame", "MUFUnitTooltip", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    Holder:SetFrameStrata("TOOLTIP")
    Holder:SetSize(160, 60)
    Holder:SetBackdrop({ bgFile = FLAT_TEXTURE, edgeFile = FLAT_TEXTURE, edgeSize = 1 })
    Holder:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
    Holder:SetBackdropBorderColor(0.55, 0.6, 0.75, 1)
    Holder:Hide()
    self.Holder = Holder

    self.Lines = {}
    for Index = 1, LINE_COUNT do
        local Line = Holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        Line:SetJustifyH("LEFT")
        Line:SetWordWrap(false)
        if Index == 1 then
            Line:SetPoint("TOPLEFT", PADDING, -PADDING)
        else
            Line:SetPoint("TOPLEFT", self.Lines[Index - 1], "BOTTOMLEFT", 0, -2)
        end
        self.Lines[Index] = Line
    end

    local Health = CreateFrame("StatusBar", nil, Holder)
    Health:SetStatusBarTexture(FLAT_TEXTURE)
    Health:SetPoint("BOTTOMLEFT", PADDING, PADDING)
    Health:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
    Health:SetHeight(HEALTH_HEIGHT)
    local HealthBackground = Health:CreateTexture(nil, "BACKGROUND")
    HealthBackground:SetAllPoints()
    HealthBackground:SetColorTexture(0, 0, 0, 0.6)
    self.Health = Health

    self.Mover = self:CreateMover()
    self:ApplyPosition()

    local Elapsed = 0
    Holder:SetScript("OnUpdate", function(_, Delta)
        Elapsed = Elapsed + Delta
        if Elapsed < UPDATE_INTERVAL then
            return
        end
        Elapsed = 0
        self:Update()
    end)

    local Driver = CreateFrame("Frame")
    Driver:SetScript("OnUpdate", function(_, Delta)
        self:Poll(Delta)
    end)
    self.PollElapsed = 0
end

function UnitTooltip:CreateMover()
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
    Label:SetText("UnitTooltip")

    Overlay:SetScript("OnDragStart", function()
        MUF.MoverGrid:BeginDrag(self.Holder)
    end)
    Overlay:SetScript("OnDragStop", function()
        local NewPoint = MUF.MoverGrid:EndDrag()
        if NewPoint ~= nil then
            MUF.DB.UnitTooltip.Point = NewPoint
        end
    end)
    return Overlay
end

function UnitTooltip:ApplyPosition()
    local Settings = MUF.DB.UnitTooltip
    local Point = Settings.Point
    self.Holder:SetScale(Settings.Scale)
    self.Holder:ClearAllPoints()
    self.Holder:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])
end

function UnitTooltip:SetMoverShown(Shown)
    if self.Mover == nil then
        return
    end
    self.Mover:SetShown(Shown)
    if Shown == true then
        self.Holder:Show()
        self:Fill("player")
        return
    end
    self.Holder:Hide()
end

function UnitTooltip:IsGameTooltipOnUnit()
    if GameTooltip:IsShown() == false then
        return false
    end
    local Success, _, Unit = pcall(GameTooltip.GetUnit, GameTooltip)
    if Success == true and Unit ~= nil then
        return true
    end
    return GameTooltip:GetOwner() == UIParent and UnitExists("mouseover") == true
end

-- Clicking a unit hides GameTooltip and a held button (camera drag) briefly clears "mouseover",
-- so once shown ours stays up through the click and picks the unit back up afterwards.
function UnitTooltip:IsShowingSteadily()
    return self.Holder:IsShown() == true
end

function UnitTooltip:IsMouseButtonHeld()
    return IsMouseButtonDown("LeftButton") == true or IsMouseButtonDown("RightButton") == true
end

function UnitTooltip:Poll(Delta)
    self.PollElapsed = self.PollElapsed + Delta
    if self.PollElapsed < 0.03 then
        return
    end
    local Step = self.PollElapsed
    self.PollElapsed = 0
    if MUF.DB == nil or self.Holder == nil then
        return
    end
    if MUF.DB.UnitTooltip.Enabled == false then
        if self.Holder:IsShown() == true and self.Mover:IsShown() == false then
            self.Holder:Hide()
        end
        if GameTooltip:GetAlpha() == 0 then
            GameTooltip:SetAlpha(1)
        end
        return
    end
    if self.Mover:IsShown() == true then
        return
    end
    if UnitExists("mouseover") == true and (self:IsGameTooltipOnUnit() == true or self:IsShowingSteadily() == true) then
        GameTooltip:SetAlpha(0)
        self.Suppressed = true
        self.FadeLeft = nil
        self.Holder:SetAlpha(1)
        self:Fill("mouseover")
        self.Holder:Show()
        return
    end
    if self.Holder:IsShown() == true and self.FadeLeft == nil and self:IsMouseButtonHeld() == true then
        return
    end
    if self.Holder:IsShown() == true then
        if self.FadeLeft == nil then
            self.FadeLeft = FADE_SECONDS
        end
        self.FadeLeft = self.FadeLeft - Step
        if self.FadeLeft <= 0 then
            self.FadeLeft = nil
            self.Holder:Hide()
            self.Holder:SetAlpha(1)
        else
            self.Holder:SetAlpha(self.FadeLeft / FADE_SECONDS)
        end
    end
    self:ReleaseGameTooltip()
end

function UnitTooltip:ReleaseGameTooltip()
    if self.Suppressed ~= true then
        return
    end
    self.Suppressed = false
    if GameTooltip:IsShown() == true and GameTooltip:GetOwner() == UIParent then
        GameTooltip:Hide()
    end
    GameTooltip:SetAlpha(1)
end

function UnitTooltip:InstallHooks()
    GameTooltip:HookScript("OnShow", function()
        if MUF.DB == nil or MUF.DB.UnitTooltip.Enabled == false then
            return
        end
        if UnitExists("mouseover") == true and GameTooltip:GetOwner() == UIParent then
            GameTooltip:SetAlpha(0)
            self.Suppressed = true
        end
    end)
    if GameTooltip.FadeOut ~= nil then
        hooksecurefunc(GameTooltip, "FadeOut", function()
            if self.Suppressed == true and GameTooltip:GetOwner() == UIParent then
                GameTooltip:Hide()
                GameTooltip:SetAlpha(0)
            end
        end)
    end
end

function UnitTooltip:Refresh()
    if self.Mover:IsShown() == true then
        self:Fill("player")
        return
    end
    if UnitExists("mouseover") == true then
        self:Fill("mouseover")
    end
end

function UnitTooltip:Update()
    if self.Mover:IsShown() == true or UnitExists("mouseover") == false then
        return
    end
    self:Fill("mouseover")
end

function UnitTooltip:Fill(Unit)
    if self:IsTrue(UnitExists(Unit)) == false then
        return
    end
    local Lines = self.Lines
    local Index = 1
    local function Add(Text, Red, Green, Blue)
        if Index > LINE_COUNT or Text == nil then
            return
        end
        Lines[Index]:SetText(Text)
        Lines[Index]:SetTextColor(Red, Green, Blue)
        Lines[Index]:Show()
        Index = Index + 1
    end

    local Red, Green, Blue = self:GetNameColor(Unit)
    Add(UnitPVPName(Unit) or UnitName(Unit), Red, Green, Blue)
    local Settings = MUF.DB.UnitTooltip
    local GuildName = nil
    if Settings.ShowGuild == true and self:IsTrue(UnitIsPlayer(Unit)) == true then
        GuildName = GetGuildInfo(Unit)
    end
    if GuildName ~= nil then
        Add("<" .. GuildName .. ">", 0.25, 0.9, 0.5)
    end
    Add(self:GetLevelText(Unit), 1, 1, 1)
    if Settings.ShowPvP == true and self:IsTrue(UnitIsPVP(Unit)) == true then
        Add("PvP", 1, 0.3, 0.3)
    end
    if Settings.ShowTarget == true and self:IsTrue(UnitExists(Unit .. "target")) == true then
        local TargetRed, TargetGreen, TargetBlue = self:GetNameColor(Unit .. "target")
        Add("Target: " .. UnitName(Unit .. "target"), TargetRed, TargetGreen, TargetBlue)
    end
    if Unit == "mouseover" then
        for _, QuestLine in ipairs(self:GetQuestLines()) do
            Add(QuestLine.Text, QuestLine.Red, QuestLine.Green, QuestLine.Blue)
        end
    end
    for Hidden = Index, LINE_COUNT do
        Lines[Hidden]:Hide()
    end

    local ShowHealth = Settings.ShowHealth == true
    self.Health:SetShown(ShowHealth)
    if ShowHealth == true then
        local Maximum = UnitHealthMax(Unit)
        self.Health:SetMinMaxValues(0, Maximum)
        self.Health:SetValue(UnitHealth(Unit))
        self.Health:SetStatusBarColor(Red, Green, Blue)
    end

    local Width = 120
    for Used = 1, Index - 1 do
        local LineWidth = Lines[Used]:GetStringWidth()
        if issecretvalue == nil or issecretvalue(LineWidth) == false then
            Width = math.max(Width, LineWidth)
        else
            Width = math.max(Width, SECRET_LINE_WIDTH)
        end
    end
    self.Holder:SetSize(Width + PADDING * 2, (Index - 1) * 16 + PADDING * 2 + (ShowHealth == true and HEALTH_HEIGHT + 4 or 0))
end

MUF:RegisterSpawner(function()
    UnitTooltip:Create()
    UnitTooltip:InstallHooks()
end)
