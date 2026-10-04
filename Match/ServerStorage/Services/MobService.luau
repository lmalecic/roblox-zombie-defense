--!strict
-- LOCATION: ServerStorage/Services/MobService
--[[
	Service responsible for spawning mobs.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Assets = require(ReplicatedStorage.Shared.Assets)

local MobConstants = require(ReplicatedStorage.Constants.MobConstants)
local ProjectileConstants = require(ReplicatedStorage.Constants.ProjectileConstants)

local MobTemplate = ReplicatedStorage.Templates.Mob
type Mob = typeof(MobTemplate)
type MobHitbox = index<Assets.MobModel, "Hitbox">

local MobsFolder = Instance.new("Folder", workspace)
MobsFolder.Name = "Mobs"

type MobService = {
	Init: (self: MobService) -> (),
	Start: (self: MobService) -> (),

	SpawnMob: (self: MobService, assetId: string, spawnCFrame: CFrame?) -> Mob?,
	DamageMob: (self: MobService, mobInstance: Types.Mob, damage: number) -> (),
	OnMobHit: (self: MobService, projectile: ProjectileConstants.Projectile, hitResult: RaycastResult) -> (),
}
local MobService: MobService = {} :: MobService

-- local mobsCache: { [number]: Mob } = {}
local mobsCounter: number = 0

--[[
	Spawns a mob with given asset info and optional spawn location.
	If a spawn location isn't provided, you will have to parent the mob yourself and set its CFrame.
]]
function MobService:SpawnMob(assetId: string, spawnCFrame: CFrame?): Mob?
	local assetInfo = Assets.GetAssetInfo<<Assets.Mob>>(assetId)
	if not assetInfo then
		warn(`[{script.Name}] Invalid assetId {assetId}.`)
		return nil
	end

	local mob = MobTemplate:Clone()
	mob.Name = assetInfo.Id

	mobsCounter += 1
	local uuid = mobsCounter

	mob:SetAttribute(MobConstants.Attributes.UUID, uuid)
	mob:SetAttribute(Assets.ASSET_ID_ATTRIBUTE, assetInfo.Id)
	mob:SetAttribute(MobConstants.Attributes.WALK_SPEED, assetInfo.WalkSpeed)
	mob:SetAttribute(MobConstants.Attributes.HEALTH, assetInfo.MaxHealth)
	mob:SetAttribute(MobConstants.Attributes.MAX_HEALTH, assetInfo.MaxHealth)
	mob:SetAttribute(MobConstants.Attributes.ATTACK_COOLDOWN, assetInfo.AttackCooldown)
	mob:SetAttribute(MobConstants.Attributes.DAMAGE, assetInfo.Damage)

	mob:AddTag(MobConstants.TAG)

	-- mob.Destroying:Once(function()
	-- 	mobsCache[uuid] = nil
	-- end)

	-- mobsCache[uuid] = mob

	task.defer(function()
		if spawnCFrame then
			local actualSpawnCFrame = spawnCFrame + Vector3.new(0, mob.Root.Size.Y / 2, 0)
			mob:PivotTo(actualSpawnCFrame)
			mob.Parent = MobsFolder
		end
	end)

	return mob
end

return MobService
