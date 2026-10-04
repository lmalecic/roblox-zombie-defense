--!strict
-- LOCATION: ReplicatedStorage/Configuration/DataConfiguration
--[[
	Configuration that defines the structure of player data, including default values and constructors for various data types.
	This module is essential for ensuring consistency in how player data is created and managed across the game.
	Also provides data type definitions.
]]

-- Data types
export type Weapon = {
	Level: number
}

local DataConfiguration = {}
DataConfiguration.DATA_REPLICA_TOKEN = "DataReplica"

--[[
	Table holding constructors for various data types.
	This is the preferred way of creating new data entries, as it ensures consistency and makes it easier to update data structures in the future.
]]
DataConfiguration.new = {
	Weapon = function(level: number?): Weapon
		return {
			Level = level or 1,
		}
	end
}

--[[
	Default data structure for new players. This is used when a new profile is created on the server and for type checking.
]]
DataConfiguration.Default = {
	Bucks = 1000,

	SelectedClass = "Survivor",
	SelectedLoadout = {
		[1] = "Pistol",
		[2] = "Shotgun",
		[3] = "SMG",
		[4] = "AR"
	},

	Classes = { "Survivor" },
	Weapons = {
		["Pistol"] = DataConfiguration.new.Weapon(),
		["Shotgun"] = DataConfiguration.new.Weapon(),
		["SMG"] = DataConfiguration.new.Weapon(),
		["AR"] = DataConfiguration.new.Weapon(),
	},
	
	LastLogoutTimestamp = -1,
}

export type Data = typeof(DataConfiguration.Default)
export type DataKey = keyof<Data>
export type DataPath = { DataKey | string | number }

return DataConfiguration
