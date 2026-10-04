--!strict
-- LOCATION: ReplicatedStorage/Components/GuiControls/MatchMakerControl
--[[
	A component that manages the session maker UI for players.
]]
	
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local MatchMakerConstants = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("MatchMakerConstants"))
local InstanceHelper = require(ReplicatedStorage:WaitForChild("Helpers"):WaitForChild("InstanceHelper"))

local NetworkClient = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("NetworkClient"))
local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))
local Result = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Result"))

local MapConfiguration = require(ReplicatedStorage:WaitForChild("Configuration"):WaitForChild("MapConfiguration"))
local GameConfiguration = require(ReplicatedStorage:WaitForChild("Configuration"):WaitForChild("GameConfiguration"))

local Player = game:GetService("Players").LocalPlayer :: Player

local MapSelectionItem = ReplicatedStorage:WaitForChild("Templates"):WaitForChild("MapSelectionItem")

type MatchMakerControl = Types.Component<typeof(game.StarterGui.MatchMakerGui), {
	Instances: {
		Default: Frame,
		LeaveButton: GuiButton,

		MapSelection: Frame,
		Maps: Frame,
		ConfirmButton: GuiButton,
		CancelButton: GuiButton,

		HostControls: Frame,
		StartButton: GuiButton,
		LeaveButtonHost: GuiButton,

		DecrementMaxPlayers: GuiButton,
		DecrementBackground: ImageLabel,
		DecrementBackgroundDisabled: ImageLabel,

		IncrementMaxPlayers: GuiButton,
		IncrementBackground: ImageLabel,
		IncrementBackgroundDisabled: ImageLabel,
		MaxPlayers: TextLabel,
	},

	MapSelectionItems: { typeof(MapSelectionItem) },
	
	SelectedMap: number?,

	Show: (self: MatchMakerControl, isHost: boolean) -> (),
	Hide: (self: MatchMakerControl) -> (),
	SelectMap: (self: MatchMakerControl, mapIndex: number) -> (),
	OnMaxPlayersChanged: (self: MatchMakerControl, maxPlayers: number) -> (),
}>

local MatchMakerControl = Component.new({
	Tag = script.Name,
	Ancestors = { Player }
}) :: MatchMakerControl

function MatchMakerControl:Construct()
	self.MapSelectionItems = {}
	self.Instances = InstanceHelper:GetDescendantsWithNameMultiple(self.Instance, {
		"Default",
		"LeaveButton",

		"MapSelection",
		"Maps",
		"ConfirmButton",
		"CancelButton",

		"HostControls",
		"StartButton",
		"LeaveButtonHost",

		"DecrementMaxPlayers",
		"DecrementBackground",
		"DecrementBackgroundDisabled",

		"IncrementMaxPlayers",
		"IncrementBackground",
		"IncrementBackgroundDisabled",

		"MaxPlayers",
	}) :: any
end

