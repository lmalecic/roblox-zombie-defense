--!strict
-- LOCATION: ReplicatedStorage/Controllers/DataController
--[[
    Controller responsible for managing player data using a Replica.
    It listens for changes to the data, keeping it in sync with the server and provides signals for other client-side scripts to react to those changes.

    Usage:
    - Use DataController:GetData() to access the player's data.
    - Use DataController:GetChangedSignal(key) to get a signal that fires when a specific data key changes.

    Please note that you should wait for the data replica to be ready before attempting to access the data.
    You can use DataController:IsReady() to check if it's ready, or DataController:WaitForReady() to yield until it is.
    Normally, this is handled for you if you're using the framework's controller system and not fetching data in the Init() method of a Controller,
    but if you're accessing DataController from an external script, make sure to wait for it to be ready.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataConfiguration = require(ReplicatedStorage.Configuration.DataConfiguration)
local Replica = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("ReplicaClient"))

local LocalPlayer = game:GetService("Players").LocalPlayer :: Player

local WAITFORREADY_YIELD_MESSAGE_AFTER = 5

local dataChangedEvents: { [DataConfiguration.DataKey]: BindableEvent } = {}

local DataController = {}
DataController.Replica = nil :: Replica.Replica?

function DataController:Init()
    Replica.OnNew(DataConfiguration.DATA_REPLICA_TOKEN, function(replica: Replica.Replica)
        if replica.Tags.UserId == LocalPlayer.UserId then
            replica:OnChange(function(action: "Set" | "SetValues" | "TableInsert" | "TableRemove", path: {any}, param1, param2: any?)
                local event = dataChangedEvents[path[1]]
                if event then
                    event:Fire(replica.Data[path[1]])
                end
            end)

            self.Replica = replica
            print("[DataController] Data replica ready!")
        end
    end)

    -- Request the server to send replicas
    Replica.RequestData()
    self:WaitForReady() -- wait for the replica to be ready before continuing with other Controller initializations
end

--[[
    Returns the player's data. Yields until the data replica is ready.
]]
function DataController:GetData(): DataConfiguration.Data?
    if not self:IsReady() then
        warn(`[DataController] Attempted to get data before replica was ready, returning nil!`)
        return nil
    end
    return self.Replica.Data
end

--[[
    Returns a signal that fires whenever the specified data key changes.
    The signal returns the new value of the data key as the parameter.
]]
function DataController:GetChangedSignal(key: DataConfiguration.DataKey): RBXScriptSignal
    if not dataChangedEvents[key] then
        dataChangedEvents[key] = Instance.new("BindableEvent")
    end

    return dataChangedEvents[key].Event
end

--[[
    Checks if the data replica for the local player is ready.
    Returns true if ready, false otherwise.
]]
function DataController:IsReady()
    return self.Replica ~= nil
end

--[[
    Waits until the data replica for the local player is available.
    Use this in cases where you need to ensure the replica is ready before proceeding, such as when accessing the data from an external script outside the framework.
]]
function DataController:WaitForReady()
    local startTime = tick()
    while not self:IsReady() do
        task.wait()

        if startTime and tick() >= startTime + WAITFORREADY_YIELD_MESSAGE_AFTER then
            warn("[DataController] Still waiting for data replica to be ready...", debug.traceback("\n"))
            startTime = nil
        end
    end
end

return DataController