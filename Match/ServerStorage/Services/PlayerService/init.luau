--!strict
-- LOCATION: ServerStorage/Services/PlayerService
--[[
	Service that handles all player lifecycle events and makes the event method calls to submodules.
	
	Submodule lifecycle methods:
	 - Init() - called on PlayerService.Init()
	 - Start() - called on PlayerService.Start()
	 - OnPlayerAdded(player: Player) - called when a player joins the game, also includes players that were already in the game before the connection was made
	 - OnPlayerRemoving(player: Player) - called when a player leaves the game
	 - OnPlayerDied(player: Player) - called when a player dies
	 - OnCharacterAdded(player: Player, character: Model) - called when a player's character is created

	Submodules may have a priority number field. This is used to determine the order in which the lifecycle methods are called.
	Lower numbers are called first. If no priority is given, the module will be called after all modules with a defined priority.
	This is useful to ensure that certain modules are ready for use before other modules that depend on them are initialized.
	For example, the Data module should be initialized before any modules that depend on it, so that those modules can access the player's data in their OnPlayerAdded method.
]]

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Loader)
local CollisionGroups = require(ReplicatedStorage.Constants.CollisionGroups)

local Players = game:GetService("Players")

local LifecycleMethods = {
	INIT = "Init",
	START = "Start",
	ON_CHARACTER_ADDED = "OnCharacterAdded",
	ON_PLAYER_DIED = "OnPlayerDied",
	ON_PLAYER_REMOVING = "OnPlayerRemoving",
	ON_PLAYER_ADDED = "OnPlayerAdded",
}

local PlayerService = {}
type PlayerService = typeof(PlayerService)

function PlayerService.Init(self: PlayerService)
	self.modules = Loader.LoadChildren(script)

	-- Sort modules by priority (lower numbers = higher priority)
	table.sort(self.modules, function(a: any, b: any)
		local priorityA = a.Priority or math.huge
		local priorityB = b.Priority or math.huge
		return priorityA < priorityB
	end)

	Loader.CallMethodOnAll(self.modules, LifecycleMethods.INIT)
end

function PlayerService.Start(self: PlayerService)
	Loader.CallMethodOnAllSpawn(self.modules, LifecycleMethods.START)

	local function handleCharacterAdded(player: Player, character: Model)
		for _, part in character:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end

			part.CollisionGroup = CollisionGroups.PLAYERS

			if part ~= character.PrimaryPart then
				part.Massless = true
			end
		end	

		Loader.CallMethodOnAll(self.modules, LifecycleMethods.ON_CHARACTER_ADDED, player, character)

		local Humanoid = character:WaitForChild("Humanoid") :: Humanoid
		Humanoid.Died:Connect(function() 
			Loader.CallMethodOnAll(self.modules, LifecycleMethods.ON_PLAYER_DIED, player)
		end)
	end

	local function handlePlayerAdded(player: Player)
		Loader.CallMethodOnAll(self.modules, LifecycleMethods.ON_PLAYER_ADDED, player)

		if player.Character then
			handleCharacterAdded(player, player.Character)
		end

		player.CharacterAdded:Connect(function(character: Model) 
			handleCharacterAdded(player, character)
		end)
	end

	for _, player in Players:GetPlayers() do
		handlePlayerAdded(player)
	end

	Players.PlayerAdded:Connect(handlePlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player) 
		Loader.CallMethodOnAll(self.modules, LifecycleMethods.ON_PLAYER_REMOVING, player)
	end)
end

return PlayerService