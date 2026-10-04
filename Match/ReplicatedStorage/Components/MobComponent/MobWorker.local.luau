--!strict
-- LOCATION: ReplicatedStorage/Components/MobComponent/MobWorker

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local MobConstants = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("MobConstants"))

local actor = script:GetActor()
assert(actor, `{script.Name} script must be parented to an Actor!`)

local STUDS_MEDIUM = 50
local STUDS_FAR = 100

local MEDIUM_UPDATE_INTERVAL = 0.1
local FAR_UPDATE_INTERVAL = 0.4

-- Mobs further than this are considered truly desynced and will hard-snap.
local SNAP_DIST = 10

-- Below this horizontal distance, skip position lerp and only update Y + rotation.
-- Prevents separation micro-nudges from producing visible jitter.
local MIN_MOVE_DIST = 0.15

-- How many seconds it takes the visual model to close ~63% of the gap to the
-- server position. Lower = snappier tracking, higher = smoother but more lag.
-- At 0.08 the model is visually indistinguishable from the server part at normal
-- play distances while still being smooth.
local POSITION_TRACK_TIME = 0.08

-- Vertical tracking is much tighter so models don't float above stairs/ramps.
local VERTICAL_TRACK_TIME = 0.03

local Player = game:GetService("Players").LocalPlayer :: Player

local activeMobModels: { [Types.Mob]: {
	AssetModel: PVInstance,
	nextUpdateTime: number?,
} } = {}

actor:BindToMessage(MobConstants.ActorTopics.MOB_SPAWNED, function(Mob: Types.Mob, AssetModel: PVInstance)
	activeMobModels[Mob] = {
		AssetModel = AssetModel,
		nextUpdateTime = nil,
	}
end)

actor:BindToMessage(MobConstants.ActorTopics.MOB_DESTROYED, function(Mob: Types.Mob)
	activeMobModels[Mob] = nil
end)

game:GetService("RunService").RenderStepped:Connect(function(dt: number)
	local characterPosition = if Player.Character then Player.Character:GetPivot().Position else nil
	local currentTime = workspace:GetServerTimeNow()

	for mob, modelData in activeMobModels do
		local assetModel = modelData.AssetModel
		local targetCFrame = mob:GetPivot()
		local currentCFrame = assetModel:GetPivot()
		local updateInterval: number

		if characterPosition then
			local distanceToPlayer = (currentCFrame.Position - characterPosition).Magnitude

			if distanceToPlayer > STUDS_FAR then
				if modelData.nextUpdateTime and currentTime < modelData.nextUpdateTime then
					continue
				end
				task.synchronize()
				modelData.nextUpdateTime = currentTime + FAR_UPDATE_INTERVAL
				updateInterval = FAR_UPDATE_INTERVAL
			elseif distanceToPlayer > STUDS_MEDIUM then
				if modelData.nextUpdateTime and currentTime < modelData.nextUpdateTime then
					continue
				end
				task.synchronize()
				modelData.nextUpdateTime = currentTime + MEDIUM_UPDATE_INTERVAL
				updateInterval = MEDIUM_UPDATE_INTERVAL
			else
				task.synchronize()
				modelData.nextUpdateTime = nil
				updateInterval = dt
			end
		else
			if modelData.nextUpdateTime and currentTime < modelData.nextUpdateTime then
				continue
			end
			task.synchronize()
			modelData.nextUpdateTime = currentTime + FAR_UPDATE_INTERVAL
			updateInterval = FAR_UPDATE_INTERVAL
		end

		local walkSpeed = mob:GetAttribute(MobConstants.Attributes.WALK_SPEED) :: number? or 8

		-- Maximum studs the model may travel horizontally in this update.
		-- For throttled frames updateInterval is larger, giving a bigger budget
		-- to catch up across the gap since the last update.
		-- Add a small catchup margin (1.2x) so the model doesn't permanently
		-- trail a moving mob by one frame's worth of distance.
		local maxStep = walkSpeed * updateInterval * 1.2

		task.desynchronize()
		local toTarget = targetCFrame.Position - currentCFrame.Position
		local dist = toTarget.Magnitude

		-- Hard snap if truly desynced (teleport, respawn, etc.)
		if dist > SNAP_DIST then
			task.synchronize()
			assetModel:PivotTo(targetCFrame)
			continue
		end

		-- Rotation: smooth exponential lerp, always based on raw dt
		local turnAlpha = 1 - math.pow(0.75, dt * 60)
		local newLook = currentCFrame.LookVector:Lerp(targetCFrame.LookVector, turnAlpha).Unit
		local orientCFrame = CFrame.lookAt(currentCFrame.Position, currentCFrame.Position + newLook)
		local _, Y, _ = orientCFrame:ToOrientation()

		-- Separate horizontal and vertical so the model stays grounded
		local toTargetH = Vector3.new(toTarget.X, 0, toTarget.Z)
		local distH = toTargetH.Magnitude

		if distH < MIN_MOVE_DIST then
			-- Micro-movement: snap Y, update rotation only, skip horizontal lerp
			local newPosition = Vector3.new(currentCFrame.Position.X, targetCFrame.Position.Y, currentCFrame.Position.Z)
			task.synchronize()
			assetModel:PivotTo(CFrame.new(newPosition) * CFrame.Angles(0, Y, 0))
			continue
		end

		-- Horizontal: exponential lerp toward target, capped to maxStep.
		-- posAlpha is derived from POSITION_TRACK_TIME so it's tunable and
		-- frame-rate independent. At 60fps this closes ~18% of the gap per frame.
		-- local posAlpha = 1 - math.pow(math.exp(-1), dt / POSITION_TRACK_TIME)
		local posAlpha = 1 - math.pow(math.exp(-1), dt / POSITION_TRACK_TIME)
		local lerpedDistH = math.min(maxStep, distH * posAlpha)
		local newPositionH = currentCFrame.Position + toTargetH.Unit * lerpedDistH

		-- Vertical: tighter tracking to prevent floating on height changes
		local vertAlpha = 1 - math.pow(math.exp(-1), dt / VERTICAL_TRACK_TIME)
		local newPositionY = math.lerp(currentCFrame.Position.Y, targetCFrame.Position.Y, vertAlpha)

		local newPosition = Vector3.new(newPositionH.X, newPositionY, newPositionH.Z)
		task.synchronize()
		assetModel:PivotTo(CFrame.new(newPosition) * CFrame.Angles(0, Y, 0))
	end
end)