--!strict
-- LOCATION: ServerStorage/Services/ProjectileService
--[[
    Service responsible for handling projectile spawning and management.
    Listens to fire events from weapons and spawns projectiles accordingly.
    Also handles projectile hit detection and notifies clients of hits.

    The clients render the projectile visuals, while the server handles the logic and hit detection to prevent cheating.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = require(game:GetService("ServerStorage").Packages.NetworkServer)
local TableUtil = require(ReplicatedStorage.Utility.TableUtil)

local ProjectileConstants = require(ReplicatedStorage.Constants.ProjectileConstants)
local CollisionGroups = require(ReplicatedStorage.Constants.CollisionGroups)

local InstanceHelper = require(ReplicatedStorage.Helpers.InstanceHelper)
local MobHelper = require(ReplicatedStorage.Helpers.MobHelper)

local projectileCounter = 1

local AngleRNG = Random.new()

-- Parallel stuff
local HitEvent = script.Hit
local DestroyedEvent = script.Destroyed

local WORKER_COUNT = 32 -- Increase this as neccessary, more bullets = more workers needed
local workers: { Actor } = table.create<<Actor>>(WORKER_COUNT)
local nextWorker = 1

local WorkerFolder = Instance.new("Folder", workspace)
WorkerFolder.Name = "ProjectileWorkers"

for i= 1, WORKER_COUNT do
	local actor = Instance.new("Actor", WorkerFolder)
	local workerScript = script.ProjectileWorker:Clone()
	workerScript.Parent = actor
	workerScript.Enabled = true
	table.insert(workers, actor)
end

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

local function onProjectileDestroyed(projectileId: number)
    Network.FireAllClients(ProjectileConstants.Events.DESTROYED, projectileId)
end

local function onProjectileHit(projectile: ProjectileConstants.Projectile, result: RaycastResult)
    print("Projectile hit: ", projectile.Id, " Hit part: ", result.Instance:GetFullName())
    if result.Instance.CollisionGroup == CollisionGroups.MOBS then
        local MobComponent = require(game:GetService("ServerStorage").Components.MobComponent)
        local mobComponent = MobComponent:FromInstance(InstanceHelper.GetSpecificAncestor<<Types.Mob>>(result.Instance, MobHelper.IsMob))
        if mobComponent then
            mobComponent:TakeDamage(projectile.Damage, projectile.Owner)
        end
    end
end

local function getNewProjectileId(): number
    local id = projectileCounter
    projectileCounter += 1
    return id
end

local ProjectileService = {}
    
function ProjectileService:Init()
    Network.RegisterEvents(TableUtil.GetValuesUnpacked(ProjectileConstants.Events))
end

function ProjectileService:Start()
    HitEvent.Event:Connect(onProjectileHit)
    DestroyedEvent.Event:Connect(onProjectileDestroyed)
end

--[[
    Spawns a projectile batch of n projectiles from given projectile, applying spread.
    Each projectile in the batch gets its own unique Id, and the batch is sent to clients via the PROJECTILE_SPAWN event.
]]
function ProjectileService:SpawnProjectileBatch(projectile: ProjectileConstants.Projectile, n: number, spreadAngle: number)
    local batch: { ProjectileConstants.Projectile } = {}

    for i = 1, n do
        local newProjectile = table.clone(projectile)
        newProjectile.Id = getNewProjectileId()

        if spreadAngle > 0 then
            local spread = AngleRNG:NextNumber(-spreadAngle / 2, spreadAngle / 2)
            local rotation = CFrame.fromAxisAngle(Vector3.new(0, 1, 0), math.rad(spread))
            newProjectile.Direction = rotation:VectorToWorldSpace(newProjectile.Direction)
        end

        table.insert(batch, newProjectile)
        sendToNextWorker(ProjectileConstants.ActorTopics.PROJECTILE_SPAWNED, newProjectile)
    end

    Network.FireAllClients(ProjectileConstants.Events.SPAWNED, batch)
end

return ProjectileService