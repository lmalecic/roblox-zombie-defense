--!strict
-- LOCATION: ServerStorage/Services/PlayerService/ReplicatedState
--[[
	Module that handles temporary player state.
	Provides an easy interface for getting and setting player state, as well as listening to changes in the state.
	Also handles client replication of player state using Replica.
]]

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TableUtil = require(game:GetService("ReplicatedStorage").Utility.TableUtil)

local Replica = require(ServerStorage.Packages.ReplicaServer)

local StateConfiguration = require(ReplicatedStorage.Configuration.ReplicatedStateConfiguration)

local Replicas: { [Player]: Replica.Replica } = {}
local StateToken = Replica.Token(StateConfiguration.REPLICA_TOKEN)

type Predicate = (value: any, key: (string | number)?) -> boolean

local valueChangeEvents: { [string]: BindableEvent } = {}
local tableInsertEvents: { [string]: BindableEvent } = {}
local tableRemoveEvents: { [string]: BindableEvent } = {}

local function dispatchValueChange(player: Player, statePath: StateConfiguration.StatePath)
	local replica = Replicas[player]
	if not replica then return end

	local currentPath = {}
	for _, key in ipairs(statePath) do
		table.insert(currentPath, key)
	end

	for _ = #statePath, 1, -1 do
		local pathString = TableUtil.PathToString(currentPath)
		local event = valueChangeEvents[pathString]
		if event then
			local updatedValue = TableUtil.GetAtPath(replica.Data, currentPath)
			event:Fire(player, updatedValue)
		end
		table.remove(currentPath)
	end
end

local function dispatchTableInsert(player: Player, statePath: StateConfiguration.StatePath, index: number, element: any)
	local pathString = TableUtil.PathToString(statePath)
	local event = tableInsertEvents[pathString]
	if event then
		event:Fire(player, element, index)
	end
	dispatchValueChange(player, statePath)
end

local function dispatchTableRemove(player: Player, statePath: StateConfiguration.StatePath, index: number, element: any)
	local pathString = TableUtil.PathToString(statePath)
	local event = tableRemoveEvents[pathString]
	if event then
		event:Fire(player, element, index)
	end
	dispatchValueChange(player, statePath)
end

local ReplicatedState = { Priority = 2 }

--[[
	Returns the player's state. Warns if the state replica isn't found.
]]
function ReplicatedState:GetState(player: Player): StateConfiguration.State?
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to get state for player {player}; Replica not found!`)
		return nil
	end

	return replica.Data
end

--[[
	Returns the value at the specified path in the player's state. Warns if the state replica isn't found.
]]
function ReplicatedState:Get(player: Player, statePath: StateConfiguration.StatePath): any?
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to get state for player {player}; Replica not found!`)
		return nil
	end

	return TableUtil.GetAtPath(replica.Data, statePath)
end

--[[
	Calls Replica:Set() with provided parameters on the player's replica to set the value at the specified path in the player's state.
]]
function ReplicatedState:Set(player: Player, statePath: StateConfiguration.StatePath, value: any)
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to set state for player {player}; Replica not found!`)
		return
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to set state for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return
	end

	replica:Set(statePath :: { string }, value)
	dispatchValueChange(player, statePath)
end

--[[
	Calls Replica:SetValues() with provided parameters on the player's replica to set the values at the specified path in the player's state.
]]
function ReplicatedState:SetValues(player: Player, statePath: StateConfiguration.StatePath, values: { [string]: any })
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to set state for player {player}; Replica not found!`)
		return
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to set state for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return
	end

	replica:SetValues(statePath :: { string }, values)
	
	for key, _ in values do
		local subPath = table.clone(statePath)
		table.insert(subPath, key)
		dispatchValueChange(player, subPath)
	end
end

