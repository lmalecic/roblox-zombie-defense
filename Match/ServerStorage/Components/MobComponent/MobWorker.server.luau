--!strict
-- LOCATION: ServerStorage/Components/MobComponent/MobWorker

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")

local Types = require(ReplicatedStorage.Shared.Types)

local MobConstants = require(ReplicatedStorage.Constants.MobConstants)
local CollisionGroups = require(ReplicatedStorage.Constants.CollisionGroups)

local NEGATIVE_Y_VECTOR = Vector3.new(0, -1, 0)

-- How often (in seconds) to re-check if the direct path is clear.
local DIRECT_PATH_CHECK_INTERVAL = 0.5

-- How far the target must move before we invalidate the cached path.
local PATH_INVALIDATION_DISTANCE = 12

local actor = script:GetActor()
if not actor then
	error(`[{script.Name}] MobWorker must be parented to an Actor!`)
end

local raycastParams = RaycastParams.new()
raycastParams.CollisionGroup = CollisionGroups.MOBS

local gravity = game.Workspace.Gravity

local SEPARATION_STRENGTH = 0.6

-- How strongly shoulder wall hits push the mob away from the wall surface.
local WALL_SLIDE_STRENGTH = 0.1
local WALL_LOOKAHEAD = 1 -- studs ahead of the mob's surface to check for walls

-- Caps how fast a mob can fall.
local TERMINAL_VELOCITY = -100
local TARGET_REACHED_EXTRA_RADIUS = 2 -- stud buffer to make target "reachable"

type Mob = {
	instance: Types.Mob,
	targetPart: BasePart?,
	usePathfinding: boolean,
	targetReached: boolean,
	cachedPath: Path?,
	currentWaypointIndex: number,
	isUsingPathfinding: boolean,
	lastTargetPosition: Vector3?,
	velocityY: number,
	lastDirectPathCheckTime: number,
	lastDirectPathClearResult: boolean,
	posTable: SharedTable,
	mobId: number,
	-- Attack state
	attackTarget: Instance?,
	nextAttackTime: number,
}

local activeMobs: { [Types.Mob]: Mob } = {}

-- ─────────────────────────────────────────────────────────────────────────────
-- Helpers
-- ─────────────────────────────────────────────────────────────────────────────

local function getSeparationOffset(mobId: number, currentPos: Vector3, agentRadius: number, posTable: SharedTable): Vector3
	local offset = Vector3.zero
	local diameter = agentRadius * 2 + 1

	for id, packed in posTable :: any do
		if id == mobId then
			continue
		end

		local otherPos = Vector3.new(packed.X, packed.Y, packed.Z)
		local diff = Vector3.new(currentPos.X - otherPos.X, 0, currentPos.Z - otherPos.Z)
		local dist = diff.Magnitude

		if dist < diameter and dist > 0.01 then
			local strength = (1 - (dist / diameter)) * SEPARATION_STRENGTH
			offset += diff.Unit * strength
		end
	end

	return offset
end

local function getFeetY(centerY: number, halfHeight: number): number
	return centerY - halfHeight
end

local function isDirectPathClear(mob: Mob, startPos: Vector3, endPos: Vector3, agentRadius: number, halfHeight: number): boolean
	local chestY = startPos.Y + halfHeight * 0.5
	local castOrigin = Vector3.new(startPos.X, chestY, startPos.Z)

	local flatEnd = Vector3.new(endPos.X, chestY, endPos.Z)
	local fullDirection = flatEnd - castOrigin
	local distance = fullDirection.Magnitude

	if distance < 0.1 then
		return true
	end

	local cappedDirection = if distance > 1023 then fullDirection.Unit * 1023 else fullDirection
	local ray = workspace:Raycast(castOrigin, cappedDirection, raycastParams)

	if not ray then
		return true
	end

	if ray.Instance == mob.targetPart then
		return true
	end

	local feetY = getFeetY(startPos.Y, halfHeight)
	local climbThreshold = halfHeight * (2 / 3)
	if ray.Position.Y <= feetY + climbThreshold then
		return true
	end

	return false
end

