--!strict
-- LOCATION: StarterPlayer/StarterPlayerScripts/Client
--[[
	Main entry point for client-side code.

	LIFECYCLE:
	1. Requires all controllers defined in ReplicatedStorage/Controllers.
	2. Calls the Init method of each controller to set them up. This is done sequentially to ensure that controllers are initialized before other controllers could use them.
	3. Calls the Start method of each controller to start them independently using task.spawn().
	   Safe to use other controllers here since all controllers are guaranteed to be initialized by this point.
	4. Loads all client components defined in ReplicatedStorage/Components. These can now safely require controllers since they are loaded after all controllers have been initialized and started.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Loader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loader"))

type Controller = {
	Init: (self: Controller) -> (),
	Start: (self: Controller) -> (),
	[string]: any,
}

local Controllers = Loader.LoadChildren(ReplicatedStorage:WaitForChild("Controllers")) :: { Controller }

for _, controller in Controllers do
	if not controller.Init then
		continue
	end
	
	if type(controller.Init) ~= "function" then
		warn(`💥 Failed to initialize {controller[Loader.NameKey]}; Init must be a function!`)
		continue
	end

	print(`🌱 Initializing {controller[Loader.NameKey]}...`)
	local start = tick()
	controller:Init()
	print(`✅ {controller[Loader.NameKey]} initialized; took {tick() - start}s`)
end

for _, controller in Controllers do
	if not controller.Start then
		continue
	end
	
	if type(controller.Start) ~= "function" then
		warn(`💥 Failed to start {controller[Loader.NameKey]}; Start must be a function!`)
		continue
	end

	task.spawn(function()
		print(`🚀 Starting {controller[Loader.NameKey]}...`)
		local start = tick()
		controller:Start()
		print(`✅ {controller[Loader.NameKey]} started; took {tick() - start}s`)
	end)
end

print("🌟 All controllers initialized and started!")

print("⚙️ Loading client components!")
Loader.LoadDescendants(ReplicatedStorage:WaitForChild("Components"))
