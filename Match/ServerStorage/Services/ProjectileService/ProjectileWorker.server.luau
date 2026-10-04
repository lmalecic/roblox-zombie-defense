--!strict
-- LOCATION: ServerStorage/Services/ProjectileService/WorkerScript

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProjectileConstants = require(ReplicatedStorage.Constants.ProjectileConstants)
local CollisionGroups = require(ReplicatedStorage.Constants.CollisionGroups)

local ProjectileServiceModule = game:GetService("ServerStorage").Services.ProjectileService

local actor = script:GetActor() :: Actor
local hitEvent = ProjectileServiceModule.Hit
local destroyedEvent = ProjectileServiceModule.Destroyed

local hitRaycastParams = RaycastParams.new()
hitRaycastParams.CollisionGroup = CollisionGroups.HITBOXES

local activeProjectiles: { [number]: ProjectileConstants.Projectile } = {}

actor:BindToMessage(ProjectileConstants.ActorTopics.PROJECTILE_SPAWNED, function(projectile: ProjectileConstants.Projectile)
    activeProjectiles[projectile.Id] = projectile
end)

local function destroyProjectile(projectileId: number)
	activeProjectiles[projectileId] = nil
	destroyedEvent:Fire(projectileId)
end

game:GetService("RunService"):BindToSimulation(function(dt: number)
    local currentTime = DateTime.now().UnixTimestampMillis / 1000
	task.desynchronize()
    for _, projectile in activeProjectiles do
        if projectile.Hit then
            continue
        end

        if currentTime >= projectile.DespawnTimestamp then
			task.synchronize()
			destroyProjectile(projectile.Id)
			continue
		end
		
		local progress = math.clamp((currentTime - projectile.SpawnTimestamp) / (projectile.DespawnTimestamp - projectile.SpawnTimestamp), 0, 1)
		local currentPosition = projectile.Origin + projectile.Direction * projectile.Range * progress
		local raycastResult = game.Workspace:Raycast(currentPosition, projectile.Direction * projectile.Speed * dt * 1.5, hitRaycastParams)
		if raycastResult then
			task.synchronize()
			projectile.Hit = true
			hitEvent:Fire(projectile, raycastResult)
		end
    end
end, Enum.StepFrequency.Hz30, 1999)