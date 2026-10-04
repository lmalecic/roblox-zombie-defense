--!strict
-- LOCATION: ReplicatedStorage/Utility/Format
--[[
	Utility module for formatting numbers in various ways, such as adding suffixes (K, M, B, etc.) or inserting commas for thousands separators.
]]

local Format = {}

local numberSuffixes = {"", "K", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "Oc", "No"}
local INFINITY = "∞"
local PRIMARY_CURRENCY_SYMBOL = "₴"
local SECONDARY_CURRENCY_SYMBOL = "$"
local PRICE_NIL_PLACEHOLDER = "[ERR]"

function Format.NumberSuffix(number: number, decimals: number?): string
	if number == math.huge then
		return INFINITY
	end
	
	decimals = decimals or 0

	-- Work with absolute value to determine index
	local absNum = math.abs(number)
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
	if number < 0 then
		formatted = "-" .. formatted
	end

	return formatted .. numberSuffixes[suffixIndex]
end

function Format.WithCommas(number: number): string
	if number == math.huge then
		return INFINITY
	end
	
	local str = tostring(number)
	local int, decimal = str:match("(-?%d+)(%.?%d*)")
	if not int or not decimal then
		warn(`[{script.Name}] Failed to format number with commas; invalid number, got {str}!`)
		return "[ERROR]"
	end

	local reversed = int:reverse()
	local result = reversed:gsub("%d%d%d", "%0,")
	result = result:reverse()

	-- Clean up any leading comma from numbers divisible by 3 digits (e.g. 1,000,)
	result = result:gsub("^,", "")

	return result .. decimal
end

--[[
	Formats a number as a price string with the given currency symbol, and an optional formatting function for the numeric part (e.g. to add suffixes or commas).
	If number is nil, the function will return a placeholder string defined as PRICE_NIL_PLACEHOLDER (e.g. "???") instead of a number.
	If a formatFunction is defined, it will be called with the number and any additional arguments (variadic) the formatting function takes.
	Example usage: Format.Currency("$", 1500, Format.NumberSuffix, 1) -> "$1.5K"
]]
function Format.Currency<A...>(currencySymbol: string, number: number?, formatFunction: (number, A...) -> string, ...: A...): string
	return `{currencySymbol}{if number and formatFunction then formatFunction(number, ...) else number or PRICE_NIL_PLACEHOLDER}`
end

--[[
	Formats a number as a price string for the primary currency, with an optional formatting function for the numeric part (e.g. to add suffixes or commas).
	If number is nil, the function will return a placeholder string defined as PRICE_NIL_PLACEHOLDER (e.g. "???") instead of a number.
	If a formatFunction is defined, it will be called with the number and any additional arguments (variadic) the formatting function takes.
	Example usage: Format.PrimaryCurrency(1500, Format.NumberSuffix, 1) -> "$1.5K"
]]
function Format.PrimaryCurrency<A...>(number: number?, formatFunction: (number, A...) -> string, ...: A...): string
	return Format.Currency(PRIMARY_CURRENCY_SYMBOL, number, formatFunction, ...)
end

--[[
	Formats a number as a price string for the secondary currency, with an optional formatting function for the numeric part (e.g. to add suffixes or commas).
	If number is nil, the function will return a placeholder string defined as PRICE_NIL_PLACEHOLDER (e.g. "???") instead of a number.
	If a formatFunction is defined, it will be called with the number and any additional arguments (variadic) the formatting function takes.
	Example usage: Format.SecondaryCurrency(1500, Format.NumberSuffix, 1) -> "$1.5K"
]]
function Format.SecondaryCurrency<A...>(number: number?, formatFunction: (number, A...) -> string, ...: A...): string
	return Format.Currency(SECONDARY_CURRENCY_SYMBOL, number, formatFunction, ...)
end

return Format

