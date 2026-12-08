local AddonName, MUF = ...

local BLIZZARD_FRAME_NAMES =
{
    "PlayerFrame",
    "TargetFrame",
    "FocusFrame",
    "PetFrame",
    "PartyFrame",
}

local HiddenParent = CreateFrame("Frame")
HiddenParent:Hide()

function MUF:HideBlizzardFrames()
    if self.DB.HideBlizzard == false then
        return
    end
    for _, FrameName in ipairs(BLIZZARD_FRAME_NAMES) do
        local BlizzardFrame = _G[FrameName]
        if BlizzardFrame ~= nil then
            pcall(function()
                BlizzardFrame:UnregisterAllEvents()
                BlizzardFrame:SetParent(HiddenParent)
                BlizzardFrame:Hide()
            end)
        end
    end
end