local function getNextWaypointDirection(mob: Mob, currentPos: Vector3): Vector3?
	local path = mob.cachedPath
	if not path or not mob.isUsingPathfinding then
		return nil
	end

	task.synchronize()
	if mob.cachedPath ~= path or not mob.isUsingPathfinding then
		task.desynchronize()
		return nil
	end

	local waypoints = path:GetWaypoints()
	if mob.currentWaypointIndex > #waypoints then
		mob.isUsingPathfinding = false
		mob.cachedPath = nil
		task.desynchronize()
		return nil
	end

	local currentWaypoint = waypoints[mob.currentWaypointIndex]
	local direction = currentWaypoint.Position - currentPos
	local horizontalDirection = Vector3.new(direction.X, 0, direction.Z)

	task.desynchronize()
	if horizontalDirection.Magnitude < 3 then
		mob.currentWaypointIndex += 1
		return getNextWaypointDirection(mob, currentPos)
	end

	return horizontalDirection.Unit
end

local function calculatePath(startPos: Vector3, endPos: Vector3, agentRadius: number, agentHeight: number): Path?
	task.synchronize()
	local path = PathfindingService:CreatePath({
		AgentRadius = agentRadius,
		AgentHeight = agentHeight,
		AgentCanJump = false,
		WaypointSpacing = 3,
		Costs = {
			Water = math.huge,
		},
	})

	local success, _ = pcall(function()
		path:ComputeAsync(startPos, endPos)
	end)

	task.desynchronize()
	if success and path.Status == Enum.PathStatus.Success then
		return path
	end

	return nil
end

local function centreHitsWall(
	currentPos: Vector3,
	direction: Vector3,
	distance: number,
	agentLength: number,
	halfHeight: number
): boolean
	local castLength = agentLength + WALL_LOOKAHEAD
	local chestOffset = Vector3.new(0, halfHeight * 0.5, 0)
	local feetY = getFeetY(currentPos.Y, halfHeight)
	local climbThreshold = halfHeight * (2 / 3)

	local ray = workspace:Raycast(currentPos + chestOffset, direction * castLength, raycastParams)
	if not ray then
		return false
	end
	if ray.Position.Y <= feetY + climbThreshold then
		return false
	end
	return true
end

local function getWallSlideOffset(
	currentPos: Vector3,
	direction: Vector3,
	distance: number,
	agentWidth: number,
	halfHeight: number
): Vector3
	local chestOffset = Vector3.new(0, halfHeight * 0.5, 0)
	local origin = currentPos + chestOffset
	local feetY = getFeetY(currentPos.Y, halfHeight)
	local climbThreshold = halfHeight * (2 / 3)
	local perp = Vector3.new(-direction.Z, 0, direction.X)
	local halfAgentWidth = agentWidth / 2

	local slideOffset = Vector3.zero

	local leftRay = workspace:Raycast(origin - perp * 0.25, perp * halfAgentWidth, raycastParams)
	if leftRay and leftRay.Position.Y > feetY + climbThreshold then
		local wallNormal = Vector3.new(leftRay.Normal.X, 0, leftRay.Normal.Z)
		if wallNormal.Magnitude > 0.001 then
			slideOffset += wallNormal.Unit * WALL_SLIDE_STRENGTH
		end
	end

	local rightRay = workspace:Raycast(origin + perp * 0.25, -perp * halfAgentWidth, raycastParams)
	if rightRay and rightRay.Position.Y > feetY + climbThreshold then
		local wallNormal = Vector3.new(rightRay.Normal.X, 0, rightRay.Normal.Z)
		if wallNormal.Magnitude > 0.001 then
			slideOffset += wallNormal.Unit * WALL_SLIDE_STRENGTH
		end
	end

	return slideOffset
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Attack / Target-reached logic
-- ─────────────────────────────────────────────────────────────────────────────

--[[
	Resolves what the mob should attack when it reaches its target part, then
	switches back to desynchronized execution. Must be called from a
	desynchronized context; it internally synchronizes for the Players API.
]]
local function onTargetReached(instance: Types.Mob, targetPart: BasePart)
	task.synchronize()

	local mob = activeMobs[instance]
	if not mob then
		return
	end

	if targetPart.Name == MobConstants.DESTROY_PART_NAME then
		instance:Destroy()
		return
	end

	local player = Players:GetPlayerFromCharacter(targetPart.Parent :: Model)
	if player and player.Character then
		mob.attackTarget = player.Character:FindFirstChild("Humanoid")
		task.desynchronize()
		return
	end

	if targetPart.Parent and targetPart.Parent:HasTag("Damageable") then
		mob.attackTarget = targetPart.Parent
		task.desynchronize()
		return
	end

	-- No valid attack target at this position
	mob.attackTarget = nil
	task.desynchronize()
