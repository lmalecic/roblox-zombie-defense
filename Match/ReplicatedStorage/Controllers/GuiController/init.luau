--!strict
-- LOCATION: ReplicatedStorage/Controllers/GuiController
--[[
	Controller responsible for managing the Main GUI, including the view transitions and button animations.
]]

local Notifications = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Notifications"))

local Animations = require(script:WaitForChild("Animations"))

type MainGui = typeof(game.StarterGui.MainGui)

type GuiController = {
	currentView: string?,
	MainGui: MainGui,
	Views: Frame,
	
	Constants: {
		BUTTON_PRESSED: string,
	},
	
	GetView: (self: GuiController, viewId: string) -> Frame?,
	GetCurrentView: (self: GuiController) -> string?,
	SetCurrentView: (self: GuiController, viewId: string?) -> (),
	SetUpButton: (self: GuiController, Button: GuiButton, AnimationTarget: GuiObject?, onClick: () -> ()?) -> (),
	Appear: (self: GuiController, Object: Instance, skipAnimation: boolean?) -> (),
	Disappear: (self: GuiController, Object: Instance, skipAnimation: boolean?) -> (),

	Init: (self: GuiController) -> (),
	Start: (self: GuiController) -> (),
}

local GuiController: GuiController = {} :: GuiController
GuiController.Constants = {
	BUTTON_PRESSED = "GuiController.ButtonPressed",
}

function GuiController:Init()
	self.MainGui = (game:GetService("Players").LocalPlayer :: Player):WaitForChild("PlayerGui"):WaitForChild("MainGui") :: MainGui
	self.Views = self.MainGui:WaitForChild("Views")
	Notifications.Client.Initialize(self.MainGui:WaitForChild("HUD"):WaitForChild("Notifications"))
end

function GuiController:GetView(viewId: string): Frame?
	local View = self.Views:FindFirstChild(viewId) :: Frame?
	if not View then
		warn(`[{script.Name}] No view found for id: {viewId}!`)
	end

	return View
end

function GuiController:GetCurrentView(): string?
	return self.currentView
end

function GuiController:SetCurrentView(viewId: string?): ()
	if self.currentView == viewId then
		return
	end
	
	if not self.currentView then
		local View = if viewId then self:GetView(viewId) else nil
		if View then
			Animations.View:Open(View)
		end
	elseif self.currentView ~= viewId then
		local currentView = self:GetView(self.currentView)
		if currentView then
			Animations.View:Close(currentView, viewId ~= nil)
		end

		local View = if viewId then self:GetView(viewId) else nil
		if View then
			Animations.View:Open(View)
		end
	end
	
	self.currentView = viewId
end

--[[
	Sets up button animations for a given button.
	Optional animation target can be supplied if the button is not the instance that should be animated (e.g. TextButton with an ImageLabel child that should be animated instead).
	Optional onClick method can be supplied for auto click cooldown handling.
]]
function GuiController:SetUpButton(Button: GuiButton, AnimationTarget: GuiObject?, onClick: () -> ()?)
	local isHovering = false
	
	Button:GetAttributeChangedSignal(self.Constants.BUTTON_PRESSED):Connect(function()
		local isPressed = Button:GetAttribute(self.Constants.BUTTON_PRESSED)
		if isPressed then
			Animations.Button.MouseButton1Down(AnimationTarget or Button)
		else
			Animations.Button.MouseButton1Up(AnimationTarget or Button, isHovering)
		end
	end)

	Button.MouseEnter:Connect(function()
		isHovering = true
		Animations.Button.MouseEnter(AnimationTarget or Button)
	end)
	
	Button.MouseLeave:Connect(function()
		isHovering = false
		Animations.Button.MouseLeave(AnimationTarget or Button)
	end)
	
	Button.MouseButton1Down:Connect(function()
		-- Animations.Button.MouseButton1Down(AnimationTarget or Button)
		Button:SetAttribute(self.Constants.BUTTON_PRESSED, true)
	end)
	
	Button.MouseButton1Up:Connect(function()
		-- Animations.Button.MouseButton1Up(AnimationTarget or Button, isHovering)
		Button:SetAttribute(self.Constants.BUTTON_PRESSED, false)
	end)

	if onClick then
		local cooldown = false
		Button.MouseButton1Click:Connect(function()
			if cooldown then
				return
			end
			
			cooldown = true
			task.delay(.2, function()
				cooldown = false
			end)
			
			onClick()
		end)
	end
end

function GuiController:Appear(Object: Instance, skipAnimation: boolean?)
	assert(Animations.Appear[Object.ClassName], `No Appear support for objects of class {Object.ClassName} yet! :(`)

	if Object:GetAttribute("_appeared") then
		return
	end

	Object:SetAttribute("_appeared", true)
	Animations.Appear[Object.ClassName](Animations.Appear, Object, skipAnimation)
end

function GuiController:Disappear(Object: Instance, skipAnimation: boolean?)
	assert(
		Animations.Disappear[Object.ClassName],
		`No Disappear support for objects of class {Object.ClassName} yet! :(`
	)

	if Object:GetAttribute("_appeared") == false then
		return
	end

	Object:SetAttribute("_appeared", false)
	Animations.Disappear[Object.ClassName](Animations.Disappear, Object, skipAnimation)
end

return GuiController