local AddonName, MUF = ...

local function MakeFrameDefaults(Overrides)
    local Settings =
    {
        Enabled = true,
        Scale = 1,
        Alpha = 1,
        Width = 200,
        ShowPortrait = true,
        Portrait3D = true,
        ShowPower = true,
        ShowHealPrediction = true,
        ShowHotPrediction = true,
        ShowDispelHighlight = true,
        ShowPowerPrediction = true,
        HealthText = "CURRENT_MAX",
        PowerText = "CURRENT_MAX",
        ShowBuffs = false,
        ShowDebuffs = false,
        ShowCastBar = false,
        AuraSize = 18,
        MaxAuras = 16,
        OnlyMyBuffs = false,
        OnlyMyDebuffs = false,
        OnlyDispellableBuffs = false,
        BuffOffsetX = 0,
        BuffOffsetY = 0,
        DebuffOffsetX = 0,
        DebuffOffsetY = 0,
        HideLongBuffs = false,
        MaxBuffMinutes = 15,
        AuraSort = "DEFAULT",
        DebuffTypeBorder = true,
        RangeFade = false,
        Spacing = 14,
        Point = { "CENTER", "CENTER", 0, 0 },
    }
    for Key, Value in pairs(Overrides) do
        Settings[Key] = Value
    end
    return Settings
end

MUF.Defaults =
{
    HideBlizzard = true,
    Locked = true,
    Grid = { Enabled = true, Size = 20 },
    BarTexture = "Interface\\TargetingFrame\\UI-StatusBar",
    PlayerCastBar = { Enabled = true, Width = 300, Height = 24, Scale = 1, FontSize = 12, ShowIcon = true, ShowSpark = true, ShowLatency = true, ShowTime = true, ShowTarget = true, Point = { "CENTER", "CENTER", 0, -200 } },
    UnitTooltip = { Enabled = true, Scale = 1, ShowGuild = true, ShowPvP = true, ShowTarget = true, ShowHealth = true, Point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -30, 140 } },
    FloatingText = { Enabled = true, ShowIcons = true, FontSize = 20, Scale = 1, Speed = 35, Duration = 2.2, CurveWidth = 40, LeftPoint = { "CENTER", "CENTER", -170, 40 }, RightPoint = { "CENTER", "CENTER", 130, 40 } },
    BlizzardMovers = {},
    StanceBar = { Enabled = true, ButtonSize = 30, Spacing = 4, Scale = 1, Point = { "BOTTOM", "BOTTOM", 0, 110 } },
    ActionBars =
    {
        Enabled = true,
        ShowMainArt = false,
        RainbowEnabled = true,
        RainbowSpeed = 0.3,
        ButtonSize = 36,
        Scale = 1,
        SpacingX = 6,
        SpacingY = 4,
        Rows =
        {
            { Bar = "MultiBarBottomRight", Count = 12 },
            { Bar = "MultiBarBottomLeft", Count = 12 },
            { Bar = "Main", Count = 12 },
        },
        Point = { "BOTTOM", "BOTTOM", 0, 60 },
    },
    Frames =
    {
        Player = MakeFrameDefaults({ ShowManaBar = true, Point = { "CENTER", "CENTER", -250, -160 } }),
        Pet = MakeFrameDefaults({ Width = 130, ShowPortrait = false, HealthText = "PERCENT", Point = { "CENTER", "CENTER", -285, -215 } }),
        Target = MakeFrameDefaults({ ShowBuffs = true, ShowDebuffs = true, ShowCastBar = true, Point = { "CENTER", "CENTER", 250, -160 } }),
        TargetTarget = MakeFrameDefaults({ Width = 130, ShowPortrait = false, HealthText = "PERCENT", Point = { "CENTER", "CENTER", 285, -215 } }),
        Focus = MakeFrameDefaults({ ShowDebuffs = true, ShowCastBar = true, MaxAuras = 8, Point = { "CENTER", "CENTER", 0, -60 } }),
        Party = MakeFrameDefaults({ TanksFirst = true, ShowPlayer = true, ShowDispelHighlight = true, ShowPartyPets = true, ShowPartyTargets = false, Width = 170, ShowBuffs = true, ShowDebuffs = true, AuraSize = 14, MaxAuras = 6, RangeFade = true, Spacing = 24, Point = { "CENTER", "CENTER", -600, 150 } }),
        Raid = MakeFrameDefaults({ TanksFirst = true, Width = 80, Height = 34, ShowPortrait = false, ShowPower = false, ShowPowerBar = true, PowerBarHeight = 5, ShowDebuffs = true, AuraSize = 12, MaxAuras = 3, RangeFade = true, Spacing = 2, ColumnSpacing = 4, Point = { "TOPLEFT", "TOPLEFT", 30, -250 } }),
    },
}

MUF.BarTextures =
{
    { Value = "Interface\\TargetingFrame\\UI-StatusBar", Text = "Blizzard" },
    { Value = "Interface\\Buttons\\WHITE8X8", Text = "Flat" },
    { Value = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill", Text = "Raid" },
}
