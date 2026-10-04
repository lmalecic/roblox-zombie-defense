--!strict
-- LOCATION: ReplicatedStorage/Controllers/StateController
--[[
    Controller responsible for managing player state using a Replica.
    It listens for changes to the state, keeping it in sync with the server and provides signals for other client-side scripts to react to those changes.

    Usage:
    - Use StateController:GetData() to access the player's state.
    - Use StateController:GetValueChangedSignal(path) to get a signal that fires when a specific value changes.
    - Use StateController:GetTableInsertedSignal(path) to get a signal for insertions.
    - Use StateController:GetTableRemovedSignal(path) to get a signal for removals.

    Please note that you should wait for the state replica to be ready before attempting to access the state.
    You can use StateController:IsReady() to check if it's ready, or StateController:WaitForReady() to yield until it is.
    Normally, this is handled for you if you're using the framework's controller system and not fetching data in the Init() method of a Controller,
    but if you're accessing StateController from an external script, make sure to wait for it to be ready.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TableUtil = require(ReplicatedStorage.Utility.TableUtil)
local StateConfiguration = require(ReplicatedStorage.Configuration.ReplicatedStateConfiguration)
local Replica = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("ReplicaClient"))

local LocalPlayer = game:GetService("Players").LocalPlayer :: Player

local WAITFORREADY_YIELD_MESSAGE_AFTER = 5

local valueChangeEvents: { [string]: BindableEvent } = {}
local tableInsertEvents: { [string]: BindableEvent } = {}
local tableRemoveEvents: { [string]: BindableEvent } = {}

local function dispatchValueChange(replica: Replica.Replica, statePath: {any})
    local currentPath = {}
    for _, key in ipairs(statePath) do
        table.insert(currentPath, key)
    end

    for _ = #statePath, 1, -1 do
        local pathString = TableUtil.PathToString(currentPath)
        local event = valueChangeEvents[pathString]
        if event then
            local updatedValue = TableUtil.GetAtPath(replica.Data, currentPath)
            event:Fire(updatedValue)
        end
        table.remove(currentPath)
    end
end

local function dispatchTableInsert(replica: Replica.Replica, statePath: {any}, index: number, element: any)
    local pathString = TableUtil.PathToString(statePath)
    local event = tableInsertEvents[pathString]
    if event then
        event:Fire(element, index)
    end
    dispatchValueChange(replica, statePath)
end

local function dispatchTableRemove(replica: Replica.Replica, statePath: {any}, index: number, element: any)
    local pathString = TableUtil.PathToString(statePath)
    local event = tableRemoveEvents[pathString]
    if event then
        event:Fire(element, index)
    end
    dispatchValueChange(replica, statePath)
end

type ReplicatedStateController = {
    Replica: Replica.Replica?,
    Init: (self: ReplicatedStateController) -> (),
    GetState: (self: ReplicatedStateController) -> StateConfiguration.State?,
    GetValueChangedSignal: (self: ReplicatedStateController, statePath: StateConfiguration.StatePath) -> RBXScriptSignal,
    GetTableInsertedSignal: (self: ReplicatedStateController, statePath: StateConfiguration.StatePath) -> RBXScriptSignal,
    GetTableRemovedSignal: (self: ReplicatedStateController, statePath: StateConfiguration.StatePath) -> RBXScriptSignal,
    IsReady: (self: ReplicatedStateController) -> boolean,
    WaitForReady: (self: ReplicatedStateController) -> (),
}
local ReplicatedStateController = {} :: ReplicatedStateController

function ReplicatedStateController:Init()
    Replica.OnNew(StateConfiguration.REPLICA_TOKEN, function(replica: Replica.Replica)
        if replica.Tags.UserId == LocalPlayer.UserId then
            replica:OnChange(function(action: "Set" | "SetValues" | "TableInsert" | "TableRemove", path: {any}, param1: any, param2: any?)
                local statePath = path
                if action == "Set" then
                    dispatchValueChange(replica, statePath)
                elseif action == "SetValues" then
                    for k, _ in pairs(param1 :: {[string]: any}) do
                        local subPath = table.clone(statePath)
                        table.insert(subPath, k)
                        dispatchValueChange(replica, subPath)
                    end
                elseif action == "TableInsert" then
                    local index = param2 :: number
                    local element = param1 :: any
                    dispatchTableInsert(replica, statePath, index, element)
                elseif action == "TableRemove" then
                    local index = param2 :: number
                    local element = param1 :: any
                    dispatchTableRemove(replica, statePath, index, element)
                end
            end)

            self.Replica = replica
            print(`[{script.Name}] State replica ready!`)
        end
    end)

    -- Request the server to send replicas
    Replica.RequestData()
    self:WaitForReady() -- wait for the replica to be ready before continuing with other Controller initializations
end

--[[
    Returns the player's state. Yields until the state replica is ready.
]]
function ReplicatedStateController:GetState(): StateConfiguration.State?
    if not self:IsReady() then
        warn(`[{script.Name}] Attempted to get data before replica was ready, returning nil!`)
        return nil
    end
    return (self.Replica :: Replica.Replica).Data
end

--[[
    Returns a signal that fires when the value of a specific path in the player's state changes.
    The signal returns the new value of the state as the parameter.
]]
function ReplicatedStateController:GetValueChangedSignal(statePath: StateConfiguration.StatePath): RBXScriptSignal
    local pathString = TableUtil.PathToString(statePath)
    if not valueChangeEvents[pathString] then
        valueChangeEvents[pathString] = Instance.new("BindableEvent")
    end

    return valueChangeEvents[pathString].Event
end

--[[
    Returns a signal that fires when an element is inserted into an array-like table at a specific path.
    The signal passes the inserted element and the index.
]]
function ReplicatedStateController:GetTableInsertedSignal(statePath: StateConfiguration.StatePath): RBXScriptSignal
    local pathString = TableUtil.PathToString(statePath)
    if not tableInsertEvents[pathString] then
        tableInsertEvents[pathString] = Instance.new("BindableEvent")
    end
    return tableInsertEvents[pathString].Event
end

--[[
    Returns a signal that fires when an element is removed from an array-like table at a specific path.
    The signal passes the removed element and the index.
]]
function ReplicatedStateController:GetTableRemovedSignal(statePath: StateConfiguration.StatePath): RBXScriptSignal
    local pathString = TableUtil.PathToString(statePath)
    if not tableRemoveEvents[pathString] then
        tableRemoveEvents[pathString] = Instance.new("BindableEvent")
    end
    return tableRemoveEvents[pathString].Event
end

--[[
    Checks if the state replica for the local player is ready.
    Returns true if ready, false otherwise.
]]
function ReplicatedStateController:IsReady()
    return self.Replica ~= nil
end

--[[
    Waits until the state replica for the local player is available.
    Use this in cases where you need to ensure the replica is ready before proceeding, such as when accessing the state from an external script outside the framework.
]]
function ReplicatedStateController:WaitForReady()
    local startTime = tick()
    while not self:IsReady() do
        task.wait()

        if startTime and tick() >= startTime + WAITFORREADY_YIELD_MESSAGE_AFTER then
            warn(`[{script.Name}] Still waiting for state replica to be ready...`, debug.traceback("\n"))
            startTime = nil
        end
    end
end

return ReplicatedStateController