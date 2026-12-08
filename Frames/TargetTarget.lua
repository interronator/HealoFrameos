local AddonName, MUF = ...

MUF:RegisterSpawner(function(Self)
    Self:SpawnUnitFrame("targettarget", "TargetTarget",
    {
        UnitEvents = { { Event = "UNIT_TARGET", Unit = "target" } },
        GlobalEvents = { "PLAYER_TARGET_CHANGED" },
        PollInterval = 0.25,
        PollAll = true,
    })
end)
