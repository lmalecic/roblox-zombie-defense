--!strict
-- LOCATION: ServerStorage/Services/PlayerService/Tools/Seeds
--[[
	Interface and implementation for creating seed tools based on inventory items with the ItemType of "Seed".
]]

local Assets = require(game:GetService("ReplicatedStorage").Shared.Assets)

local SeedTools = {}

function SeedTools.CreateTool(item: any): Tool?
	local assetModel, assetInfo = Assets:GetAssetModel(item.AssetId, item.Mutation)
	assetModel = assetModel :: Model?
	assetInfo = assetInfo :: Assets.Brainrot?

	if not assetModel then
		warn(`[Tools] Failed to create {item.ItemType} Tool; asset model not found!`)
		return nil
	end

	if not assetInfo then
		warn(`[Tools] Failed to create {item.ItemType} Tool; asset info not found!`)
		return nil
	end

	local seedTool = Instance.new("Tool")
	seedTool.Name = assetInfo.DisplayName or assetInfo.Id
	seedTool.ToolTip = `[{item.Mutation}][Lvl {item.Level}]`

	local handle = Instance.new("Part", seedTool)
	handle.Name = "Handle"
	handle.Size = Vector3.one
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false

	local handleAttachment = Instance.new("Attachment", handle)
	local assetModelAttachment = Instance.new("Attachment", assetModel.PrimaryPart or assetModel:FindFirstChild("BoundingBox"))
	if assetModel.PrimaryPart then
		assetModelAttachment.CFrame = assetModel.PrimaryPart.PivotOffset
	end

	local RigidConstraint = Instance.new("RigidConstraint", handle)
	RigidConstraint.Attachment0 = handleAttachment
	RigidConstraint.Attachment1 = assetModelAttachment
	RigidConstraint.Enabled = true

	for _, part in assetModel:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end

		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
	end

	assetModel.Parent = seedTool
	
	return seedTool
end

return SeedTools