end

--[[
	Deals damage to the mob's current attackTarget.

	• Humanoid targets  → Humanoid:TakeDamage()
	• Damageable models → Looks for a Damageable tag and a HEALTH attribute,
	  and decrements it directly (same pattern as MobComponent:TakeDamage).

	Called from within task.synchronize() inside attackStep.
]]
local function applyAttackDamage(mob: Mob)
	local target = mob.attackTarget
	if not target or not target.Parent then
		mob.attackTarget = nil
		return
	end

	local damage = mob.instance:GetAttribute(MobConstants.Attributes.DAMAGE) :: number?
	if not damage or damage <= 0 then
		return
	end

	-- Humanoid (player characters or NPC rigs)
	if target:IsA("Humanoid") then
		if target.Health > 0 then
			target:TakeDamage(damage)
		else
			mob.attackTarget = nil
		end
		return
	end

	-- Generic damageable model (has a HEALTH attribute, e.g. a structure)
	if target:HasTag("Damageable") then
		local currentHealth = target:GetAttribute(MobConstants.Attributes.HEALTH) :: number?
		local maxHealth = target:GetAttribute(MobConstants.Attributes.MAX_HEALTH) :: number?
		if currentHealth and maxHealth then
			local newHealth = math.clamp(currentHealth - damage, 0, maxHealth)
			target:SetAttribute(MobConstants.Attributes.HEALTH, newHealth)
		else
			-- Target is no longer valid
			mob.attackTarget = nil
		end
		return
	end

	-- Unknown target type — clear it
	mob.attackTarget = nil
end

--[[
	Runs every simulation step for mobs that have reached their target.
	Handles:
	  • Clearing a stale attackTarget if it was destroyed or became invalid.
	  • Throttling attacks via nextAttackTime.
	  • Writing the ATTACKING / IDLE state attribute.

	Must be entered from a *desynchronized* context; it synchronizes internally
	only for attribute writes and damage calls.
]]
local function attackStep(mob: Mob, currentTime: number)
	local target = mob.attackTarget

	-- ── Validate target ────────────────────────────────────────────────────
	if target then
		local isAlive = true

		if target:IsA("Humanoid") then
			-- Humanoid is gone or dead
			if not target.Parent or target.Health <= 0 then
				isAlive = false
			end
		elseif target:HasTag("Damageable") then
			if not target.Parent then
				isAlive = false
			else
				local health = target:GetAttribute(MobConstants.Attributes.HEALTH) :: number?
				if health ~= nil and health <= 0 then
					isAlive = false
				end
			end
		else
			isAlive = false
		end

		if not isAlive then
			mob.attackTarget = nil
			target = nil
		end
	end

	-- ── State + attack tick ────────────────────────────────────────────────
	task.synchronize()

	if target and currentTime >= mob.nextAttackTime then
		-- Fetch cooldown on main thread (attribute read)
		local cooldown = mob.instance:GetAttribute(MobConstants.Attributes.ATTACK_COOLDOWN) :: number?
		mob.nextAttackTime = currentTime + (cooldown or 1)

		-- Damage + state
		applyAttackDamage(mob)
		mob.instance:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.ATTACKING)
	else
		-- No target or attack on cooldown, nothing to attack
		mob.instance:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.IDLE)
	end

	task.desynchronize()
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Actor message bindings
-- ─────────────────────────────────────────────────────────────────────────────

actor:BindToMessage(MobConstants.ActorTopics.MOB_SPAWNED, function(instance: Types.Mob, targetPart: BasePart?, usePathfinding: boolean, mobPositionsTable: SharedTable, mobId: number)
	if not instance then
		return
	end

	activeMobs[instance] = {
		instance = instance,
		targetPart = targetPart,
		usePathfinding = usePathfinding,
		targetReached = false,
		cachedPath = nil,
		currentWaypointIndex = 1,
		isUsingPathfinding = false,
		lastTargetPosition = nil,
		velocityY = 0,
		lastDirectPathCheckTime = 0,
		lastDirectPathClearResult = true,
		posTable = mobPositionsTable,
		mobId = mobId,
		-- Attack state
		attackTarget = nil,
		nextAttackTime = 0,
	}
end)

