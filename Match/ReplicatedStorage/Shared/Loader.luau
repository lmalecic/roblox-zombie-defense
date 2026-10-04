--!strict
-- LOCATION: ReplicatedStorage/Shared/Loader
--[[
	Loader module for requiring ModuleScripts in a given container and calling functions on them.
	Modules are given a name field (defined in Loader.NameKey) with the value of their ModuleScript name for easier identification when calling functions on them.
]]

type Predicate = (module: ModuleScript) -> boolean

local function call(module: any, methodName: string, ...)
	if not module[methodName] then
		return
	end

	if type(module[methodName]) ~= "function" then
		warn(`[{script.Name}] Failed to call method {methodName} for module {module.Name}; not a function!`)
		return
	end

	module[methodName](...)
end

local Loader = {}
Loader.NameKey = "_ldr_name"

--[[
	Requires all child ModuleScripts in a given container, and returns them as an array.
	Optionally, a predicate function can be supplied to filter which ModuleScripts to require.
	
	This method adds the Name property to the returned module if it is a table.
]]
function Loader.LoadChildren(container: Instance, predicate: Predicate?): { any }
	local modules = {}

	for _, child in container:GetChildren() do
		if not child:IsA("ModuleScript") then
			continue
		end

		if predicate and not predicate(child) then
			continue
		end

		local required = require(child) :: any
		if type(required) == "table" then
			if required[Loader.NameKey] then warn(`[{script.Name}] Module {child.Name} already has {Loader.NameKey} key; this field is reserved by Loader!`) end
			required[Loader.NameKey] = child.Name
		end

		table.insert(modules, required)
	end

	return modules
end

--[[
	Requires all child ModuleScripts in a given container and returns them as a dictionary with keys set to the ModuleScript name.
	Optionally, a predicate function can be supplied to filter which ModuleScripts to require.
]]
function Loader.LoadChildrenByName(container: Instance, predicate: Predicate?): { [string]: any }
	local modules = {}

	for _, child in container:GetChildren() do
		if not child:IsA("ModuleScript") then
			continue
		end

		if predicate and not predicate(child) then
			continue
		end

		local required = require(child) :: any
		if type(required) == "table" then
			if required[Loader.NameKey] then warn(`[{script.Name}] Module {child.Name} already has {Loader.NameKey} key; this field is reserved by Loader!`) end
			required[Loader.NameKey] = child.Name
		end

		modules[child.Name] = required
	end

	return modules
end

--[[
	Requires all descendant ModuleScripts of a given container and returns them as an array.
	Optionally, a predicate function can be supplied to filter which ModuleScripts to require.
]]
function Loader.LoadDescendants(container: Instance, predicate: Predicate?): { any }
	local modules = {}

	for _, child in container:GetDescendants() do
		if not child:IsA("ModuleScript") then
			continue
		end

		if predicate and not predicate(child) then
			continue
		end

		local required = require(child) :: any
		if type(required) == "table" then
			if required[Loader.NameKey] then warn(`[{script.Name}] Module {child.Name} already has {Loader.NameKey} key; this field is reserved by Loader!`) end
			required[Loader.NameKey] = child.Name
		end
		
		table.insert(modules, required)
	end

	return modules
end

--[[
	Calls a function on all of the provided modules if it exists.
]]
function Loader.CallOnAll(modules: { any }, functionName: string, ...)
	for _, module in modules do
		call(module, functionName, ...)
	end
end

--[[
	Calls a method on all of the provided modules if it exists.
	Works like CallOnAll() but passes the module itself as the first argument, calling the function in the same way as with the colon (:) notation.
]]
function Loader.CallMethodOnAll(modules: { any }, methodName: string, ...)
	for _, module in modules do
		call(module, methodName, module, ...)
	end
end

--[[
	Calls a function on all of the provided modules if it exists.
	Spawns each call in a new independent thread.
]]
function Loader.CallOnAllSpawn(modules: { any }, functionName: string, ...)
	for _, module in modules do
		task.spawn(call, module, functionName, ...)
	end
end

--[[
	Calls a method on all of the provided modules if it exists.
	Works like CallMethodOnAll() but spawns each call in a new independent thread.
]]
function Loader.CallMethodOnAllSpawn(modules: { any }, methodName: string, ...)
	for _, module in modules do
		task.spawn(call, module, methodName, module, ...)
	end
end

return Loader
