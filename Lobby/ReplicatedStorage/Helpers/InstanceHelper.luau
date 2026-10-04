--!strict
-- LOCATION: ReplicatedStorage/Helpers/InstanceHelper
--[[
	Helper functions for working with instances, such as finding descendants by name or tag, and managing their properties.
]]

local InstanceHelper = {}
type InstanceHelper = typeof(InstanceHelper)

function InstanceHelper.GetDescendantsWithName(self: InstanceHelper, parent: Instance, name: string): { Instance }
	local descArray = {}
	
	for _, desc in parent:GetDescendants() do
		if desc.Name == name then
			table.insert(descArray, desc)
		end
	end
	
	return descArray
end

function InstanceHelper.GetDescendantsWithNameMultiple(self: InstanceHelper, parent: Instance, names: { string }): { [string]: Instance }
	local descs: { [string]: Instance } = {}

	for _, desc in parent:GetDescendants() do
		if table.find(names, desc.Name) then
			descs[desc.Name] = desc
		end
	end

	return descs
end

function InstanceHelper.GetDescendantWithName(self: InstanceHelper, parent: Instance, name: string): Instance?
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
function InstanceHelper.GetTaggedDescendants(self: InstanceHelper, parent: Instance, tag: string): { Instance }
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
function InstanceHelper.GetTaggedDescendant(self: InstanceHelper, parent: Instance, tag: string): Instance?
	for _, desc in parent:GetDescendants() do
		if desc:HasTag(tag) then
			return desc
		end
	end

	return nil
end

function InstanceHelper.GetTaggedChild(self: InstanceHelper, parent: Instance, tag: string): Instance?
	for _, child in parent:GetChildren() do
		if child:HasTag(tag) then
			return child
		end
	end

	return nil
end

function InstanceHelper.GetTaggedDescendantsMultiple(self: InstanceHelper, parent: Instance, ...: string): { [string]: Instance }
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
function InstanceHelper.SetTransparency(self: InstanceHelper, instance: Instance, transparency: number)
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
function InstanceHelper.RestoreTransparency(self: InstanceHelper, instance: Instance)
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
function InstanceHelper.ForgetProperties(self: InstanceHelper, instance: Instance)
	originalProperties[instance] = nil
	
	for _, desc in instance:GetDescendants() do
		originalProperties[desc] = nil
	end
end

return InstanceHelper
