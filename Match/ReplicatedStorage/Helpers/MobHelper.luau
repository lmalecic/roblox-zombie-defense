--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Types = require(Shared:WaitForChild("Types"))

local Constants = ReplicatedStorage:WaitForChild("Constants")
local MobConstants = require(Constants:WaitForChild("MobConstants"))
local UIStyle = require(Constants:WaitForChild("UIStyle"))

local MobHud = ReplicatedStorage:WaitForChild("Templates"):WaitForChild("MobHud")
export type MobHud = typeof(MobHud)

local MobUtil = {}

function MobUtil.GetMobDisplayName(mobInfo: Assets.Asset, modifiers: { string }?, richText: boolean?)
	return mobInfo.DisplayName or mobInfo.Id
end

function MobUtil.IsMob(instance: Instance): boolean
	return instance:HasTag(MobConstants.TAG)
end

function MobUtil.CreateMobHud(mob: Types.Mob, parent: Instance?): MobHud
	local hud = MobHud:Clone()

	hud.Adornee = parent or mob
	hud.Parent = parent or mob

	MobUtil.UpdateHealthDisplay(mob, hud)

	return hud
end

function MobUtil.UpdateHealthDisplay(mob: Types.Mob, hud: MobHud)
	local healthLabel = hud:WaitForChild("HealthLabel")
	local healthBar = hud:WaitForChild("HealthBar")
	local healthBarFill = healthBar:WaitForChild("Fill")
	local healthBarFillStroke = healthBarFill:WaitForChild("UIStroke")
	local healthBarFillGradient = healthBarFill:WaitForChild("UIGradient")

	local health = mob:GetAttribute(MobConstants.Attributes.HEALTH) :: number?
	local maxHealth = mob:GetAttribute(MobConstants.Attributes.MAX_HEALTH) :: number?

	if health and maxHealth then
		healthLabel.Text = `{health} HP`
		healthBarFill.Size = UDim2.new(health / maxHealth, 0, 1, 0)

		local healthPercent = health / maxHealth
		healthBarFillGradient.Color = if healthPercent > 0.667 then UIStyle.Gradients.GREEN
			elseif healthPercent > 0.333 then UIStyle.Gradients.YELLOW
			else UIStyle.Gradients.RED
		healthBarFillStroke.Color = if healthPercent > 0.667 then UIStyle.StrokeColors.GREEN
			elseif healthPercent > 0.333 then UIStyle.StrokeColors.YELLOW
			else UIStyle.StrokeColors.RED
	else
		healthLabel.Visible = false
		healthBar.Visible = false
	end
end

return MobUtil
