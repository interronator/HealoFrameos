local AddonName, MUF = ...

local FloatingText = {}
MUF.FloatingText = FloatingText

local LINE_WIDTH = 120
local LINE_POOL_LIMIT = 40
local CRIT_SCALE = 1.2
local FADE_START = 0.6

FloatingText.Sides =
{
    Left = { Key = "Left", PointKey = "LeftPoint", Label = "Healing", Lines = {}, Free = {} },
    Right = { Key = "Right", PointKey = "RightPoint", Label = "Damage taken", Lines = {}, Free = {} },
}

function FloatingText:Create()
    self.Driver = CreateFrame("Frame", nil, UIParent)
    self.DriverHandler = function(_, Elapsed)
        self:OnUpdate(Elapsed)
    end

    for _, Side in pairs(self.Sides) do
        local Anchor = CreateFrame("Frame", "MUFFloatingText" .. Side.Key, UIParent)
        Anchor:SetSize(LINE_WIDTH, 24)
        Anchor:SetMovable(true)
        Anchor:SetClampedToScreen(true)
        Side.Anchor = Anchor
        Side.Mover = self:CreateMover(Side)
    end
    self:ApplySettings()
end

function FloatingText:CreateMover(Side)
    local Overlay = CreateFrame("Frame", nil, UIParent)
    Overlay:SetAllPoints(Side.Anchor)
    Overlay:SetFrameStrata("DIALOG")
    Overlay:EnableMouse(true)
    Overlay:RegisterForDrag("LeftButton")
    Overlay:Hide()

    local Background = Overlay:CreateTexture(nil, "BACKGROUND")
    Background:SetAllPoints()
    Background:SetColorTexture(0.1, 0.5, 1, 0.5)
    local Label = Overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    Label:SetPoint("CENTER")
    Label:SetText("Text " .. Side.Key)

    Overlay:SetScript("OnDragStart", function()
        Side.Anchor:StartMoving()
    end)
    Overlay:SetScript("OnDragStop", function()
        Side.Anchor:StopMovingOrSizing()
        local Point, _, RelativePoint, OffsetX, OffsetY = Side.Anchor:GetPoint()
        MUF.DB.FloatingText[Side.PointKey] = { Point, RelativePoint, OffsetX, OffsetY }
    end)
    return Overlay
end

function FloatingText:SetMoverShown(Shown)
    for _, Side in pairs(self.Sides) do
        if Side.Mover ~= nil then
            Side.Mover:SetShown(Shown)
        end
    end
end

function FloatingText:ApplySettings()
    local Settings = MUF.DB.FloatingText
    for _, Side in pairs(self.Sides) do
        local Point = Settings[Side.PointKey]
        Side.Anchor:SetScale(Settings.Scale)
        Side.Anchor:ClearAllPoints()
        Side.Anchor:SetPoint(Point[1], UIParent, Point[2], Point[3], Point[4])
    end
end

function FloatingText:CreateLine(Side)
    local Line = CreateFrame("Frame", nil, Side.Anchor)
    Line:SetSize(LINE_WIDTH, 28)
    Line:SetFrameStrata("HIGH")

    Line.Text = Line:CreateFontString(nil, "OVERLAY")
    Line.Icon = Line:CreateTexture(nil, "OVERLAY")
    Line.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return Line
end

function FloatingText:LayoutLine(Line, Side, IconShown, Size)
    local IconSize = Size
    Line.Text:ClearAllPoints()
    Line.Icon:ClearAllPoints()
    Line.Icon:SetSize(IconSize, IconSize)
    Line.Icon:SetShown(IconShown)

    if Side.Key == "Right" then
        Line.Text:SetPoint("LEFT")
        Line.Text:SetJustifyH("LEFT")
        Line.Icon:SetPoint("LEFT", Line.Text, "RIGHT", 4, 0)
        return
    end

    Line.Text:SetPoint("RIGHT")
    Line.Text:SetJustifyH("RIGHT")
    Line.Icon:SetPoint("RIGHT", Line.Text, "LEFT", -4, 0)
end

function FloatingText:AcquireLine(Side)
    local Line = table.remove(Side.Free)
    if Line ~= nil then
        return Line
    end
    if #Side.Lines >= LINE_POOL_LIMIT then
        local Oldest = table.remove(Side.Lines, 1)
        return Oldest
    end
    return self:CreateLine(Side)
end

function FloatingText:ReleaseLine(Side, Index)
    local Line = table.remove(Side.Lines, Index)
    Line:Hide()
    table.insert(Side.Free, Line)
end

function FloatingText:FormatAmount(Amount)
    if MUF.IsSecret(Amount) == true then
        return nil
    end
    if type(Amount) ~= "number" then
        return tostring(Amount)
    end
    if Amount >= 1000000 then
        return string.format("%.1fM", Amount / 1000000)
    end
    if Amount >= 10000 then
        return string.format("%.1fk", Amount / 1000)
    end
    return string.format("%d", Amount)
end

