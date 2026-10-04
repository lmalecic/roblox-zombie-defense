--!strict
-- LOCATION: ServerStorage/Services/UpgradeService/Health
--[[
    Upgrade function for applying the Health upgrade.
    Updates the player's max health based on the current level of the Health upgrade.
    Also sets the player's current health to the new max health if they are currently at full health.
]]

--[[
    Function to calculate the max health based on the current upgrade level. This is just an example formula and can be adjusted as needed.
    Current implementation gives 100 base health and increases by 30 for each upgrade level (Lvl 1 -> 2 = 130 HP, Lvl 2 -> 3 = 160 HP, etc.).
]]
local function calculateHealth(currentLevel: number)
    return 100 + (currentLevel - 1) * 30
end

return function(player: Player, currentLevel: number)
    local character = player.Character
    if not character then return end

    local Humanoid = character:FindFirstChildOfClass("Humanoid")
    if not Humanoid then return end

    local maxHealth = calculateHealth(currentLevel)
    local shouldApplyToHealth = Humanoid.Health == Humanoid.MaxHealth

    Humanoid.MaxHealth = maxHealth
    if shouldApplyToHealth then
        Humanoid.Health = maxHealth
    end
end
