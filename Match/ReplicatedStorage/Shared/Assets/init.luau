--!strict
-- LOCATION: ReplicatedStorage/Shared/Assets
--[[
	Module for managing assets in the game.
	Assets are defined as ModuleScripts organized in folders by asset type under this directory, with each ModuleScript returning a table of asset info.
	Each asset must have a unique Id, which is determined by the name of its ModuleScript.
	Asset models are stored in ReplicatedStorage/AssetModels, organized by asset type, then by mutation if applicable, and lastly by asset id.

	Also used to provide asset types.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetModels = ReplicatedStorage:WaitForChild("AssetModels")

local Assets = {}
Assets.ASSET_ID_ATTRIBUTE = "AssetId"

export type AssetModel = typeof(script.ASSET_MODEL)

export type Asset<T={}> = {
	Id: string,
	Type: string,
	DisplayName: string?,
	IconImage: string?,
} & T

export type Gear = Asset<{
	Rarity: string,
	BaseCost: number,
	Description: string?,
	Cooldown: number?,
	Duration: number?
}>

export type Weapon = Asset<{
	Slot: number,
	BaseDamage: number,
	Projectile: string,
	ProjectileCount: number,
	ProjectileSpeed: number,
	FireRate: number,
	SpreadAngle: number,
	MaxRange: number,
}>

export type Mob = Asset<{
	WalkSpeed: number,
	MaxHealth: number,
	Damage: number,
	AttackCooldown: number,
}>

export type MobModel = typeof(AssetModels.Mobs._TEMPLATE_)

local assets: { [string]: { [string]: Asset } } = {}
assets.byId = {}

--[[
	Returns all assets in the game.
	Optional type parameter to filter by asset type.
]]
function Assets.GetAll(assetType: string?): { [string]: Asset }
	if assetType then
		if not assets[assetType] then
			warn(`[{script.Name}] No asset of type {assetType} found; returning empty table!`)
			return {}
		end

		return assets[assetType]
	end

	return assets.byId
end

--[[
	Retrieves asset info for a specified asset id.
]]
function Assets.GetAssetInfo<A>(assetId: string): A?
	if not assets.byId[assetId] then
		warn(`[{script.Name}] Invalid assetId {assetId}!`, debug.traceback("\n"))
		return nil
	end
	return assets.byId[assetId]
end

--[[
	Retreives the asset model of a specified asset id. Also passes the asset info as a second return value for convenience.
	Doesn't return a clone, if you want to get a clone of the asset model, use GetAssetModelClone instead.
]]
function Assets.GetAssetModel<M, A>(assetId: string, mutation: string?): (M?, A?)
	local asset = Assets.GetAssetInfo<<Asset>>(assetId)
	if asset == nil then
		warn(`[{script.Name}] Failed to get asset model of {assetId}; asset info not found!`, debug.traceback("\n"))
		return nil, nil
	end

	local assetModelTypeFolder = AssetModels:WaitForChild(asset.Type, 3)
	if not assetModelTypeFolder then
		warn(`[{script.Name}] Failed to get asset model of {assetId}; container for {asset.Type} assets not found in AssetModels!`)
		return nil, nil
	end
	
	local mutationFolder = if mutation then assetModelTypeFolder:FindFirstChild(mutation) else assetModelTypeFolder
	if not mutationFolder then
		warn(`[{script.Name}] Failed to get asset model of {mutation} {assetId}; mutation folder {mutation} not found in {asset.Type}!`)
		return nil, nil
	end
	
	if not mutationFolder:IsA("Folder") then
		warn(`[{script.Name}] Failed to get asset model of {mutation} {assetId}; Found {mutation} but it is not a folder!`)
		return nil, nil
	end

	local templateModel = mutationFolder:WaitForChild(assetId, 3)
	if not templateModel then
		warn(`[{script.Name}] Failed to get asset model of {assetId}; asset model not found in assets of type {asset.Type}!`)
		return nil, nil
	end

	return templateModel, asset
end

--[[
	Returns a clone of the asset model with the specified asset id along with its asset info.
	Automatically creates a bounding box for the model and sets it to be the primary part if not set.
]]
function Assets.GetAssetModelClone<M, A>(assetId: string, mutation: string?): (M?, A?)
	local templateModel, asset = Assets.GetAssetModel<<AssetModel, Asset>>(assetId, mutation)
	if templateModel == nil or asset == nil then
		warn(`[{script.Name}] Failed to get asset model clone of {assetId}; could not retrieve asset model!`)
		return nil, nil
	end

	local assetModel = templateModel:Clone()
	local orientation, size = assetModel:GetBoundingBox()

	local boundingBox = Instance.new("Part", assetModel)
	boundingBox.Name = "BoundingBox"
	boundingBox.CFrame = orientation
	boundingBox.Size = size
	boundingBox.Transparency = 1
	boundingBox.CanCollide = false
	boundingBox.Massless = true
	boundingBox.RootPriority = 2

	local weld = Instance.new("WeldConstraint", boundingBox)
	weld.Part0 = assetModel.PrimaryPart :: BasePart
	weld.Part1 = boundingBox

	if not assetModel.PrimaryPart then
		assetModel.PrimaryPart = boundingBox
	end
	
	for _, part in assetModel:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = asset.Type
		end
	end

	return assetModel, asset
end

function Assets.GetAssetModelExtents(assetId: string): Vector3?
	local templateModel, asset = Assets.GetAssetModel<<AssetModel, Asset>>(assetId)
	if asset == nil then
		warn(`[{script.Name}] Failed to get extents of asset model of {assetId}; asset not found!`)
		return nil
	end

	if templateModel == nil then
		warn(`[{script.Name}] Failed to get extents of asset model {assetId}; asset model not found in assets of type {asset.Type}!`)
		return nil
	end

	return templateModel:GetExtentsSize()
end

for _, desc in script:GetDescendants() do
	if not desc:IsA("ModuleScript") then
		continue
	end

	local typeFolder = desc.Parent :: Instance
	local assetType = typeFolder.Name
	if not assets[assetType] then
		assets[assetType] = {}
	end

	local asset = require(desc) :: any
	asset.Id = desc.Name
	asset.Type = assetType

	assets[asset.Type][asset.Id] = asset

	assert(not assets.byId[asset.Id], `[{script.Name}] Duplicate asset Id found: {asset.Id}; asset Ids must be unique!`)
	assets.byId[asset.Id] = asset
end

return Assets
