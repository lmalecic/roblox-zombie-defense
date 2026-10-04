--!strict
-- LOCATION: ReplicatedStorage/Configuration/DataConfiguration
--[[
	Configuration that defines the structure of player data, including default values and constructors for various data types.
	This module is essential for ensuring consistency in how player data is created and managed across the game.
	Also provides data type definitions.
]]

-- Data types
export type Field = {
	PlantedAssetId: string?,
	GrownTimestamp: number?,
	Mutation: string?,
	Level: number?
}

export type Seed = {
	Guid: string,
	AssetId: string,
	Mutation: string,
	Level: number
}

local DataConfiguration = {}
DataConfiguration.DATA_REPLICA_TOKEN = "DataReplica"

--[[
	Table holding constructors for various data types.
	This is the preferred way of creating new data entries, as it ensures consistency and makes it easier to update data structures in the future.
]]
DataConfiguration.new = {
	Field = function(plantedAssetId: string?, grownTimestamp: number?, mutation: string?, level: number?): Field
		return {
			PlantedAssetId = plantedAssetId,
			GrownTimestamp = grownTimestamp,
			Mutation = mutation or plantedAssetId and "Normal",
			Level = level,
		}
	end,

	Seed = function(guid: string, assetId: string, mutation: string?, level: number?): Seed
		return {
			Guid = guid,
			ItemType = "Seeds",
			AssetId = assetId,
			Mutation = mutation or "Normal",
			Level = level or 1,
		}
	end
}

--[[
	Default data structure for new players. This is used when a new profile is created on the server and for type checking.
]]
DataConfiguration.Default = {
	Cash = 1000,
	Life = 1,
	
	PlotLevel = 1,
	PlotFields = {
		["1"] = DataConfiguration.new.Field("1x1x1x1", DateTime.now().UnixTimestampMillis / 1000 + 10, "Diamond", 1)	
	} :: { [string]: Field },
	
	-- All items in inventory MUST have ItemType and Guid for data syncing with tools to work!
	Inventory = {
		DataConfiguration.new.Seed("1", "1x1x1x1", "Diamond"),
	},

	LastLogoutTimestamp = -1,
}

export type Data = typeof(DataConfiguration.Default)
export type DataKey = keyof<Data>
export type DataPath = { DataKey | string | number }

return DataConfiguration
