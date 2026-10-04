--!strict
-- LOCATION: ServerStorage/Services/PlayerService/Data
--[[
	Module that handles player data using ProfileStore.
	Provides an easy interface for getting and setting player data, as well as listening to changes in the data.
	Also handles client replication of player data using Replica.
]]

local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TableUtil = require(game:GetService("ReplicatedStorage").Utility.TableUtil)

local Replica = require(ServerStorage.Packages.ReplicaServer)
local ProfileStore = require(ServerStorage.Packages.ProfileStore)

local DataConfiguration = require(ReplicatedStorage.Configuration.DataConfiguration)

local PROFILE_TEMPLATE = DataConfiguration.Default
local StoreName = "PlayerData-DEV-001"

local PlayerStore = ProfileStore.New(StoreName, PROFILE_TEMPLATE :: DataConfiguration.Data & ProfileStore.JSONAcceptable)
local Profiles: { [Player]: ProfileStore.Profile<DataConfiguration.Data> } = {}
local Replicas: { [Player]: Replica.Replica } = {}

local PlayerProfileToken = Replica.Token(DataConfiguration.DATA_REPLICA_TOKEN)

local saveInStudio = false
if not saveInStudio and game:GetService("RunService"):IsStudio() then
	PlayerStore = PlayerStore.Mock
end

type Predicate = (value: any, key: (string | number)?) -> boolean

local valueChangeEvents: { [string]: BindableEvent } = {}
local tableInsertEvents: { [string]: BindableEvent } = {}
local tableRemoveEvents: { [string]: BindableEvent } = {}

local function dispatchValueChange(player: Player, dataPath: DataConfiguration.DataPath)
	local profile = Profiles[player]
	if not profile then return end

	local currentPath = {}
	for _, key in ipairs(dataPath) do
		table.insert(currentPath, key)
	end

	for _ = #dataPath, 1, -1 do
		local pathString = TableUtil.PathToString(currentPath)
		local event = valueChangeEvents[pathString]
		if event then
			local updatedValue = TableUtil.GetAtPath(profile.Data, currentPath)
			event:Fire(player, updatedValue)
		end
		table.remove(currentPath)
	end
end

local function dispatchTableInsert(player: Player, dataPath: DataConfiguration.DataPath, index: number, element: any)
	local pathString = TableUtil.PathToString(dataPath)
	local event = tableInsertEvents[pathString]
	if event then
		event:Fire(player, element, index)
	end
	dispatchValueChange(player, dataPath)
end

local function dispatchTableRemove(player: Player, dataPath: DataConfiguration.DataPath, index: number, element: any)
	local pathString = TableUtil.PathToString(dataPath)
	local event = tableRemoveEvents[pathString]
	if event then
		event:Fire(player, element, index)
	end
	dispatchValueChange(player, dataPath)
end

local Data = { Priority = 1 }

--[[
	Returns the player's profile.
]]
function Data:GetProfile(player: Player)
	return Profiles[player]
end

--[[
	Returns the player's data from the profile.
	Shorthand for Data:GetProfile(player).Data, also warns if the profile isn't found.
]]
function Data:GetData(player: Player): DataConfiguration.Data?
	local profile = Profiles[player]
	if not profile then
		warn(`[{script.Name}] Failed to get data for player {player}; Profile not found!`)
		return nil
	end

	return profile.Data
end

