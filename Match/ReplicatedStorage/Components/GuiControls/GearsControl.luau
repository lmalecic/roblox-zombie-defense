--!strict
-- LOCATION: ReplicatedStorage/Components/GuiControls/GearsControl
--[[
    A component that initializes the gear purchase buttons in the UI based on the player's selected class and the GearsConfiguration.
    It also sets up the keybinds for purchasing gears and listens for changes in the number of times a gear has been purchased to update the price accordingly.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Notifications = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Notifications")).Client

local Utility = ReplicatedStorage:WaitForChild("Utility")
local Format = require(Utility:WaitForChild("Format"))
local InputUtility = require(Utility:WaitForChild("InputUtility"))

local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))
local NetworkClient = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("NetworkClient"))
local Result = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Result"))

local Controllers = ReplicatedStorage:WaitForChild("Controllers")
local DataController = require(Controllers:WaitForChild("DataController"))
local ReplicatedStateController = require(Controllers:WaitForChild("ReplicatedStateController"))
local GuiController = require(Controllers:WaitForChild("GuiController"))

local Configuration = ReplicatedStorage:WaitForChild("Configuration")
local ClassConfiguration = require(Configuration:WaitForChild("ClassConfiguration"))
local GearsConfiguration = require(Configuration:WaitForChild("GearsConfiguration"))

local Player = game:GetService("Players").LocalPlayer :: Player
local GearButtonTemplate = ReplicatedStorage:WaitForChild("Templates"):WaitForChild("GearButton")

-- Default keybinds for the gear slots.
local GearSlotPurchaseBindings: { [number]: InputUtility.ActionBindings } = {
    [1] = {
        [Enum.PreferredInput.KeyboardAndMouse] = {
            KeyCode = Enum.KeyCode.Q,
        },
        [Enum.PreferredInput.Gamepad] = {
            KeyCode = Enum.KeyCode.DPadLeft
        },
    },
    [2] = {
        [Enum.PreferredInput.KeyboardAndMouse] = {
            KeyCode = Enum.KeyCode.E
        },
        [Enum.PreferredInput.Gamepad] = {
            KeyCode = Enum.KeyCode.DPadUp
        },
    },
    [3] = {
        [Enum.PreferredInput.KeyboardAndMouse] = {
            KeyCode = Enum.KeyCode.R
        },
        [Enum.PreferredInput.Gamepad] = {
            KeyCode = Enum.KeyCode.DPadRight
        },
    }
}

local GearsInputContext = InputUtility.RegisterInputContext("Gears")
local PurchaseInputActions: { [number]: InputAction } = {}

-- Populate PurchaseInputActions based on the GearSlotPurchaseBindings configuration defined above
for slot, binding in GearSlotPurchaseBindings do
    PurchaseInputActions[slot] = InputUtility.RegisterActionToContext(GearsInputContext, `Gear{slot}.Purchase`, binding)
end

type ComponentInstance = typeof(game.StarterGui.MainGui.HUD.Right.Gear)

type GearsControlComponent = Types.Component<ComponentInstance, {
	InitializeButtons: (self: GearsControlComponent) -> (),
}>

local GearsControl = Component.new({
	Tag = script.Name,
	Ancestors = { Player, workspace }
}) :: GearsControlComponent

function GearsControl:Start()
	self:InitializeButtons()
end

function GearsControl:InitializeButtons()
    local playerData = DataController:GetData()
    local replicatedState = ReplicatedStateController:GetState()
    if not playerData or not replicatedState then
        return
    end

    local classConfig = ClassConfiguration[playerData.SelectedClass]
    if not classConfig then
        warn(`[{script.Name}] No class configuration found for selected class: {playerData.SelectedClass}!`)
        return
    end

    local preferredInput = InputUtility.GetPreferredInput()

    for i, gear in classConfig.Gear do
        local gearInfo = GearsConfiguration.GetGearInfo(gear)

        local GearContainer = GearButtonTemplate:Clone()
        GearContainer.LayoutOrder = i
        GearContainer.Name = gear

        local Button = GearContainer:WaitForChild("Button")
        local PriceLabel = Button:WaitForChild("Price")
        local Keybind = Button:WaitForChild("Keybind")

        Button:WaitForChild("Name").Text = if gearInfo then gearInfo.DisplayName or gear else gear
        Button:WaitForChild("Icon").Image = if gearInfo and gearInfo.IconImage then gearInfo.IconImage else ""
        
        PriceLabel.Text = Format.SecondaryCurrency(GearsConfiguration.GetGearPrice(gear, replicatedState.GearPurchasedTimes[gear] or 0) or nil, Format.NumberSuffix, 1)

        local function purchase()
            local result: Result.Empty = NetworkClient.InvokeFunction(GearsConfiguration.PURCHASE_FUNCTION, gear)
            if result.message then
                Notifications.Notify(result.message, if result.success then Notifications.Constants.Types.SUCCESS else Notifications.Constants.Types.ERROR)
            end
        end

        local purchaseKeybindAction = PurchaseInputActions[i]
        if purchaseKeybindAction then
            purchaseKeybindAction.Pressed:Connect(function()
                Button:SetAttribute(GuiController.Constants.BUTTON_PRESSED, true)
            end)
            
            purchaseKeybindAction.Released:Connect(function()
                Button:SetAttribute(GuiController.Constants.BUTTON_PRESSED, false)
                purchase()
            end)
            
            local slotKeybind = GearSlotPurchaseBindings[i] and GearSlotPurchaseBindings[i][preferredInput]
            if slotKeybind and slotKeybind.KeyCode then
                Keybind:WaitForChild("KeybindLabel").Text = InputUtility.GetKeybindText(slotKeybind.KeyCode)
                Keybind.Visible = true
            else
                Keybind.Visible = false
            end
        else
            Keybind.Visible = false
        end

        Button.MouseButton1Click:Connect(purchase)

        GearContainer.Parent = self.Instance:WaitForChild("Content")

        ReplicatedStateController:GetValueChangedSignal({ "GearPurchasedTimes", gear }):Connect(function(purchaseCount)
            PriceLabel.Text = Format.SecondaryCurrency(GearsConfiguration.GetGearPrice(gear, purchaseCount or 0) or nil, Format.NumberSuffix, 1)
        end)
    end
end

return GearsControl