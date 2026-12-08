local AddonName, MUF = ...

MUF:RegisterSpawner(function(Self)
    Self:SpawnUnitFrame("player", "Player", {})
end)
