local AddonName, MUF = ...

local BarStyle = {}
MUF.BarStyle = BarStyle

local HIGHLIGHT_ALPHA = 0.22
local SHADE_ALPHA = 0.22
local EDGE_ALPHA = 0.32

function BarStyle.SetGradient(Texture, BottomR, BottomG, BottomB, BottomA, TopR, TopG, TopB, TopA)
    Texture:SetColorTexture(1, 1, 1, 1)
    if Texture.SetGradient ~= nil and CreateColor ~= nil then
        Texture:SetGradient("VERTICAL", CreateColor(BottomR, BottomG, BottomB, BottomA), CreateColor(TopR, TopG, TopB, TopA))
        return
    end
    Texture:SetGradientAlpha("VERTICAL", BottomR, BottomG, BottomB, BottomA, TopR, TopG, TopB, TopA)
end

function BarStyle.AddGloss(Bar)
    local Gloss = {}
    Gloss.Top = Bar:CreateTexture(nil, "ARTWORK", nil, 3)
    BarStyle.SetGradient(Gloss.Top, 1, 1, 1, 0, 1, 1, 1, HIGHLIGHT_ALPHA)
    Gloss.Bottom = Bar:CreateTexture(nil, "ARTWORK", nil, 3)
    BarStyle.SetGradient(Gloss.Bottom, 0, 0, 0, SHADE_ALPHA, 0, 0, 0, 0)
    Gloss.Edge = Bar:CreateTexture(nil, "ARTWORK", nil, 4)
    Gloss.Edge:SetColorTexture(1, 1, 1, EDGE_ALPHA)
    Gloss.Edge:SetHeight(1)
    Bar.Gloss = Gloss
end

function BarStyle.AnchorGloss(Bar)
    local Gloss = Bar.Gloss
    if Gloss == nil then
        return
    end
    local Fill = Bar:GetStatusBarTexture()
    Gloss.Top:ClearAllPoints()
    Gloss.Top:SetPoint("TOPLEFT", Fill, "TOPLEFT")
    Gloss.Top:SetPoint("TOPRIGHT", Fill, "TOPRIGHT")
    Gloss.Top:SetPoint("BOTTOM", Bar, "CENTER")
    Gloss.Bottom:ClearAllPoints()
    Gloss.Bottom:SetPoint("BOTTOMLEFT", Fill, "BOTTOMLEFT")
    Gloss.Bottom:SetPoint("BOTTOMRIGHT", Fill, "BOTTOMRIGHT")
    Gloss.Bottom:SetPoint("TOP", Bar, "CENTER")
    Gloss.Edge:ClearAllPoints()
    Gloss.Edge:SetPoint("TOPLEFT", Fill, "TOPLEFT")
    Gloss.Edge:SetPoint("TOPRIGHT", Fill, "TOPRIGHT")
end

function BarStyle.SetValue(Bar, Value, Key)
    local Interpolation = nil
    if Enum ~= nil and Enum.StatusBarInterpolation ~= nil then
        Interpolation = Enum.StatusBarInterpolation.ExponentialEaseOut
    end
    if Interpolation ~= nil and Bar.SmoothKey == Key then
        Bar:SetValue(Value, Interpolation)
        return
    end
    Bar.SmoothKey = Key
    Bar:SetValue(Value)
end

function BarStyle.UnitKey(Unit)
    local Success, Guid = pcall(UnitGUID, Unit)
    if Success == false or Guid == nil or MUF.IsSecret(Guid) == true then
        return Unit
    end
    return Guid
end
