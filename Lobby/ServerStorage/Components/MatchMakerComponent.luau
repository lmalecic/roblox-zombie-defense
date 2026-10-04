--!strict
-- LOCATION: ServerStorage/Components/MatchMakerComponent
--[[
    Component that handles creating sessions for players and teleports those players to the created session.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local NetworkServer = require(ServerStorage.Packages.NetworkServer)
local MatchMakerConstants = require(ReplicatedStorage.Constants.MatchMakerConstants)
local Types = require(ReplicatedStorage.Shared.Types)

local CooldownHelper = require(ReplicatedStorage.Helpers.CooldownHelper)

local GameConfiguration = require(ReplicatedStorage.Configuration.GameConfiguration)
local MapConfiguration = require(ReplicatedStorage.Configuration.MapConfiguration)

local Component = require(ReplicatedStorage.Packages.Component)
local Result = require(ReplicatedStorage.Packages.Result)
local SafeTeleport = require(ReplicatedStorage.Utility.SafeTeleport)
local TableUtil = require(ReplicatedStorage.Utility.TableUtil)

local MatchMakerHud = ReplicatedStorage.Templates.MatchMakerHUD

local STARTING_TEXT = MatchMakerHud.StartingLabel.Text
local GO_TEXT = "GO!"

export type ComponentInstance = typeof(game.Workspace.MatchMakers["1"])
export type MatchMakerComponent = Types.Component<ComponentInstance, {
	playersInQueue: { Player }, -- Players waiting to be put into a match
	maxPlayers: number,
	chosenMap: MapConfiguration.Map?,
	started: boolean,

	teleportTimerConnection: RBXScriptConnection?,
	Hud: typeof(MatchMakerHud),

	Cancel: (self: MatchMakerComponent) -> (),

	GetHost: (self: MatchMakerComponent) -> Player?,
	IsFull: (self: MatchMakerComponent) -> boolean,
	AbortTeleportTimer: (self: MatchMakerComponent) -> (),
	StartTeleportTimer: (self: MatchMakerComponent) -> (),
	AddPlayerToQueue: (self: MatchMakerComponent, player: Player) -> (),
	RemovePlayerFromQueue: (self: MatchMakerComponent, player: Player) -> (),
	StartMatch: (self: MatchMakerComponent) -> (),
	Reset: (self: MatchMakerComponent) -> (),
	SelectMap: (self: MatchMakerComponent, mapIndex: number) -> Result.Empty,
	IncrementMaxPlayers: (self: MatchMakerComponent) -> (),
	DecrementMaxPlayers: (self: MatchMakerComponent) -> (),
	UpdateOccupancy: (self: MatchMakerComponent) -> (),

	OnMaxPlayersChanged: (self: MatchMakerComponent) -> (),
}>

local MatchMakerComponent = Component.new({
	Tag = MatchMakerConstants.TAG,
	Ancestors = { workspace.MatchMakers },
}) :: MatchMakerComponent

local matchMakersByPlayer = {} :: { [Player]: MatchMakerComponent }

function MatchMakerComponent:Construct()
	self.Hud = MatchMakerHud:Clone()
	self.Hud.Adornee = self.Instance.Hitbox
	self.Hud.Parent = self.Instance.Hitbox
	self:Reset()
end

function MatchMakerComponent:Start()
	self.Instance.Hitbox.Touched:Connect(function(hit: BasePart)
		local player = Players:GetPlayerFromCharacter(hit.Parent :: any)
		if not player then
			return
		end

		if CooldownHelper:IsOnAttributeCooldown(self.Instance.Hitbox) then
			return
		end

		CooldownHelper:StartAttributeCooldown(self.Instance.Hitbox, 0.5)

		if self:IsFull() then
			-- TODO: Notify the player that the session is full.
			return
		end

		self:AddPlayerToQueue(player)
	end)
end

function MatchMakerComponent:GetHost(): Player?
	return self.playersInQueue[1]
end

function MatchMakerComponent:IsFull()
	return #self.playersInQueue >= self.maxPlayers
end

function MatchMakerComponent:SelectMap(mapIndex: number)
	if self.chosenMap then
		return Result.Error("Map already selected")
	end

	local map = MapConfiguration[mapIndex]
	if not map then
		return Result.Error("Invalid map!")
	end

	self.chosenMap = map

	if self:IsFull() then
		self:StartTeleportTimer()
	end

	self.Hud.Map.MapName.Text = map.Name
	self.Hud.Map.MapImage.Image = map.ImageId or ""
	self.Hud.PickMap.Visible = false
	self.Hud.Map.Visible = true

	return Result.Ok()
end

function MatchMakerComponent:IncrementMaxPlayers()
	if self.maxPlayers >= GameConfiguration.MAX_PLAYERS_PER_SESSION then
		return
	end

	if not self.chosenMap then
		return
	end

	self:AbortTeleportTimer()

	self.maxPlayers = math.max(1, self.maxPlayers + 1)
	self:OnMaxPlayersChanged()
end

function MatchMakerComponent:DecrementMaxPlayers()
	if self.maxPlayers <= 1 then
		return
	end

	if not self.chosenMap then
		return
	end

	self:AbortTeleportTimer()

	self.maxPlayers = math.max(1, self.maxPlayers - 1)
	self:OnMaxPlayersChanged()
end

function MatchMakerComponent:UpdateOccupancy()
	self.Hud.OccupancyFrame.Occupancy.Text = `{#self.playersInQueue} / {self.maxPlayers}`
end

function MatchMakerComponent:OnMaxPlayersChanged()
	if #self.playersInQueue > self.maxPlayers then
		for i = #self.playersInQueue, self.maxPlayers + 1, -1 do
			self:RemovePlayerFromQueue(self.playersInQueue[i])
		end
	end

	if self:IsFull() then
		self:StartTeleportTimer()
	end

	self:UpdateOccupancy()
end

function MatchMakerComponent:AddPlayerToQueue(player: Player)
	if table.find(self.playersInQueue, player) then
		return
	end

	table.insert(self.playersInQueue, player)
	matchMakersByPlayer[player] = self

	NetworkServer.FireClient(MatchMakerConstants.RemoteEvents.QUEUE_JOINED, player, #self.playersInQueue == 1, self.maxPlayers)

	if player.Character then
		player.Character:PivotTo(self.Instance.InsideTeleport.CFrame)
	end

	if self.chosenMap and self:IsFull() then
		self:StartTeleportTimer()
	end

	self:UpdateOccupancy()
end

function MatchMakerComponent:RemovePlayerFromQueue(player: Player)
	local index = table.find(self.playersInQueue, player)
	if not index then
		if #self.playersInQueue == 0 then
			self:Reset()
		end
		return
	end

	if index == 1 then
		-- Host left, cancel the session maker
		self:Cancel()
		return
	end

	table.remove(self.playersInQueue, index)
	matchMakersByPlayer[player] = nil

	if self.chosenMap and self:IsFull() then
		self:StartTeleportTimer()
	end

	if player.Character then
		player.Character:PivotTo(self.Instance.OutsideTeleport.CFrame)
	end

	self:UpdateOccupancy()
end

function MatchMakerComponent:AbortTeleportTimer()
	if self.teleportTimerConnection then
		self.teleportTimerConnection:Disconnect()
		self.teleportTimerConnection = nil
	end

	self.Hud.StartingLabel.Visible = false
end

function MatchMakerComponent:StartTeleportTimer()
	local teleportTime = tick() + GameConfiguration.MATCHMAKER_STARTING_COOLDOWN

	if self.teleportTimerConnection then
		self.teleportTimerConnection:Disconnect()
		self.teleportTimerConnection = nil
	end

	self.teleportTimerConnection = game:GetService("RunService").Heartbeat:Connect(function(deltaTime)
		if tick() < teleportTime then
			return
		end

		teleportTime = math.huge

		if self.teleportTimerConnection then
			self.teleportTimerConnection:Disconnect()
			self.teleportTimerConnection = nil
		end

		self:StartMatch()
	end)

	self.Hud.StartingLabel.Text = STARTING_TEXT
	self.Hud.StartingLabel.Visible = true
end

function MatchMakerComponent:StartMatch()
	if self.started then
		return
	end

	self.started = true

	if self.teleportTimerConnection then
		self.teleportTimerConnection:Disconnect()
		self.teleportTimerConnection = nil
	end

	self.Hud.StartingLabel.Text = GO_TEXT
	self.Hud.StartingLabel.Visible = true

	if #self.playersInQueue == 0 then
		self:Reset()
		return
	end

	NetworkServer.FireClients(MatchMakerConstants.RemoteEvents.STARTED, self.playersInQueue)

	local matchData: Types.MatchData = {
		mapName = self.chosenMap.Name,
		numberOfPlayers = #self.playersInQueue,
	}

	local teleportOptions = Instance.new("TeleportOptions")
	teleportOptions.ShouldReserveServer = true
	teleportOptions:SetTeleportData(matchData)

	local success, result = SafeTeleport(GameConfiguration.MATCH_PLACE_ID, self.playersInQueue, teleportOptions)
	if not success then
		warn(`[MatchMaker] Failed to teleport players to session: {result}`)
		self:Cancel()
		return
	end

	self:Reset()
end

function MatchMakerComponent:Reset()
	self:AbortTeleportTimer()
	self.started = false

	self.Hud.Map.Visible = false
	self.Hud.PickMap.Visible = true
	self.Hud.StartingLabel.Text = STARTING_TEXT
	self.Hud.StartingLabel.Visible = false

	self.chosenMap = nil
	self.playersInQueue = {}
	self.maxPlayers = self.Instance:GetAttribute(MatchMakerConstants.Attributes.INITIAL_MAX_PLAYERS) :: number

	self:UpdateOccupancy()
end

function MatchMakerComponent:Cancel()
	self:AbortTeleportTimer()

	-- Remove all the players from the queue
	for _, player in self.playersInQueue do
		matchMakersByPlayer[player] = nil

		NetworkServer.FireClient(MatchMakerConstants.RemoteEvents.CANCELLED, player)

		if player.Character then
			player.Character:PivotTo(self.Instance.OutsideTeleport.CFrame)
		end
	end

	self:Reset()
end

do
	-- Set up remote events and remote functions
	NetworkServer.RegisterEvents(TableUtil.GetValuesUnpacked(MatchMakerConstants.RemoteEvents))
	NetworkServer.RegisterFunctions(TableUtil.GetValuesUnpacked(MatchMakerConstants.RemoteFunctions))

	NetworkServer.ListenToFunction(MatchMakerConstants.RemoteFunctions.DECREMENT_MAX_PLAYERS, function(player: Player): Result.Result<number>
		local MatchMaker = matchMakersByPlayer[player]
		if not MatchMaker then
			return Result.Error("Session not found!")
		end

		-- Validate if player is host
		if MatchMaker:GetHost() ~= player then
			return Result.Error("You are not the host!")
		end

		MatchMaker:DecrementMaxPlayers()

		return Result.OkWith(MatchMaker.maxPlayers)
	end)

	NetworkServer.ListenToFunction(MatchMakerConstants.RemoteFunctions.INCREMENT_MAX_PLAYERS, function(player: Player): Result.Result<number>
		local MatchMaker = matchMakersByPlayer[player]
		if not MatchMaker then
			return Result.Error("Session not found!")
		end

		-- Validate if player is host
		if MatchMaker:GetHost() ~= player then
			return Result.Error("You are not the host!")
		end

		MatchMaker:IncrementMaxPlayers()

		return Result.OkWith(MatchMaker.maxPlayers)
	end)

	NetworkServer.ListenToFunction(MatchMakerConstants.RemoteFunctions.SELECT_MAP, function(player: Player, mapIndex: number): Result.Empty
		local MatchMaker = matchMakersByPlayer[player]
		if not MatchMaker then
			return Result.Error("Session not found!")
		end

		-- Map cannot be changed once selected
		if MatchMaker.chosenMap then
			return Result.Error("Map already selected!")
		end

		-- Validate if player is host
		if MatchMaker:GetHost() ~= player then
			return Result.Error("You are not the host!")
		end

		return MatchMaker:SelectMap(mapIndex)
	end)

	NetworkServer.ListenToEvent(MatchMakerConstants.RemoteEvents.LEAVE_QUEUE, function(player: Player)
		local MatchMaker = matchMakersByPlayer[player]
		if not MatchMaker then
			return
		end

		MatchMaker:RemovePlayerFromQueue(player)
	end)

	NetworkServer.ListenToEvent(MatchMakerConstants.RemoteEvents.FORCE_START, function(player: Player)
		local MatchMaker = matchMakersByPlayer[player]
		if not MatchMaker then
			return
		end

		-- Validate if player is host
		if MatchMaker:GetHost() ~= player then
			return
		end

		if not MatchMaker.chosenMap then
			return
		end

		MatchMaker:StartMatch()
	end)
end

Players.PlayerRemoving:Connect(function(player: Player)
	local MatchMaker = matchMakersByPlayer[player]
	if not MatchMaker then
		return
	end

	MatchMaker:RemovePlayerFromQueue(player)
	matchMakersByPlayer[player] = nil
end)

return MatchMakerComponent
