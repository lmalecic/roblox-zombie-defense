--!strict
-- LOCATION: ReplicatedStorage/Helpers/CooldownHelper
--[[
	Helper for ez cooldowns with unique identifiers and attribute-based cooldowns on instances.
]]

local CooldownHelper = {}
local expiryTimes: { [string]: number } = {}

--[[
	Returns whether or not there is an active cooldown with the specified id.
]]
function CooldownHelper.IsOnCooldown(id: string): boolean
	local cooldownExpiryTime = expiryTimes[id]
	return if cooldownExpiryTime then DateTime.now().UnixTimestampMillis / 1000 < cooldownExpiryTime
		else false
end

--[[
	Starts a cooldown with the specified unique id and specified duration.
	Keep in mind that the cooldown stays in memory forever.
]]
function CooldownHelper.StartCooldown(id: string, duration: number): ()
	expiryTimes[id] = DateTime.now().UnixTimestampMillis / 1000 + duration
end

--[[
	Returns the time in seconds left until the cooldown expires.
	Returns 0 if the cooldown has expired.
]]
function CooldownHelper.GetRemainingTime(id: string): number
	local expiryTime = expiryTimes[id]
	return if expiryTime then math.max(0, expiryTime - DateTime.now().UnixTimestampMillis / 1000)
		else 0
end

--[[
	Starts a cooldown on an object with the specified duration.
	Optional id for different cooldowns on the same object.
]]
function CooldownHelper.StartAttributeCooldown(obj: Instance, duration: number, id: string?)
	local cooldownAttribute = "_COOLDOWN"
	
	if id then
		cooldownAttribute ..= `_{id}`
	end
	
	obj:SetAttribute(cooldownAttribute, DateTime.now().UnixTimestampMillis / 1000 + duration)
end

--[[
	Returns whether or not there is an active cooldown on the specified object.
	Optional id for different cooldowns on the same object.
	Optional tolerance for slight discrepancies in cooldown timing; useful for client-side checks to prevent desync.
]]
function CooldownHelper.IsOnAttributeCooldown(obj: Instance, id: string?, tolerance: number?): boolean
	local cooldownAttribute = "_COOLDOWN"

	if id then
		cooldownAttribute ..= `_{id}`
	end
	
	local cooldownExpiryTime = obj:GetAttribute(cooldownAttribute) :: number?
	local tolerance = tolerance or 0
	
	return if cooldownExpiryTime then DateTime.now().UnixTimestampMillis / 1000 < cooldownExpiryTime - tolerance
		else false
end

local nextHb: number = 0
game:GetService("RunService").Heartbeat:Connect(function()
	local currentTime = DateTime.now().UnixTimestampMillis / 1000
	if currentTime <= nextHb then
		return
	end
	
	nextHb = currentTime + .2
	
	for id, expiryTime in expiryTimes do
		if currentTime >= expiryTime then
			expiryTimes[id] = nil
		end
	end
end)

return CooldownHelper