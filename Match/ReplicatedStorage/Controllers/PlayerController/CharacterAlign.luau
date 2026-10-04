--!strict
-- LOCATION: ReplicatedStorage/Controllers/PlayerController/CharacterAlign
--[[
    Module that sets up AlignOrientation on the player's character for any use that might need to forcefully rotate the character.
    Provides methods to manipulate the AlignOrientation.
]]
type CharacterAlign = {
    Character: Model?,
    Humanoid: Humanoid?,
    HumanoidRootPart: BasePart?,
    LookIKControl: IKControl?,
    LookIKControlTarget: Part?,

    originalRootRigAttachmentCFrame: CFrame?,

    SetAutoRotate: (self: CharacterAlign, enabled: boolean) -> (),
    SetOrientation: (self: CharacterAlign, orientation: CFrame) -> (),
    LookAt: (self: CharacterAlign, position: Vector3, alpha: number?) -> (),
    LookAtYaw: (self: CharacterAlign, position: Vector3, alpha: number?) -> (),
    ResetLook: (self: CharacterAlign) -> (),

    OnCharacterAdded: (self: CharacterAlign, character: Model) -> ()
}
local CharacterAlign = {} :: CharacterAlign

--[[
    Completely orientates the character by setting the Yaw orientation and using IK to look up/down.
    Optional alpha parameter to lerp the orientation with the given number instead of snapping to it.
]]
function CharacterAlign:LookAt(position: Vector3, alpha: number?)
    if self.LookIKControlTarget then
        self.LookIKControlTarget.CFrame = CFrame.new(position)
    end
    if self.LookIKControl then
        self.LookIKControl.Enabled = true
    end

    self:LookAtYaw(position, alpha)
end

--[[
    Orientates the character to look in the direction of the given position, but only on the Yaw axis.
    In other words, the character will only rotate left and right to look at the position, but won't tilt up or down.
    Optional alpha parameter to lerp the orientation with the given number instead of snapping to it.
]]
function CharacterAlign:LookAtYaw(position: Vector3, alpha: number?)
    if not self.HumanoidRootPart then
        return
    end

    if self.Humanoid then
        self.Humanoid.AutoRotate = false
    end

    local rootPosition = self.HumanoidRootPart.CFrame.Position
    local lookAtOrientation = CFrame.lookAt(rootPosition, position).Rotation

    local _, Y, _ = lookAtOrientation:ToOrientation()
    local yawOnlyCFrame = CFrame.Angles(0, Y, 0)

    local finalCFrame = CFrame.new(rootPosition) * yawOnlyCFrame

    -- We lerp it
    if alpha then
        self.HumanoidRootPart.CFrame = self.HumanoidRootPart.CFrame:Lerp(finalCFrame, alpha)
    else
        self.HumanoidRootPart.CFrame = finalCFrame
    end
end

function CharacterAlign:ResetLook()
    if self.Humanoid then
        self.Humanoid.AutoRotate = true
    end

    if self.LookIKControl then
        self.LookIKControl.Enabled = false
    end
end

function CharacterAlign:OnCharacterAdded(character: Model)
    local UpperTorso = character:WaitForChild("UpperTorso")
    local RootRigAttachment = character:WaitForChild("LowerTorso"):WaitForChild("RootRigAttachment") :: Attachment
    
    local lookIKTarget = Instance.new("Part")
    lookIKTarget.Name = "LookIKTarget"
    lookIKTarget.Transparency = 1
    lookIKTarget.Size = Vector3.one
    lookIKTarget.Anchored = true
    lookIKTarget.CanCollide = false
    lookIKTarget.CanTouch = false
    lookIKTarget.CanQuery = false
    lookIKTarget.Parent = workspace

    local lookIKControl = Instance.new("IKControl", UpperTorso)
    lookIKControl.Name = "LookIKControl"
    lookIKControl.Type = Enum.IKControlType.LookAt
    lookIKControl.ChainRoot = UpperTorso
    lookIKControl.EndEffector = UpperTorso
    lookIKControl.Target = lookIKTarget
    lookIKControl.Enabled = false

    self.LookIKControl = lookIKControl

    if self.LookIKControlTarget then
        self.LookIKControlTarget:Destroy()
    end
    self.LookIKControlTarget = lookIKTarget

    self.originalRootRigAttachmentCFrame = RootRigAttachment.CFrame
    self.Humanoid = character:WaitForChild("Humanoid") :: Humanoid
    self.Character = character
    self.HumanoidRootPart = character:WaitForChild("HumanoidRootPart") :: BasePart
end

return CharacterAlign
