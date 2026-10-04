--!strict
-- LOCATION: ReplicatedStorage/Utility/DelayUtil
--[[
    Utility module for managing delayed tasks that automatically cancel any existing task with the same identifier.
]]

local DelayUtil = {}
local cache: { [string | Instance]: thread } = {}

--[[
    Schedules a callback to be executed after a specified delay. If another task is already scheduled for the same identifier, it will be cancelled and replaced with the new one.
    The identifier can be any string or Instance, allowing for flexible usage across different contexts.
]]
function DelayUtil.Set<A..., R...>(identifier: string | Instance, delayTime: number, callback: (A...) -> (R...), ...: A...)
    local existingThread = cache[identifier]
    if existingThread then
        task.cancel(existingThread)
    end

    local args = { ... } :: any

    cache[identifier] = task.delay(delayTime, function()
        callback(unpack(args))
        cache[identifier] = nil
    end)
end

--[[
    Cancels a pending delayed task for the given identifier, if one exists.
]]
function DelayUtil.Cancel(identifier: string | Instance)
    local targetThread = cache[identifier]
    if targetThread then
        task.cancel(targetThread)
    end
end

return DelayUtil