--!strict
-- LOCATION: ReplicatedStorage/Configuration/RaritiesConfiguration
--[[
	Configuration for item rarities, including their display properties and drop chances.
]]

export type Rarity = {
	DisplayName: string?,
	Chance: number,
	Color: Color3 | ColorSequence,
	GuaranteedTimeInterval: number?,
}

local Rarities: { [string]: Rarity } = {
	Common = {
		Chance = 100,
		Color = Color3.fromRGB(186, 186, 186),
	},
	
	Uncommon = {
		Chance = 600,
		Color = Color3.fromRGB(102, 255, 55),
	},
	
	Rare = {
		Chance = 250,
		Color = Color3.fromRGB(24, 232, 255),
	},
	
	Epic = {
		Chance = 100,
		Color = Color3.fromRGB(217, 0, 255),
	},
	
	Legendary = {
		Chance = 25,
		Color = ColorSequence.new(Color3.fromRGB(255,225,0), Color3.fromRGB(255,106,0)),
		GuaranteedTimeInterval = 5,
	},
	
	Mythical = {
		Chance = 10,
		Color = Color3.fromRGB(255, 0, 0),
		GuaranteedTimeInterval = 120,
	},
	
	Godly = {
		Chance = 5,
		Color = Color3.fromRGB(255, 255, 0),
		GuaranteedTimeInterval = 240,
	},
}

export type RarityUpdateFn = (Gradient: UIGradient) -> ()

local RNG = Random.new()

local RaritiesConfiguration = {}
RaritiesConfiguration.RARITY_CONTROL_TAG = "RarityColorControl"
RaritiesConfiguration.RARITY_EFFECT_OFFSET = "RarityEffectOffset"
RaritiesConfiguration.RARITY = "Rarity"

local function getOffset(g: UIGradient): number
	local offset = g:GetAttribute(RaritiesConfiguration.RARITY_EFFECT_OFFSET) :: number?
	if not offset then
		offset = RNG:NextNumber()
		g:SetAttribute(RaritiesConfiguration.RARITY_EFFECT_OFFSET, offset)
	end
	
	return offset :: number
end

local rarityUpdateFuncs: { [string]: RarityUpdateFn } = {
	Mythical = function(g: UIGradient)
		local t = tick() * 1.1 + getOffset(g)

		-- Slightly offset the phase for a visible gradient difference
		local shine1 = math.sin(t * 3) * 0.5 + 0.5
		local shine2 = math.sin(t * 3 + 1.5) * 0.5 + 0.5

		local darkRed = Color3.fromRGB(211, 0, 0)
		local brightRed = Color3.fromRGB(255, 19, 19)

		local function addShine(color: Color3, strength: number)
			return Color3.new(
				color.R + (1 - color.R) * strength,
				color.G + (1 - color.G) * strength,
				color.B + (1 - color.B) * strength
			)
		end

		local color1 = addShine(darkRed, shine1 * 0.2)
		local color2 = addShine(brightRed, shine2 * 0.2)

		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color1),
			ColorSequenceKeypoint.new(1, color2),
		})
	end,
	
	Godly = function(g: UIGradient)
		local offset: number = getOffset(g)
		local h = tick() * 0.25 + offset
		local h1 = h % 1
		local h2 = (h + 0.25) % 1 -- wider gap gives nicer gradient

		-- Use lower saturation to keep purples / cyans bright
		local base1 = Color3.fromHSV(h1, 1, 1)
		local base2 = Color3.fromHSV(h2, 01, 1)

		-- Light-blend toward white for extra shine
		local function lighten(c: Color3, factor: number)
			return Color3.new(
				c.R + (1 - c.R) * factor,
				c.G + (1 - c.G) * factor,
				c.B + (1 - c.B) * factor
			)
		end

		local color1 = lighten(base1, 0.25)
		local color2 = lighten(base2, 0.25)

		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color1),
			ColorSequenceKeypoint.new(1, color2),
		})

		-- Add slow rotation
		g.Rotation = (tick() * 20 + offset * 360) % 360
	end,
}

function RaritiesConfiguration.GetUpdateFunc(rarity: string): RarityUpdateFn?
	return rarityUpdateFuncs[rarity]
end

function RaritiesConfiguration.GetAll(): { [string]: Rarity }
	return Rarities
end

function RaritiesConfiguration.Get(rarity: string): Rarity?
	local rar = Rarities[rarity]
	if not rar then warn(`[{script.Name}] Failed to get rarity {rarity}; not found!`, debug.traceback("\n", 1)) end
	return rar
end

return RaritiesConfiguration