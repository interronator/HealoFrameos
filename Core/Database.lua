local AddonName, MUF = ...

MUF.NO_MAIN = "NONE"

local function CopyDefaults(Source, Target)
    for Key, Value in pairs(Source) do
        if type(Value) == "table" then
            if type(Target[Key]) ~= "table" then
                Target[Key] = {}
            end
            CopyDefaults(Value, Target[Key])
        elseif Target[Key] == nil then
            Target[Key] = Value
        end
    end
end

function MUF:InitDatabase()
    MyUnitFramesDB = MyUnitFramesDB or {}
    MyUnitFramesDB.Profiles = MyUnitFramesDB.Profiles or {}

    local ProfileName = self:GetCharacterKey()
    MyUnitFramesDB.Profiles[ProfileName] = MyUnitFramesDB.Profiles[ProfileName] or {}

    -- With a main chosen, every character works directly on the main's settings, so a
    -- change made on any of them is the same change for all.
    local Main = MyUnitFramesDB.Main
    if Main ~= nil and MyUnitFramesDB.Profiles[Main] == nil then
        Main = nil
        MyUnitFramesDB.Main = nil
    end
    self.ActiveProfile = Main or ProfileName
    self.DB = MyUnitFramesDB.Profiles[self.ActiveProfile]
    CopyDefaults(self.Defaults, self.DB)

    if self.DB.ShortBuffsApplied ~= true then
        self.DB.ShortBuffsApplied = true
        for _, Settings in pairs(self.DB.Frames) do
            Settings.MaxBuffMinutes = 15
        end
        self.DB.Frames.Party.HideLongBuffs = true
        self.DB.Frames.Raid.HideLongBuffs = true
    end

    if self.DB.PartyBuffsDefaultApplied ~= true then
        self.DB.PartyBuffsDefaultApplied = true
        self.DB.Frames.Party.ShowBuffs = true
    end

    if self.DB.PartyPetsDefaultApplied ~= true then
        self.DB.PartyPetsDefaultApplied = true
        self.DB.Frames.Party.ShowPartyPets = true
    end
end

function MUF:GetCharacterKey()
    return UnitName("player") .. "-" .. GetRealmName()
end

function MUF:GetMainOptions()
    local Names = {}
    for Name in pairs(MyUnitFramesDB.Profiles) do
        Names[#Names + 1] = Name
    end
    table.sort(Names)
    local Options = { { Value = MUF.NO_MAIN, Text = "None" } }
    local Current = self:GetCharacterKey()
    for _, Name in ipairs(Names) do
        local Text = Name
        if Name == Current then
            Text = Name .. " (this character)"
        end
        Options[#Options + 1] = { Value = Name, Text = Text }
    end
    return Options
end

function MUF:GetMain()
    return MyUnitFramesDB.Main or MUF.NO_MAIN
end

function MUF:SetMain(Name)
    if Name == MUF.NO_MAIN or MyUnitFramesDB.Profiles[Name] == nil then
        Name = nil
    end
    if Name == MyUnitFramesDB.Main then
        return
    end
    MyUnitFramesDB.Main = Name
    ReloadUI()
end

function MUF:ResetDatabase()
    MyUnitFramesDB.Profiles[self.ActiveProfile or self:GetCharacterKey()] = {}
    ReloadUI()
end
