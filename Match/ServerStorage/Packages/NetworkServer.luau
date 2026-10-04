--!strict
-- LOCATION: ServerStorage/Packages/NetworkServer
--[[
	Network module for server-side scripts.
	Provides an easy, centralized interface for creating and listening to RemoteEvents and RemoteFunctions.
	
	Usage: 1. Register your RemoteEvents and RemoteFunctions with RegisterEvents() and RegisterFunctions()
		   2. Use ListenToEvent() and ListenToFunction() to listen to the registered events
		   3. Use FireClient(), FireClients(), FireAllClients(), and InvokeClient() to send messages to the clients.

	All remote events and functions must be registered before they can be used, and all registered remote events/functions must have unique names.
	You may use any naming convention for your remote events/functions, but it's generally a good idea to use some sort of namespacing (e.g. "Inventory.AddItem", "Inventory.RemoveItem", "Chat.SendMessage", etc.) to avoid naming conflicts and to make it clear what each event/function does.
]]

type callbackFunc = (player: Player, ...any) -> ...any

local NetworkFolder = Instance.new("Folder", game:GetService("ReplicatedStorage"))
NetworkFolder.Name = "Network"

local Events = Instance.new("Folder", NetworkFolder)
Events.Name = "RE"
local Functions = Instance.new("Folder", NetworkFolder)
Functions.Name = "RF"

local NetworkServer = {}

--[[
    Registers the given remote events by creating RemoteEvent instances in the RE folder of the Network folder.
]]
function NetworkServer.RegisterEvents(...: string)
	for _, eventName in { ... } do
        if Events:FindFirstChild(eventName) then
            warn(`[{script.Name}] RemoteEvent {eventName} already registered; All remote events must have unique names, skipping.`)
            continue
        end

		local remote = Instance.new("RemoteEvent", Events)
		remote.Name = eventName
	end
end

--[[
    Registers the given remote functions by creating RemoteFunction instances in the RF folder of the Network folder.
]]
function NetworkServer.RegisterFunctions(...: string)
	for _, functionName in { ... } do
        if Functions:FindFirstChild(functionName) then
            warn(`[{script.Name}] RemoteFunction {functionName} already registered; All remote functions must have unique names, skipping.`)
            continue
        end

		local remote = Instance.new("RemoteFunction", Functions)
		remote.Name = functionName
	end
end

--[[
    Listens to a registered remote event with the given name for any events coming from the clients.
]]
function NetworkServer.ListenToEvent(name: string, callback: callbackFunc)
	local remote: RemoteEvent = Events:FindFirstChild(name) :: any
	if not remote then
		warn(`[{script.Name}] RemoteEvent {name} not found; did you forget to register it?`)
		return
	end

	remote.OnServerEvent:Connect(callback)
end

--[[
    Listens to a registered remote function with the given name for invocations from clients.
	Please note that RemoteFunctions only allow for one callback at a time, so calling ListenToFunction multiple times with the same function name will overwrite the previous callback and may cause unintended behaviour.
]]
function NetworkServer.ListenToFunction(name: string, callback: callbackFunc)
	local remote = Functions:FindFirstChild(name) :: RemoteFunction
	if not remote then
		warn(`[{script.Name}] RemoteFunction {name} not found; did you forget to register it?`)
		return
	end

	remote.OnServerInvoke = callback
end

--[[
   Fires a registered remote event with the given name and parameters to the specified player.
]]
function NetworkServer.FireClient(name: string, player: Player, ...: any)
	local remote = Events:FindFirstChild(name) :: RemoteEvent
	if not remote then
		warn(`[{script.Name}] RemoteEvent {name} not found; did you forget to register it?`)
		return
	end

	remote:FireClient(player, ...)
end

--[[
    Fires a registered remote event with the given name and parameters to a list of players.
]]
function NetworkServer.FireClients(name: string, players: { Player }, ...: any)
	local remote = Events:FindFirstChild(name) :: RemoteEvent
	if not remote then
		warn(`[{script.Name}] RemoteEvent {name} not found; did you forget to register it?`)
		return
	end

	for _, player in players do
		remote:FireClient(player, ...)
	end
end

--[[
    Fires a registered remote event with the given name and parameters to all players.
]]
function NetworkServer.FireAllClients(name: string, ...: any)
	local remote = Events:FindFirstChild(name) :: RemoteEvent
	if not remote then
		warn(`[{script.Name}] RemoteEvent {name} not found; did you forget to register it?`)
		return
	end

	remote:FireAllClients(...)
end

--[[
    Invokes a registered remote function with the given name and parameters on a specific player.
]]
function NetworkServer.InvokeClient(name: string, player: Player, ...: any): ...any
	local remote = Functions:FindFirstChild(name) :: RemoteFunction
	if not remote then
		warn(`[{script.Name}] RemoteFunction {name} not found; did you forget to register it?`)
		return
	end

	return remote:InvokeClient(player, ...)
end

return NetworkServer
