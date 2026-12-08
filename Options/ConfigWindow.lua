local AddonName, MUF = ...

local ConfigWindow = {}
MUF.ConfigWindow = ConfigWindow

ConfigWindow.TabDefinitions = {}
ConfigWindow.Tabs = {}

ConfigWindow.GroupByTitle =
{
    General = "General",
    Player = "Unit Frames",
    Pet = "Unit Frames",
    Target = "Unit Frames",
    ["Target's Target"] = "Unit Frames",
    Focus = "Unit Frames",
    Party = "Unit Frames",
    Raid = "Unit Frames",
}
ConfigWindow.DEFAULT_GROUP = "Extras"
ConfigWindow.WIDTH = 800
ConfigWindow.HEIGHT = 580
ConfigWindow.SIDEBAR_WIDTH = 190

function MUF:RegisterConfigTab(Title, BuildFunction)
    table.insert(ConfigWindow.TabDefinitions, { Title = Title, Build = BuildFunction })
end

function ConfigWindow:SelectTab(SelectedIndex)
    local Gold = MUF.Widgets.Colors.Gold
    for Index, Tab in ipairs(self.Tabs) do
        local IsSelected = Index == SelectedIndex
        Tab.Content:SetShown(IsSelected)
        Tab.Selection:SetShown(IsSelected)
        if IsSelected == true then
            Tab.Label:SetTextColor(1, 1, 1, 1)
            self.SectionTitle:SetText(Tab.Title)
            for _, Widget in ipairs(Tab.Widgets) do
                Widget:Refresh()
            end
        end
        if IsSelected == false then
            Tab.Label:SetTextColor(Gold[1], Gold[2], Gold[3], 1)
        end
    end
end

function ConfigWindow:RefreshMoveButton()
    if self.MoveButton == nil then
        return
    end
    if self.SnapCheck ~= nil then
        self.SnapCheck:Refresh()
    end
    if MUF.DB.Locked == false then
        self.MoveButton:SetText("Lock UI")
        return
    end
    self.MoveButton:SetText("Edit Mode")
end

function ConfigWindow:RefreshCurrent()
    self:RefreshMoveButton()
    for _, Tab in ipairs(self.Tabs) do
        if Tab.Content:IsShown() == true then
            for _, Widget in ipairs(Tab.Widgets) do
                Widget:Refresh()
            end
        end
    end
end

function ConfigWindow:TabMatches(Tab, Query)
    if string.find(string.lower(Tab.Title), Query, 1, true) ~= nil then
        return true
    end
    for _, Widget in ipairs(Tab.Widgets) do
        local Text = Widget.SearchText
        if Text ~= nil and string.find(string.lower(Text), Query, 1, true) ~= nil then
            return true
        end
    end
    return false
end

function ConfigWindow:ApplySearch(RawQuery)
    local Query = string.lower(strtrim(RawQuery or ""))
    local FirstMatch = nil
    for Index, Tab in ipairs(self.Tabs) do
        local Matches = Query == "" or self:TabMatches(Tab, Query)
        Tab.Button:SetAlpha(Matches == true and 1 or 0.3)
        if Matches == true and Query ~= "" and FirstMatch == nil then
            FirstMatch = Index
        end
    end
    if FirstMatch ~= nil then
        self:SelectTab(FirstMatch)
    end
end