--[[
	Calls Replica:Set() with provided parameters on the player's replica to increment the value at the specified path in the player's state by the given amount.
	Returns the new value or nil if the operation failed.
]]
function ReplicatedState:Increment(player: Player, statePath: StateConfiguration.StatePath, amount: number): number?
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to increment state for player {player}; Replica not found!`)
		return nil
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to increment state for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return nil
	end

	local currentValue = TableUtil.GetAtPath(replica.Data, statePath)
	if type(currentValue) ~= "number" then
		warn(`[{script.Name}] Failed to increment state for player {player}; current value at statePath is not a number!`)
		return nil
	end

	local newValue = currentValue + amount

	replica:Set(statePath :: { string }, newValue)
	dispatchValueChange(player, statePath)
	
	return newValue
end

--[[
	Calls Replica:Set() with provided parameters on the player's replica to decrement the value at the specified path in the player's state by the given amount.
	Returns the new value or nil if the operation failed.
	Syntactic sugar for ReplicatedState:Increment(player, statePath, -amount)
]]
function ReplicatedState:Decrement(player: Player, statePath: StateConfiguration.StatePath, amount: number): number?
	return self:Increment(player, statePath, -amount)
end

--[[
	Calls Replica:TableInsert() with provided parameters on the player's replica to insert a value at the specified index in an array-like table at the specified path in the player's state.
	Returns the index the value was inserted at or nil if the operation failed.
]]
function ReplicatedState:TableInsert(player: Player, statePath: StateConfiguration.StatePath, value: any, index: number?): number?
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to insert value for player {player}; Replica not found!`)
		return nil
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to insert value for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return nil
	end

	local insertedAt = replica:TableInsert(statePath :: { string }, value, index)
	dispatchTableInsert(player, statePath, insertedAt :: number, value)

	return insertedAt
end

--[[
	Calls Replica:TableRemove() with provided parameters on the player's replica to remove a value at the specified index from an array-like table at the specified path in the player's state.
	Returns the removed value or nil if the operation failed.
]]
function ReplicatedState:TableRemoveIndex(player: Player, statePath: StateConfiguration.StatePath, index: number): any?
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to remove value by index for player {player}; Replica not found!`)
		return nil
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to remove value by index for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return nil
	end

	local removedValue = replica:TableRemove(statePath :: { string }, index)
	dispatchTableRemove(player, statePath, index, removedValue)

	return removedValue
end

--[[
	Calls Replica:TableRemove() with provided parameters on the player's replica to remove the first occurrence of a value from an array-like table at the specified path in the player's state.
	The value will only get removed if the reference matches (i.e., it's the same table instance) for tables. Use ReplicatedState:TableRemoveBy() with a predicate for specific removal (eg. removing items by their properties) as two tables with the same properties may not be considered equal.
	Returns the removed value or nil if the operation failed or the value was not found in the table.
]]
function ReplicatedState:TableRemoveByValue(player: Player, statePath: StateConfiguration.StatePath, value: any): any?
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to remove value by value for player {player}; Replica not found!`)
		return nil
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to remove value by value for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return nil
	end

	local pointer = TableUtil.GetAtPath(replica.Data, statePath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove value by value for player {player}; statePath does not point to a table!`)
		return nil
	end

	for index, currentValue in ipairs(pointer) do
		if currentValue == value then
			replica:TableRemove(statePath :: { string }, index)
			dispatchTableRemove(player, statePath, index, currentValue)
			return currentValue
		end
	end

	return nil -- Value not found in the table
end

--[[
	Calls Replica:TableRemove() with provided parameters on the player's replica to remove the first value that matches the given predicate function from an array-like table at the specified path in the player's state.
	The predicate function takes the value and key as parameters and should return true for the value that should be removed.
	Returns the removed value or nil if the operation failed or no matching value was found.
]]
function ReplicatedState:TableRemoveBy(player: Player, statePath: StateConfiguration.StatePath, predicate: Predicate): any?
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to remove value by predicate for player {player}; Replica not found!`)
		return nil
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to remove value by predicate for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return nil
	end

	local pointer = TableUtil.GetAtPath(replica.Data, statePath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove value by predicate for player {player}; statePath does not point to a table!`)
		return nil
	end

	for index, currentValue in ipairs(pointer) do
		if predicate(currentValue, index) then
			replica:TableRemove(statePath :: { string }, index)
			dispatchTableRemove(player, statePath, index, currentValue)
			return currentValue
		end
	end

	return nil -- No matching value found in the table
end

--[[
	Calls Replica:TableRemove() with provided parameters on the player's replica to remove all occurrences of a value from an array-like table at the specified path in the player's state.
	The value will only get removed if the reference matches (i.e., it's the same table instance) for tables. Use ReplicatedState:TableRemoveAllBy() with a predicate for specific removal (eg. removing items by their properties) as two tables with the same properties may not be considered equal.
	Returns a table of removed values with their corresponding keys or an empty table if none were found.
]]
function ReplicatedState:TableRemoveAllByValue(player: Player, statePath: StateConfiguration.StatePath, value: any): { [any]: any }
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to remove values by value for player {player}; Replica not found!`)
		return {}
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to remove values by value for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return {}
	end

	local pointer = TableUtil.GetAtPath(replica.Data, statePath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove values by value for player {player}; statePath does not point to a table!`)
		return {}
	end

	local removedValues = {}
	for index = #pointer, 1, -1 do -- Iterate backwards to avoid skipping elements after removal
		if pointer[index] == value then
			replica:TableRemove(statePath :: { string }, index)
			removedValues[index] = value
			dispatchTableRemove(player, statePath, index, value)
		end
	end

	return removedValues
end

--[[
	Calls Replica:TableRemove() with provided parameters on the player's replica to remove all values from an array-like table at the specified path in the player's state that match the given predicate function and returns a table of removed values with their corresponding keys or an empty table if none were found.
	The predicate function takes the value and key as parameters and should return true for values that should be removed.
	Returns a table of removed values with their corresponding keys or an empty table if none were found.
]]
function ReplicatedState:TableRemoveAllBy(player: Player, statePath: StateConfiguration.StatePath, predicate: Predicate): { [any]: any }
	local replica = Replicas[player]
	if not replica then
		warn(`[{script.Name}] Failed to remove values by predicate for player {player}; Replica not found!`)
		return {}
	end

	if #statePath == 0 then
		warn(`[{script.Name}] Failed to remove values by predicate for player {player}; statePath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire state.`)
		return {}
	end

	local pointer = TableUtil.GetAtPath(replica.Data, statePath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove values by predicate for player {player}; statePath does not point to a table!`)
		return {}
	end

	local removedValues = {}
	for index = #pointer, 1, -1 do -- Iterate backwards to avoid skipping elements after removal
		local currentValue = pointer[index]
		if predicate(currentValue, index) then
			replica:TableRemove(statePath :: { string }, index)
			removedValues[index] = currentValue
			dispatchTableRemove(player, statePath, index, currentValue)
		end
	end

	return removedValues
