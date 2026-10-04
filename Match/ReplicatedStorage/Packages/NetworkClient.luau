--!strict
-- LOCATION: ReplicatedStorage/Packages/NetworkClient

--[[
	Network module for client-side scripts.
	Provides an easy, centralized interface for listening to RemoteEvents and RemoteFunctions from the server, as well as firing/invoking them.

	Before using any methods in this module, make sure that the corresponding RemoteEvents and RemoteFunctions have been registered on the server using the NetworkServer module, otherwise the client will yield indefinitely waiting for the remotes to appear.

	Usage: 1. Register events/functions on the server (check NetworkServer for details)
		   2. Use ListenToEvent() and ListenToFunction() to listen to the registered incoming events/functions from the server
		   3. Use FireEvent() and InvokeFunction() to send messages to the server.
]]

local NetworkFolder = game:GetService("ReplicatedStorage"):WaitForChild("Network")
local Events = NetworkFolder:WaitForChild("RE")
local Functions = NetworkFolder:WaitForChild("RF")

local NetworkClient = {}

--[[
    Fires a remote event with the given name and parameters to the server.
    Waits for the remote to exist if it doesn't.
]]
function NetworkClient.FireEvent(name: string, ...)
	local remote: RemoteEvent = Events:WaitForChild(name) :: RemoteEvent
	remote:FireServer(...)
end

--[[
    Invokes a remote function with the given name and parameters on the server.
    Waits for the remote to exist if it doesn't.
]]
function NetworkClient.InvokeFunction(name: string, ...): ...any
	local remote: RemoteFunction = Functions:WaitForChild(name) :: RemoteFunction
	return remote:InvokeServer(...)
end

--[[
    Listens to a remote event with the given name.
    Waits for the remote to exist if it doesn't.
]]
function NetworkClient.ListenToEvent(name: string, callback: (...any) -> ()): RBXScriptConnection
	local remote: RemoteEvent = Events:WaitForChild(name) :: RemoteEvent
	return remote.OnClientEvent:Connect(callback)
end

--[[
	Listens to a remote function with the given name.
	Waits for the remote to exist if it doesn't.
]]
function NetworkClient.ListenToFunction(name: string, callback: (...any) -> ...any)
	local remote: RemoteFunction = Functions:WaitForChild(name) :: RemoteFunction
	remote.OnClientInvoke = callback
end

return NetworkClient
