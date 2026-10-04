--!strict
-- LOCATION: ReplicatedStorage/Controllers/ProjectileController

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Debris = game:GetService("Debris")

local SFXHelper = require(ReplicatedStorage:WaitForChild("Helpers"):WaitForChild("SFXHelper"))
local Network = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("NetworkClient"))

local ProjectileConstants = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("ProjectileConstants"))
local CollisionGroups = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("CollisionGroups"))

local ProjectileModelsFolder = ReplicatedStorage:WaitForChild("Projectiles")

local ProjectilesFolder = Instance.new("Folder", game.Workspace)
ProjectilesFolder.Name = ProjectileConstants.PROJECTILES_FOLDER_NAME

local Player = game:GetService("Players").LocalPlayer

type Projectile = {
    Instance: BasePart,
    Data: ProjectileConstants.Projectile,
    Destroyed: boolean,
    workerId: number,
}

local hitRaycastParams = RaycastParams.new()
hitRaycastParams.CollisionGroup = CollisionGroups.HITBOXES

local HitEvent = script:WaitForChild("Hit")
local DestroyEvent = script:WaitForChild("Destroy")

local WORKER_COUNT = 64
local workers: { Actor } = table.create<<Actor>>(WORKER_COUNT)
local nextWorker = 1

local WorkerFolder = Instance.new("Folder", Player:WaitForChild("PlayerScripts"))
WorkerFolder.Name = "ProjectileWorkersClient"

for i= 1, WORKER_COUNT do
	local actor = Instance.new("Actor", WorkerFolder)
	local workerScript = script.ProjectileWorker:Clone()
	workerScript.Parent = actor
	workerScript.Enabled = true
	table.insert(workers, actor)
end

local projectiles: { [number]: Projectile } = {}

-- Uses round-robin to dispatch messages to workers
local function sendToNextWorker(message: string, ...): number
    local currentWorker = nextWorker
	workers[currentWorker]:SendMessage(message, ...)
	nextWorker = (nextWorker % WORKER_COUNT) + 1
    return currentWorker
end

local function sendToWorker(workerId: number, message: string, ...)
    workers[workerId]:SendMessage(message, ...)
end

local function destroyProjectile(projectileId: number, comingFromWorker: boolean?)
    local projectile = projectiles[projectileId]
    if not projectile then
        return
    end

    if projectile.Destroyed then
        return
    end

    projectile.Destroyed = true
    projectiles[projectileId] = nil
    projectile.Instance:Destroy()

    if not comingFromWorker then
        sendToWorker(projectile.workerId, ProjectileConstants.ActorTopics.PROJECTILE_DESTROYED, projectileId)
    end
end

local function onProjectileHit(projectileId: number, raycastResult: RaycastResult, comingFromWorker: boolean?)
    local projectile = projectiles[projectileId]
    if not projectile then
        return
    end

    local hitEffect = projectile.Instance:FindFirstChild("HitEffect") :: ParticleEmitter?
    if hitEffect then
        local hitAttachment = Instance.new("Attachment", raycastResult.Instance)
        hitAttachment.WorldCFrame = CFrame.lookAt(raycastResult.Position, raycastResult.Position + raycastResult.Normal)
        hitEffect.Parent = hitAttachment
        hitEffect:Emit(hitEffect:GetAttribute("EmitCount") :: number? or 5)
        Debris:AddItem(hitAttachment, 1)
    end

    if raycastResult.Instance.CollisionGroup ~= "Default" and PhysicsService:CollisionGroupsAreCollidable(raycastResult.Instance.CollisionGroup, CollisionGroups.HITBOXES) then
        SFXHelper.PlaySound("Hitmarker")
    end

    destroyProjectile(projectileId, comingFromWorker)
end

HitEvent.Event:Connect(function(projectileId: number, raycastResult: RaycastResult)
    onProjectileHit(projectileId, raycastResult, true)
end)

DestroyEvent.Event:Connect(function(projectileId: number)
    destroyProjectile(projectileId, true)
end)

local function createProjectile(projectileData: ProjectileConstants.Projectile): BasePart?
    local projectilePart = ProjectileModelsFolder:FindFirstChild(projectileData.Type) :: BasePart?
    if not projectilePart then
        warn(`[{script.Name}] Failed to spawn projectile; unknown type {projectileData.Type}! Did you forget to create a projectile model for this type?`)
        return nil
    end

    local projectileInstance = projectilePart:Clone()
    projectileInstance.Anchored = true
    projectileInstance.CanCollide = false
    projectileInstance.CanQuery = false
    projectileInstance.CanTouch = false
    projectileInstance.AudioCanCollide = false
    projectileInstance.CFrame = CFrame.lookAt(projectileData.Origin, projectileData.Origin + projectileData.Direction)
    projectileInstance.CollisionGroup = CollisionGroups.PROJECTILES

	local projectile: Projectile = {
		Instance = projectileInstance,
		Data = projectileData,
		Destroyed = false,
        workerId = 0
	}

	projectileInstance.Destroying:Once(function()
		destroyProjectile(projectileData.Id)
	end)

    projectiles[projectileData.Id] = projectile
    projectileInstance.Parent = ProjectilesFolder

    projectile.workerId = sendToNextWorker(ProjectileConstants.ActorTopics.PROJECTILE_SPAWNED, projectileData.Id, projectileInstance, projectileData)

    return projectileInstance
end

local ProjectileController = {}

function ProjectileController:Start()
    Network.ListenToEvent(ProjectileConstants.Events.SPAWNED, function(projectiles: { ProjectileConstants.Projectile })
        for _, projectile in projectiles do
            createProjectile(projectile)
        end
    end)

    Network.ListenToEvent(ProjectileConstants.Events.DESTROYED, destroyProjectile)
end

return ProjectileController