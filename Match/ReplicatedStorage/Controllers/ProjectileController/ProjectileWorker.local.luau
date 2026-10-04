--!strict
-- LOCATION: ReplicatedStorage/Controllers/ProjectileController/WorkerScript

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ProjectileConstants = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("ProjectileConstants"))
local CollisionGroups = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("CollisionGroups"))

local ProjectileControllerModule = ReplicatedStorage:WaitForChild("Controllers"):WaitForChild("ProjectileController")

local Player = game:GetService("Players").LocalPlayer

local actor = script:GetActor() :: Actor
local hitEvent = ProjectileControllerModule:WaitForChild("Hit")
local destroyEvent = ProjectileControllerModule:WaitForChild("Destroy")

local hitRaycastParams = RaycastParams.new()
hitRaycastParams.CollisionGroup = CollisionGroups.HITBOXES

type Projectile = {
    Instance: BasePart,
    Data: ProjectileConstants.Projectile,
    Hit: boolean,
	Destroyed: boolean,
}

local ownProjectiles: { [number]: Projectile } = {}
local othersProjectiles: { [number]: Projectile } = {}

local function destroyProjectile(projectileId: number, fireEvent: boolean?)
	local projectile = ownProjectiles[projectileId] or othersProjectiles[projectileId]
	if projectile then
		projectile.Destroyed = true
	end
	ownProjectiles[projectileId] = nil
	othersProjectiles[projectileId] = nil

	if fireEvent then
		destroyEvent:Fire(projectileId)
	end
end

local function projectileHit(projectile: Projectile, raycastResult: RaycastResult)
	projectile.Hit = true
	hitEvent:Fire(projectile.Data.Id, raycastResult)
	destroyProjectile(projectile.Data.Id)
end

actor:BindToMessage(ProjectileConstants.ActorTopics.PROJECTILE_SPAWNED, function(projectileId: number, projectileInstance: BasePart, projectileData: ProjectileConstants.Projectile)
	local projectilesTable = if projectileData.Owner == Player then ownProjectiles else othersProjectiles
	local projectile: Projectile = {
		Instance = projectileInstance,
		Data = projectileData,
		Hit = false,
		Destroyed = false,
	}
	projectilesTable[projectileId] = projectile
end)

actor:BindToMessage(ProjectileConstants.ActorTopics.PROJECTILE_DESTROYED, function(projectileId: number)
	destroyProjectile(projectileId)
end)

local function step(dt: number, currentTime: number, projectile: Projectile)
	if projectile.Hit or projectile.Destroyed then
		return
	end

	if currentTime >= projectile.Data.DespawnTimestamp then
		task.synchronize()
		destroyProjectile(projectile.Data.Id, true)
		return
	end
	
	local progress = math.clamp((currentTime - projectile.Data.SpawnTimestamp) / (projectile.Data.DespawnTimestamp - projectile.Data.SpawnTimestamp), 0, 1)
	local currentPosition = projectile.Data.Origin + projectile.Data.Direction * projectile.Data.Range * progress
	local raycastResult = game.Workspace:Raycast(currentPosition, projectile.Data.Direction * projectile.Data.Speed * dt * 1.5, hitRaycastParams)
	if raycastResult then
		task.synchronize()
		projectileHit(projectile, raycastResult)
        return
	end

    local nextPosition = projectile.Data.Origin + projectile.Data.Direction * projectile.Data.Range * progress
    task.synchronize()
    projectile.Instance.CFrame = CFrame.lookAt(nextPosition, nextPosition + projectile.Data.Direction)
end

RunService:BindToSimulation(function(dt: number)
	local currentTime = DateTime.now().UnixTimestampMillis / 1000
	for _, projectile in ownProjectiles do
		step(dt, currentTime, projectile)
	end
end, ProjectileConstants.OWN_PROJECTILES_FREQUENCY, ProjectileConstants.OWN_PROJECTILES_PRIORITY)

RunService:BindToSimulation(function(dt: number)
	local currentTime = DateTime.now().UnixTimestampMillis / 1000
	for _, projectile in othersProjectiles do
		step(dt, currentTime, projectile)
	end
end, ProjectileConstants.OTHERS_PROJECTILES_FREQUENCY, ProjectileConstants.OTHERS_PROJECTILES_PRIORITY)
