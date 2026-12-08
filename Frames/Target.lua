local AddonName, MUF = ...

MUF:RegisterSpawner(function(Self)
    Self:SpawnUnitFrame("target", "Target",
    {
        GlobalEvents = { "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" },
        UseBlizzardAuras = true,
    })
    local TargetUnitFrame = Self.Frames.Target
    if TargetUnitFrame ~= nil and Self.BlizzardAuras:Install(TargetUnitFrame) == true then
        TargetUnitFrame.UseBlizzardAuras = true
    end
end)
