--!strict
-- LOCATION: ReplicatedStorage/Constants/MatchMakerConstants
--[[
	Constants used by MatchMakerComponent.
]]

return {
	TAG = "MatchMakerComponent",

	RemoteEvents = {
		QUEUE_JOINED = "MatchMaker.QueueJoined",
		LEAVE_QUEUE = "MatchMaker.LeaveQueue",
		FORCE_START = "MatchMaker.ForceStart",
		CANCELLED = "MatchMaker.Cancelled",
		STARTED = "MatchMaker.Started",
	},

	RemoteFunctions = {
		DECREMENT_MAX_PLAYERS = "MatchMaker.DecrementMaxPlayers",
		INCREMENT_MAX_PLAYERS = "MatchMaker.IncrementMaxPlayers",
		SELECT_MAP = "MatchMaker.SelectMap",
	},
	
	Attributes = {
		INITIAL_MAX_PLAYERS = "InitialMaxPlayers",
	}
}