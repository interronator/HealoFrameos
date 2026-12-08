local AddonName, MUF = ...

MUF:RegisterSpawner(function(Self)
    Self:SpawnUnitFrame("pet", "Pet",
    {
        UnitEvents = { { Event = "UNIT_PET", Unit = "player" } },
    })
end)
