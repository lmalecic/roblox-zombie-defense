--!strict
-- LOCATION: ServerStorage/Services/PlayerService/Gears
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Loader = require(ReplicatedStorage.Shared.Loader)

local NetworkServer = require(ServerStorage.Packages.NetworkServer)
local Result = require(ReplicatedStorage.Packages.Result)

local ReplicatedState = require(ServerStorage.Services.PlayerService.ReplicatedState)

local ResultMessages = require(ReplicatedStorage.Constants.ResultMessages)
local GearsConfiguration = require(ReplicatedStorage.Configuration.GearsConfiguration)

local Gears = {}

type GearFunction = (player: Player, currentLevel: number) -> ()
local GearFunctions: { [string]: GearFunction } = {}

function Gears:Init()
    GearFunctions = Loader.LoadChildrenByName(script)
	NetworkServer.RegisterFunctions(GearsConfiguration.PURCHASE_FUNCTION)
end

function Gears:Start()
    -- Listen to purchase requests from clients
	NetworkServer.ListenToFunction(GearsConfiguration.PURCHASE_FUNCTION, function(player: Player, gearName: string): Result.Empty
        if not GearsConfiguration.Gears[gearName] then
            warn(`[{script.Name}] Player {player.Name} attempted to purchase invalid gear {gearName}!`)
            return Result.Error(ResultMessages.INVALID_GEAR)
        end

        local replicatedState = ReplicatedState:GetState(player)
        if not replicatedState then
            warn(`[{script.Name}] No replicated state found for player {player.Name}!`)
            return Result.Error(ResultMessages.SERVER_ERROR)
        end

        local timesPurchased: number = replicatedState.GearPurchasedTimes[gearName]
        if not timesPurchased then
            ReplicatedState:Set(player, { "GearPurchasedTimes", gearName }, 0)
            timesPurchased = 0
        end

        local cash: number = replicatedState.Cash or 0
        local gearPrice = GearsConfiguration.GetGearPrice(gearName, timesPurchased)
        if not gearPrice then
            return Result.Error(ResultMessages.SERVER_ERROR)
        end

        if cash < gearPrice then
            return Result.Error(ResultMessages.NOT_ENOUGH_CASH)
        end

        local gearFn = GearFunctions[gearName]
        if not gearFn then
            warn(`[{script.Name}] Missing gear function for gear {gearName}! Did you forget to implement it? This upgrade will have no effect.`)
        end

        ReplicatedState:Decrement(player, { "Cash" }, gearPrice)
        ReplicatedState:Increment(player, { "GearPurchasedTimes", gearName }, 1)

        return Result.Ok()
    end)
end

return Gears