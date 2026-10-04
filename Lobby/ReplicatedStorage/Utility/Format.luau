--!strict
-- LOCATION: ReplicatedStorage/Utility/Format
--[[
	Utility module for formatting numbers in various ways, such as adding suffixes (K, M, B, etc.) or inserting commas for thousands separators.
]]

local Format = {}

local numberSuffixes = {"", "K", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "Oc", "No"}
local INFINITY = "∞"

function Format.NumberSuffix(num: number, decimals: number?)
	if num == math.huge then
		return INFINITY
	end
	
	decimals = decimals or 0

	-- Work with absolute value to determine index
	local absNum = math.abs(num)
	local suffixIndex = 1

	while absNum >= 1000 and suffixIndex < #numberSuffixes do
		absNum = absNum / 1000
		suffixIndex += 1
	end

	-- Format using the chosen suffix, but strip unnecessary trailing zeros
	local formatted
	if decimals <= 0 then
		formatted = string.format("%d", absNum)
	else
		formatted = string.format(`%.{tostring(decimals)}f` :: any, absNum)
		-- remove trailing zeros and optional decimal point if no decimals remain
		formatted = formatted:gsub("%.?0+$", "")
	end

	-- Preserve sign for negative numbers
	if num < 0 then
		formatted = "-" .. formatted
	end

	return formatted .. numberSuffixes[suffixIndex]
end

function Format.WithCommas(num: number): string
	if num == math.huge then
		return INFINITY
	end
	
	local str = tostring(num)
	local int, decimal = str:match("(-?%d+)(%.?%d*)")
	if not int or not decimal then
		warn(`[Format] Failed to format number with commas; invalid number, got {str}!`)
		return "[ERROR]"
	end

	local reversed = int:reverse()
	local result = reversed:gsub("%d%d%d", "%0,")
	result = result:reverse()

	-- Clean up any leading comma from numbers divisible by 3 digits (e.g. 1,000,)
	result = result:gsub("^,", "")

	return result .. decimal
end

return Format

