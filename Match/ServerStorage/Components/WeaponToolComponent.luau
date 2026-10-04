--!strict
-- LOCATION: ServerStorage/Components/WeaponComponent

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Assets = require(ReplicatedStorage.Shared.Assets)

local InstanceHelper = require(ReplicatedStorage.Helpers.InstanceHelper)

local Component = require(ReplicatedStorage.Packages.Component)

local WeaponConstants = require(ReplicatedStorage.Constants.WeaponConstants)

type WeaponModel = typeof(ReplicatedStorage.AssetModels.Weapons._TEMPLATE_)
export type WeaponToolComponent = Types.Component<Types.Tool, {
    WeaponModel: WeaponModel?,
    RenderModel: (self: WeaponToolComponent, assetId: string?) -> (),
}>
local WeaponToolComponent = Component.new({
    Tag = WeaponConstants.TAG,
    Ancestors = { game:GetService("Players"), game.Workspace },
    Extensions = {
        {
            ShouldConstruct = function(self: Types.Component)
                if not self.Instance:IsA("Tool") then
                    warn(`[{script.Name}] Failed to construct weapon {self.Instance:GetFullName()}; not a Tool!`)
                    return false
                end

                for _, attribute in WeaponConstants.Attributes :: { [string]: string } do
                    if self.Instance:GetAttribute(attribute) == nil then
                        warn(`[{script.Name}] Failed to construct weapon {self.Instance:GetFullName()}; missing required attribute {attribute}!`)
                        return false
                    end
                end

                return true
            end
        }
    }
}) :: WeaponToolComponent

function WeaponToolComponent:Construct()
    self:RenderModel(self.Instance:GetAttribute(Assets.ASSET_ID_ATTRIBUTE) :: string?)
end

function WeaponToolComponent:RenderModel(assetId: string?)
    if self.WeaponModel then
        self.WeaponModel:Destroy()
        self.WeaponModel = nil
    end

    if not assetId then
        return
    end

    local model, info = Assets.GetAssetModelClone<<WeaponModel, Assets.Weapon>>(assetId)
    if model == nil or info == nil then
        warn(`[{script.Name}] Failed to render model for Weapon Tool; asset {assetId} not found!`)
        return
    end

    local HandleAttachment = Instance.new("Attachment", self.Instance.Handle)
    HandleAttachment.Name = "HandleAttachment"
    local RigidConstraint = Instance.new("RigidConstraint", self.Instance.Handle)
    RigidConstraint.Attachment0 = HandleAttachment
    RigidConstraint.Attachment1 = model.Root.HandleAttachment

    InstanceHelper.ApplyToDescendants(model, function(desc: Instance)
        if not desc:IsA("BasePart") then
            return
        end

        if desc ~= model.Root then
            InstanceHelper.WeldTo(desc, model.Root)
        end

        desc.Anchored = false
        desc.CanCollide = false
        desc.CanQuery = false
        desc.CanTouch = false
        desc.EnableFluidForces = false
    end)

    model.Name = WeaponConstants.WEAPON_MODEL_NAME
    self.WeaponModel = model
    model.Parent = self.Instance
end

return WeaponToolComponent