function ConfigWindow:BuildTopBar(Window)
    local Widgets = MUF.Widgets
    local Colors = Widgets.Colors

    local Title = Window:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    Title:SetPoint("TOPLEFT", 22, -14)
    Title:SetText("|cffffffffMy|r|cffffd100UnitFrames|r")

    local SearchBox = CreateFrame("EditBox", nil, Window, "BackdropTemplate")
    SearchBox:SetSize(240, 24)
    SearchBox:SetPoint("TOPLEFT", 250, -16)
    SearchBox:SetAutoFocus(false)
    SearchBox:SetFontObject("GameFontHighlight")
    SearchBox:SetTextInsets(24, 8, 0, 0)
    Widgets.ApplyBox(SearchBox, Colors.Field, Colors.GoldDim)
    local Hint = SearchBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    Hint:SetPoint("LEFT", 24, 0)
    Hint:SetText("Search")
    local Icon = SearchBox:CreateTexture(nil, "OVERLAY")
    Icon:SetSize(14, 14)
    Icon:SetPoint("LEFT", 6, 0)
    Icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    SearchBox:SetScript("OnEscapePressed", function(Self)
        Self:SetText("")
        Self:ClearFocus()
    end)
    SearchBox:SetScript("OnEnterPressed", SearchBox.ClearFocus)
    SearchBox:SetScript("OnTextChanged", function(Self)
        Hint:SetShown(Self:GetText() == "")
        ConfigWindow:ApplySearch(Self:GetText())
    end)
    self.SearchBox = SearchBox

    local CloseButton = Widgets.CreateStyledButton(Window, "X", 26, 26, Colors.Red, Colors.RedHover, function()
        Window:Hide()
    end)
    CloseButton:SetPoint("TOPRIGHT", -14, -14)
    CloseButton.Caption:SetTextColor(1, 0.82, 0, 1)

    local ResetButton = Widgets.CreateStyledButton(Window, "Reset All", 90, 24, Colors.Red, Colors.RedHover, function()
        MUF:ResetDatabase()
    end)
    ResetButton:SetPoint("RIGHT", CloseButton, "LEFT", -14, 0)

    local MoveButton = Widgets.CreateStyledButton(Window, "Edit Mode", 90, 24, Colors.Red, Colors.RedHover, function()
        MUF:SetLocked(MUF.DB.Locked == false)
    end)
    MoveButton:SetPoint("RIGHT", ResetButton, "LEFT", -8, 0)
    self.MoveButton = MoveButton

    local SnapCheck = Widgets.CreateCheckbox(Window, "Snap", 0, 0,
        function()
            return MUF.DB.Grid.Enabled
        end,
        function(Value)
            MUF.MoverGrid:SetEnabled(Value)
        end)
    SnapCheck:ClearAllPoints()
    SnapCheck:SetPoint("RIGHT", MoveButton, "LEFT", -52, 0)
    SnapCheck:SetScript("OnEnter", function(Self)
        GameTooltip:SetOwner(Self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Snap to grid while moving UI elements")
        GameTooltip:Show()
    end)
    SnapCheck:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    self.SnapCheck = SnapCheck
    self:RefreshMoveButton()

    local Divider = Window:CreateTexture(nil, "ARTWORK")
    Divider:SetPoint("TOPLEFT", 4, -52)
    Divider:SetPoint("TOPRIGHT", -4, -52)
    Divider:SetHeight(2)
    Divider:SetColorTexture(0.35, 0.28, 0.05, 1)
end

function ConfigWindow:BuildSidebar(Window)
    local Widgets = MUF.Widgets
    local SidebarBackground = Window:CreateTexture(nil, "BACKGROUND")
    SidebarBackground:SetPoint("TOPLEFT", 4, -54)
    SidebarBackground:SetPoint("BOTTOMLEFT", 4, 28)
    SidebarBackground:SetWidth(self.SIDEBAR_WIDTH)
    SidebarBackground:SetColorTexture(0.09, 0.075, 0.06, 1)

    local SidebarEdge = Window:CreateTexture(nil, "ARTWORK")
    SidebarEdge:SetPoint("TOPLEFT", SidebarBackground, "TOPRIGHT", 0, 0)
    SidebarEdge:SetPoint("BOTTOMLEFT", SidebarBackground, "BOTTOMRIGHT", 0, 0)
    SidebarEdge:SetWidth(2)
    SidebarEdge:SetColorTexture(0.35, 0.28, 0.05, 1)

    local ContentArea = CreateFrame("Frame", nil, Window)
    ContentArea:SetPoint("TOPLEFT", self.SIDEBAR_WIDTH + 20, -64)
    ContentArea:SetPoint("BOTTOMRIGHT", -18, 36)
    self.ContentArea = ContentArea

    local HeaderBar = ContentArea:CreateTexture(nil, "BACKGROUND")
    HeaderBar:SetPoint("TOPLEFT")
    HeaderBar:SetPoint("TOPRIGHT")
    HeaderBar:SetHeight(28)
    HeaderBar:SetColorTexture(1, 0.82, 0, 0.12)
    local HeaderLine = ContentArea:CreateTexture(nil, "ARTWORK")
    HeaderLine:SetPoint("BOTTOMLEFT", HeaderBar, "BOTTOMLEFT")
    HeaderLine:SetPoint("BOTTOMRIGHT", HeaderBar, "BOTTOMRIGHT")
    HeaderLine:SetHeight(1)
    HeaderLine:SetColorTexture(1, 0.82, 0, 0.6)
    local SectionTitle = ContentArea:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    SectionTitle:SetPoint("CENTER", HeaderBar, "CENTER")
    self.SectionTitle = SectionTitle

    local CursorY = -62
    local LastGroup = nil
    for Index, Definition in ipairs(self.TabDefinitions) do
        local Group = self.GroupByTitle[Definition.Title] or self.DEFAULT_GROUP
        if Group ~= LastGroup then
            if LastGroup ~= nil then
                CursorY = CursorY - 14
            end
            local GroupBar = CreateFrame("Frame", nil, Window, "BackdropTemplate")
            GroupBar:SetPoint("TOPLEFT", 8, CursorY)
            GroupBar:SetSize(self.SIDEBAR_WIDTH - 8, 28)
            Widgets.ApplyBox(GroupBar, { 0.03, 0.025, 0.02, 1 }, { 0.2, 0.16, 0.05, 1 })
            local GroupText = GroupBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            GroupText:SetPoint("LEFT", 12, 0)
            GroupText:SetTextColor(1, 1, 1, 1)
            GroupText:SetText(Group)
            CursorY = CursorY - 34
            LastGroup = Group
        end

        local Button = CreateFrame("Button", nil, Window)
        Button:SetPoint("TOPLEFT", 8, CursorY)
        Button:SetSize(self.SIDEBAR_WIDTH - 8, 26)
        local Selection = Button:CreateTexture(nil, "BACKGROUND")
        Selection:SetAllPoints()
        Selection:SetColorTexture(1, 0.82, 0, 0.14)
        Selection:Hide()
        local Label = Button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        Label:SetPoint("LEFT", 22, 0)
        Label:SetText(Definition.Title)
        Button:SetHighlightTexture(Widgets.WHITE, "ADD")
        Button:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.07)
        Button:SetScript("OnClick", function()
            ConfigWindow:SelectTab(Index)
        end)

        local Scroll = CreateFrame("ScrollFrame", nil, ContentArea)
        Scroll:SetPoint("TOPLEFT", 0, -40)
        Scroll:SetPoint("BOTTOMRIGHT", 0, 0)
        Scroll:Hide()
        local Content = CreateFrame("Frame", nil, Scroll)
        Content:SetSize(self.WIDTH - self.SIDEBAR_WIDTH - 40, 400)
        Scroll:SetScrollChild(Content)
        Scroll:EnableMouseWheel(true)
        Scroll:SetScript("OnMouseWheel", function(Self, Delta)
            local MaxScroll = math.max(Content:GetHeight() - Self:GetHeight(), 0)
            Self:SetVerticalScroll(math.min(math.max(Self:GetVerticalScroll() - Delta * 40, 0), MaxScroll))
        end)

        table.insert(self.Tabs,
        {
            Title = Definition.Title,
            Button = Button,
            Label = Label,
            Selection = Selection,
            Content = Scroll,
            Widgets = Definition.Build(Content),
        })
        CursorY = CursorY - 30
    end
