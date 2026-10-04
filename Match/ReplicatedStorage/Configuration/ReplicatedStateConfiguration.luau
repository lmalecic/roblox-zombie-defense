--!strict
-- LOCATION: ReplicatedStorage/Configuration/ReplicatedStateConfiguration
--[[
	Configuration for the ReplicatedState module.
	Provides state structure and default values.
]]

local ReplicatedStateConfiguration = {}
ReplicatedStateConfiguration.REPLICA_TOKEN = "ReplicatedState"

ReplicatedStateConfiguration.Default = {
	Cash = 999_999_999,
	UpgradeLevels = {} :: { [string]: number },
	GearPurchasedTimes = {} :: { [string]: number },
}

export type State = typeof(ReplicatedStateConfiguration.Default)
export type StateKey = keyof<State>
export type StatePath = { StateKey | string | number }

return ReplicatedStateConfiguration