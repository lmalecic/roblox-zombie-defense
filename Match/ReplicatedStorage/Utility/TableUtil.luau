--!strict
-- LOCATION: ReplicatedStorage/Utility/TableUtil
--[[
	Utility functions for working with tables.
]]

local TableUtil = {}

function TableUtil.PathToString(path : { string | number }, separator: string?): string
	local pathString = ""
	for i, pathPart in ipairs(path) do
		if typeof(pathPart) == "number" then
			pathString ..= `[{pathPart}]`
		else
			if i > 1 then
				pathString ..= separator or "."
			end
			pathString ..= pathPart
		end
	end
	return pathString
end

--[[
	Returns a deep copy of the given table.
	Note that this doesn't handle cyclic references, metatables, or userdata.
]]
function TableUtil.DeepCopy<T>(original: T): T
	if typeof(original) ~= "table" then
		return original
	end

	local copy = {}
	for key, value in original :: any do
		copy[key] = TableUtil.DeepCopy(value)
	end

	return copy
end

--[[
	Returns the value at a given path. Errors if the path is invalid or if any intermediate value isn't a table.
	If lastIgnoreCount is provided, it will ignore that many items from the end of the path. Useful for SetAtPath.

	[Example]
	local tbl = { Foo = { Bar = 2, [2] = "baz" } }
	TableUtil.GetAtPath(tbl, { "Foo", "Bar" }) --> 2
	TableUtil.GetAtPath(tbl, { "Foo", 2 }) --> "baz"
]]
function TableUtil.GetAtPath<T>(tbl: T, path: { keyof<T> | string | number }, lastIgnoreCount: number?): any
	assert(typeof(tbl) == "table", `[{script.Name}] Invalid argument, expected table for 'tbl'!`)
	local pointer = tbl :: any
	local pathLen = #path
	if lastIgnoreCount then
		pathLen = pathLen - lastIgnoreCount
	end
	for i = 1, pathLen do
		assert(pointer[path[i]] ~= nil, `[{script.Name}] Invalid data path, {path[i]} not found in {TableUtil.PathToString(path)}!`)
		assert(i == pathLen or typeof(pointer[path[i]]) == "table", `[{script.Name}] Invalid data path, expected {path[i]} in {TableUtil.PathToString(path)} to be table!`)
		pointer = pointer[path[i]]
	end

	return pointer
end

--[[
	Sets the value at a given path. Errors if the path is invalid or if any intermediate value isn't a table.

	[Example]
	local tbl = { Foo = { Bar = 2, [2] = "baz" } }
	TableUtil.SetAtPath(tbl, { "Foo", "Bar" }, 5)
	print(tbl.Foo.Bar) --> 5
]]
function TableUtil.SetAtPath<T>(tbl: T, path: { keyof<T> | string | number }, value: any)
	local targetParentTable = TableUtil.GetAtPath(tbl, path, 1)
	assert(typeof(targetParentTable) == "table", `[{script.Name}] Invalid data path, expected {path[#path - 1]} in {TableUtil.PathToString(path)} to be table!`)
	targetParentTable[path[#path]] = value
end

--[[
	Returns an array of the values in the given table.
	Note that the order isn't guaranteed since dictionaries don't have a defined order.
]]
function TableUtil.GetValues<T>(tbl: T): { index<T, keyof<T>> }
	local values = {}
	for _, value in tbl :: any do
		table.insert(values, value)
	end
	return values
end

--[[
	Returns the values in the given table as a tuple.
	Note that the order isn't guaranteed since dictionaries don't have a defined order.
	Syntactic sugar for unpack(TableUtil.GetValues(tbl)).
]]
function TableUtil.GetValuesUnpacked<T>(tbl: T): ...index<T, keyof<T>>
	return unpack(TableUtil.GetValues(tbl) :: any)
end

return TableUtil