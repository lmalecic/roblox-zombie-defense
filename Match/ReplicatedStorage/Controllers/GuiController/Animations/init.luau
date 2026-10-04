--!strict
-- LOCATION: ReplicatedStorage/Controllers/GuiController/Animations
--[[
	Animation definitions for GuiController.
	Each animation should be defined as a function that takes in the object to animate and any relevant parameters, and applies the appropriate tween or property changes to achieve the desired effect.
	The animations are organized into categories (e.g. View, Appear, Disappear, Button) for better structure and readability.
	The style may be changed by modifying the Style module, which contains configuration for tween durations, easing styles, and any other relevant parameters for the animations.
	You may also if you wish, replace the require to your desired style module, as long as it returns a table with the expected structure and values.
]]

local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Blur = Lighting:WaitForChild("UIBlur")
local DepthOfField = Lighting:WaitForChild("DepthOfField")
local Camera = workspace.Camera

local Style = require(script.Style)

type ThemeFunction = (self: any, Object: Instance, ...any) -> ()

local originalScales: { [Instance]: number } = {}

local function getOriginalProperty(Object: Instance, property: string)
	return Object:GetAttribute(`_ORIGINAL_{property}`)
end

local function setOriginalPropertiesForGoal(Object: Instance, Goal: { [string]: any })
	for property, _ in Goal do
		if Object:GetAttribute(`_ORIGINAL_{property}`) then
			continue
		end

		Object:SetAttribute(`_ORIGINAL_{property}`, (Object :: any)[property])
	end
end

local function getScale(Object: GuiObject): UIScale
	local scale: UIScale = Object:FindFirstChildOfClass("UIScale") :: UIScale
	if not scale then
		scale = Instance.new("UIScale", Object)
	end

	if not originalScales[Object] then
		originalScales[Object] = scale.Scale
		Object.Destroying:Once(function()
			originalScales[Object] = nil
		end)
	end

	return scale
end

local function applyGoalInstantly(Object: Instance, Goal: { [string]: any })
	for prop, val in Goal do
		if not (Object :: any)[prop] or typeof((Object :: any)[prop]) == "Instance" then
			continue
		end
		
		local success, errorMsg = pcall(function()
			(Object :: any)[prop] = val
			return true
		end)
		
		if not success then
			warn(`[{script.Name}] Failed to apply {Object} property {prop}:`, errorMsg)
		end
	end
end

local function applyToDescendantsByClassName(Theme: { [string]: ThemeFunction }, Object: GuiBase, ...)
	for _, desc in Object:GetDescendants() do
		if not Theme[desc.ClassName] then
			continue
		end

		Theme[desc.ClassName](Theme, desc, ...)
	end
end