end

--[[
    Returns a signal that fires when the value of a specific path in the player's state changes.
	The signal passes the player and new value as parameters.
]]
function ReplicatedState:GetValueChangedSignal(statePath: StateConfiguration.StatePath): RBXScriptSignal
	local pathString = TableUtil.PathToString(statePath)
	if not valueChangeEvents[pathString] then
		valueChangeEvents[pathString] = Instance.new("BindableEvent")
	end
	return valueChangeEvents[pathString].Event
end

--[[
    Returns a signal that fires when an element is inserted into an array-like table at a specific path.
	The signal passes the player, the inserted element, and the index.
]]
function ReplicatedState:GetTableInsertedSignal(statePath: StateConfiguration.StatePath): RBXScriptSignal
	local pathString = TableUtil.PathToString(statePath)
	if not tableInsertEvents[pathString] then
		tableInsertEvents[pathString] = Instance.new("BindableEvent")
	end
	return tableInsertEvents[pathString].Event
end

--[[
    Returns a signal that fires when an element is removed from an array-like table at a specific path.
	The signal passes the player, the removed element, and the index.
]]
function ReplicatedState:GetTableRemovedSignal(statePath: StateConfiguration.StatePath): RBXScriptSignal
	local pathString = TableUtil.PathToString(statePath)
	if not tableRemoveEvents[pathString] then
		tableRemoveEvents[pathString] = Instance.new("BindableEvent")
	end
	return tableRemoveEvents[pathString].Event
end

function ReplicatedState:OnPlayerRemoving(player: Player)
	local replica = Replicas[player]
	if replica then
		replica:Destroy()
		Replicas[player] = nil
	end
end

function ReplicatedState:OnPlayerAdded(player: Player)
	-- Create a replica of the player's state for client access:
	local replica = Replica.New({
		Token = StateToken :: any,
		Tags = { UserId = player.UserId },
		Data = TableUtil.DeepCopy(StateConfiguration.Default)
	})

	Replicas[player] = replica
	replica:Replicate()
end

return ReplicatedState
