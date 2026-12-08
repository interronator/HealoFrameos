local AddonName, MUF = ...

local Widgets = {}
MUF.Widgets = Widgets

Widgets.WHITE = "Interface\\Buttons\\WHITE8X8"
Widgets.Colors =
{
    Panel = { 0.05, 0.04, 0.035, 0.96 },
    Field = { 0.12, 0.115, 0.11, 1 },
    FieldHover = { 0.2, 0.19, 0.17, 1 },
    Border = { 0.02, 0.02, 0.02, 1 },
    Gold = { 1, 0.82, 0, 1 },
    GoldDim = { 0.6, 0.5, 0.1, 1 },
    Red = { 0.45, 0.04, 0.04, 1 },
    RedHover = { 0.65, 0.08, 0.08, 1 },
}

function Widgets.ApplyBox(Frame, Fill, Border)
    Frame:SetBackdrop({ bgFile = Widgets.WHITE, edgeFile = Widgets.WHITE, edgeSize = 1 })
    Frame:SetBackdropColor(unpack(Fill))
    Frame:SetBackdropBorderColor(unpack(Border))
end

function Widgets.CreateStyledButton(Parent, Text, Width, Height, Fill, FillHover, OnClick)
    local Button = CreateFrame("Button", nil, Parent, "BackdropTemplate")
    Button:SetSize(Width, Height)
    Widgets.ApplyBox(Button, Fill, Widgets.Colors.Border)
    Button.Caption = Button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    Button.Caption:SetPoint("CENTER", 0, 0)
    Button.Caption:SetText(Text)
    Button:SetScript("OnEnter", function(Self)
        Self:SetBackdropColor(unpack(FillHover))
    end)
    Button:SetScript("OnLeave", function(Self)
        Self:SetBackdropColor(unpack(Fill))
    end)
    Button:SetScript("OnClick", OnClick)
    function Button:SetText(NewText)
        self.Caption:SetText(NewText)
    end
    function Button:GetText()
        return self.Caption:GetText()
    end
    return Button
end

function Widgets.CreateLabel(Parent, Text, OffsetX, OffsetY)
    local Label = Parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Label:SetPoint("TOPLEFT", OffsetX, OffsetY)
    Label:SetText(Text)
    Label.SearchText = Text
    return Label
end

function Widgets.CreateCheckbox(Parent, Text, OffsetX, OffsetY, GetValue, SetValue)
    local Check = CreateFrame("CheckButton", nil, Parent, "BackdropTemplate")
    Check:SetSize(22, 22)
    Check:SetPoint("TOPLEFT", OffsetX, OffsetY)
    Widgets.ApplyBox(Check, Widgets.Colors.Field, Widgets.Colors.Border)
    Check:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    Check:GetCheckedTexture():SetVertexColor(1, 0.82, 0, 1)
    Check:GetCheckedTexture():SetAllPoints()
    Check:SetHighlightTexture(Widgets.WHITE, "ADD")
    Check:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.1)

    local Label = Check:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Label:SetPoint("LEFT", Check, "RIGHT", 8, 0)
    Label:SetText(Text)
    Check.SearchText = Text

    Check:SetScript("OnClick", function(Self)
        SetValue(Self:GetChecked() == true)
    end)
    function Check:Refresh()
        self:SetChecked(GetValue() == true)
    end
    return Check
end

function Widgets.CreateSlider(Parent, Text, OffsetX, OffsetY, Minimum, Maximum, Step, GetValue, SetValue)
    local Holder = CreateFrame("Frame", nil, Parent)
    Holder:SetSize(220, 36)
    Holder:SetPoint("TOPLEFT", OffsetX, OffsetY)

    Holder.SearchText = Text
    local Label = Holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Label:SetPoint("TOPLEFT")

    local Slider = CreateFrame("Slider", nil, Holder)
    Slider:SetOrientation("HORIZONTAL")
    Slider:SetSize(200, 16)
    Slider:SetPoint("TOPLEFT", 0, -16)
    Slider:SetMinMaxValues(Minimum, Maximum)
    Slider:SetValueStep(Step)
    Slider:SetObeyStepOnDrag(true)

    local Track = Slider:CreateTexture(nil, "BACKGROUND")
    Track:SetPoint("LEFT")
    Track:SetPoint("RIGHT")
    Track:SetHeight(6)
    Track:SetColorTexture(0.12, 0.115, 0.11, 1)

    Slider:SetThumbTexture(Widgets.WHITE)
    Slider:GetThumbTexture():SetVertexColor(1, 0.82, 0, 1)
    Slider:GetThumbTexture():SetSize(8, 16)

    local function UpdateLabel(Value)
        Label:SetText(Text .. ": " .. string.format("%.2f", Value):gsub("%.?0+$", ""))
    end

    Slider:SetScript("OnValueChanged", function(Self, Value)
        local Snapped = math.floor(Value / Step + 0.5) * Step
        UpdateLabel(Snapped)
        if Holder.Refreshing == true then
            return
        end
        SetValue(Snapped)
    end)

    function Holder:Refresh()
        self.Refreshing = true
        local Value = GetValue()
        Slider:SetValue(Value)
        UpdateLabel(Value)
        self.Refreshing = false
    end
    return Holder
