--!strict
-- LOCATION: ReplicatedStorage/Components/MobComponent/MobWorker

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local MobConstants = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("MobConstants"))

local actor = script:GetActor()
assert(actor, `{script.Name} script must be parented to an Actor!`)

local STUDS_MEDIUM = 50
local STUDS_FAR = 100

local MEDIUM_UPDATE_INTERVAL = 0.1
local FAR_UPDATE_INTERVAL = 0.4

local Player = game:GetService("Players").LocalPlayer :: Player

local activeMobModels: { [Types.Mob]: {
    AssetModel: PVInstance,
    nextUpdateTime: number?,
} } = {}

actor:BindToMessage(MobConstants.ActorTopics.MOB_SPAWNED, function(Mob: Types.Mob, AssetModel: PVInstance)
    activeMobModels[Mob] = {
        AssetModel = AssetModel,
        nextUpdateTime = nil
    }
end)

actor:BindToMessage(MobConstants.ActorTopics.MOB_DESPAWNED, function(Mob: Types.Mob)
    activeMobModels[Mob] = nil
end)

game:GetService("RunService"):BindToSimulation(function(dt: number)
    local characterPosition = if Player.Character then Player.Character:GetPivot().Position else nil
    local currentTime = tick()

    for mob, modelData in activeMobModels do
        local assetModel = modelData.AssetModel
        local targetCFrame = mob:GetPivot()
        local currentCFrame = assetModel:GetPivot()
        local updateInterval: number

        if characterPosition then
            local distanceToPlayer = (currentCFrame.Position - characterPosition).Magnitude
            if distanceToPlayer > STUDS_FAR then
                -- Too far, update at very low frequency
                if modelData.nextUpdateTime and currentTime < modelData.nextUpdateTime then
                    continue
                else
                    task.synchronize()
                    modelData.nextUpdateTime = currentTime + FAR_UPDATE_INTERVAL -- Update every FAR_UPDATE_INTERVAL seconds when far
                    updateInterval = FAR_UPDATE_INTERVAL
                end
            elseif distanceToPlayer > STUDS_MEDIUM then
                -- Far, update less frequently
                if modelData.nextUpdateTime and currentTime < modelData.nextUpdateTime then
                    continue
                else
                    task.synchronize()
                    modelData.nextUpdateTime = currentTime + MEDIUM_UPDATE_INTERVAL -- Update every MEDIUM_UPDATE_INTERVAL seconds when medium
                    updateInterval = MEDIUM_UPDATE_INTERVAL
                end
            else
                -- Close, remove nextUpdateTime to render at full frequency
                task.synchronize()
                modelData.nextUpdateTime = nil
                updateInterval = 1
            end
        else
            -- Render at far distance if player has no character
            if modelData.nextUpdateTime and currentTime < modelData.nextUpdateTime then
                continue
            else
                task.synchronize()
                modelData.nextUpdateTime = currentTime + FAR_UPDATE_INTERVAL -- Update every FAR_UPDATE_INTERVAL seconds when far
                updateInterval = FAR_UPDATE_INTERVAL
            end
        end

        local walkSpeed = mob:GetAttribute(MobConstants.Attributes.WALK_SPEED) :: number? or 8
        local maxStep = walkSpeed * (dt / updateInterval) -- Scale movement by update interval to ensure consistent speed regardless of throttling

        task.desynchronize()
        local toTarget = targetCFrame.Position - currentCFrame.Position
        local dist = toTarget.Magnitude

        if dist > 10 or dist < 0.05 then
            task.synchronize()
            assetModel:PivotTo(targetCFrame)
            -- mob:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.IDLE)
            return
        end

        -- Linear position interpolation at walkSpeed
        local posAlpha = math.clamp(maxStep / dist, 0, 1)
        local newPosition = currentCFrame.Position:Lerp(targetCFrame.Position, posAlpha)

        -- Fast orientation interpolation
        local fastTurnAlpha = 1 - math.pow(.75, (dt / updateInterval) * 60)
        local newLook = currentCFrame.LookVector:Lerp(targetCFrame.LookVector, fastTurnAlpha).Unit

        local newCFrame = CFrame.lookAt(newPosition, newPosition + newLook)
        local _, Y, _ = newCFrame:ToOrientation()
        newCFrame = CFrame.new(newCFrame.Position) * CFrame.Angles(0, Y, 0) -- Lock X and Z rotation to prevent unwanted tilting
        task.synchronize()
        assetModel:PivotTo(newCFrame)
    end
end, Enum.StepFrequency.Hz60, MobConstants.BindToSimulationPriority)
