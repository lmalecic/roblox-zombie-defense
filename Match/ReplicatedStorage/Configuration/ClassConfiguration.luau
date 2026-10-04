--!strict
-- LOCATION: ReplicatedStorage/Configuration/ClassConfiguration
--[[
    Contains configuration for various classes that can be bought and selected by players.
	The order of gears in the configuration determines the order they will be displayed in the UI from top to bottom.
]]

export type ClassConfiguration = {
    Cost: number,
    Rarity: string,
    Gear: { string }
}

return {
	Survivor = {
		Cost = 0,
		Rarity = "Common",
		Gear = { "Barricade", "Turret", "Landmine" },
	},

	Medic = {
		Cost = 10_000,
		Rarity = "Uncommon",
		Gear = { "HealingStation", "RepairTower", "QuickShot" }
	},

	Marksman = {
		Cost = 15_000,
		Rarity = "Uncommon",
		Gear = { "Grenade", "Deadeye", "Sonar" }
	},

	Engineer = {
		Cost = 20_000,
		Rarity = "Rare",
		Gear = { "Turret", "SteelBarricade", "FireTurret" }
	},

	Ninja = {
		Cost = 25_000,
		Rarity = "Rare",
		Gear = { "Cloak", "Shuriken", "Tornado" }
	},

	Demolitionist = {
		Cost = 50_000,
		Rarity = "Epic",
		Gear = { "QuickShot", "ShockwaveMine", "Molotov" }
	},

	Tactician = {
		Cost = 75_000,
		Rarity = "Epic",
		Gear = { "HeavyTurret", "Spikes", "SteelBarricade" }
	},

	Bastion = {
		Cost = 200_000,
		Rarity = "Legendary",
		Gear = { "Shelter", "LaserTurret", "Drone" }
	},

	Necromancer = {
		Cost = 250_000,
		Rarity = "Legendary",
		Gear = { "SoulHarvest", "SoulSummon", "SoulBomb" }
	}
} :: { [string]: ClassConfiguration }