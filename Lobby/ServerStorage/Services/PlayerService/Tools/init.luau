--!strict
-- LOCATION: ServerStorage/Services/PlayerService/Tools
--[[
	Module that handles giving players tools based on their inventory data.
	When a player joins the game, we check their inventory data and give them the appropriate tools.
	Tools are automatically added and removed from the player's Backpack and StarterGear when their inventory data changes.
	StarterGear ensures that the player will be given the tools when they respawn.

	Tool giving is handled through submodules that implement the ToolTypeModule interface, which allows for different types of tools to be created based on the item data and custom tool logic.
]]

local Data = require(game:GetService("ServerStorage").Services.PlayerService.Data)

local DATA_TOOLS_TAG = "DATA_TOOLS"

type ToolTypeModule = {
	CreateTool: (item: any) -> Tool?
}

local toolTypeModules: { [string]: ToolTypeModule } = {}

local function createTool(item: any): Tool?
	print("Creating tool", item)

	assert(item.ItemType, `[Tools] ItemType field not found in item, all items in inventory must have ItemType field!`)
	assert(item.Guid, `[Tools] Guid field not found in item, all items in inventory must have Guid field!`)

	local toolTypeModule = toolTypeModules[item.ItemType]
	if not toolTypeModule then
		warn(`[Tools] Failed to create {item.ItemType} Tool, missing matching ToolTypeModule; did you forget to implement it?`)
		return nil
	end

	local tool: Tool? = toolTypeModule.CreateTool(item)
	if not tool then
		warn(`[Tools] Failed to create {item.ItemType} Tool!`)
		return nil
	end

	tool:SetAttribute("ItemType", item.ItemType)
	tool:SetAttribute("Guid", item.Guid)
	tool:AddTag(DATA_TOOLS_TAG)

	return tool
end

local function itemExistsInContainer(container: Instance, item: any): boolean
	for _, v in container:GetChildren() do
		if not v:IsA("Tool") then
			continue
		end

		if not v:HasTag(DATA_TOOLS_TAG) then
			continue
		end

		local itemType = v:GetAttribute("ItemType")
		local guid = v:GetAttribute("Guid")
		if not itemType or not guid then
			continue
		end

		if itemType == item.ItemType and guid == item.Guid then
			return true
		end
	end

	return false
end

local function itemExistsInInventory(inventory: any, itemType: string, itemGuid: string): boolean
	for _, itm in inventory do
		if itm.ItemType == itemType and itm.Guid == itemGuid then
			return true
		end
	end

	return false
end

local function checkForRemovedItems(container: Instance, dataInventory: any)
	for _, tool in container:GetChildren() do
		if not tool:IsA("Tool") then
			continue
		end

		if not tool:HasTag(DATA_TOOLS_TAG) then
			continue
		end

		local itemType = tool:GetAttribute("ItemType") :: string?
		local guid = tool:GetAttribute("Guid") :: string?

		if not itemType or not guid then
			warn(`[Tools] Tool from Data failed to get removed; doesn't have ItemType or Guid attributes!`)
			continue
		end

		if not itemExistsInInventory(dataInventory, itemType, guid) then
			tool:Destroy()
		end
	end
end

local function syncPlayerInventory(player: Player, inventory: any)
	local playerStarterGear = player:FindFirstChild("StarterGear")
	local playerBackpack = player:FindFirstChildOfClass("Backpack")
	local character = player.Character

	if not playerStarterGear then return end

	-- Unload old, non existing items
	checkForRemovedItems(playerStarterGear, inventory)
	if playerBackpack then
		checkForRemovedItems(playerBackpack, inventory)
	end
	if character then
		checkForRemovedItems(character, inventory)
	end

	-- Load new items
	for _, item in inventory do
		-- Update StarterGear
		if not itemExistsInContainer(playerStarterGear, item) then
			local tool = createTool(item)
			if tool then
				tool.Parent = playerStarterGear
			end
		end

		-- Ensure we don't clone a new tool if they currently have it equipped (in Character)
		local inBackpack = playerBackpack and itemExistsInContainer(playerBackpack, item)
		local inCharacter = character and itemExistsInContainer(character, item)

		if not inBackpack and not inCharacter and playerBackpack then
			local tool = createTool(item)
			if tool then
				tool.Parent = playerBackpack
			end
		end
	end
end


local Tools = { Priority = 2 }

function Tools:Init()
	for _, module in script:GetChildren() do
		toolTypeModules[module.Name] = require(module) :: ToolTypeModule
	end
end

function Tools:Start()
	-- Listens for changes (e.g. buying or discarding a seed)
	Data:GetChangedSignal("Inventory"):Connect(function(player: Player, newInventory: any)
		syncPlayerInventory(player, newInventory)
	end)
end

function Tools:OnPlayerAdded(player: Player)
	local profile = Data:GetProfile(player)

	-- Force the tools to spawn when the player joins the game
	if profile and profile.Data.Inventory then
		task.defer(function()
			syncPlayerInventory(player, profile.Data.Inventory)
		end)
	end
end

function Tools:OnCharacterAdded(player: Player, character: Model)
	local profile = Data:GetProfile(player)

	-- Satchel/Backpacks refresh on death, so we ensure the tools respawn cleanly
	if profile and profile.Data.Inventory then
		task.defer(function()
			syncPlayerInventory(player, profile.Data.Inventory)
		end)
	end
end

return Tools