actor:BindToMessage(MobConstants.ActorTopics.MOB_DESTROYED, function(instance: Types.Mob, mobId: number)
	if not instance then
		return
	end

	local mob = activeMobs[instance]
	activeMobs[instance] = nil
	if mob and mob.posTable then
		mob.posTable[mobId] = nil
	end
end)

actor:BindToMessage(MobConstants.ActorTopics.MOB_TARGET_CHANGED, function(instance: Types.Mob, targetPart: BasePart?, usePathfinding: boolean)
	if not instance then
		return
	end

	local mob = activeMobs[instance]
	if not mob then
		return
	end

	mob.targetPart = targetPart
	mob.usePathfinding = usePathfinding
	mob.targetReached = false
	mob.cachedPath = nil
	mob.currentWaypointIndex = 1
	mob.isUsingPathfinding = false
	mob.lastTargetPosition = nil
	mob.velocityY = 0
	mob.lastDirectPathCheckTime = 0
	mob.lastDirectPathClearResult = true
	-- Clear attack state when target changes — new target may not be attackable
	mob.attackTarget = nil
	mob.nextAttackTime = 0
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- Simulation loop
-- ─────────────────────────────────────────────────────────────────────────────

game:GetService("RunService"):BindToSimulation(function(dt: number)
	local now = workspace:GetServerTimeNow()

	for instance, mob in activeMobs do
		local USE_PATHFINDING = mob.usePathfinding

		if not instance or not instance.Parent then
			activeMobs[instance] = nil
			continue
		end

		local currentPos: Vector3 = instance.Root.Position
		local height = instance.Root.Size.Y
		local halfHeight = height / 2
		local agentRadius = math.max(instance.Root.Size.X, instance.Root.Size.Z) / 2 + 1
		local speed = instance:GetAttribute(MobConstants.Attributes.WALK_SPEED) :: number? or 10

		mob.velocityY = mob.velocityY or 0

		mob.velocityY = math.max(mob.velocityY - gravity * dt, TERMINAL_VELOCITY)
		local nextY = currentPos.Y + (mob.velocityY * dt)

		task.desynchronize()
		local rayStart = currentPos + Vector3.new(0, halfHeight + 1, 0)
		local feetNextY = nextY - halfHeight
		local rayDist = math.min(1023, rayStart.Y - feetNextY + 2)

		local heightRaycast = workspace:Raycast(rayStart, NEGATIVE_Y_VECTOR * rayDist, raycastParams)

		if heightRaycast then
			currentPos = Vector3.new(currentPos.X, heightRaycast.Position.Y + halfHeight, currentPos.Z)
			mob.velocityY = 0
		else
			currentPos = Vector3.new(currentPos.X, nextY, currentPos.Z)
		end

		local targetPart = mob.targetPart :: BasePart?
		if not targetPart or not targetPart.Parent then
			-- No target — ensure state is IDLE and stop processing this mob
			task.synchronize()
			instance.Root.CFrame = CFrame.new(currentPos) * instance.Root.CFrame.Rotation
			instance:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.IDLE)
			continue
		end

		local targetPos: Vector3 = targetPart.Position
		local targetDirection = targetPos - currentPos
		local horizontalDirection = Vector3.new(targetDirection.X, 0, targetDirection.Z)
		local distanceToTarget = horizontalDirection.Magnitude

		local targetRadius = math.max(targetPart.Size.X, targetPart.Size.Z) / 2 + TARGET_REACHED_EXTRA_RADIUS

		if distanceToTarget <= targetRadius then
			if not mob.targetReached then
				mob.targetReached = true
				onTargetReached(instance, targetPart)
				-- onTargetReached ends desynchronized, so attackStep is safe to call
			end
			-- Run the attack tick (handles state write internally)
			attackStep(mob, now)
			-- attackStep ends desynchronized; synchronize for the CFrame write below
			task.synchronize()
			-- Don't move — mob has arrived
			continue
		else
			-- Target is no longer in range — clear any attack state and mark
			-- as not reached so we resume walking
			if mob.targetReached then
				mob.targetReached = false
				mob.attackTarget = nil
			end
		end

		-- ── Walking state ─────────────────────────────────────────────────
		-- We're on the desynchronized thread here. Batch the state write with
		-- the CFrame update at the end of the frame to minimize sync calls.

		local intendedDistance = dt * speed
		local actualDistance = math.min(intendedDistance, distanceToTarget)

		local direction: Vector3

		-- Invalidate cached path if target moved significantly
		if mob.lastTargetPosition and (mob.lastTargetPosition - targetPos).Magnitude > PATH_INVALIDATION_DISTANCE then
			mob.cachedPath = nil
			mob.isUsingPathfinding = false
			mob.currentWaypointIndex = 1
			mob.lastDirectPathCheckTime = 0
		end
		mob.lastTargetPosition = targetPos

		-- Throttle the direct-path raycast
		local directPathIsClear: boolean
		if (now - (mob.lastDirectPathCheckTime or 0)) >= DIRECT_PATH_CHECK_INTERVAL then
			directPathIsClear = isDirectPathClear(mob, currentPos, targetPos, agentRadius, halfHeight)
			mob.lastDirectPathClearResult = directPathIsClear
			mob.lastDirectPathCheckTime = now
		else
			directPathIsClear = mob.lastDirectPathClearResult
		end

		-- Movement strategy: greedy vs pathfinding
		if USE_PATHFINDING and mob.isUsingPathfinding and mob.cachedPath then
			if directPathIsClear then
				mob.isUsingPathfinding = false
				mob.cachedPath = nil
				direction = horizontalDirection.Unit
			else
				local waypointDirection = getNextWaypointDirection(mob, currentPos)
				direction = waypointDirection or horizontalDirection.Unit
			end
		else
			if USE_PATHFINDING and not directPathIsClear then
				local path = calculatePath(currentPos, targetPos, agentRadius, height)
				if path then
					mob.cachedPath = path
					mob.currentWaypointIndex = 1
					mob.isUsingPathfinding = true

					local waypointDirection = getNextWaypointDirection(mob, currentPos)
					direction = waypointDirection or horizontalDirection.Unit
				else
					task.synchronize()
					instance.Root.CFrame = CFrame.new(currentPos) * instance.Root.CFrame.Rotation
					instance:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.IDLE)
					continue
				end
			else
				direction = horizontalDirection.Unit
			end
		end

		local posTable = mob.posTable
		local mobId = mob.mobId
		local separation = if posTable and mobId
			then getSeparationOffset(mobId, currentPos, agentRadius, posTable)
			else Vector3.zero

		local wallSlide = getWallSlideOffset(currentPos, direction, actualDistance, instance.Root.Size.X, halfHeight)

		local moveVec = (direction * actualDistance) + (separation * actualDistance)
		local moveDir = if moveVec.Magnitude > 0.001 then moveVec.Unit else direction

		if centreHitsWall(currentPos, moveDir, actualDistance, instance.Root.Size.Z, halfHeight) then
			mob.cachedPath = nil
			mob.isUsingPathfinding = false

			local path = calculatePath(currentPos, targetPos, agentRadius, height)
			if path then
				mob.cachedPath = path
				mob.currentWaypointIndex = 1
				mob.isUsingPathfinding = true

				local waypointDirection = getNextWaypointDirection(mob, currentPos)
				if waypointDirection then
					direction = waypointDirection
					moveVec = direction * actualDistance
					moveDir = direction
				else
					task.synchronize()
					instance.Root.CFrame = CFrame.new(currentPos) * instance.Root.CFrame.Rotation
					instance:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.WALKING)
					continue
				end
			else
				task.synchronize()
				instance.Root.CFrame = CFrame.new(currentPos) * instance.Root.CFrame.Rotation
				instance:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.IDLE)
				continue
			end
		end

		if posTable and mobId then
			posTable[mobId] = { X = currentPos.X, Y = currentPos.Y, Z = currentPos.Z }
		end

		local nextPos = currentPos + moveVec + wallSlide

		-- Single synchronize for CFrame + state — avoids double sync cost
		task.synchronize()
		instance.Root.CFrame = CFrame.lookAt(nextPos, nextPos + moveDir)
		instance:SetAttribute(MobConstants.Attributes.STATE, MobConstants.AttributeValues.State.WALKING)
	end
end, Enum.StepFrequency.Hz15, 1998)