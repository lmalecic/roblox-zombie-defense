--!strict
-- LOCATION: ReplicatedStorage/Configuration/GearsConfiguration
--[[
    Configuration for Gears, containing gear info and pricing information.
    Current system supports only formula-based prices.
    By default, a formula of BaseCost + (TimesPurchased * BaseCost * 0.1) is used, meaning each subsequent purchase increases the price by 10% of the base cost.

    To use a custom pricing formula, define a CalculatePrice method inside the Gear that takes the timesPurchased as an argument and returns the price for the next purchase.
    Example: CalculatePrice = function(self, timesPurchased)
        return 100 * (timesPurchased + 1) -- This means the first purchase costs 100, the second costs 200, the third costs 300, etc.
    end
]]

type PriceFormulaFn = (timesPurchased: number) -> number

type Gear = {
    Rarity: string,
	DisplayName: string?,
	Description: string?,
	IconImage: string?,
	BaseCost: number,
	Cooldown: number?,
	Duration: number?,
    CalculatePrice: PriceFormulaFn,
}

--[[
    Formula definitions. To add a new formula, simply add a new function which takes any parameters you want and should return a PriceFormulaFn.
    Then, in your gear definitions, set the CalculatePrice field to a function that calls your formula with the appropriate parameters from the gear definition.
]]
local PriceFormulas = {
    Linear = function(basePrice: number, increasePerPurchase: number)
        return function(timesPurchased: number)
            return basePrice + (timesPurchased * increasePerPurchase)
        end
    end,

    -- Exponentially increases price by multiplying the previous price by a constant multiplier. For example, with a base price of 100 and a multiplier of 1.05, the first purchase costs 100, the second costs 105, the third costs 110.25, etc.
    Exponential = function(basePrice: number, multiplier: number)
        return function(timesPurchased: number)
            return basePrice * (multiplier ^ timesPurchased)
        end
    end,

    -- Increases price by a percentage of the base price with each purchase
    RelativeToPriceLinear = function(basePrice: number, increasePercentage: number)
        return function(timesPurchased: number)
            return basePrice * (1 + timesPurchased * increasePercentage)
        end
    end,

    -- Same price every purchase
    Constant = function(price: number)
        return function()
            return price
        end
    end
}

local GearsConfiguration = {}
GearsConfiguration.PURCHASE_FUNCTION = "Gears.Purchase"

