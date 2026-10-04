--!strict
-- LOCATION: ReplicatedStorage/Configuration/UpgradesConfiguration
--[[
    Configuration for Upgrades, includes prices and max level.
    Current system supports both predefined prices per level and formula-based prices. Also supports optional max level caps.

    [PRICES]
    For predefined prices, add a PricePerLevel field with an array of numbers, where the index corresponds to the upgrade level (starting from 1).
    Example: PricePerLevel = { 100, 200, 300 } means Lvl 1 -> 2 costs 100, Lvl 2 -> 3 costs 200, and Lvl 3 -> 4 costs 300.

    For formula prices, add a CalculatePrice field which is a function that takes the current level as an argument and returns the upgrade price for that level.
    Example: CalculatePrice = function(currentLevel)
        return 100 * currentLevel -- This means the price to upgrade to the next level is 100 times the current level (Lvl 1 -> 2 costs 100, Lvl 2 -> 3 costs 200, etc.).
    end

    It is advised to not use the CalculatePrice method or PricesPerLevel directly, but rather use the GetUpgradePrice method provided in this module, which will handle both price types and also check for max level caps.
]]

type UpgradeWithPredefinedPrice = {
    PriceType: "Predefined",
    PricePerLevel: { number },
}

type UpgradeWithFormulaPrice = {
    PriceType: "Formula",
    CalculatePrice: (currentLevel: number) -> number
}

export type Upgrade = {
    Slot: number, -- Used for keybinds and UI placement
    DisplayName: string?, -- Optional, if not provided, the upgrade's key in the Upgrades table will be used as its display name
    ButtonBackgroundImage: string?, -- Optional, a default image will be used if not provided
    IconImage: string?, -- Optional, image used for the upgrade icon
    IconScale: number?, -- Optional, scale used to adjust the size of the icon
    MaxLevel: number?, -- Optional, if not provided, the upgrade will have no max level and can be upgraded indefinitely
    PriceType: "Predefined" | "Formula", -- Defines the price type, read the documentation of this module for more details
} & (UpgradeWithPredefinedPrice | UpgradeWithFormulaPrice)

local UpgradesConfiguration = {}

UpgradesConfiguration.Upgrades = {
    ["Health"] = {
        Slot = 1,
        IconImage = "rbxassetid://80179714556419",
        PriceType = "Formula",
        CalculatePrice = function(currentLevel: number)
            return 100 * currentLevel -- Example: each level costs 100 more than the previous
        end
    },

    ["Weapon"] = {
        Slot = 2,
        ButtonBackgroundImage = "rbxassetid://124335278989652",
        MaxLevel = 4,
        IconScale = 1.2,
        PriceType = "Predefined",
        PricePerLevel = { 150, 300, 500 }
	},
} :: { [string]: Upgrade }

UpgradesConfiguration.PURCHASE_FUNCTION = "Upgrades.Purchase"

--[[
    Returns true if the given upgrade is at max level based on the current level, false if it's not at max level.
    Returns nil if the upgrade doesn't exist.
]]
function UpgradesConfiguration.IsMaxLevel(upgradeName: string, currentLevel: number): boolean?
    local upgrade = UpgradesConfiguration.Upgrades[upgradeName]
    if not upgrade then
        warn(`[{script.Name}] Upgrade {upgradeName} does not exist!`, debug.traceback("\n"))
        return nil
    end

    if not upgrade.MaxLevel then
        return false
    end

    return currentLevel >= upgrade.MaxLevel
end

--[[
    Returns the price for purchasing the next level of the given upgrade based on the current level.
    Returns nil if the upgrade doesn't exist, if the current level is already at or above max level, or if there's a configuration error (e.g., missing price for predefined type).
    To check for max level before calling this function, use the IsMaxLevel function.
]]
function UpgradesConfiguration.GetUpgradePrice(upgradeName: string, currentLevel: number): number?
    local upgrade = UpgradesConfiguration.Upgrades[upgradeName]
    if not upgrade then
        warn(`[{script.Name}] Upgrade {upgradeName} does not exist!`, debug.traceback("\n"))
        return nil
    end

    if upgrade.MaxLevel and currentLevel >= upgrade.MaxLevel then
        return nil
	end

	if upgrade.PriceType == "Predefined" then
        local price = upgrade.PricePerLevel[currentLevel]

        if not price then
            warn(`[{script.Name}] No predefined price for upgrade {upgradeName} at level {currentLevel}! If this wasn't a mistake, consider checking the MaxLevel field!`, debug.traceback("\n"))
            return nil
        end

        return price
	elseif upgrade.PriceType == "Formula" then
        return upgrade.CalculatePrice(currentLevel)
    end

    warn(`[{script.Name}] Upgrade {upgradeName} has invalid PriceType; only "Predefined" and "Formula" are accepted!`, debug.traceback("\n"))
    return nil
end

--[[
    Returns info about the upgrade with the given name.
    Returns nil if the upgrade doesn't exist and prints a warning.
]]
function UpgradesConfiguration.GetUpgradeInfo(upgradeName: string): Upgrade?
    local upgrade = UpgradesConfiguration.Upgrades[upgradeName]
    if not upgrade then
        warn(`[{script.Name}] Upgrade {upgradeName} does not exist!`, debug.traceback("\n"))
        return nil
    end

    return upgrade
end

return UpgradesConfiguration
