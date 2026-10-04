--!strict
-- LOCATION: ReplicatedStorage/Helpers/InstanceHelper
--[[
	Helper functions for working with instances, such as finding descendants by name or tag, and managing their properties.
]]

local InstanceHelper = {}

--[[
	Returns an array of descendants of the specified parent with the specified name.
]]
function InstanceHelper.GetDescendantsWithName(parent: Instance, name: string): { Instance }
	local descArray = {}
	
	for _, desc in parent:GetDescendants() do
		if desc.Name == name then
			table.insert(descArray, desc)
		end
	end
	
	return descArray
end

--[[
	Returns a dictionary of descendants of the specified parent with the specified names, where the keys are the names and the values are the instances.
]]
function InstanceHelper.GetDescendantsWithNameMultiple(parent: Instance, names: { string }): { [string]: Instance }
	local descs: { [string]: Instance } = {}

	for _, desc in parent:GetDescendants() do
		if table.find(names, desc.Name) then
			descs[desc.Name] = desc
		end
	end

	return descs
end

--[[
	Returns the first descendant of the specified parent with the specified name, or nil if no such descendant exists.
]]
function InstanceHelper.GetDescendantWithName(parent: Instance, name: string): Instance?
	for _, desc in parent:GetDescendants() do
		if desc.Name == name then
			return desc
		end
	end
	
	return nil
end

--[[
	Returns an array of instances tagged with the specified tag within specified parent.
]]
function InstanceHelper.GetTaggedDescendants(parent: Instance, tag: string): { Instance }
	local tagged = {}
	
	for _, desc in parent:GetDescendants() do
		if desc:HasTag(tag) then
			table.insert(tagged, desc)
		end
	end
	
	return tagged
end

--[[
	Returns an array of instances tagged with the specified tag within specified parent.
]]
function InstanceHelper.GetTaggedDescendant(parent: Instance, tag: string): Instance?
	for _, desc in parent:GetDescendants() do
		if desc:HasTag(tag) then
			return desc
		end
	end

	return nil
end

--[[
	Returns the first child of the specified parent with the specified tag, or nil if no such child exists.
]]
function InstanceHelper.GetTaggedChild(parent: Instance, tag: string): Instance?
	for _, child in parent:GetChildren() do
		if child:HasTag(tag) then
			return child
		end
	end

	return nil
end

--[[
	Returns a dictionary of instances tagged with the specified tags within specified parent, where the keys are the tags and the values are the instances.
]]
function InstanceHelper.GetTaggedDescendantsMultiple(parent: Instance, ...: string): { [string]: Instance }
	local tagged: { [string]: Instance } = {}
	
	for _, desc in parent:GetDescendants() do
		for _, tag in { ... } do
			if desc:HasTag(tag) then
				tagged[tag] = desc
				break
			end
		end
	end
	
	return tagged
end

local originalProperties: { [Instance]: { [string]: any } } = {}

local function rememberProperty(instance: Instance, property: string)
	if not originalProperties[instance] then
		originalProperties[instance] = {}
	end
	
	local success, errorMsg = pcall(function()
		originalProperties[instance][property] = (instance :: any)[property]
		return true
	end)
end

--[[
	Sets the transparency of the instance and all of its descendants to the specified value.
]]
function InstanceHelper.SetTransparency(instance: Instance, transparency: number)
	if instance:IsA("BasePart") and instance.Transparency < 1 then
		rememberProperty(instance, "Transparency")
		instance.Transparency = transparency
	end
	
	for _, desc in instance:GetDescendants() do
		if desc:IsA("BasePart") and desc.Transparency < 1 then
			rememberProperty(desc, "Transparency")
			desc.Transparency = transparency
		end
	end
end

--[[
	Restores the transparency of an instance and all of its descendants if they were previously set using InstanceHelper.SetTransparency.
]]
function InstanceHelper.RestoreTransparency(instance: Instance)
	if instance:IsA("BasePart") and originalProperties[instance] then
		instance.Transparency = originalProperties[instance].Transparency
	end
	
	for _, desc in instance:GetDescendants() do
		if desc:IsA("BasePart") and originalProperties[desc] then
			desc.Transparency = originalProperties[desc].Transparency
		end
	end
end

--[[
	Releases the remembered properties of an instance and all of its descendants from the memory.
	Use when the instance is no longer needed to prevent memory leaks.
]]
function InstanceHelper.ForgetProperties(instance: Instance)
	originalProperties[instance] = nil
	
	for _, desc in instance:GetDescendants() do
		originalProperties[desc] = nil
	end
end

--[[
	Welds two BaseParts together using a WeldConstraint.
]]
function InstanceHelper.WeldTo(part0: BasePart, part1: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Name = `{part0.Name} → {part1.Name}`
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

--[[
	Welds all BasePart descendants of the specified model to the specified root part using WeldConstraints.
]]
function InstanceHelper.WeldModel(model: Model, rootPart: BasePart)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end

		if part == rootPart then
			continue
		end

		InstanceHelper.WeldTo(part, rootPart)
	end
end

--[[
	Unanchors the specified instance and all of its descendants.
]]
function InstanceHelper.UnAnchor(instance: Instance)
	if instance:IsA("BasePart") then
		instance.Anchored = false
	end
	
	for _, desc in instance:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
		end
	end
end

function InstanceHelper.ApplyToDescendants(instance: Instance, applyFunc: (Instance) -> ())
	for _, desc in instance:GetDescendants() do
		applyFunc(desc)
	end
end

function InstanceHelper.DestroySpecificChild<T>(container: Instance, predicate: (T) -> boolean)
	for _, child in container:GetChildren() do
		if predicate(child) then
			child:Destroy()
			return
		end
	end
end

--[[
	Returns the first ancestor of the specified instance that satisfies the given predicate, or nil if no such ancestor exists.
]]
function InstanceHelper.GetSpecificAncestor<T>(instance: Instance, predicate: (Instance) -> boolean): T?
	local currentAncestor = instance.Parent
	while currentAncestor do
		if currentAncestor == game then
			return nil
		end
		if predicate(currentAncestor) then
			return currentAncestor :: T
		end
		currentAncestor = currentAncestor.Parent
	end
	return nil
end

return InstanceHelper