function MatchMakerControl:Start()
	-- Host controls
	self.Instances.StartButton.MouseButton1Click:Connect(function()
		NetworkClient.FireEvent(MatchMakerConstants.RemoteEvents.FORCE_START)
		self:Hide()
	end)

	self.Instances.LeaveButton.MouseButton1Click:Connect(function()
		NetworkClient.FireEvent(MatchMakerConstants.RemoteEvents.LEAVE_QUEUE)
		self:Hide()
	end)

	self.Instances.DecrementMaxPlayers.MouseButton1Click:Connect(function()
		local result: Result.Result<number> = NetworkClient.InvokeFunction(MatchMakerConstants.RemoteFunctions.DECREMENT_MAX_PLAYERS)
		if result.success then
			self:OnMaxPlayersChanged(result.data)
		end
	end)

	self.Instances.IncrementMaxPlayers.MouseButton1Click:Connect(function()
		local result: Result.Result<number> = NetworkClient.InvokeFunction(MatchMakerConstants.RemoteFunctions.INCREMENT_MAX_PLAYERS)
		if result.success then
			self:OnMaxPlayersChanged(result.data)
		end
	end)

	self.Instances.LeaveButtonHost.MouseButton1Click:Connect(function()
		NetworkClient.FireEvent(MatchMakerConstants.RemoteEvents.LEAVE_QUEUE)
		self:Hide()
	end)

	-- Map selection controls
	for i, map in MapConfiguration do
		local mapSelection = MapSelectionItem:Clone()
		mapSelection.LayoutOrder = i
		mapSelection.Name = map.Name

		local Button = mapSelection:WaitForChild("Button")
		Button:WaitForChild("MapName").Text = map.Name;
		Button:WaitForChild("MapImage").Image = map.ImageId or "";

		mapSelection.Parent = self.Instances.Maps;
		table.insert(self.MapSelectionItems, mapSelection)

		Button.MouseButton1Click:Connect(function()
			self:SelectMap(i)
		end)
	end

	self.Instances.ConfirmButton.MouseButton1Click:Connect(function()
		if not self.SelectedMap then
			-- TODO: Notify the player to select a map.
			return
		end

		local result: Result.Empty = NetworkClient.InvokeFunction(MatchMakerConstants.RemoteFunctions.SELECT_MAP, self.SelectedMap)
		if not result.success then
			-- TODO: Notify the player that the map selection failed.
			return
		end

		self.Instances.MapSelection.Visible = false
		self.Instances.HostControls.Visible = true
	end)

	self.Instances.CancelButton.MouseButton1Click:Connect(function()
		NetworkClient.FireEvent(MatchMakerConstants.RemoteEvents.LEAVE_QUEUE)
		self:Hide()
	end)

	-- Default controls
	self.Instances.LeaveButton.MouseButton1Click:Connect(function()
		NetworkClient.FireEvent(MatchMakerConstants.RemoteEvents.LEAVE_QUEUE)
		self:Hide()
	end)
end

function MatchMakerControl:Show(isHost: boolean)
	self.Instances.HostControls.Visible = false
	self.Instances.MapSelection.Visible = isHost
	self.Instances.Default.Visible = not isHost

	self.Instance.Enabled = true
end

function MatchMakerControl:SelectMap(mapIndex: number)
	self.SelectedMap = mapIndex

	for i, mapSelection in self.MapSelectionItems do
		mapSelection.Button.Background.Visible = i ~= mapIndex
		mapSelection.Button.BackgroundSelected.Visible = i == mapIndex
	end
end

function MatchMakerControl:OnMaxPlayersChanged(maxPlayers: number)
	local incrementEnabled = maxPlayers < GameConfiguration.MAX_PLAYERS_PER_SESSION
	local decrementEnabled = maxPlayers > 1
	self.Instances.IncrementBackground.Visible = incrementEnabled
	self.Instances.IncrementBackgroundDisabled.Visible = not incrementEnabled
	self.Instances.DecrementBackground.Visible = decrementEnabled
	self.Instances.DecrementBackgroundDisabled.Visible = not decrementEnabled
	self.Instances.MaxPlayers.Text = tostring(maxPlayers)
end

function MatchMakerControl:Hide()
	self.Instance.Enabled = false
	self.SelectedMap = nil

	for _, mapSelection in self.MapSelectionItems do
		mapSelection.Button.Background.Visible = true
		mapSelection.Button.BackgroundSelected.Visible = false
	end
end

NetworkClient.ListenToEvent(MatchMakerConstants.RemoteEvents.QUEUE_JOINED, function(isHost: boolean, maxPlayers: number)
	local matchMakerControl = MatchMakerControl:GetAll()[1]
	if not matchMakerControl then
		return
	end

	matchMakerControl:OnMaxPlayersChanged(maxPlayers)
	matchMakerControl:Show(isHost)
end)

NetworkClient.ListenToEvent(MatchMakerConstants.RemoteEvents.CANCELLED, function()
	local matchMakerControl = MatchMakerControl:GetAll()[1]
	if not matchMakerControl then
		return
	end

	matchMakerControl:Hide()
end)

NetworkClient.ListenToEvent(MatchMakerConstants.RemoteEvents.STARTED, function()
	local matchMakerControl = MatchMakerControl:GetAll()[1]
	if not matchMakerControl then
		return
	end

	matchMakerControl:Hide()
end)

return MatchMakerControl