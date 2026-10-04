--!strict
-- LOCATION: ServerStorage/Services/WeaponService

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local Network = require(ServerStorage.Packages.NetworkServer)
local TableUtil = require(ReplicatedStorage.Utility.TableUtil)
local CooldownHelper = require(ReplicatedStorage.Helpers.CooldownHelper)
local SFXHelper = require(ReplicatedStorage.Helpers.SFXHelper)

local ProjectileService = require(ServerStorage.Services.ProjectileService)

local WeaponConstants = require(ReplicatedStorage.Constants.WeaponConstants)

type WeaponService = {
    Init: (self: WeaponService) -> (),
    Start: (self: WeaponService) -> (),
}
local WeaponService = {} :: WeaponService

function WeaponService:Init()
    Network.RegisterEvents(TableUtil.GetValuesUnpacked(WeaponConstants.Events))
end

function WeaponService:Start()
    Network.ListenToEvent(WeaponConstants.Events.FIRE, function(player: Player, requestPayload: WeaponConstants.FireRequestPayload)
        if not player.Character then
            return
        end

        local equippedTool = player.Character:FindFirstChildOfClass("Tool") :: Types.Tool?
        if not equippedTool or not equippedTool:HasTag(WeaponConstants.TAG) then
            return
        end

        if CooldownHelper.IsOnAttributeCooldown(equippedTool, nil, 1) then
            return
        end

        local fireRate = equippedTool:GetAttribute(WeaponConstants.Attributes.FIRE_RATE) :: number? or 2
        CooldownHelper.StartAttributeCooldown(equippedTool, 1 / fireRate)
        
        task.spawn(function()
            local WeaponModel = equippedTool:FindFirstChild("WeaponModel")
            local root = WeaponModel and WeaponModel:FindFirstChild("Root")
            local firedSound = root and root:FindFirstChild("Fired") :: Sound?
            if firedSound and root then
                SFXHelper.PlaySoundCloned(firedSound, root)
            end
        end)

        local currentTime = DateTime.now().UnixTimestampMillis / 1000
        if requestPayload.Timestamp > currentTime + 2 then
            requestPayload.Timestamp = currentTime -- don't drop the request, but adjust the timestamp to prevent
        end

        local damage = equippedTool:GetAttribute(WeaponConstants.Attributes.DAMAGE) :: number? or 0
        local projectileType = equippedTool:GetAttribute(WeaponConstants.Attributes.PROJECTILE) :: string? or "Bullet"
        local projectileCount = equippedTool:GetAttribute(WeaponConstants.Attributes.PROJECTILE_COUNT) :: number? or 1
        local projectileSpeed = equippedTool:GetAttribute(WeaponConstants.Attributes.PROJECTILE_SPEED) :: number? or 20
        local spreadAngle = equippedTool:GetAttribute(WeaponConstants.Attributes.SPREAD_ANGLE) :: number? or 0
        local maxRange = equippedTool:GetAttribute(WeaponConstants.Attributes.MAX_RANGE) :: number? or 100

        ProjectileService:SpawnProjectileBatch({
            Id = 0,
            Owner = player,
            Type = projectileType,
            Damage = damage,
            Range = maxRange,
            Speed = projectileSpeed,
            Origin = requestPayload.Origin,
            Direction = if requestPayload.Direction.Magnitude > 1 then requestPayload.Direction else requestPayload.Direction.Unit,
            SpawnTimestamp = requestPayload.Timestamp,
            DespawnTimestamp = requestPayload.Timestamp + maxRange / projectileSpeed,
            Hit = false,
        }, projectileCount, spreadAngle)
    end)
end

return WeaponService