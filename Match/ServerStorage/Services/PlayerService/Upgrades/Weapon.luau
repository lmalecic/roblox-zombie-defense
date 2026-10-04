--!strict
-- LOCATION: ServerStorage/Services/UpgradeService/Weapon
--[[
    Upgrade function for applying the Weapon upgrade.
    Gives the player a new weapon based on the current level of the Weapon upgrade.
    Removes the old one if present.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConstants = require(ReplicatedStorage.Constants.WeaponConstants)
local InstanceHelper = require(ReplicatedStorage.Helpers.InstanceHelper)
local Assets = require(ReplicatedStorage.Shared.Assets)

local Data = require(game:GetService("ServerStorage").Services.PlayerService.Data)

local function isWeapon(tool: Tool): boolean
    return tool:IsA("Tool") and tool:HasTag(WeaponConstants.TAG)
end

local function removeWeapon(player: Player)
    for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
        InstanceHelper.DestroySpecificChild(container, isWeapon)
    end
end

local function addWeapon(player: Player, weaponName: string)
    local weaponTool = Instance.new("Tool")
    weaponTool.Name = weaponName
    weaponTool:SetAttribute("AssetId", weaponName)

    local handle = Instance.new("Part", weaponTool)
    handle.Name = "Handle"
    handle.Size = Vector3.one
    handle.Anchored = false
    handle.CanCollide = false
    handle.CanQuery = false
    handle.CanTouch = false
    handle.Transparency = 1

    local assetInfo = Assets.GetAssetInfo<<Assets.Weapon>>(weaponName)
    if assetInfo then
        weaponTool.TextureId = assetInfo.IconImage or ""
        weaponTool.ToolTip = assetInfo.DisplayName or weaponName

        weaponTool:SetAttribute(WeaponConstants.Attributes.DAMAGE, assetInfo.BaseDamage)
        weaponTool:SetAttribute(WeaponConstants.Attributes.FIRE_RATE, assetInfo.FireRate)
        weaponTool:SetAttribute(WeaponConstants.Attributes.PROJECTILE, assetInfo.Projectile)
        weaponTool:SetAttribute(WeaponConstants.Attributes.PROJECTILE_COUNT, assetInfo.ProjectileCount)
        weaponTool:SetAttribute(WeaponConstants.Attributes.PROJECTILE_SPEED, assetInfo.ProjectileSpeed)
        weaponTool:SetAttribute(WeaponConstants.Attributes.SPREAD_ANGLE, assetInfo.SpreadAngle)
        weaponTool:SetAttribute(WeaponConstants.Attributes.MAX_RANGE, assetInfo.MaxRange)
    end

    weaponTool:AddTag(WeaponConstants.TAG)
    weaponTool.Parent = player:FindFirstChildOfClass("Backpack")
end

return function(player: Player, currentLevel: number)
    local data = Data:GetData(player)
    if not data then
        warn(`[{script.Name}] Failed to apply weapon upgrade for player {player.Name}; player data not found!`)
        return
    end

    local weapon = data.SelectedLoadout[currentLevel]
    if not weapon then
        warn(`[{script.Name}] Failed to apply weapon upgrade for player {player.Name}; no weapon found in loadout for current level {currentLevel} in player's data!`)
        return
    end

    removeWeapon(player)
    addWeapon(player, weapon)
end
