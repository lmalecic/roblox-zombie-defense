--!strict
-- LOCATION: ReplicatedStorage/Configuration/AssetRenderConfiguration
--[[
	Configuration for asset rendering, such as camera settings.
]]

export type CameraConfiguration = {
	FieldOfView: number,
	Yaw: number,
	Pitch: number,
	Offset: Vector3?,
	ZoomOut: number?,
}

local CameraConfiguration: { [string]: CameraConfiguration } = {
	Default = {
		FieldOfView = 40,
		Yaw = 15,
		Pitch = 5
	},

	Mob = {
		FieldOfView = 40,
		Yaw = -90,
		Pitch = 0,
		Offset = Vector3.new(0, 2, 0),
		ZoomOut = 1,
	},
}

local AssetRenderConfiguration = {}

function AssetRenderConfiguration.GetCameraConfiguration(cameraConfigType: string): CameraConfiguration
	if not CameraConfiguration[cameraConfigType] then
		warn(`[AssetRenderConfiguration] Camera configuration for type {cameraConfigType} does not exist! Returning default configuration.`, debug.traceback("\n", 1))
		return CameraConfiguration.Default
	end
	return CameraConfiguration[cameraConfigType]
end

return AssetRenderConfiguration