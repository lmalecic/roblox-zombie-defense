--!strict
-- LOCATION: ReplicatedStorage/Utility/InputUtility

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

export type ActionInputBinding = ({
    KeyCode: Enum.KeyCode,
    UIButton: nil,
    PrimaryModifier: Enum.KeyCode?,
    SecondaryModifier: Enum.KeyCode?,
} | {
    KeyCode: nil,
    UIButton: GuiButton?,
    PrimaryModifier: Enum.KeyCode?,
    SecondaryModifier: Enum.KeyCode?,
})

export type ActionBindings = {
    [Enum.PreferredInput]: ActionInputBinding
}

local InputUtility = {}

local InputContextFolder = Instance.new("Folder", ReplicatedStorage)
InputContextFolder.Name = "InputContexts"

local KEYBIND_TEXTS: { [Enum.KeyCode]: string } = {
    [Enum.KeyCode.DPadUp] = "↑",
    [Enum.KeyCode.DPadDown] = "↓",
    [Enum.KeyCode.DPadLeft] = "←",
    [Enum.KeyCode.DPadRight] = "→",
    [Enum.KeyCode.ButtonA] = "A",
    [Enum.KeyCode.ButtonB] = "B",
    [Enum.KeyCode.ButtonX] = "X",
    [Enum.KeyCode.ButtonY] = "Y",
    [Enum.KeyCode.ButtonR1] = "R1",
    [Enum.KeyCode.ButtonL1] = "L1",
    [Enum.KeyCode.ButtonR2] = "R2",
    [Enum.KeyCode.ButtonL2] = "L2",
}

--[[
    Client-side utility for getting the player's preferred input type (e.g. keyboard/mouse, gamepad, touch).
]]
function InputUtility.GetPreferredInput()
    return UserInputService.PreferredInput
end

--[[
    Gets the appropriate verb for the player's preferred input type (e.g. "click" for keyboard/mouse, "tap" for touch).
    If capitalize is true, the verb will be returned in uppercase (e.g. "Click", "Tap").
]]
function InputUtility.GetClickVerb(capitalize: boolean?)
    local verb = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "tap" else "click"
    if capitalize then
        verb = verb:sub(1, 1):upper() .. verb:sub(2)
    end
    return verb
end

--[[
    Returns the display text for a given keybind based on the configuration in KEYBIND_TEXTS.
    If the keybind is not found in the configuration, it will return the default name of the Enum.KeyCode.
]]
function InputUtility.GetKeybindText(keyCode: Enum.KeyCode)
    return KEYBIND_TEXTS[keyCode] or keyCode.Name
end

--[[
    Registers a new input context with the given name. Input contexts can be used to manage different sets of input bindings for various game states or UI elements.
    See the Input Action system at https://create.roblox.com/docs/input/input-action-system for more info.
]]
function InputUtility.RegisterInputContext(contextName: string): InputContext
    local context = Instance.new("InputContext")
    context.Name = contextName
    context.Parent = InputContextFolder
    return context
end

--[[
    Registers a new input action to the given input context with the specified bindings and action type.
    The action will be triggered when any of the specified bindings are activated by the player.
    See the Input Action system at https://create.roblox.com/docs/input/input-action-system for more info.
]]
function InputUtility.RegisterActionToContext(inputContext: InputContext, actionName: string, actionBindings: ActionBindings, actionType: Enum.InputActionType?): InputAction
    local action = Instance.new("InputAction", inputContext)
    action.Name = actionName
    action.Type = actionType or Enum.InputActionType.Bool

    for inputType, binding in actionBindings do
        local inputBinding = Instance.new("InputBinding", action)
        inputBinding.Name = inputType.Name
        
		if binding.KeyCode then
            inputBinding.KeyCode = binding.KeyCode
        elseif binding.UIButton then
            inputBinding.UIButton = binding.UIButton
        end

        inputBinding.PrimaryModifier = binding.PrimaryModifier or Enum.KeyCode.Unknown
        inputBinding.SecondaryModifier = binding.SecondaryModifier or Enum.KeyCode.Unknown
    end

    return action
end

return InputUtility