-- Gear info, including the formula used by GetGearPrice.
GearsConfiguration.Gears = {
    ["Barricade"] = {
        Rarity = "Common",
        Description = "Placeable barricade. Blocks zombie movement and absorbs damage.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(50, 1.05)
    },

    ["Cloak"] = {
        Rarity = "Rare",
        Description = "Instant use. Grants invisibility and a speed boost for a short duration.",
        IconImage = "",
        Duration = 5,
        Cooldown = 15,
        CalculatePrice = PriceFormulas.Exponential(300, 1.05),
    },

    ["Deadeye"] = {
        Rarity = "Uncommon",
        Description = "Instant use. Bullets pierce through enemies with boosted damage for a short duration.",
        IconImage = "",
        Duration = 10,
        Cooldown = 15,
        CalculatePrice = PriceFormulas.Exponential(100, 1.05),
    },

    ["Drone"] = {
        Rarity = "Epic",
        Description = "Instant use. Summons a drone to attack enemies and tank damage for you.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(200, 1.05),
    },

    ["FireTurret"] = {
        Rarity = "Rare",
        Description = "Placeable turret. Automatically lights nearby enemies on fire.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(250, 1.05),
    },

    ["Fortress"] = {
        Rarity = "Rare",
        Description = "Placeable shelter. Provides protection from enemies, health regeneration and damage boost.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(300, 1.05),
    },

    ["Grenade"] = {
        Rarity = "Uncommon",
        Description = "Instant use. Throws a grenade that explodes on impact, dealing area damage to all nearby enemies.",
        IconImage = "",
        Cooldown = 3,
        CalculatePrice = PriceFormulas.Exponential(40, 1.05),
    },

    ["HealingStation"] = {
        Rarity = "Rare",
        Description = "Placeable healing station. Continuously heals nearby players.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(300, 1.05),
    },

    ["HeavyTurret"] = {
        Rarity = "Epic",
        Description = "Placeable turret. Shoots high damage shots to the strongest enemy.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(300, 1.05),
    },

    ["Landmine"] = {
        Rarity = "Uncommon",
        Description = "Placeable explosive trap. Explodes when enemies step on it, dealing area damage.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(50, 1.05),
    },

    ["LaserTurret"] = {
        Rarity = "Epic",
        Description = "Placeable turret. Shoots lasers rapidly at enemies in range.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(300, 1.05),
    },

    ["Molotov"] = {
        Rarity = "Rare",
        Description = "Instant use. Throws a molotov that bursts into flames on impact, dealing area damage and burning enemies over time.",
        IconImage = "",
        Cooldown = 3,
        CalculatePrice = PriceFormulas.Exponential(75, 1.05),
    },

    ["QuickShot"] = {
        Rarity = "Uncommon",
        Description = "Instant use. Boosts fire rate and movement speed by 50% at the cost of some health.",
        IconImage = "",
        Duration = 15,
        Cooldown = 20,
        CalculatePrice = PriceFormulas.Exponential(100, 1.05),
    },

    ["RepairTower"] = {
        Rarity = "Rare",
        Description = "Placeable tower. Continuosly repairs nearby structures.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(300, 1.05),
    },

    ["ShockwaveMine"] = {
        Rarity = "Epic",
        Description = "Placeable trap. When stepped on, creates a shockwave that knocks back and stuns enemies.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(65, 1.05),
    },

    ["Shuriken"] = {
        Rarity = "Rare",
        Description = "Instant use. Throws shurikens at nearby enemies, dealing damage on impact.",
        IconImage = "",
        Cooldown = 5,
        CalculatePrice = PriceFormulas.Exponential(80, 1.05),
    },

    ["Sonar"] = {
        Rarity = "Uncommon",
        Description = "Instant use. Sends a pulse that marks all nearby enemies. Marked enemies take bonus damage.",
        IconImage = "",
        Cooldown = 15,
        CalculatePrice = PriceFormulas.Exponential(150, 1.05),
    },

    ["SoulBomb"] = {
        Rarity = "Epic",
        Description = "Instant use. Explodes all of your minions, each dealing massive area damage.",
        IconImage = "",
        Cooldown = 15,
        CalculatePrice = PriceFormulas.Exponential(300, 1.05),
    },

    ["SoulHarvest"] = {
        Rarity = "Epic",
        Description = "Instant use. Harvests souls from nearby corpses which are used to summon them.",
        IconImage = "",
        Cooldown = 15,
        CalculatePrice = PriceFormulas.Exponential(200, 1.05),
    },

    ["SoulSummon"] = {
        Rarity = "Epic",
        Description = "Instant use. Consumes souls to summon enemy minions that fight for you.",
        IconImage = "",
        Cooldown = 15,
        CalculatePrice = PriceFormulas.Exponential(250, 1.05),
    },

    ["Spikes"] = {
        Rarity = "Uncommon",
        Description = "Placeable trap. Periodically extends spikes outward, dealing damage to enemies standing on it.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(50, 1.05),
    },

    ["SteelBarricade"] = {
        Rarity = "Rare",
        Description = "Placeable barricade. Has more health than regular barricades.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(60, 1.05),
    },

    ["Tornado"] = {
        Rarity = "Epic",
        Description = "Instant use. Spin rapidly for a short time, periodically damaging all nearby enemies.",
        IconImage = "",
        Duration = 10,
        Cooldown = 20,
        CalculatePrice = PriceFormulas.Exponential(200, 1.05),
    },

    ["Turret"] = {
        Rarity = "Rare",
        Description = "Placeable turret. Automatically shoots nearby enemies.",
        IconImage = "",
        CalculatePrice = PriceFormulas.Exponential(200, 1.05),
    },
}

--[[
    Returns the price for purchasing a gear based on the formula defined in the gear's configuration and the number of times it has been purchased.
    The price is floored to ensure it's an integer.
]]
function GearsConfiguration.GetGearPrice(gearName: string, timesPurchased: number): number?
    local gear = GearsConfiguration.Gears[gearName]
    if not gear then
        warn(`[{script.Name}] Gear {gearName} does not exist!`, debug.traceback("\n"))
        return nil
    end

    return math.floor(gear.CalculatePrice(timesPurchased))
end

function GearsConfiguration.GetGearInfo(gearName: string): Gear?
    local gear = GearsConfiguration.Gears[gearName]
    if not gear then
        warn(`[{script.Name}] Gear {gearName} does not exist!`, debug.traceback("\n"))
        return nil
    end

    return gear
end

return GearsConfiguration
