--!strict
-- LOCATION: ReplicatedStorage/Components/GuiControls/UpgradesControl
--[[
    A component that initializes the upgrade purchase buttons in the UI based on the UpgradesConfiguration.
    It also sets up the keybinds for purchasing upgrades and listens for changes in the player's upgrade levels to update the price accordingly.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Notifications = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Notifications")).Client
local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))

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

local UpgradesConfiguration = require(ReplicatedStorage:WaitForChild("Configuration"):WaitForChild("UpgradesConfiguration"))

local Player = game:GetService("Players").LocalPlayer :: Player
local UpgradeButtonTemplate = ReplicatedStorage:WaitForChild("Templates"):WaitForChild("UpgradeButton")

-- Default keybinds for the upgrade slots.
local UpgradeSlotPurchaseBindings: { [number]: InputUtility.ActionBindings } = {
    -- Example configuration, commented out for now to let you have a choice if you want keybindings for upgrades or not.
    -- [1] = {
    --     [Enum.PreferredInput.KeyboardAndMouse] = {
    --         KeyCode = Enum.KeyCode.Q,
    --     },
    --     [Enum.PreferredInput.Gamepad] = {
    --         KeyCode = Enum.KeyCode.DPadLeft
    --     },
    -- },
    -- [2] = {
    --     [Enum.PreferredInput.KeyboardAndMouse] = {
    --         KeyCode = Enum.KeyCode.E
    --     },
    --     [Enum.PreferredInput.Gamepad] = {
    --         KeyCode = Enum.KeyCode.DPadUp
    --     },
    -- },
    -- [3] = {
    --     [Enum.PreferredInput.KeyboardAndMouse] = {
    --         KeyCode = Enum.KeyCode.R
    --     },
    --     [Enum.PreferredInput.Gamepad] = {
    --         KeyCode = Enum.KeyCode.DPadRight
    --     },
    -- }
}

-- Input context for any actions related to upgrades, such as purchasing upgrades with keybinds.
local UpgradesInputContext = InputUtility.RegisterInputContext("Upgrades")
local PurchaseInputActions: { [number]: InputAction } = {}

-- Populate PurchaseInputActions based on the UpgradeSlotPurchaseBindings configuration defined above
for slot, binding in UpgradeSlotPurchaseBindings do
    PurchaseInputActions[slot] = InputUtility.RegisterActionToContext(UpgradesInputContext, `Upgrade{slot}.Purchase`, binding)
end

type ComponentInstance = typeof(game.StarterGui.MainGui.HUD.Left.Upgrades)

type UpgradesControlComponent = Types.Component<ComponentInstance, {
	InitializeButtons: (self: UpgradesControlComponent) -> (),
}>

local UpgradesControl = Component.new({
	Tag = script.Name,
	Ancestors = { Player, workspace }
}) :: UpgradesControlComponent

function UpgradesControl:Start()
	self:InitializeButtons()
end

function UpgradesControl:InitializeButtons()
    local playerData = DataController:GetData()
    local replicatedState = ReplicatedStateController:GetState()
    if not playerData or not replicatedState then
        return
    end

    local preferredInput = InputUtility.GetPreferredInput()

    for upgradeName, upgrade in UpgradesConfiguration.Upgrades do
        local currentLevel: number = replicatedState.UpgradeLevels[upgradeName] or 1

        local GearContainer = UpgradeButtonTemplate:Clone()
        GearContainer.LayoutOrder = if upgrade then upgrade.Slot or 0 else 0
        GearContainer.Name = upgradeName

        local Button = GearContainer:WaitForChild("Button")
        local PriceLabel = Button:WaitForChild("Price")
        local Keybind = Button:WaitForChild("Keybind")
        local NameLabel = Button:WaitForChild("Name")
        local Icon = Button:WaitForChild("Icon")

        if upgrade.ButtonBackgroundImage then
            Button:WaitForChild("Background").Image = upgrade.ButtonBackgroundImage
        end

        if upgrade.IconScale then
            Icon.Size = UDim2.new(Icon.Size.X.Scale * upgrade.IconScale, Icon.Size.X.Offset * upgrade.IconScale, Icon.Size.Y.Scale * upgrade.IconScale, Icon.Size.Y.Offset * upgrade.IconScale)
        end

        local function updateButton(level: number)
            local iconImage: string = upgrade.IconImage or ""
            local nameText: string = upgrade.DisplayName or upgradeName
            -- Weapon images for the Weapon upgrade
            if upgradeName == "Weapon" then
                local weapon = playerData.SelectedLoadout[level + 1] or playerData.SelectedLoadout[level]
                local weaponAsset = if weapon then Assets.GetAssetInfo<<Assets.Weapon>>(weapon) else nil
                if weaponAsset then
                    iconImage = weaponAsset.IconImage or iconImage
                    nameText = weaponAsset.DisplayName or weaponAsset.Id
                    if upgrade.MaxLevel and level < upgrade.MaxLevel then
                        nameText = `Next: {nameText}`
                    end
                end
            end

            PriceLabel.Text = if upgrade.MaxLevel and level >= upgrade.MaxLevel then "MAX"
                else Format.SecondaryCurrency(UpgradesConfiguration.GetUpgradePrice(upgradeName, level) or nil, Format.NumberSuffix, 1)
            NameLabel.Text = nameText
            Icon.Image = iconImage
        end

        local function purchase()
            local result: Result.Empty = NetworkClient.InvokeFunction(UpgradesConfiguration.PURCHASE_FUNCTION, upgradeName)
            if result.message then
                Notifications.Notify(result.message, if result.success then Notifications.Constants.Types.SUCCESS else Notifications.Constants.Types.ERROR)
            end
        end

        updateButton(currentLevel)

        local purchaseKeybindAction = upgrade.Slot and PurchaseInputActions[upgrade.Slot]
        if purchaseKeybindAction then
            purchaseKeybindAction.Pressed:Connect(function()
                Button:SetAttribute(GuiController.Constants.BUTTON_PRESSED, true)
            end)
            
            purchaseKeybindAction.Released:Connect(function()
                Button:SetAttribute(GuiController.Constants.BUTTON_PRESSED, false)
                purchase()
            end)
            
            local slotKeybind = UpgradeSlotPurchaseBindings[upgrade.Slot] and UpgradeSlotPurchaseBindings[upgrade.Slot][preferredInput]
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

        ReplicatedStateController:GetValueChangedSignal({ "UpgradeLevels", upgradeName }):Connect(updateButton)
    end
end

return UpgradesControl