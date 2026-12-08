local AddonName, MUF = ...

local Range = {}
MUF.Range = Range

local OUT_OF_RANGE_FACTOR = 0.5

Range.Polled = true

function Range:Create(UnitFrame)
end

function Range:Update(UnitFrame)
    local Settings = UnitFrame.Settings
    if Settings.RangeFade ~= true or UnitIsUnit(UnitFrame.Unit, "player") == true then
        UnitFrame:SetAlpha(Settings.Alpha)
        return
    end

    local Success, InRange, Checked = pcall(UnitInRange, UnitFrame.Unit)
    if Success == false or (MUF.IsSecret(Checked) == false and Checked == false) then
        UnitFrame:SetAlpha(Settings.Alpha)
        return
    end

    if UnitFrame.SetAlphaFromBoolean ~= nil then
        if pcall(UnitFrame.SetAlphaFromBoolean, UnitFrame, InRange, Settings.Alpha, Settings.Alpha * OUT_OF_RANGE_FACTOR) == true then
            return
        end
    end
    if MUF.IsSecret(InRange) == true then
        return
    end
    if InRange == true then
        UnitFrame:SetAlpha(Settings.Alpha)
        return
    end
    UnitFrame:SetAlpha(Settings.Alpha * OUT_OF_RANGE_FACTOR)
end
