local AddonName, MUF = ...

local Portrait = {}
MUF.Portrait = Portrait

Portrait.Events = { "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED" }

local BADGE_WIDTH = 20
local BADGE_HEIGHT = 14
local CLASS_ICON_SIZE = 16
local MODEL_RETRIES = 6
local MODEL_RETRY_DELAY = 0.25

local BORDER_BACKDROP =
{
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10,
}

function Portrait:Create(UnitFrame)
    local Texture = UnitFrame:CreateTexture(nil, "ARTWORK")
    Texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    UnitFrame.Portrait = Texture

    local Model = CreateFrame("PlayerModel", nil, UnitFrame)
    Model:SetAllPoints(Texture)
    Model:SetFrameLevel(UnitFrame:GetFrameLevel() + 1)
    UnitFrame.PortraitModel = Model
    Model:SetScript("OnModelLoaded", function(Self)
        Portrait.FrameModel(Self)
        if Self:IsShown() == true then
            UnitFrame.Portrait:SetAlpha(0)
        end
    end)
    UnitFrame.NameBar:SetFrameLevel(UnitFrame:GetFrameLevel() + 2)

    local Border = CreateFrame("Frame", nil, UnitFrame, "BackdropTemplate")
    Border:SetBackdrop(BORDER_BACKDROP)
    Border:SetBackdropBorderColor(0.75, 0.75, 0.75, 1)
    Border:SetFrameLevel(UnitFrame:GetFrameLevel() + 3)
    Border:SetPoint("TOPLEFT", Texture, "TOPLEFT", -3, 3)
    Border:SetPoint("BOTTOMRIGHT", Texture, "BOTTOMRIGHT", 3, -3)
    UnitFrame.PortraitBorder = Border

    local NameBar = UnitFrame.NameBar

    UnitFrame.LevelBadge = NameBar:CreateTexture(nil, "OVERLAY", nil, 1)
    UnitFrame.LevelBadge:SetColorTexture(0, 0, 0, 0)
    UnitFrame.LevelBadge:SetSize(BADGE_WIDTH, BADGE_HEIGHT)
    UnitFrame.LevelBadge:SetPoint("TOPRIGHT", Texture, "TOPLEFT", -5, 0)

    UnitFrame.ClassIcon = NameBar:CreateTexture(nil, "OVERLAY", nil, 1)
    UnitFrame.ClassIcon:SetSize(CLASS_ICON_SIZE, CLASS_ICON_SIZE)
    UnitFrame.ClassIcon:SetPoint("BOTTOMRIGHT", Texture, "BOTTOMLEFT", -4, 0)
    UnitFrame.ClassIcon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
end

function Portrait:Layout(UnitFrame)
    local ShowPortrait = UnitFrame.Portrait:IsShown()
    UnitFrame.PortraitBorder:SetShown(ShowPortrait)
    local Use3D = ShowPortrait == true and UnitFrame.Settings.Portrait3D == true
    UnitFrame.PortraitModel:SetShown(Use3D)
    UnitFrame.Portrait:SetAlpha(Use3D == true and 0 or 1)
    UnitFrame.LevelBadge:SetShown(ShowPortrait)

    UnitFrame.LevelText:SetDrawLayer("OVERLAY", 2)
    UnitFrame.LevelText:ClearAllPoints()
    UnitFrame.NameText:ClearAllPoints()
    UnitFrame.NameText:SetPoint("LEFT", 4, 0)
    local FontPath, FontSize = GameFontNormalSmall:GetFont()
    if ShowPortrait == true then
        UnitFrame.LevelText:SetFont(FontPath, FontSize + 2, "THICKOUTLINE")
        UnitFrame.LevelText:SetShadowColor(1, 1, 1, 0.35)
        UnitFrame.LevelText:SetShadowOffset(0, 0)
        UnitFrame.LevelText:SetPoint("CENTER", UnitFrame.LevelBadge, "CENTER", 0, 0)
        UnitFrame.NameText:SetPoint("RIGHT", UnitFrame.NameBar, "RIGHT", -4, 0)
        UnitFrame.NameText:SetJustifyH("CENTER")
        return
    end
    UnitFrame.LevelText:SetFont(FontPath, FontSize, "")
    UnitFrame.LevelText:SetShadowColor(0, 0, 0, 1)
    UnitFrame.LevelText:SetShadowOffset(1, -1)
    UnitFrame.NameText:SetJustifyH("LEFT")
    UnitFrame.LevelText:SetPoint("RIGHT", UnitFrame.NameBar, "RIGHT", -4, 0)
    UnitFrame.NameText:SetPoint("RIGHT", UnitFrame.LevelText, "LEFT", -4, 0)
