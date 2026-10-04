--!strict
-- LOCATION: ReplicatedStorage/Components/GuiControls/RarityColorControl
--[[
	A component that applies colors/gradients to tagged UI instances.
	Uses the RarityConfiguration to determine what colors/gradients to apply, and also supports dynamic gradient updates via the RarityUpdateFn.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loader"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local RaritiesConfiguration = require(ReplicatedStorage:WaitForChild("Configuration"):WaitForChild("RaritiesConfiguration"))

local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))

local Player = game:GetService("Players").LocalPlayer :: Player

type RarityColorInstance = TextLabel | ImageLabel

type RarityColorControlComponent = Types.Component<RarityColorInstance, {
	rarityUpdateFn: RaritiesConfiguration.RarityUpdateFn?,
	Gradient: UIGradient?,

	OnRarityChanged: (self: RarityColorControlComponent) -> (),
	StartHeartbeatUpdate: (self: RarityColorControlComponent) -> (),
	_heartbeatUpdate: ((self: RarityColorControlComponent, dt: number) -> ())?,
}>

local RarityColorControl = Component.new({
	Tag = RaritiesConfiguration.RARITY_CONTROL_TAG,
	Ancestors = { Player, workspace }
}) :: RarityColorControlComponent

function RarityColorControl:Construct()
	self.rarityUpdateFn = nil
	self.Gradient = nil
end

function RarityColorControl:Start()
	self:OnRarityChanged()
	self.Instance:GetAttributeChangedSignal(RaritiesConfiguration.RARITY):Connect(function()
		self:OnRarityChanged()
	end)
end

function RarityColorControl:StartHeartbeatUpdate()
	self._heartbeatUpdate = function(self, dt: number)
		if not self.Instance.Visible then
			return
		end
		
		local Gradient: UIGradient? = self.Gradient
		if not Gradient then
			return
		end
		
		local updateFn: RaritiesConfiguration.RarityUpdateFn? = self.rarityUpdateFn
		if not updateFn then
			return
		end
		
		updateFn(Gradient)
	end
end

function RarityColorControl:OnRarityChanged()
	local rarity = self.Instance:GetAttribute(RaritiesConfiguration.RARITY) :: string?
	
	if self.Gradient then
		self.Gradient:Destroy()
		self.Gradient = nil
	end
	
	if not rarity then
		self.rarityUpdateFn = nil
		return
	end
	
	self.rarityUpdateFn = RaritiesConfiguration.GetUpdateFunc(rarity)
	
	if self.rarityUpdateFn then
		self:StartHeartbeatUpdate()
	else
		self._heartbeatUpdate = nil
	end
	
	local Rarity = RaritiesConfiguration.Get(rarity)
	if Rarity then
		if self.Instance:IsA("TextLabel") then
			self.Instance.Text = Rarity.DisplayName or rarity
			self.Instance.TextColor3 = if self.rarityUpdateFn or typeof(Rarity.Color) == "ColorSequence" then Color3.new(1, 1, 1)
				else Rarity.Color
			
			if self.rarityUpdateFn then
				local Gradient = Instance.new("UIGradient")
				Gradient.Rotation = 90
				Gradient.Parent = self.Instance
				self.Gradient = Gradient
			elseif typeof(Rarity.Color) == "ColorSequence" then
				local Gradient = Instance.new("UIGradient")
				Gradient.Rotation = 90
				Gradient.Color = Rarity.Color
				Gradient.Parent = self.Instance
				self.Gradient = Gradient
			end
		end
	else
		if self.Instance:IsA("TextLabel") then
			self.Instance.Text = "[ERROR]"
			self.Instance.TextColor3 = Color3.new(1, 0, 0)
		end
	end
end

game:GetService("RunService").Heartbeat:Connect(function(dt: number)
	Loader.CallMethodOnAllSpawn(RarityColorControl:GetAll(), "_heartbeatUpdate", dt)
end)

return RarityColorControl