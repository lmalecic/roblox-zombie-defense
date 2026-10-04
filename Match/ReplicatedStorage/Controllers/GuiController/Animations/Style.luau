--!strict
-- LOCATION: ReplicatedStorage/Controllers/GuiController/Animations/Style
--[[
	Animation style definitions for Gui animations.
]]

return {
	View = {
		Close = {
			Scale = .98,
			PositionOffset = UDim2.fromOffset(0, 40),
			TweenInfo = TweenInfo.new(0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		},
		
		Open = {
			TweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		},
	},
	
	Appear = {
		TweenInfo = TweenInfo.new(.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	},
	
	Disappear = {
		BillboardGuiOffset = Vector3.new(0, -3, 0),
		TweenInfo = TweenInfo.new(.15, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
	},
	
	Button = {
		MouseEnter = {
			ScaleOffset = 0.075,
			TweenInfo = TweenInfo.new(.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
		},
		
		MouseLeave = {
			TweenInfo = TweenInfo.new(.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		},
		
		MouseButton1Down = {
			ScaleOffset = 0.075,
			TweenInfo = TweenInfo.new(.1, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		},
		
		MouseButton1Up = {
			TweenInfo = TweenInfo.new(.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		},
	}
}