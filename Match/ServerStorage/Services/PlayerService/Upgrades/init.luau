--!strict
-- LOCATION: ServerStorage/Services/PlayerService/Upgrades
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Loader = require(ReplicatedStorage.Shared.Loader)

local NetworkServer = require(ServerStorage.Packages.NetworkServer)
local Result = require(ReplicatedStorage.Packages.Result)

local ReplicatedState = require(ServerStorage.Services.PlayerService.ReplicatedState)

local ResultMessages = require(ReplicatedStorage.Constants.ResultMessages)
local UpgradesConfiguration = require(ReplicatedStorage.Configuration.UpgradesConfiguration)

local Upgrades = {}

type UpgradeFunction = (player: Player, currentLevel: number) -> ()
local UpgradeFunctions: { [string]: UpgradeFunction } = {}

function Upgrades:Init()
    UpgradeFunctions = Loader.LoadChildrenByName(script)
	NetworkServer.RegisterFunctions(UpgradesConfiguration.PURCHASE_FUNCTION)
end

function Upgrades:Start()
    -- Listen to changes in upgrade levels and apply the upgrade effects automatically when they change
    for upgradeName, upgradeFn in UpgradeFunctions do
        ReplicatedState:GetValueChangedSignal({ "UpgradeLevels", upgradeName }):Connect(upgradeFn)
    end

    -- Listen to purchase requests from clients
	NetworkServer.ListenToFunction(UpgradesConfiguration.PURCHASE_FUNCTION, function(player: Player, upgradeName: string): Result.Empty
        if not UpgradesConfiguration.Upgrades[upgradeName] then
            warn(`[{script.Name}] Player {player.Name} attempted to purchase invalid upgrade {upgradeName}!`)
            return Result.Error(ResultMessages.INVALID_UPGRADE)
        end

        local replicatedState = ReplicatedState:GetState(player)
        if not replicatedState then
            warn(`[{script.Name}] No replicated state found for player {player.Name}!`)
            return Result.Error(ResultMessages.SERVER_ERROR)
        end

        local currentLevel: number = replicatedState.UpgradeLevels[upgradeName]
        if not currentLevel then
            ReplicatedState:Set(player, { "UpgradeLevels", upgradeName }, 1)
            currentLevel = 1
        end

        if UpgradesConfiguration.IsMaxLevel(upgradeName, currentLevel) then
            return Result.Error(ResultMessages.MAX_LEVEL_REACHED)
        end

        local cash: number = replicatedState.Cash
        local upgradePrice = UpgradesConfiguration.GetUpgradePrice(upgradeName, currentLevel)
        if not upgradePrice then
            return Result.Error(ResultMessages.SERVER_ERROR)
        end

        if cash < upgradePrice then
            return Result.Error(ResultMessages.NOT_ENOUGH_CASH)
        end

        local upgradeFn = UpgradeFunctions[upgradeName]
        if not upgradeFn then
            warn(`[{script.Name}] Missing upgrade function for upgrade {upgradeName}! Did you forget to implement it? This upgrade will have no effect.`)
        end

        ReplicatedState:Decrement(player, { "Cash" }, upgradePrice)
        ReplicatedState:Increment(player, { "UpgradeLevels", upgradeName }, 1)

        return Result.Ok(ResultMessages.UPGRADE_SUCCESS)
    end)
end

function Upgrades:OnPlayerAdded(player: Player)
    -- Initialize all player's upgrade levels to 1 on join.
    for upgradeName, _ in UpgradesConfiguration.Upgrades do
        ReplicatedState:Set(player, { "UpgradeLevels", upgradeName }, 1) 
    end
end

function Upgrades:OnCharacterAdded(player: Player)
    -- Apply the effects of the player's upgrades when they spawn in.
    -- This is important for upgrades that affect the player's character or give tools, such as health or weapons.
    local playerUpgrades = ReplicatedState:Get(player, { "UpgradeLevels" })
    if not playerUpgrades then
        warn(`[{script.Name}] Failed to get upgrade levels for player {player.Name} on join!`)
        return
    end

    for upgradeName, upgradeFn in UpgradeFunctions do
        if playerUpgrades[upgradeName] then
            upgradeFn(player, playerUpgrades[upgradeName])
        end
    end
end

return Upgrades