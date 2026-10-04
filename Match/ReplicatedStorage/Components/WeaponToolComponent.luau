--!strict
-- LOCATION: ServerStorage/Components/WeaponComponent

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Component = require(Packages:WaitForChild("Component"))
local Network = require(Packages:WaitForChild("NetworkClient"))

local AnimationHelper = require(ReplicatedStorage:WaitForChild("Helpers"):WaitForChild("AnimationHelper"))

local Constants = ReplicatedStorage:WaitForChild("Constants")
local WeaponConstants = require(Constants:WaitForChild("WeaponConstants"))
local CollisionGroups = require(Constants:WaitForChild("CollisionGroups"))

local CharacterAlign = require(ReplicatedStorage:WaitForChild("Controllers"):WaitForChild("PlayerController"):WaitForChild("CharacterAlign"))

local Player = Players.LocalPlayer :: Player
local Mouse = Player:GetMouse()

local TARGET_UPDATE_COOLDOWN = .1
local AIM_TURN_SPEED = 0.15

local CURSOR_IMAGE = "rbxassetid://9524023207"

local defaultMouseIcon = Mouse.Icon

local targetRaycastParams = RaycastParams.new()
targetRaycastParams.CollisionGroup = CollisionGroups.TARGET_HITBOXES

local function getPrimaryPart(instance: BasePart): BasePart
    local model = instance:FindFirstAncestorWhichIsA("Model")
    if model and model.PrimaryPart then
        return model.PrimaryPart
    end

    return instance
end

type WeaponModel = typeof(ReplicatedStorage.AssetModels.Weapons._TEMPLATE_)
export type WeaponToolComponent = Types.Component<Types.Tool, {
    WeaponModel: WeaponModel,
    MuzzleAttachment: Attachment,

    isEquipped: boolean,
    isFiring: boolean,
    TargetPart: BasePart?,
    nextFireTimestamp: number,
    nextTargetTimestamp: number,
    fireDirection: Vector3?,

    RenderModel: (self: WeaponToolComponent, assetId: string?) -> (),
    AimStep: (self: WeaponToolComponent, dt: number) -> (),
    FireHeartbeat: (self: WeaponToolComponent, currentTime: number, dt: number) -> (),
    TargetHeartbeat: (self: WeaponToolComponent, currentTime: number, dt: number) -> ()
}>
local WeaponToolComponent = Component.new({
    Tag = WeaponConstants.TAG,
    Ancestors = { Players, game.Workspace },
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
    self.WeaponModel = self.Instance:WaitForChild(WeaponConstants.WEAPON_MODEL_NAME) :: WeaponModel
    self.MuzzleAttachment = self.WeaponModel:WaitForChild("Root"):WaitForChild("MuzzleAttachment") :: Attachment
    self.isEquipped = false
    self.isFiring = false
    self.nextFireTimestamp = 0
    self.nextTargetTimestamp = 0

    local character = Player.Character
    if character then
        AnimationHelper.LoadAnimations(character, self.WeaponModel:WaitForChild("Animations"):GetChildren() :: { Animation })
    end
end

function WeaponToolComponent:Start()
    self.Instance.Equipped:Connect(function()
        self.isEquipped = true
        Mouse.Icon = CURSOR_IMAGE

        local character = Player.Character
        if character then
            AnimationHelper.PlayAnimation(character, WeaponConstants.Animations.IDLE)
        end
    end)

    self.Instance.Unequipped:Connect(function()
        self.isEquipped = false
        CharacterAlign:ResetLook()
        Mouse.Icon = defaultMouseIcon
        local character = Player.Character
        if character then
            AnimationHelper.StopAllAnimations(character)
        end
    end)

    self.Instance.Activated:Connect(function()
        self.isFiring = true
    end)

    self.Instance.Deactivated:Connect(function()
        self.isFiring = false
    end)
end

function WeaponToolComponent:SteppedUpdate(dt: number)
    if not self.isEquipped then
        return
    end

    self:AimStep(dt)
end

function WeaponToolComponent:AimStep(dt: number)
    local target = self.TargetPart
    local hit = Mouse.Hit

    local lookPosition: Vector3
    if target then
        lookPosition = target.Position
        self.fireDirection = (target.Position - self.MuzzleAttachment.WorldPosition).Unit
    elseif hit then
        local character = Player.Character
        local upperTorso = character and character:FindFirstChild("UpperTorso") :: BasePart?
        if not upperTorso then
            return
        end

        local charPosition = upperTorso.Position
        local maxRange = self.Instance:GetAttribute(WeaponConstants.Attributes.MAX_RANGE) :: number? or 100
        local direction = hit.Position * Vector3.new(1, 0, 1) - Vector3.new(charPosition.X, 0, charPosition.Z)
        local clampedDistance = math.min(direction.Magnitude, maxRange)
        lookPosition = charPosition + direction.Unit * clampedDistance
        self.fireDirection = direction.Unit
    else
        CharacterAlign:ResetLook()
        return
    end

    CharacterAlign:LookAt(lookPosition, AIM_TURN_SPEED)
end

function WeaponToolComponent:HeartbeatUpdate(dt: number)
    if not self.isEquipped then
        return
    end

    local currentTime = DateTime.now().UnixTimestampMillis / 1000
    self:FireHeartbeat(currentTime, dt)
    self:TargetHeartbeat(currentTime, dt)
end

function WeaponToolComponent:TargetHeartbeat(currentTime: number, dt: number)
    if currentTime < self.nextTargetTimestamp then
        return
    end

    self.nextTargetTimestamp = currentTime + TARGET_UPDATE_COOLDOWN

    local mouseTarget = Mouse.Target
    if mouseTarget and PhysicsService:CollisionGroupsAreCollidable(mouseTarget.CollisionGroup, CollisionGroups.TARGET_HITBOXES) then
        self.TargetPart = getPrimaryPart(mouseTarget)
        return
    end

    local character = Player.Character
    if character == nil then
        self.TargetPart = nil
        return
    end
    
    local maxRange = self.Instance:GetAttribute(WeaponConstants.Attributes.MAX_RANGE) :: number? or 100

    local originPosition = character:GetPivot().Position
    local hitPosition = Mouse.Hit.Position * Vector3.new(1, 0, 1) + Vector3.new(0, originPosition.Y, 0)
    local direction = (hitPosition - originPosition).Unit * maxRange
    local raycastResult = game.Workspace:Raycast(originPosition, direction, targetRaycastParams)

    self.TargetPart = if raycastResult then getPrimaryPart(raycastResult.Instance) else nil
end

function WeaponToolComponent:FireHeartbeat(currentTime: number, dt: number)
    if not self.isFiring then
        return
    end

    if currentTime < self.nextFireTimestamp then
        return
    end
    
    self.nextFireTimestamp = currentTime + (1 / self.Instance:GetAttribute(WeaponConstants.Attributes.FIRE_RATE) :: number)

    if self.fireDirection == nil then
        return
    end

    local fireRequestPayload: WeaponConstants.FireRequestPayload = {
        Origin = self.MuzzleAttachment.WorldPosition,
        Direction = self.fireDirection,
        Timestamp = currentTime,
    }

    Network.FireEvent(WeaponConstants.Events.FIRE, fireRequestPayload)

    local character = Player.Character
    if character then
        AnimationHelper.PlayAnimation(character, WeaponConstants.Animations.FIRE, true)
    end
end

function WeaponToolComponent:Stop()
    CharacterAlign:ResetLook()
end

return WeaponToolComponent