return {
	View = {
		Open = function(self: any, Object: GuiObject, skip: boolean?)
			if Object:GetAttribute("_closed") == nil then
				self:Close(Object, true)
			end
			
			local Scale = getScale(Object)
			local scaleGoal = {
				Scale = getOriginalProperty(Scale, "Scale") or 1,
			}

			local originalPosition = getOriginalProperty(Object, "Position")
			local objectGoal = {
				Position = originalPosition or UDim2.fromScale(.5, .5)
			}

			if skip then
				applyGoalInstantly(Scale, scaleGoal)
				applyGoalInstantly(Object, objectGoal)
				Object.Visible = true
				return
			end

			local scaleTween = TweenService:Create(Scale, Style.View.Open.TweenInfo, scaleGoal)
			local objectTween = TweenService:Create(Object, Style.View.Open.TweenInfo, objectGoal)
			
			Object.Visible = true
			
			scaleTween:Play()
			objectTween:Play()
		end,

		Close = function(self: any, Object: GuiObject, skip: boolean?)
			local Scale = getScale(Object)
			local scaleGoal = {
				Scale = Scale.Scale * Style.View.Close.Scale,
			}
			setOriginalPropertiesForGoal(Scale, scaleGoal)

			local objectGoal = {
				Position = Object.Position + Style.View.Close.PositionOffset,
			}
			setOriginalPropertiesForGoal(Object, objectGoal)
			
			Object:SetAttribute("_closed", true)

			if skip then
				applyGoalInstantly(Scale, scaleGoal)
				applyGoalInstantly(Object, objectGoal)
				Object.Visible = false
				return
			end

			local scaleTween = TweenService:Create(Scale, Style.View.Close.TweenInfo, scaleGoal)
			local objectTween = TweenService:Create(Object, Style.View.Close.TweenInfo, objectGoal)

			scaleTween:Play()
			objectTween:Play()

			task.delay(Style.View.Close.TweenInfo.Time * .29, function()
				if Object:GetAttribute("_closed") then
					Object:SetAttribute("_closed", false)
					Object.Visible = false
				end
			end)
		end,
	},

	Appear = {
		BillboardGui = function(self: any, Object: BillboardGui, skip: boolean?)
			local Goal = { StudsOffsetWorldSpace = getOriginalProperty(Object, "StudsOffsetWorldSpace") }
			task.spawn(applyToDescendantsByClassName, self, Object, skip)

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end
			
			TweenService:Create(Object, Style.Appear.TweenInfo, Goal):Play()
		end,

		ImageLabel = function(self: any, Object: ImageLabel, skip: boolean?)
			local Goal = { ImageTransparency = getOriginalProperty(Object, "ImageTransparency") }

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end

			TweenService:Create(Object, Style.Appear.TweenInfo, Goal):Play()
		end,

		TextLabel = function(self: any, Object: TextLabel, skip: boolean?)
			local Goal = { TextTransparency = getOriginalProperty(Object, "TextTransparency") }

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end

			TweenService:Create(Object, Style.Appear.TweenInfo, Goal):Play()
		end,

		UIStroke = function(self: any, Object: UIStroke, skip: boolean?)
			local Goal = { Transparency = getOriginalProperty(Object, "Transparency") }

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end

			TweenService:Create(Object, Style.Appear.TweenInfo, Goal):Play()
		end,
	},

	Disappear = {
		BillboardGui = function(self: any, Object: BillboardGui, skip: boolean?)
			local Goal = { StudsOffsetWorldSpace = Style.Disappear.BillboardGuiOffset }
			setOriginalPropertiesForGoal(Object, Goal)
			task.spawn(applyToDescendantsByClassName, self, Object, skip)

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end

			TweenService:Create(Object, Style.Disappear.TweenInfo, Goal):Play()
		end,

		ImageLabel = function(self: any, Object: ImageLabel, skip: boolean?)
			local Goal = { ImageTransparency = 1 }
			setOriginalPropertiesForGoal(Object, Goal)

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end

			TweenService:Create(Object, Style.Disappear.TweenInfo, Goal):Play()
		end,

		TextLabel = function(self: any, Object: TextLabel, skip: boolean?)
			local Goal = { TextTransparency = 1 }
			setOriginalPropertiesForGoal(Object, Goal)

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end

			TweenService:Create(Object, Style.Disappear.TweenInfo, Goal):Play()
		end,

		UIStroke = function(self: any, Object: UIStroke, skip: boolean?)
			local Goal = { Transparency = 1 }
			setOriginalPropertiesForGoal(Object, Goal)

			if skip then
				applyGoalInstantly(Object, Goal)
				return
			end

			TweenService:Create(Object, Style.Disappear.TweenInfo, Goal):Play()
		end,
	},

	Button = {
		MouseEnter = function(Object: GuiObject)
			TweenService:Create(getScale(Object), Style.Button.MouseEnter.TweenInfo, {
				Scale = (originalScales[Object] or 1) + Style.Button.MouseEnter.ScaleOffset
			}):Play()
		end,
		
		MouseLeave = function(Object: GuiObject)
			TweenService:Create(getScale(Object), Style.Button.MouseLeave.TweenInfo, {
				Scale = originalScales[Object] or 1
			}):Play()
		end,
		
		MouseButton1Down = function(Object: GuiObject)
			TweenService:Create(getScale(Object), Style.Button.MouseButton1Down.TweenInfo, {
				Scale = (originalScales[Object] or 1) - Style.Button.MouseButton1Down.ScaleOffset
			}):Play()
		end,
		
		MouseButton1Up = function(Object: GuiObject, isHovering: boolean)
			if isHovering then
				TweenService:Create(getScale(Object), Style.Button.MouseButton1Up.TweenInfo, {
					Scale = (originalScales[Object] or 1) + Style.Button.MouseEnter.ScaleOffset
				}):Play()
			else
				TweenService:Create(getScale(Object), Style.Button.MouseButton1Up.TweenInfo, {
					Scale = originalScales[Object] or 1
				}):Play()
			end
		end,
	},
}
