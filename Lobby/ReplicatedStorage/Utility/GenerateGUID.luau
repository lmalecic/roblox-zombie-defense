--!strict
-- LOCATION: ReplicatedStorage/Utility/GenerateUUID
--[[
	Utility module for generating unique identifiers (UUIDs) without brackets.
	Provides a function to create a new unique identifier while ensuring it is not already present in a provided cache (optional).
]]

local HttpService = game:GetService("HttpService")

--[[
	Creates a new unique identifier without brackets.
	Ensures the generated UUID is not already pres ent in the provided cache.
]]
local function generateGuid<T>(cache: { [string]: T }?): string
	local uuid = HttpService:GenerateGUID(false)
	if cache and cache[uuid] then
		return generateGuid(cache)
	end

	return uuid
end

return generateGuid
