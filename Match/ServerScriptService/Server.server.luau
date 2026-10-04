--!strict
-- LOCATION: ScriptService/Server
--[[
	Main entry point for server-side code.

	LIFECYCLE:
	1. Requires all services defined in ServerStorage/Services.
	2. Calls the Init method of each service to set them up. This is done sequentially to ensure that services are initialized before other services could use them.
	3. Calls the Start method of each service to start them independently using task.spawn().
	   Safe to use other services here since all services are guaranteed to be initialized by this point.
	4. Loads all server components defined in ServerStorage/Components. These can now safely require services since they are loaded after all services have been initialized and started.
]]

local ServerStorage = game:GetService("ServerStorage")
local Loader = require(game:GetService("ReplicatedStorage").Shared.Loader)

type Service = {
	Init: (self: Service) -> (),
	Start: (self: Service) -> (),
	[string]: any,
}

local Services = Loader.LoadChildren(ServerStorage.Services) :: { Service }

for _, service in Services do
	if not service.Init then
		continue
	end

	if type(service.Init) ~= "function" then
	warn(`💥 Failed to initialize {service[Loader.NameKey]}; Init must be a function!`)
		continue
	end

	print(`🌱 Initializing {service[Loader.NameKey]}...`)
	local start = tick()
	service:Init()
	print(`✅ {service[Loader.NameKey]} initialized; took {tick() - start}s`)
end

for _, service in Services do
	if not service.Start then
		continue
	end

	if type(service.Start) ~= "function" then
		warn(`💥 Failed to start {service[Loader.NameKey]}; Start must be a function!`)
		continue
	end

	task.spawn(function()
		print(`🚀 Starting {service[Loader.NameKey]}...`)
		local start = tick()
		service:Start()
		print(`✅ {service[Loader.NameKey]} started; took {tick() - start}s`)
	end)
end

print("🌟 All services initialized and started!")

print("⚙️ Loading server components!")
Loader.LoadDescendants(ServerStorage.Components)
