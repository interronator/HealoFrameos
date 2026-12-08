local AddonName, MUF = ...

local BigIconProbe = {}
MUF.BigIconProbe = BigIconProbe

local MIN_SIZE = 40
local MAX_SIZE = 260
local MAX_LINES = 60
local SKIP_NAMES = { "MultiBar", "Stance", "ActionButton", "MainActionBar", "PetAction", "Bag", "Micro", "Chat", "Minimap", "Character", "Spellbook", "MyChat", "MyXPBar", "Portrait", "Details" }

function BigIconProbe:Out(Text)
    print(Text)
    if MyLog ~= nil then
        MyLog:Log("BigIcons", Text)
    end
end

function BigIconProbe:Safe(Value)
    return MUF.BlizzardAuras:Safe(Value)
end

function BigIconProbe:IsKnownNumber(Value)
    return type(Value) == "number" and MUF.IsSecret(Value) == false
end

function BigIconProbe:LooksLikeIcon(Frame)
    return Frame.Cooldown ~= nil or Frame.cooldown ~= nil or Frame.Icon ~= nil or Frame.icon ~= nil or Frame.CountFrame ~= nil
end

-- Returns a description when the frame is a large square on screen (or an icon whose size is hidden).
function BigIconProbe:Inspect(Frame, ScreenScale)
    if Frame:IsForbidden() == true then
        self.ForbiddenCount = self.ForbiddenCount + 1
        return nil
    end
    local Visible = Frame:IsVisible()
    if MUF.IsSecret(Visible) == true or Visible ~= true then
        return nil
    end
    local Width, Height, Scale = Frame:GetWidth(), Frame:GetHeight(), Frame:GetEffectiveScale()
    local Known = self:IsKnownNumber(Width) == true and self:IsKnownNumber(Height) == true and self:IsKnownNumber(Scale) == true
    if Known == false and self:LooksLikeIcon(Frame) == false then
        return nil
    end
    local SizeText = "size=SECRET"
    if Known == true then
        local ScreenWidth = Width * Scale / ScreenScale
        local ScreenHeight = Height * Scale / ScreenScale
        if ScreenWidth < MIN_SIZE or ScreenWidth > MAX_SIZE or ScreenHeight < ScreenWidth * 0.8 or ScreenHeight > ScreenWidth * 1.25 then
            return nil
        end
        SizeText = string.format("screen=%.0fx%.0f own=%.0fx%.0f", ScreenWidth, ScreenHeight, Width, Height)
    end
    local Chain = MUF.BlizzardAuras:GetChain(Frame)
    for _, Skip in ipairs(SKIP_NAMES) do
        if string.find(Chain, Skip, 1, true) ~= nil then
            return nil
        end
    end
    local Parent = Frame:GetParent()
    local ParentScale = Parent ~= nil and self:Safe(Parent:GetScale()) or "-"
    return string.format("big %s scale=%s parentScale=%s effScale=%s left=%s bottom=%s strata=%s icon=%s chain=%s", SizeText, self:Safe(Frame:GetScale()), ParentScale, self:Safe(Scale), self:Safe(Frame:GetLeft()), self:Safe(Frame:GetBottom()), self:Safe(Frame:GetFrameStrata()), tostring(self:LooksLikeIcon(Frame)), Chain)
end

function BigIconProbe:Run()
    local ScreenScale = UIParent:GetEffectiveScale()
    local Checked = 0
    local Found = 0
    self.ForbiddenCount = 0
    local Frame = EnumerateFrames()
    while Frame ~= nil and Found < MAX_LINES do
        Checked = Checked + 1
        local Success, Line = pcall(self.Inspect, self, Frame, ScreenScale)
        if Success == true and Line ~= nil then
            Found = Found + 1
            self:Out(Line)
        end
        Frame = EnumerateFrames(Frame)
    end
    local Cvars = {}
    for _, Name in ipairs({ "nameplateShowSelf", "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriends", "nameplateSelfScale", "nameplateGlobalScale", "nameplateShowDebuffsOnFriendly", "nameplateShowPersonalCooldowns" }) do
        Cvars[#Cvars + 1] = Name .. "=" .. self:Safe(GetCVar(Name))
    end
    self:Out("bigicons cvars: " .. table.concat(Cvars, " "))
    self:Out(string.format("bigicons: checked %d frames, listed %d, forbidden %d, combat=%s", Checked, Found, self.ForbiddenCount, tostring(InCombatLockdown())))
end
