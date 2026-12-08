local AddonName, MUF = ...

local BlizzardAuraProbe = {}
MUF.BlizzardAuraProbe = BlizzardAuraProbe

local MAX_LINES = 80

function BlizzardAuraProbe:Out(Text)
    print(Text)
    if MyLog ~= nil then
        MyLog:Log("BlizzAuras", Text)
    end
end

function BlizzardAuraProbe:Describe(Value)
    local ValueType = type(Value)
    if ValueType == "table" then
        if Value.GetObjectType ~= nil then
            local Name = Value.GetName ~= nil and Value:GetName() or "-"
            return "frame:" .. tostring(Value:GetObjectType()) .. ":" .. tostring(Name)
        end
        return "table"
    end
    if ValueType == "function" then
        return "function"
    end
    return ValueType .. "=" .. tostring(Value)
end

function BlizzardAuraProbe:DumpKeys(Owner, Label)
    local Keys = {}
    for Key, Value in pairs(Owner) do
        if type(Key) == "string" then
            table.insert(Keys, Key .. "(" .. self:Describe(Value) .. ")")
        end
    end
    table.sort(Keys)
    local Line = ""
    local Count = 0
    for _, Entry in ipairs(Keys) do
        if string.find(string.lower(Entry), "aura") ~= nil or string.find(string.lower(Entry), "buff") ~= nil or string.find(string.lower(Entry), "debuff") ~= nil then
            Line = Line .. Entry .. "; "
            Count = Count + 1
            if string.len(Line) > 220 then
                self:Out(Label .. ": " .. Line)
                Line = ""
            end
        end
    end
    if Line ~= "" then
        self:Out(Label .. ": " .. Line)
    end
    self:Out(Label .. ": " .. Count .. " aura-related keys of " .. #Keys)
end

function BlizzardAuraProbe:Run()
    local Target = _G.TargetFrame
    if Target == nil then
        self:Out("no TargetFrame")
        return
    end
    self:Out(string.format("TargetFrame shown=%s parent=%s alpha=%s", tostring(Target:IsShown()), tostring(Target:GetParent() ~= nil and Target:GetParent():GetName()), tostring(Target:GetAlpha())))
    self:DumpKeys(Target, "TargetFrame")
    local Pools = Target.auraPools
    if Pools ~= nil then
        self:Out("auraPools type=" .. self:Describe(Pools))
        self:DumpKeys(Pools, "auraPools")
        local Listed = 0
        local Success, Error = pcall(function()
            for Frame, Extra in Pools:EnumerateActive() do
                Listed = Listed + 1
                if Listed <= 12 then
                    self:Out(string.format("active %d: %s parent=%s shown=%s auraInstanceID=%s isHarmful=%s", Listed, self:Describe(Frame), self:Describe(Frame:GetParent()), tostring(Frame:IsShown()), tostring(Frame.auraInstanceID), tostring(Frame.isHarmful)))
                end
            end
        end)
        self:Out("EnumerateActive ok=" .. tostring(Success) .. " count=" .. Listed .. " " .. (Success == true and "" or tostring(Error)))
    end
    local Globals = 0
    for Name, Value in pairs(_G) do
        if type(Name) == "string" and type(Value) == "table" and string.find(Name, "^TargetFrame") ~= nil and (string.find(Name, "Debuff") ~= nil or string.find(Name, "Buff") ~= nil) then
            Globals = Globals + 1
            if Globals <= MAX_LINES then
                self:Out("global " .. Name .. " " .. self:Describe(Value))
            end
        end
    end
    self:Out("target globals with buff/debuff: " .. Globals)
    for _, FunctionName in ipairs({ "TargetFrame_UpdateAuras", "TargetFrame_UpdateBuffAnchor", "TargetFrame_UpdateDebuffAnchor" }) do
        self:Out(FunctionName .. " = " .. tostring(_G[FunctionName] ~= nil))
    end
    self:Out("TargetFrame.UpdateAuras=" .. tostring(Target.UpdateAuras ~= nil))
    local ChildCount = 0
    for _, Child in ipairs({ Target:GetChildren() }) do
        ChildCount = ChildCount + 1
        if ChildCount <= 25 then
            self:Out("child " .. ChildCount .. " " .. self:Describe(Child))
        end
    end
end
