--!strict
-- LOCATION: ReplicatedStorage/Components/GuiControls/RenderAssetControl
--[[
	A component that automatically renders a 3D asset in a ViewportFrame based on an AssetId attribute.
	The component will automatically adjust the camera to fit the asset within the viewport, and will update the rendered asset whenever the AssetId attribute changes.
	Camera configurations for different asset types can be defined in the AssetRenderConfiguration module, allowing for customized camera angles and zoom levels for different types of assets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))
local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))

local AssetRenderConfiguration = require(ReplicatedStorage:WaitForChild("Configuration"):WaitForChild("AssetRenderConfiguration"))

local Player = game:GetService("Players").LocalPlayer :: Player

export type RenderAssetControl = Types.Component<ViewportFrame, {
	Camera: Camera,
	OnAssetIdChanged: (self: RenderAssetControl) -> (),	
}>

local RenderAssetControl = Component.new({
	Tag = script.Name,
	Ancestors = { Player }
}) :: RenderAssetControl

function RenderAssetControl:Construct()
	self.Camera = Instance.new("Camera", self.Instance)
	self.Instance.CurrentCamera = self.Camera
end

function RenderAssetControl:Start()
	self:OnAssetIdChanged()
	self.Instance:GetAttributeChangedSignal(Assets.ASSET_ID_ATTRIBUTE):Connect(function()
		self:OnAssetIdChanged()
	end)
end

function RenderAssetControl:OnAssetIdChanged()
	for _, child in self.Instance:GetChildren() do
		if child:IsA("Camera") or child:IsA("WorldModel") or child:IsA("GuiObject") or child:IsA("UIBase") then
			continue
		end
		
		child:Destroy()
	end
	
	local assetId = self.Instance:GetAttribute(Assets.ASSET_ID_ATTRIBUTE) :: string?
	if not assetId or assetId == "" then
		return
	end
	
	local assetModel, assetInfo = Assets.GetAssetModelClone<<Assets.AssetModel, Assets.Asset>>(assetId)
	if assetModel == nil or assetInfo == nil then
		return
	end
	
	local modelSize = assetModel.BoundingBox.Size.Magnitude / 2
	
	local camera: Camera = self.Camera
	local cameraConfig = AssetRenderConfiguration.GetCameraConfiguration(assetInfo and assetInfo.Type or "Default")
	local cameraCFrame = CFrame.lookAt(
		Vector3.new(
			math.cos(math.rad(cameraConfig.Yaw)),
			math.sin(math.rad(cameraConfig.Pitch)),
			math.sin(math.rad(cameraConfig.Yaw))
		) * (modelSize + (cameraConfig.ZoomOut or 0)),
		Vector3.zero
	)
	
	if cameraConfig.Offset then
		cameraCFrame += cameraConfig.Offset
	end
	
	camera.CFrame = cameraCFrame
	camera.FieldOfView = cameraConfig.FieldOfView
	
	assetModel:PivotTo(CFrame.identity)
	assetModel.Parent = self.Instance:FindFirstChildOfClass("WorldModel") or self.Instance
end

return RenderAssetControl