end

function Portrait.ReadGuid(Unit)
    local Success, Guid = pcall(UnitGUID, Unit)
    if Success == false or Guid == nil or MUF.IsSecret(Guid) == true then
        return nil
    end
    return Guid
end

function Portrait.IsModelLoaded(Model)
    if Model.GetModelFileID == nil then
        return false
    end
    local Success, FileId = pcall(Model.GetModelFileID, Model)
    return Success == true and FileId ~= nil and MUF.IsSecret(FileId) == false and FileId ~= 0
end

function Portrait.FrameModel(Model)
    Model:SetPortraitZoom(1)
    Model:SetCamDistanceScale(1)
end

-- Setting a unit whose model is not ready leaves the previous model (the last player)
-- on screen and still reports it as loaded, so the old model is cleared first.
function Portrait:ApplyModel(UnitFrame, Attempt, KeepOld)
    if UnitFrame.Unit == nil then
        return
    end
    local Model = UnitFrame.PortraitModel
    if Attempt == 1 then
        UnitFrame.ModelRequest = (UnitFrame.ModelRequest or 0) + 1
        if KeepOld ~= true then
            Model:ClearModel()
        end
    end
    Model:SetUnit(UnitFrame.Unit)
    Portrait.FrameModel(Model)

    local Loaded = Portrait.IsModelLoaded(Model)
    UnitFrame.Portrait:SetAlpha(Loaded == true and 0 or 1)
    if Loaded == true or Attempt >= MODEL_RETRIES then
        return
    end

    local Unit = UnitFrame.Unit
    local Request = UnitFrame.ModelRequest
    C_Timer.After(MODEL_RETRY_DELAY, function()
        if UnitFrame.PortraitModel:IsShown() == false or UnitFrame.Unit ~= Unit or UnitFrame.ModelRequest ~= Request then
            return
        end
        Portrait:ApplyModel(UnitFrame, Attempt + 1)
    end)
end

-- The same unit refreshed again keeps its model, so it does not blink or restart.
function Portrait:RefreshModel(UnitFrame, Event)
    local Model = UnitFrame.PortraitModel
    local Guid = Portrait.ReadGuid(UnitFrame.Unit)
    local SameUnit = Guid ~= nil and Guid == UnitFrame.ModelGuid
    UnitFrame.ModelGuid = Guid
    if Event == nil and SameUnit == true and Portrait.IsModelLoaded(Model) == true then
        return
    end
    local KeepOld = Guid == nil and Event == nil and UnitFrame.Options.PollAll == true
    self:ApplyModel(UnitFrame, 1, KeepOld)
end

function Portrait:Update(UnitFrame, Event)
    if UnitFrame.Portrait:IsShown() == false then
        UnitFrame.ClassIcon:Hide()
        return
    end
    SetPortraitTexture(UnitFrame.Portrait, UnitFrame.Unit)

    if UnitFrame.PortraitModel:IsShown() == true then
        self:RefreshModel(UnitFrame, Event)
    end

    local Coords = nil
    local IsPlayer = UnitIsPlayer(UnitFrame.Unit)
    if MUF.IsSecret(IsPlayer) == false and IsPlayer == true then
        local _, ClassToken = UnitClass(UnitFrame.Unit)
        if ClassToken ~= nil and MUF.IsSecret(ClassToken) == false then
            Coords = CLASS_ICON_TCOORDS[ClassToken]
        end
    end
    if Coords == nil then
        UnitFrame.ClassIcon:Hide()
        return
    end
    UnitFrame.ClassIcon:SetTexCoord(Coords[1], Coords[2], Coords[3], Coords[4])
    UnitFrame.ClassIcon:Show()
end