end

function ConfigWindow:BuildFooter(Window)
    local FooterLine = Window:CreateTexture(nil, "ARTWORK")
    FooterLine:SetPoint("BOTTOMLEFT", 4, 27)
    FooterLine:SetPoint("BOTTOMRIGHT", -4, 27)
    FooterLine:SetHeight(2)
    FooterLine:SetColorTexture(0.35, 0.28, 0.05, 1)

    local Version = "?"
    local GetMetadata = (C_AddOns ~= nil and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if GetMetadata ~= nil then
        Version = GetMetadata("MyUnitFrames", "Version") or Version
    end

    local Left = Window:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    Left:SetPoint("BOTTOMLEFT", 14, 9)
    Left:SetText("WoW Forever")
    Left:SetTextColor(0.7, 0.7, 0.7, 1)
    local Right = Window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Right:SetPoint("BOTTOMRIGHT", -14, 8)
    Right:SetText("v" .. Version)
end

function ConfigWindow:Build()
    local Widgets = MUF.Widgets
    local Window = CreateFrame("Frame", "MyUnitFramesConfig", UIParent, "BackdropTemplate")
    Window:SetSize(self.WIDTH, self.HEIGHT)
    Window:SetPoint("CENTER")
    Window:SetFrameStrata("DIALOG")
    Window:SetMovable(true)
    Window:EnableMouse(true)
    Window:SetClampedToScreen(true)
    Window:RegisterForDrag("LeftButton")
    Window:SetScript("OnDragStart", Window.StartMoving)
    Window:SetScript("OnDragStop", Window.StopMovingOrSizing)
    Widgets.ApplyBox(Window, Widgets.Colors.Panel, { 0.45, 0.35, 0.08, 1 })
    Window:SetBackdrop(
    {
        bgFile = Widgets.WHITE,
        edgeFile = Widgets.WHITE,
        edgeSize = 3,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    Window:SetBackdropColor(unpack(Widgets.Colors.Panel))
    Window:SetBackdropBorderColor(0.45, 0.35, 0.08, 1)
    Window:Hide()
    Window:SetScript("OnHide", function()
        if MUF.DB.Locked == false then
            MUF:SetLocked(true)
        end
    end)

    self:BuildTopBar(Window)
    self:BuildSidebar(Window)
    self:BuildFooter(Window)

    table.insert(UISpecialFrames, "MyUnitFramesConfig")
    self.Window = Window
end

function ConfigWindow:Toggle()
    if self.Window == nil then
        self:Build()
        self:SelectTab(1)
    end
    if self.Window:IsShown() == true then
        self.Window:Hide()
        return
    end
    self.Window:Show()
    for Index, Tab in ipairs(self.Tabs) do
        if Tab.Content:IsShown() == true then
            self:SelectTab(Index)
        end
    end
end

MUF:RegisterEvent("PLAYER_LOGIN", function(Self)
    local Panel = CreateFrame("Frame")
    Panel.name = "MyUnitFrames"
    MUF.Widgets.CreateButton(Panel, "Open MyUnitFrames options", 16, -16, 200, function()
        ConfigWindow:Toggle()
    end)
    if Settings ~= nil and Settings.RegisterCanvasLayoutCategory ~= nil then
        pcall(function()
            local Category = Settings.RegisterCanvasLayoutCategory(Panel, Panel.name)
            Settings.RegisterAddOnCategory(Category)
        end)
    end
end)