--[[
	Sets a value in the player's data at the specified path.
	Example: Data:Set(player, {"Inventory", "Sword"}, true) -> Data.Inventory.Sword = true
]]
function Data:Set(player: Player, dataPath: DataConfiguration.DataPath, value: any)
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to set data for player {player}; Profile not found!`)
		return
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to set data for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return
	end

	TableUtil.SetAtPath(profile.Data, dataPath, value)
	dispatchValueChange(player, dataPath)

	local replica = Replicas[player]
	if replica then
		replica:Set(dataPath :: { string }, value)
	end
end

--[[
	Sets multiple values in the player's data at the specified path.
	Example: Data:SetValues(player, {"Inventory"}, {Sword = true, Shield = false}) -> Data.Inventory.Sword = true, Data.Inventory.Shield = false
]]
function Data:SetValues(player: Player, dataPath: DataConfiguration.DataPath, values: { [string]: any })
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to set data for player {player}; Profile not found!`)
		return
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to set data for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to set values for player {player}; dataPath does not point to a table!`)
		return
	end

	for key, value in values do
		pointer[key] = value
		local subPath = table.clone(dataPath)
		table.insert(subPath, key)
		dispatchValueChange(player, subPath)
	end
	
	local replica = Replicas[player]
	if replica then
		replica:SetValues(dataPath :: { string }, values)
	end
end

--[[
	Increments a numeric value in the player's data at the specified path by the given amount.
	Example: Data:Increment(player, {"Stats", "Kills"}, 1) -> Data.Stats.Kills += 1
]]
function Data:Increment(player: Player, dataPath: DataConfiguration.DataPath, amount: number)
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to increment value for player {player}; Profile not found!`)
		return
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to increment value for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath, 1)
	if type(pointer[dataPath[#dataPath]]) ~= "number" then
		warn(`[{script.Name}] Failed to increment value for player {player}; dataPath does not point to a number!`)
		return
	end

	pointer[dataPath[#dataPath]] += amount
	dispatchValueChange(player, dataPath)

	local replica = Replicas[player]
	if replica then
		replica:Set(dataPath :: { string }, pointer[dataPath[#dataPath]])
	end
end

--[[
	Decrements a numeric value in the player's data at the specified path by the given amount.
	Syntactic sugar for Data:Increment(player, dataPath, -amount).
	Example: Data:Decrement(player, {"Stats", "Health"}, 10) -> Data.Stats.Health -= 10
]]
function Data:Decrement(player: Player, dataPath: DataConfiguration.DataPath, amount: number)
	self:Increment(player, dataPath, -amount)
end

--[[
	Inserts a value into an array-like table in the player's data at the specified path and returns the index at which the value was inserted if successful.
	Optional index parameter for specifying the position to insert at.
	Examples: Data:TableInsert(player, {"Inventory", "Weapons"}, "Sword") -> table.insert(Data.Inventory.Weapons, "Sword")
	Data:TableInsert(player, {"Inventory", "Weapons"}, "Bow", 1) -> table.insert(Data.Inventory.Weapons, 1, "Bow"); Data.Inventory.Weapons[1] = "Bow"
]]
function Data:TableInsert(player: Player, dataPath: DataConfiguration.DataPath, value: any, index: number?): number?
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to insert value for player {player}; Profile not found!`)
		return nil
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to insert value for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return nil
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to insert value for player {player}; dataPath does not point to a table!`)
		return nil
	end

	if index then
		table.insert(pointer, index, value)
	else
		table.insert(pointer, value)
		index = #pointer
	end

	dispatchTableInsert(player, dataPath, index :: number, value)

	local replica = Replicas[player]
	if replica then
		replica:TableInsert(dataPath :: { string }, value, index)
	end

	return index
end

--[[
	Removes a value at specified index from an array-like table in the player's data at the specified path and returns the removed value if it existed.
	Example: Data:TableRemoveIndex(player, {"Inventory", "Weapons"}, 1) -> table.remove(Data.Inventory.Weapons, 1)
]]
function Data:TableRemoveIndex(player: Player, dataPath: DataConfiguration.DataPath, index: number): any?
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to remove value by index for player {player}; Profile not found!`)
		return nil
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to remove value by index for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return nil
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove value by index for player {player}; dataPath does not point to a table!`)
		return nil
	end

	local removedValue = table.remove(pointer, index)
	dispatchTableRemove(player, dataPath, index, removedValue)

	local replica = Replicas[player]
	if replica then
		replica:TableRemove(dataPath :: { string }, index)
	end

	return removedValue
end

--[[
	Removes the first occurrence of a value from an array-like table in the player's data at the specified path and returns the removed value if it existed.
	If the value is a table, it will only get removed if the reference matches (i.e., it's the same table instance).
	Use Data:TableRemoveBy() with a predicate for value-based removal of tables (eg. removing an item by its properties) as two tables with the same properties may not be considered equal.
	
	Example: Data:TableRemoveByValue(player, {"Inventory", "Weapons"}, "Sword") -> finds the first occurrence of "Sword" in Data.Inventory.Weapons and removes it from the table
]]
function Data:TableRemoveByValue(player: Player, dataPath: DataConfiguration.DataPath, value: any): any?
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to remove value by value for player {player}; Profile not found!`)
		return nil
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to remove value by value for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return nil
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove value by value for player {player}; dataPath does not point to a table!`)
		return nil
	end

	for index, currentValue in ipairs(pointer) do
		if currentValue == value then
			table.remove(pointer, index)
			dispatchTableRemove(player, dataPath, index, currentValue)

			local replica = Replicas[player]
			if replica then
				replica:TableRemove(dataPath :: { string }, index)
			end

			return currentValue
		end
	end

	return nil -- Value not found in the table
end

--[[
	Removes the first occurrence of a value from an array-like table in the player's data at the specified path that matches the given predicate function and returns the removed value if it existed.
	The predicate function takes the value and key as parameters and should return true for the value that should be removed.

	Example: Data:TableRemoveBy(player, {"Inventory", "Weapons"}, function(value) return value.Name == "Sword" end) -> finds the first occurrence of item with Name "Sword" in Data.Inventory.Weapons and removes it from the table
]]
function Data:TableRemoveBy(player: Player, dataPath: DataConfiguration.DataPath, predicate: Predicate): any?
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to remove value by predicate for player {player}; Profile not found!`)
		return nil
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to remove value by predicate for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return nil
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove value by predicate for player {player}; dataPath does not point to a table!`)
		return nil
	end

	for index, currentValue in ipairs(pointer) do
		if predicate(currentValue, index) then
			table.remove(pointer, index)
			dispatchTableRemove(player, dataPath, index, currentValue)

			local replica = Replicas[player]
			if replica then
				replica:TableRemove(dataPath :: { string }, index)
			end

			return currentValue
		end
	end

	return nil -- No matching value found in the table
end

--[[
	Removes all occurrences of a value from an array-like table in the player's data at the specified path and returns a table of removed values with their corresponding keys.
	If the value is a table, it will only get removed if the reference matches (i.e., it's the same table instance).
	Use Data:TableRemoveAllBy() with a predicate for value-based removal of tables (eg. removing items by their properties) as two tables with the same properties may not be considered equal.

	Example: Data:TableRemoveAllByValue(player, {"Inventory", "Weapons"}, "Sword") -> finds all occurrences of "Sword" in Data.Inventory.Weapons, removes them from the table, and returns a table of removed values
]]
function Data:TableRemoveAllByValue(player: Player, dataPath: DataConfiguration.DataPath, value: any): { [any]: any }
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to remove values by value for player {player}; Profile not found!`)
		return {}
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to remove values by value for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return {}
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove values by value for player {player}; dataPath does not point to a table!`)
		return {}
	end
	
	local replica = Replicas[player]
	local removedValues = {}
	for index = #pointer, 1, -1 do -- Iterate backwards to avoid skipping elements after removal
		if pointer[index] == value then
			table.remove(pointer, index)
			removedValues[index] = value

			dispatchTableRemove(player, dataPath, index, value)

			if replica then
				replica:TableRemove(dataPath :: { string }, index)
			end
		end
	end

	return removedValues
end

--[[
	Removes all values from an array-like table in the player's data at the specified path that match the given predicate function and returns a table of removed values with their corresponding keys or an empty table if none were found.
	The predicate function takes the value and key as parameters and should return true for values that should be removed.

	Example: Data:TableRemoveAllBy(player, {"Inventory", "Weapons"}, function(value) return value.Name == "Sword" end) -> finds all occurrences of items with Name "Sword" in Data.Inventory.Weapons, removes them from the table, and returns a table of removed values
]]
function Data:TableRemoveAllBy(player: Player, dataPath: DataConfiguration.DataPath, predicate: Predicate): { [any]: any }
	local profile = self:GetProfile(player) :: ProfileStore.Profile<DataConfiguration.Data>?
	if not profile then
		warn(`[{script.Name}] Failed to remove values by predicate for player {player}; Profile not found!`)
		return {}
	end

	if #dataPath == 0 then
		warn(`[{script.Name}] Failed to remove values by predicate for player {player}; dataPath cannot be empty! This is a failsafe to prevent accidentally overwriting the entire profile data.`)
		return {}
	end

	local pointer = TableUtil.GetAtPath(profile.Data, dataPath)
	if type(pointer) ~= "table" then
		warn(`[{script.Name}] Failed to remove values by predicate for player {player}; dataPath does not point to a table!`)
		return {}
	end

	local replica = Replicas[player]
	local removedValues = {}
	for index = #pointer, 1, -1 do -- Iterate backwards to avoid skipping elements after removal
		local currentValue = pointer[index]
		if predicate(currentValue, index) then
			table.remove(pointer, index)
			removedValues[index] = currentValue
			dispatchTableRemove(player, dataPath, index, currentValue)

			if replica then
				replica:TableRemove(dataPath :: { string }, index)
			end
		end
	end

	return removedValues
end

--[[
    Returns a signal that fires when the value of a specific path in the player's data changes.
	The signal passes the player and new value as parameters.
]]
function Data:GetValueChangedSignal(dataPath: DataConfiguration.DataPath): RBXScriptSignal
	local pathString = TableUtil.PathToString(dataPath)
	if not valueChangeEvents[pathString] then
		valueChangeEvents[pathString] = Instance.new("BindableEvent")
	end
	return valueChangeEvents[pathString].Event
end

--[[
    Returns a signal that fires when an element is inserted into an array-like table at a specific path.
	The signal passes the player, the inserted element, and the index.
]]
function Data:GetTableInsertedSignal(dataPath: DataConfiguration.DataPath): RBXScriptSignal
	local pathString = TableUtil.PathToString(dataPath)
	if not tableInsertEvents[pathString] then
		tableInsertEvents[pathString] = Instance.new("BindableEvent")
	end
	return tableInsertEvents[pathString].Event
end

--[[
    Returns a signal that fires when an element is removed from an array-like table at a specific path.
	The signal passes the player, the removed element, and the index.
]]
function Data:GetTableRemovedSignal(dataPath: DataConfiguration.DataPath): RBXScriptSignal
	local pathString = TableUtil.PathToString(dataPath)
	if not tableRemoveEvents[pathString] then
		tableRemoveEvents[pathString] = Instance.new("BindableEvent")
	end
	return tableRemoveEvents[pathString].Event
end

function Data:OnPlayerRemoving(player: Player)
	local profile = Profiles[player]
	if profile ~= nil then
		profile:EndSession()
	end
	
	local replica = Replicas[player]
	if replica then
		replica:Destroy()
		Replicas[player] = nil
	end
end

function Data:OnPlayerAdded(player: Player)
	-- Start a profile session for this player's data:

	local profile = PlayerStore:StartSessionAsync(`{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	-- Handling new profile session or failure to start it:

	if profile ~= nil then
		profile:AddUserId(player.UserId) -- GDPR compliance
		profile:Reconcile() -- Fill in missing variables from PROFILE_TEMPLATE (optional)

		profile.OnSessionEnd:Connect(function()
			Profiles[player] = nil
			player:Kick(`Profile session end - Please rejoin`)
		end)

		if player.Parent == Players then
			Profiles[player] = profile :: ProfileStore.Profile<DataConfiguration.Data>
			print(`Profile loaded for {player.DisplayName}!`)
		else
			-- The player has left before the profile session started
			profile:EndSession()
		end
	else
		-- This condition should only happen when the Roblox server is shutting down
		player:Kick(`Profile load fail - Please rejoin`)
		return
	end

	-- Create a replica of the player's data for client access:
	local replica = Replica.New({
		Token = PlayerProfileToken :: any,
		Tags = { UserId = player.UserId },
		Data = profile.Data :: any,
	})

	Replicas[player] = replica
	replica:Replicate()
end

return Data
