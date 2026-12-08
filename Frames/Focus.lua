local AddonName, MUF = ...

MUF:RegisterSpawner(function(Self)
    Self:SpawnUnitFrame("focus", "Focus",
    {
        GlobalEvents = { "PLAYER_FOCUS_CHANGED" },
    })
end)
