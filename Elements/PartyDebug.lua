local AddonName, MUF = ...

local PartyDebug = {}
MUF.PartyDebug = PartyDebug

local PARTY_UNIT = "party1"

function PartyDebug:Out(Text)
    print(Text)
    if MyLog ~= nil then
        MyLog:Log("PartyDebug", Text)
    end
end

function PartyDebug:Describe(Value)
    if MUF.IsSecret(Value) == true then
        return "SECRET"
    end
    return tostring(Value)
end

function PartyDebug:CountFilter(Unit, Filter)
    local Success, IDs = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, Unit, Filter, 40)
    if Success == false then
        return "error: " .. tostring(IDs)
    end
    if type(IDs) ~= "table" then
        return "none"
    end
    return tostring(#IDs)
end

function PartyDebug:DescribeFrame(Frame, Label)
    local Name = "-"
    if Frame.GetName ~= nil and Frame:GetName() ~= nil then
        Name = Frame:GetName()
    end
    return string.format("%s name=%s type=%s shown=%s visible=%s parent=%s", Label, tostring(Name), tostring(Frame:GetObjectType()), self:Describe(Frame:IsShown()), self:Describe(Frame:IsVisible()), tostring(Frame:GetParent() ~= nil and Frame:GetParent().GetName ~= nil and Frame:GetParent():GetName() or "?"))
end

function PartyDebug:ListFields(Frame, Label)
    local Names = {}
    for Key, Value in pairs(Frame) do
        if type(Value) == "table" and type(Key) == "string" and Value.GetObjectType ~= nil then
            Names[#Names + 1] = Key
        end
    end
    table.sort(Names)
    self:Out(Label .. " frame fields: " .. table.concat(Names, ","))
end

function PartyDebug:ProbeBlizzard()
    local Roots = { "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer" }
    for _, RootName in ipairs(Roots) do
        local Root = _G[RootName]
        if Root == nil then
            self:Out(RootName .. ": missing")
        else
            self:Out(self:DescribeFrame(Root, RootName))
            self:ListFields(Root, RootName)
        end
    end

    local Members = {}
    if PartyFrame ~= nil then
        for Index = 1, 4 do
            Members[#Members + 1] = { PartyFrame["MemberFrame" .. Index], "PartyFrame.MemberFrame" .. Index }
        end
    end
    for Index = 1, 4 do
        Members[#Members + 1] = { _G["CompactPartyFrameMember" .. Index], "CompactPartyFrameMember" .. Index }
    end
    for _, Entry in ipairs(Members) do
        local Member, Label = Entry[1], Entry[2]
        if Member ~= nil then
            self:Out(self:DescribeFrame(Member, Label) .. " unit=" .. self:Describe(Member.unit))
            self:ListFields(Member, Label)
            for _, Field in ipairs({ "buffFrames", "debuffFrames", "dispelDebuffFrames", "BuffFrame", "DebuffFrame", "AuraFrame" }) do
                local Value = Member[Field]
                if type(Value) == "table" then
                    self:Out(Label .. "." .. Field .. " count=" .. tostring(#Value) .. " first=" .. tostring(Value[1] ~= nil and Value[1].GetName ~= nil and Value[1]:GetName() or "-"))
                end
            end
        end
    end
    self:Out("raid-style party setting: " .. self:Describe(GetCVar("useCompactPartyFrames")))
end

function PartyDebug:Run()
    local Unit = PARTY_UNIT
    if UnitExists(Unit) == false then
        self:Out("partydebug: no party1 unit")
        return
    end
    local Frame = nil
    for _, Child in ipairs({ MUF.Frames.Party:GetChildren() }) do
        if Child.Unit == Unit then
            Frame = Child
        end
    end

    self:Out("party1 helpful=" .. self:CountFilter(Unit, "HELPFUL") .. " helpful|player=" .. self:CountFilter(Unit, "HELPFUL|PLAYER") .. " harmful=" .. self:CountFilter(Unit, "HARMFUL"))
    if Frame == nil then
        self:Out("party1 frame not found")
        return
    end

    local Shown = 0
    for _, Icon in ipairs(Frame.BuffIcons) do
        if Icon:IsShown() == true then
            Shown = Shown + 1
        end
    end
    self:Out(string.format("buff icons=%d shown=%d ShowBuffs=%s MaxAuras=%s OnlyMyBuffs=%s UseBlizzardAuras=%s", #Frame.BuffIcons, Shown, tostring(Frame.Settings.ShowBuffs), tostring(Frame.Settings.MaxAuras), tostring(Frame.Settings.OnlyMyBuffs), tostring(Frame.UseBlizzardAuras)))

    local Parts = Frame.HealPrediction
    local Incoming = MUF.HealPrediction.GetIncoming(Frame, Unit)
    self:Out(string.format("heal prediction: calculator=%s incoming=%s clipShown=%s healWidth=%s healValue=%s healBarShown=%s", tostring(Frame.HealCalculator ~= nil), self:Describe(Incoming), tostring(Parts.Clip:IsShown()), self:Describe(Parts.Heal:GetWidth()), self:Describe(Parts.Heal:GetValue()), tostring(Parts.Heal:IsShown())))
end
