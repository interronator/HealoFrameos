local AddonName, MUF = ...

local function PrintSecretProbe(Label, Value)
    MUF:Print(Label .. ": secret=" .. tostring(MUF.IsSecret(Value)))
end

SLASH_MYUNITFRAMES1 = "/muf"
SLASH_MYUNITFRAMES2 = "/healo"
SlashCmdList["MYUNITFRAMES"] = function(Message)
    local Command = string.lower(strtrim(Message))

    if Command == "unlock" then
        MUF:SetLocked(false)
        MUF:Print("Frames unlocked. Drag them, then /muf lock.")
        return
    end
    if Command == "lock" then
        MUF:SetLocked(true)
        MUF:Print("Frames locked.")
        return
    end
    if Command == "reset" then
        MUF:ResetDatabase()
        return
    end
    if Command == "probe" then
        PrintSecretProbe("UnitHealth(target)", UnitHealth("target"))
        PrintSecretProbe("UnitHealthMax(target)", UnitHealthMax("target"))
        PrintSecretProbe("UnitPower(player)", UnitPower("player"))
        PrintSecretProbe("UnitName(target)", UnitName("target"))
        PrintSecretProbe("UnitLevel(target)", UnitLevel("target"))
        MUF:Print("InCombat=" .. tostring(InCombatLockdown()) .. " AbbreviateNumbers=" .. tostring(AbbreviateNumbers ~= nil) .. " UnitHealthPercent=" .. tostring(UnitHealthPercent ~= nil))
        return
    end

    if Command == "text" then
        MUF.FloatingText:Preview()
        return
    end

    if Command == "abdebug" then
        MUF.ActionBars:Dump(_G.ActionButton1)
        return
    end

    if Command == "partyprobe" then
        MUF.PartyDebug:ProbeBlizzard()
        return
    end

    if Command == "bigicons" then
        MUF.BigIconProbe:Run()
        return
    end

    if Command == "partyborrow" then
        MUF.PartyBlizzardAuras:Report()
        return
    end

    if Command == "hots" then
        MUF.HotPrediction:Report()
        return
    end

    if Command == "partydebug" then
        MUF.PartyDebug:Run()
        return
    end

    if Command == "auras" then
        MUF.Auras:Debug(MUF.Frames.Target)
        return
    end

    if string.match(Command, "^auraoffset") ~= nil then
        local OffsetX, OffsetY = string.match(Command, "^auraoffset%s+(-?[%d%.]+)%s+(-?[%d%.]+)")
        if OffsetX == nil then
            local CurrentX, CurrentY = MUF.BlizzardAuras:GetOffset()
            MUF:Print("Target aura offset " .. CurrentX .. ", " .. CurrentY .. ". Use /muf auraoffset X Y (try -300 0 to move left, 0 -50 to move down).")
            return
        end
        MUF.BlizzardAuras:SetOffset(tonumber(OffsetX), tonumber(OffsetY))
        MUF:Print("Target aura offset set to " .. OffsetX .. ", " .. OffsetY)
        return
    end

    if Command == "blizzauras" then
        MUF.BlizzardAuraProbe:Run()
        return
    end

    if Command == "hover" then
        MUF:Print("Hold the mouse over the odd button; reporting in 3 seconds.")
        C_Timer.After(3, function()
            MUF.ActionBars:DumpHover()
        end)
        return
    end

    if Command == "powerdebug" then
        MUF.PowerDebug = (MUF.PowerDebug ~= true)
        MUF:Print("Power debug " .. tostring(MUF.PowerDebug))
        return
    end

    if Command == "" or Command == "config" then
        MUF.ConfigWindow:Toggle()
        return
    end

    MUF:Print("Commands: /muf (options) | unlock | lock | reset | probe")
end
