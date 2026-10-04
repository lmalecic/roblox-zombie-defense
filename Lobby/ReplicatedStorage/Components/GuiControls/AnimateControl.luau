--!strict
-- LOCATION: ReplicatedStorage/Components/GuiControls/AnimateControl
--[[
    A component that automatically applies general animations to GuiObjects such as button hovers, clicks, and other interactions.
    Supports only buttons for now.
]]
    
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuiController = require(ReplicatedStorage.Controllers.GuiController)
local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

export type AnimateControl = Types.Component<GuiObject, {}>

local AnimateControl = Component.new({
    Tag = script.Name,
    Ancestors = { game:GetService("Players").LocalPlayer },
    Extensions = {
        {
            ShouldConstruct = function(component: AnimateControl)
                return component.Instance:IsA("GuiButton")
            end
        }
    }
}) :: AnimateControl

function AnimateControl:Start()
    if self.Instance:IsA("GuiButton") then
        local AnimationTargetValue = self.Instance:FindFirstChild("AnimationTarget") :: ObjectValue?
        local AnimationTarget: GuiObject?

        if AnimationTargetValue and AnimationTargetValue.Value and AnimationTargetValue.Value:IsA("GuiObject") then
            AnimationTarget = AnimationTargetValue.Value :: GuiObject
        elseif AnimationTargetValue and AnimationTargetValue.Value then
            warn(`[AnimateControl] Value of {AnimationTargetValue:GetFullName()} is not a GuiObject! AnimateControl requires the AnimationTarget value to be a GuiObject.`)
        elseif AnimationTargetValue then
            warn(`[AnimateControl] {AnimationTargetValue:GetFullName()} does not have a value set; did you forget to set the AnimationTarget value? If you don't want to use AnimationTarget, you can delete it.`)
        end

        GuiController:SetUpButton(self.Instance, AnimationTarget)
    end
end

return AnimateControl