--!strict
-- LOCATION: ServerStorage/Components/MobComponent
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Types = require(ReplicatedStorage.Shared.Types)
local Assets = require(ReplicatedStorage.Shared.Assets)

local MobConstants = require(ReplicatedStorage.Constants.MobConstants)
local CollisionGroups = require(ReplicatedStorage.Constants.CollisionGroups)

local Component = require(ReplicatedStorage.Packages.Component)

local raycastParams = RaycastParams.new()
raycastParams.CollisionGroup = CollisionGroups.MOBS

local USE_PATHFINDING = true

local WORKER_COUNT = 128 -- Increase this as neccessary, more mobs = more workers needed
local workers: { Actor } = table.create<<Actor>>(WORKER_COUNT)
local nextWorker = 1

local mobPositionsTable = SharedTable.new()
local nextMobId = 0

local function getNextMobId(): number
	nextMobId += 1
	return nextMobId
end

local WorkerFolder = Instance.new("Folder", workspace)
WorkerFolder.Name = "MobWorkers"

for i= 1, WORKER_COUNT do
	local actor = Instance.new("Actor", WorkerFolder)
	local workerScript = script.MobWorker:Clone()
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

export type MobComponent = Types.Component<Types.Mob, {
	mobId: number,
	actorNumber: number,

	targetPart: BasePart?,
	targetReached: boolean,

	attackTarget: Instance?,
	nextAttackTime: number,

	Sounds: {
		Death: Sound?,
	},

	TakeDamage: (self: MobComponent, damage: number, dealtBy: Player?) -> (),
}>

local MobComponent = Component.new({
	Tag = script.Name,
	Ancestors = { workspace },
	Extensions = {
		{
			ShouldConstruct = function(self: MobComponent)
				if not self.Instance:IsA("Model") then
					warn(`[{script.Name}] Failed to construct; instance is not a Model!`)
					return false
				end

				return true
			end
		}
	}
}) :: MobComponent

function MobComponent:Construct()
	self.mobId = getNextMobId()
	self.Instance:SetAttribute(MobConstants.Attributes.MOB_ID, self.mobId)
	self.targetPart = nil
	self.targetReached = false
	self.nextAttackTime = 0
	self.Sounds = {}

	local AssetModel = Assets.GetAssetModel<<Assets.MobModel, Assets.Mob>>(self.Instance:GetAttribute(Assets.ASSET_ID_ATTRIBUTE) :: string)

	local root = self.Instance.Root
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = true
	root.AudioCanCollide = false
	root.CollisionGroup = CollisionGroups.MOBS

	if AssetModel then
		local Hitbox = AssetModel:FindFirstChild("Hitbox")
 		local ModelRoot = AssetModel:FindFirstChild("Root")

		if Hitbox then
			root.CanQuery = false
			
			local hitboxClone = Hitbox:Clone()
			hitboxClone.Transparency = 1
			hitboxClone.Name = "Hitbox"
			hitboxClone.Anchored = false
			hitboxClone.CanCollide = false
			hitboxClone.CanTouch = false
			hitboxClone.CanQuery = true
			hitboxClone.CollisionGroup = CollisionGroups.MOBS

			local RigidConstraint = Instance.new("RigidConstraint", hitboxClone)
			RigidConstraint.Attachment0 = hitboxClone.RootAttachment
			RigidConstraint.Attachment1 = root.RootAttachment

			hitboxClone.Parent = root
		end

		if ModelRoot then
			root.Size = ModelRoot.Size
		end

		local deathSound: Sound? = AssetModel:FindFirstChild(MobConstants.DEATH_SOUND_NAME) :: Sound?
		if deathSound then
			local clone = deathSound:Clone()
			clone.Parent = self.Instance

			self.Sounds.Death = clone
		end
	end
end

function MobComponent:Start()
	-- Find the Target ObjectValue inside the mob
	local targetObjectValue = self.Instance.Target

	-- Set initial target from ObjectValue
	self.targetPart = targetObjectValue.Value :: BasePart?
	if targetObjectValue.Value then
		self.Instance:SetAttribute(MobConstants.Attributes.STATE, "Walking")
	end
	
	self.actorNumber = sendToNextWorker(MobConstants.ActorTopics.MOB_SPAWNED, self.Instance, self.targetPart, USE_PATHFINDING, mobPositionsTable, self.mobId)

	-- Listen for target changes
	targetObjectValue.Changed:Connect(function(newValue: Instance?)
		self.targetPart = newValue :: BasePart?
		self.targetReached = false
		sendToWorker(self.actorNumber, MobConstants.ActorTopics.MOB_TARGET_CHANGED, self.Instance, self.targetPart, USE_PATHFINDING, self.mobId)
	end)

	self.Instance:GetAttributeChangedSignal(MobConstants.Attributes.HEALTH):Connect(function()
		local health = self.Instance:GetAttribute(MobConstants.Attributes.HEALTH) :: number?
		if health and health > 0 then
			return
		end

		sendToWorker(self.actorNumber, MobConstants.ActorTopics.MOB_DESTROYED, self.Instance, self.mobId)
		self.Instance.Root.CollisionGroup = CollisionGroups.DEAD_MOBS
		Debris:AddItem(self.Instance, MobConstants.MOB_DEATH_DESPAWN_TIME)

		if self.Sounds.Death then
			self.Sounds.Death:Play()
		end

		local killedByUserId = self.Instance:GetAttribute(MobConstants.Attributes.DAMAGED_BY) :: number?
		local killedBy = killedByUserId and game:GetService("Players"):GetPlayerByUserId(killedByUserId)
		if killedBy then
			-- TODO: Award the player for the kill
		end
	end)

	self.Instance:GetAttributeChangedSignal(MobConstants.Attributes.MAX_HEALTH):Connect(function()
		local health = self.Instance:GetAttribute(MobConstants.Attributes.HEALTH) :: number?
		local maxHealth = self.Instance:GetAttribute(MobConstants.Attributes.MAX_HEALTH) :: number?
		if health == nil or maxHealth == nil then
			return
		end

		if health > maxHealth then
			self.Instance:SetAttribute(MobConstants.Attributes.HEALTH, maxHealth)
		end
	end)
end

function MobComponent:Stop()
	sendToWorker(self.actorNumber, MobConstants.ActorTopics.MOB_DESTROYED, self.Instance, self.mobId)
end

function MobComponent:TakeDamage(damage: number, dealtBy: Player?)
	if damage <= 0 then
		return
	end

	local currentHealth = self.Instance:GetAttribute(MobConstants.Attributes.HEALTH) :: number?
	local maxHealth = self.Instance:GetAttribute(MobConstants.Attributes.MAX_HEALTH) :: number?
	if not currentHealth or not maxHealth then
		return
	end

	if currentHealth <= 0 then
		return
	end

	currentHealth = math.clamp(currentHealth - damage, 0, maxHealth)
	self.Instance:SetAttribute(MobConstants.Attributes.HEALTH, currentHealth)
	self.Instance:SetAttribute(MobConstants.Attributes.DAMAGED_BY, dealtBy and dealtBy.UserId or nil)
end

return MobComponent