end

function Widgets.CreateCycle(Parent, Text, OffsetX, OffsetY, Options, GetValue, SetValue)
    local Button = Widgets.CreateStyledButton(Parent, "", 220, 24, Widgets.Colors.Field, Widgets.Colors.FieldHover, nil)
    Button:SetPoint("TOPLEFT", OffsetX, OffsetY)
    Button.SearchText = Text

    local function FindIndex()
        local Current = GetValue()
        for Index, Option in ipairs(Options) do
            if Option.Value == Current then
                return Index
            end
        end
        return 1
    end

    function Button:Refresh()
        self:SetText(Text .. ": " .. Options[FindIndex()].Text)
    end

    Button:SetScript("OnClick", function(Self)
        local NextIndex = FindIndex() % #Options + 1
        SetValue(Options[NextIndex].Value)
        Self:Refresh()
    end)
    return Button
end

function Widgets.CreateButton(Parent, Text, OffsetX, OffsetY, Width, OnClick)
    local Button = Widgets.CreateStyledButton(Parent, Text, Width, 24, Widgets.Colors.Field, Widgets.Colors.FieldHover, OnClick)
    Button:SetPoint("TOPLEFT", OffsetX, OffsetY)
    Button.SearchText = Text
    function Button:Refresh()
    end
    return Button
end

local SECTION_HEADER_HEIGHT = 26
local SECTION_GAP = 10

function Widgets.CreateSectionStack(Content)
    local Stack = { Content = Content, Sections = {} }

    function Stack:Layout()
        local CursorY = 0
        for _, Section in ipairs(self.Sections) do
            Section.Header:ClearAllPoints()
            Section.Header:SetPoint("TOPLEFT", self.Content, "TOPLEFT", 0, -CursorY)
            Section.Header:SetPoint("TOPRIGHT", self.Content, "TOPRIGHT", 0, -CursorY)
            CursorY = CursorY + SECTION_HEADER_HEIGHT + 6
            Section.Toggle.Caption:SetText(Section.Expanded == true and "-" or "+")
            Section.Body:SetShown(Section.Expanded)
            if Section.Expanded == true then
                Section.Body:ClearAllPoints()
                Section.Body:SetPoint("TOPLEFT", self.Content, "TOPLEFT", 12, -CursorY)
                CursorY = CursorY + Section.BodyHeight + SECTION_GAP
            end
        end
        self.Content:SetHeight(CursorY + 10)
    end

    function Stack:AddSection(Title, BodyHeight)
        local Colors = Widgets.Colors
        local Section = { Expanded = true, BodyHeight = BodyHeight }

        local Header = CreateFrame("Button", nil, self.Content)
        Header:SetHeight(SECTION_HEADER_HEIGHT)
        local Fill = Header:CreateTexture(nil, "BACKGROUND")
        Fill:SetAllPoints()
        Fill:SetColorTexture(1, 0.82, 0, 0.1)
        local Line = Header:CreateTexture(nil, "ARTWORK")
        Line:SetPoint("BOTTOMLEFT")
        Line:SetPoint("BOTTOMRIGHT")
        Line:SetHeight(1)
        Line:SetColorTexture(1, 0.82, 0, 0.5)
        Header:SetHighlightTexture(Widgets.WHITE, "ADD")
        Header:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.05)
        local Caption = Header:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        Caption:SetPoint("CENTER")
        Caption:SetText(Title)

        local Toggle = Widgets.CreateStyledButton(Header, "-", 18, 18, Colors.Red, Colors.RedHover, function()
            Section.Expanded = Section.Expanded == false
            Stack:Layout()
        end)
        Toggle:SetPoint("RIGHT", -4, 0)
        Toggle.Caption:SetTextColor(1, 0.82, 0, 1)
        Header:SetScript("OnClick", function()
            Toggle:Click()
        end)

        local Body = CreateFrame("Frame", nil, self.Content)
        Body:SetSize(500, BodyHeight)

        Section.Header = Header
        Section.Toggle = Toggle
        Section.Body = Body
        table.insert(self.Sections, Section)
        self:Layout()
        return Body
    end

    return Stack
end
