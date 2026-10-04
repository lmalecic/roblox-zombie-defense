--!strict
-- LOCATION: ServerScriptService/Services/PlayerService/Match

local ServerStorage = game:GetService("ServerStorage")

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local MobService = require(ServerStorage.Services.MobService)

local MapModels = ServerStorage.MapModels

type Match = {
    started: boolean,
    alivePlayers: { Player },
    matchData: Types.MatchData,
    MapModel: Model,

    currentWave: number,

    LoadMatch: (self: Match, matchData: Types.MatchData) -> (),
    LoadMap: (self: Match, mapName: string) -> (),
    AddPlayerToMatch: (self: Match, player: Player) -> (),
    StartMatch: (self: Match) -> (),
    EndMatch: (self: Match) -> (),
    RestartMatch: (self: Match) -> (),

    SpawnEnemy: (self: Match, assetId: string) -> (),

    OnPlayerAdded: (self: Match, player: Player) -> (),
    OnPlayerDied: (self: Match, player: Player) -> (),
}

type MapModel = typeof(MapModels._TEMPLATE_)

-- spawn parts by minimum wave, if minimum wave isn't specified, it will default to 1
local spawnParts: { [number]: { BasePart } } = {}
local SpawnPartRNG = Random.new()
local SpawnCFrameRNG = Random.new()

local Match = {} :: Match
Match.started = false
Match.alivePlayers = {} :: { Player }
Match.currentWave = 1

function Match:SpawnEnemy(assetId: string)
    local spawnPartPool: { BasePart } = {}

    for minimumWave, parts in spawnParts do
        if minimumWave <= self.currentWave then
            for _, part in parts do
                table.insert(spawnPartPool, part)
            end
        end
    end

    if #spawnPartPool == 0 then
        warn(`[{script.Name}] No spawn parts available for wave {self.currentWave}, enemy won't spawn!`)
        return
    end

    local spawnPart = spawnPartPool[SpawnPartRNG:NextInteger(1, #spawnPartPool)]
    local spawnCFrame = (spawnPart.CFrame +
        spawnPart.CFrame.RightVector * (SpawnCFrameRNG:NextNumber(-1, 1) * spawnPart.Size.X / 2) +
        spawnPart.CFrame.LookVector * (SpawnCFrameRNG:NextNumber(-1, 1) * spawnPart.Size.Z / 2)
    ) * CFrame.Angles(0, SpawnCFrameRNG:NextNumber(-math.pi, math.pi), 0)

    MobService:SpawnMob(assetId, spawnCFrame)
end

function Match:LoadMatch(matchData: Types.MatchData?)
    matchData = matchData or {
        mapName = "Tower",
        numberOfPlayers = 1,
    }
    self.matchData = matchData
    self:LoadMap(matchData.mapName)
end

function Match:LoadMap(mapName: string)
    local map = MapModels:FindFirstChild(mapName) :: Model?
    assert(map ~= nil, `[{script.Name}] Match failed to load; Map '{mapName}' not found in ServerStorage.MapModels!`)

    local clone = map:Clone() :: MapModel
    clone.Parent = game.Workspace.Map
    self.MapModel = clone

    local mapSpawnParts = clone:FindFirstChild("SpawnParts")
    if mapSpawnParts then
        for _, part in mapSpawnParts:GetDescendants() do
            if part:IsA("BasePart") then
                local minimumWave = part:GetAttribute("MinimumWave") :: number? or 1
                if not spawnParts[minimumWave] then
                    spawnParts[minimumWave] = {}
                end

                table.insert(spawnParts[minimumWave], part)
            end
        end
    else
        warn(`[{script.Name}] Map '{mapName}' does not have a SpawnParts folder, enemies won't spawn!`)
    end
end

function Match:StartMatch()
    if self.started then
        return
    end

    self.started = true

    self.MapModel:WaitForChild("SpawnLocation") -- make sure this exists, in theory it should always

    -- Spawn in players
    for _, player in self.alivePlayers do
        player:LoadCharacterAsync()
    end

    task.spawn(function()
        for i=1, 100 do
            self:SpawnEnemy("Noob")
        end
    end)
end

function Match:RestartMatch()
    error(`[{script.Name}] Restart not implemented yet...`)
end

function Match:EndMatch()
    print("All players died, match end!")
end

function Match:AddPlayerToMatch(player: Player)
    table.insert(self.alivePlayers, player)
end

function Match:OnPlayerAdded(player: Player)
    local joinData = player:GetJoinData()
    local matchData = joinData.TeleportData

    if not self.matchData then
        self:LoadMatch(matchData)
    end

    self:AddPlayerToMatch(player)

    if #self.alivePlayers >= self.matchData.numberOfPlayers then
        self:StartMatch()
    end

    if self.started and player.Character == nil then
        player:LoadCharacterAsync()
    end
end

function Match:OnPlayerDied(player: Player)
    print("Player died!")
    local index = table.find(self.alivePlayers, player)
    if index then
        table.remove(self.alivePlayers, index)
    end

    if #self.alivePlayers == 0 then
        self:EndMatch()
    end
end

return Match