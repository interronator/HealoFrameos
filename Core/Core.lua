local AddonName, MUF = ...

MUF.Name = AddonName
MUF.Frames = {}
MUF.Spawners = {}
MUF.PendingActions = {}
MUF.EventHandlers = {}

MUF.EventFrame = CreateFrame("Frame")

function MUF:Print(Message)
    print("|cff33ccffHealo Frameos|r: " .. tostring(Message))
end

function MUF:RegisterEvent(Event, Handler)
    if self.EventHandlers[Event] == nil then
        self.EventHandlers[Event] = {}
        self.EventFrame:RegisterEvent(Event)
    end
    table.insert(self.EventHandlers[Event], Handler)
end

MUF.EventFrame:SetScript("OnEvent", function(_, Event, ...)
    local Handlers = MUF.EventHandlers[Event]
    if Handlers == nil then
        return
    end
    for _, Handler in ipairs(Handlers) do
        Handler(MUF, ...)
    end
end)

function MUF:RunWhenOutOfCombat(Action)
    if InCombatLockdown() == false then
        Action()
        return
    end
    table.insert(self.PendingActions, Action)
end

MUF:RegisterEvent("PLAYER_REGEN_ENABLED", function(Self)
    local Actions = Self.PendingActions
    Self.PendingActions = {}
    for _, Action in ipairs(Actions) do
        Action()
    end
end)

function MUF:RegisterSpawner(Spawner)
    table.insert(self.Spawners, Spawner)
end

function MUF:SpawnAll()
    for _, Spawner in ipairs(self.Spawners) do
        Spawner(self)
    end
end

MUF:RegisterEvent("ADDON_LOADED", function(Self, LoadedName)
    if LoadedName ~= AddonName then
        return
    end
    Self:InitDatabase()
end)

MUF:RegisterEvent("PLAYER_LOGIN", function(Self)
    Self:RunWhenOutOfCombat(function()
        Self:HideBlizzardFrames()
        Self:SpawnAll()
    end)
end)
