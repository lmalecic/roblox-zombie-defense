--!strict
-- LOCATION: ReplicatedStorage/Controllers/PlayerController
--[[
	Handles all player lifecycle events and makes the event method calls to submodules.
	
	Submodule lifecycle methods:
	 - Init() - called on PlayerService.Init()
	 - Start() - called on PlayerService.Start()
	 - OnPlayerRemoving(player: Player) - called when a player leaves the game
	 - OnPlayerDied(player: Player) - called when a player dies
	 - OnCharacterAdded(player: Player, character: Model) - called when a player's character is created

	Submodules may have a priority number field. This is used to determine the order in which the lifecycle methods are called.
	Lower numbers are called first. If no priority is given, the module will be called after all modules with a defined priority.
	This is useful to ensure that certain modules are ready for use before other modules that depend on them are initialized.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Loader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loader"))

local Player = Players.LocalPlayer :: Player

local LifecycleMethods = {
	INIT = "Init",
	START = "Start",
	ON_CHARACTER_ADDED = "OnCharacterAdded",
	ON_PLAYER_DIED = "OnPlayerDied",
	ON_PLAYER_REMOVING = "OnPlayerRemoving",
}

type Submodule = {
	Init: (self: Submodule) -> (),
	Start: (self: Submodule) -> (),
	OnCharacterAdded: (self: Submodule, character: Model) -> (),
	OnPlayerDied: (self: Submodule) -> (),
	OnPlayerRemoving: (self: Submodule) -> (),
}

type PlayerController = {
	modules: { [string]: Submodule },
	Init: (self: PlayerController) -> (),
	Start: (self: PlayerController) -> ()
}
local PlayerController = {} :: PlayerController

function PlayerController:Init()
	self.modules = Loader.LoadChildren(script)
	Loader.CallMethodOnAll(self.modules, LifecycleMethods.INIT)
end

function PlayerController:Start()
	Loader.CallMethodOnAllSpawn(self.modules, LifecycleMethods.START)

	local function handleCharacterAdded(character: Model)
		Loader.CallMethodOnAll(self.modules, LifecycleMethods.ON_CHARACTER_ADDED, character);
		(character:WaitForChild("Humanoid") :: Humanoid).Died:Once(function()
			Loader.CallMethodOnAll(self.modules, LifecycleMethods.ON_PLAYER_DIED)
		end)
	end

	Loader.CallMethodOnAll(self.modules, LifecycleMethods.START)
	
	if Player.Character then
		handleCharacterAdded(Player.Character :: Model)
	end

	Player.CharacterAdded:Connect(handleCharacterAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		Loader.CallMethodOnAll(self.modules, LifecycleMethods.ON_PLAYER_REMOVING, player)
	end)
end

return PlayerController