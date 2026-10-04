--!strict
-- LOCATION: ReplicatedStorage/Components/GuiControls/CashLabelControl
--[[
    A component that initializes the cash label in the UI based on the player's current cash amount.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Format = require(ReplicatedStorage:WaitForChild("Utility"):WaitForChild("Format"))

local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))

local ReplicatedStateController = require(ReplicatedStorage:WaitForChild("Controllers"):WaitForChild("ReplicatedStateController"))
local Player = game:GetService("Players").LocalPlayer :: Player

type CashLabelControlComponent = Types.Component<TextLabel, {
    SetCash: (self: CashLabelControlComponent, cash: number) -> ()
}>

local CashLabelControl = Component.new({
	Tag = script.Name,
	Ancestors = { Player, workspace }
}) :: CashLabelControlComponent

function CashLabelControl:Start()
    local replicatedState = ReplicatedStateController:GetState()
    if replicatedState then
        self:SetCash(replicatedState.Cash)
    end
    
    ReplicatedStateController:GetValueChangedSignal({"Cash"}):Connect(function(newValue: number)
        self:SetCash(newValue)
    end)
end

function CashLabelControl:SetCash(cash: number?)
    if not cash then
        warn(`[CashLabelControl] SetCash called with nil value!`)
    end
    self.Instance.Text = Format.SecondaryCurrency(cash, Format.NumberSuffix, nil)
end

return CashLabelControl