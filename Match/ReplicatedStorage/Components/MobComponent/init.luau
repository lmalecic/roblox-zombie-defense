--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Assets = require(Shared:WaitForChild("Assets"))

local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))
local Result = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Result"))

local InstanceHelper = require(ReplicatedStorage:WaitForChild("Helpers"):WaitForChild("InstanceHelper"))
local AnimationHelper = require(ReplicatedStorage:WaitForChild("Helpers"):WaitForChild("AnimationHelper"))
local MobHelper = require(ReplicatedStorage:WaitForChild("Helpers"):WaitForChild("MobHelper"))

local DelayUtil = require(ReplicatedStorage:WaitForChild("Utility"):WaitForChild("DelayUtil"))

local EasyRagdoll = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("EasyRagdoll"))

local Constants = ReplicatedStorage:WaitForChild("Constants")
local MobConstants = require(Constants:WaitForChild("MobConstants"))
local CollisionGroups = require(Constants:WaitForChild("CollisionGroups"))

local Player = game:GetService("Players").LocalPlayer :: Player

local WORKER_COUNT = 128 -- Increase this as neccessary, more mobs = more workers needed
local workers: { Actor } = table.create<<Actor>>(WORKER_COUNT)
local nextWorker = 1

local WorkerFolder = Instance.new("Folder", Player:WaitForChild("PlayerScripts"))
WorkerFolder.Name = "MobWorkersClient"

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

local function sendToWorker(workerNumber: number, message: string, ...)
	workers[workerNumber]:SendMessage(message, ...)
end

type MobComponent = Types.Component<Types.Mob, {
	AssetModel: Assets.MobModel,
	Hud: MobHelper.MobHud?,
	workerId: number?,

	OnStateChanged: (self: MobComponent) -> (),
	OnDamageTaken: (self: MobComponent, damage: number) -> (),
	OnHealthChanged: (self: MobComponent) -> (),
	OnDeath: (self: MobComponent) -> (),
}>

local MobComponent = Component.new({
	Tag = script.Name,
	Ancestors = { workspace:WaitForChild("Mobs") },
	Extensions = {
		{
			ShouldConstruct = function(self: MobComponent)
				local assetId = self.Instance:GetAttribute(Assets.ASSET_ID_ATTRIBUTE) :: string?
				if assetId == "" or assetId == nil then
					warn(`[{script.Name}] Failed to construct MobComponent; missing {Assets.ASSET_ID_ATTRIBUTE} attribute!`)
					return false
				end

				local AssetModel, AssetInfo = Assets.GetAssetModelClone<<Assets.MobModel, Assets.Mob>>(assetId)
				if not AssetInfo then
					warn(`[{script.Name}] Failed to construct MobComponent; asset info not found for assetId {assetId}!`)
					return false
				end

				if not AssetModel then
					warn(`[{script.Name}] Failed to construct MobComponent; asset model not found for assetId {assetId}!`)
					return false
				end

				return true
			end,
		},
	},
}) :: MobComponent

function MobComponent:Construct()
	local assetId = self.Instance:GetAttribute(Assets.ASSET_ID_ATTRIBUTE) :: string
	local AssetModel, AssetInfo = Assets.GetAssetModelClone<<Assets.MobModel, Assets.Mob>>(assetId)
	if not AssetInfo or not AssetModel then
		return
	end

	self.AssetModel = AssetModel
	AssetModel:PivotTo(self.Instance:GetPivot())
	
	InstanceHelper.ApplyToDescendants(AssetModel, function(descendant: Instance)
		if not descendant:IsA("BasePart") then
			return
		end

		descendant.CollisionGroup = CollisionGroups.MOBS
		descendant.CanCollide = false
	end)
	
	AssetModel.Parent = self.Instance

	self.Hud = MobHelper.CreateMobHud(self.Instance, AssetModel.PrimaryPart or AssetModel)
	self.Hud.Enabled = false

	AnimationHelper.LoadAnimations(AssetModel, AssetModel:WaitForChild("Animations"):GetChildren() :: { Animation })
end

function MobComponent:Start()
	self:OnStateChanged()
	self.Instance:GetAttributeChangedSignal(MobConstants.Attributes.STATE):Connect(function()
		self:OnStateChanged()
	end)

	self.Instance:GetAttributeChangedSignal(MobConstants.Attributes.HEALTH):Connect(function()
		self:OnHealthChanged()
	end)

	self.Instance:GetAttributeChangedSignal(MobConstants.Attributes.MAX_HEALTH):Connect(function()
		self:OnHealthChanged()
	end)

	self.workerId = sendToNextWorker(MobConstants.ActorTopics.MOB_SPAWNED, self.Instance, self.AssetModel)
end

function MobComponent:Stop()
	if self.AssetModel then
		self.AssetModel:Destroy()
		self.AssetModel = nil :: any
	end

	if self.workerId then
		sendToWorker(self.workerId, MobConstants.ActorTopics.MOB_DESTROYED, self.Instance)
	end
end

function MobComponent:OnHealthChanged()
	if self.Hud then
		MobHelper.UpdateHealthDisplay(self.Instance, self.Hud)
		self.Hud.Enabled = true
		DelayUtil.Set(self.Hud, MobConstants.HUD_DISAPPEAR_TIME_AFTER_DAMAGE, function()
			if self.Hud then
				self.Hud.Enabled = false
			end
		end)
	end

	local health = self.Instance:GetAttribute(MobConstants.Attributes.HEALTH) :: number?
	if health and health <= 0 then
		self:OnDeath()
	end
end

function MobComponent:OnDeath()
	if self.workerId then
		sendToWorker(self.workerId, MobConstants.ActorTopics.MOB_DESTROYED, self.Instance)
	end
	
	if self.Hud then
		self.Hud:Destroy()
	end

	self.AssetModel:WaitForChild("Root"):Destroy()

	InstanceHelper.ApplyToDescendants(self.AssetModel, function(descendant: Instance)
		if not descendant:IsA("BasePart") then
			return
		end

		descendant.CanCollide = true
		descendant.Anchored = false
		descendant.CollisionGroup = CollisionGroups.DEAD_MOBS
	end)

	task.delay(MobConstants.MOB_DEATH_FALLTHROUGH_TIME, function()
		InstanceHelper.ApplyToDescendants(self.AssetModel, function(descendant: Instance)
			if descendant:IsA("BasePart") then
				descendant.CanCollide = false
			end
		end)
	end)

	-- ragdoll the mob
	EasyRagdoll.SetRagdoll(self.AssetModel, true)
end

function MobComponent:OnStateChanged()
	local assetModel = self.AssetModel
	if not assetModel then
		return
	end

	local state = self.Instance:GetAttribute(MobConstants.Attributes.STATE)

	if state == MobConstants.AttributeValues.State.WALKING then
		AnimationHelper.StopAnimation(assetModel, MobConstants.Animations.IDLE)
		AnimationHelper.PlayAnimation(assetModel, MobConstants.Animations.WALK)
	elseif state == MobConstants.AttributeValues.State.IDLE then
		AnimationHelper.StopAnimation(assetModel, MobConstants.Animations.WALK)
		AnimationHelper.PlayAnimation(assetModel, MobConstants.Animations.IDLE)
	elseif state == MobConstants.AttributeValues.State.ATTACKING then
		AnimationHelper.PlayAnimation(assetModel, MobConstants.Animations.ATTACK, true)
	else
		AnimationHelper.StopAllAnimations(assetModel)
	end
end

return MobComponent