function FloatingText:SetLineText(Line, Prefix, Amount, Color)
    local Formatted = self:FormatAmount(Amount)
    Line.Text:SetTextColor(Color[1], Color[2], Color[3])
    if Formatted ~= nil then
        Line.Text:SetText(Prefix .. Formatted)
        return
    end
    MUF.SetFormatted(Line.Text, Prefix .. "%d", Amount)
end

function FloatingText:Add(SideKey, Entry)
    local Settings = MUF.DB.FloatingText
    if Settings.Enabled == false then
        return
    end
    local Side = self.Sides[SideKey]
    if Side == nil or Side.Anchor == nil then
        return
    end

    local Size = Settings.FontSize
    if Entry.Critical == true then
        Size = math.floor(Size * CRIT_SCALE)
    end
    local IconShown = Entry.Icon ~= nil and Settings.ShowIcons == true

    local Line = self:AcquireLine(Side)
    for Index, Active in ipairs(Side.Lines) do
        if Active == Line then
            table.remove(Side.Lines, Index)
            break
        end
    end

    Line:SetParent(Side.Anchor)
    local Outline = "OUTLINE"
    if Entry.Critical == true then
        Outline = "THICKOUTLINE"
    end
    Line.Text:SetFont(STANDARD_TEXT_FONT, Size, Outline)
    self:LayoutLine(Line, Side, IconShown, Size)
    if IconShown == true then
        Line.Icon:SetTexture(Entry.Icon)
    end
    self:SetLineText(Line, Entry.Prefix or "", Entry.Amount, Entry.Color)

    local StartOffset = 0
    local Floor = Size + 4
    for Index = #Side.Lines, 1, -1 do
        local Active = Side.Lines[Index]
        local CurrentY = Active.Offset + Active.Age * Settings.Speed
        if CurrentY < Floor then
            Active.Offset = Active.Offset + (Floor - CurrentY)
            CurrentY = Floor
        end
        Floor = CurrentY + Active.Height
    end

    Line.Age = 0
    Line.Offset = StartOffset
    Line.Height = Size + 4
    Line.Side = Side
    Line:SetAlpha(1)
    Line:Show()
    self:PositionLine(Line, Side, StartOffset)
    table.insert(Side.Lines, Line)
    self:StartDriver()
end

function FloatingText:StartDriver()
    if self.DriverRunning == true then
        return
    end
    self.DriverRunning = true
    self.Driver:SetScript("OnUpdate", self.DriverHandler)
end

function FloatingText:StopDriver()
    self.DriverRunning = false
    self.Driver:SetScript("OnUpdate", nil)
end

function FloatingText:PositionLine(Line, Side, OffsetY)
    Line:ClearAllPoints()
    local Settings = MUF.DB.FloatingText
    local Travel = math.max(1, Settings.Speed * Settings.Duration)
    local Progress = math.min(1, math.max(0, OffsetY / Travel))
    local Bulge = (Settings.CurveWidth or 40) * math.sin(math.pi * Progress)
    if Side.Key == "Right" then
        Line:SetPoint("BOTTOMLEFT", Side.Anchor, "BOTTOMLEFT", Bulge, OffsetY)
        return
    end
    Line:SetPoint("BOTTOMRIGHT", Side.Anchor, "BOTTOMRIGHT", -Bulge, OffsetY)
end

function FloatingText:OnUpdate(Elapsed)
    local Settings = MUF.DB.FloatingText
    local Duration = Settings.Duration
    local ActiveLines = 0
    for _, Side in pairs(self.Sides) do
        for Index = #Side.Lines, 1, -1 do
            local Line = Side.Lines[Index]
            Line.Age = Line.Age + Elapsed
            if Line.Age >= Duration then
                self:ReleaseLine(Side, Index)
            else
                local Progress = Line.Age / Duration
                if Progress > FADE_START then
                    Line:SetAlpha(1 - (Progress - FADE_START) / (1 - FADE_START))
                end
                self:PositionLine(Line, Side, Line.Offset + Line.Age * Settings.Speed)
                ActiveLines = ActiveLines + 1
            end
        end
    end
    if ActiveLines == 0 then
        self:StopDriver()
    end
end

function FloatingText:Preview()
    local Spell = "Interface\\Icons\\Spell_Holy_HolyBolt"
    local Sword = "Interface\\Icons\\Ability_MeleeDamage"
    local Green = { 0.2, 1, 0.2 }
    local Red = { 1, 0.2, 0.2 }
    
    self:Add("Left", { Prefix = "+", Amount = 118, Color = Green })
    self:Add("Left", { Prefix = "+", Amount = 117, Color = Green })
    self:Add("Right", { Amount = 287, Color = Red, Icon = Spell, Critical = true })
    self:Add("Right", { Amount = 198, Color = Red, Icon = Sword })
    self:Add("Right", { Amount = 76, Color = Red, Icon = Spell })
end

MUF:RegisterSpawner(function(Self)
    if Self.DB.FloatingText.Enabled == false then
        return
    end
    FloatingText:Create()
    if Self.DB.Locked == false then
        FloatingText:SetMoverShown(true)
    end
end)
