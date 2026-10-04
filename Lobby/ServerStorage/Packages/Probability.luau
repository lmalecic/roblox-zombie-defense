--!strict
-- LOCATION: ServerStorage/Packages/Probability
--[[
	[Probability] v1.0
	A generic probability-based item roller with optional rarity-based weighting and no-consecutive-rolls support.

	USAGE:
	```lua
	local Probability = require(pathToProbability)
	local items = {
		-- Rarity field is required when using rarity-based rolls
		{ Name = "Item1", Rarity = "Common" },
		{ Name = "Item2", Rarity = "Rare" },
		{ Name = "Item3", Rarity = "Common" },
	}

	-- Create a new Probability object with the initial items pool
	local rng = Probability.new(items)

	-- Optional: set rarity weights (items must have Rarity field if using this)
	-- This enables rarity-based rolling
	rng:SetRarityConfig({
		Common = 80,
		Rare = 20,
	})

	-- Optional: allow same item to be rolled consecutively
	rng.AllowConsecutiveRolls = true

	local rolledItem = rng:Roll()

	-- Add or remove items dynamically
	rng:AddItem({ Name = "Item4", Rarity = "Uncommon" })
	rng:RemoveItem(rolledItem) -- keep in mind the parameter must be a reference to an existing item in the pool

	-- Optional: set guaranteed item rarity every N seconds
	-- Only works when rarity config is set, otherwise errors
	rng:SetGuaranteedItemRarity("Rare", 300) -- guarantee a "Rare" item every 5 minutes

	-- Optional: set luck multiplier to increase chances of rolling rarer items
	rng:SetLuckMultiplier(1.5) -- 50% luck boost to rare items
	```
]]
local Probability = {}
Probability.__index = Probability

type GuaranteedRarityData = {
	interval: number,
	nextGuaranteedTime: number,
}

type RarityTier = { rarity: string, baseWeight: number }
type self<T> = {
	AllowConsecutiveRolls: boolean?,
	LuckMultiplier: number,

	itemsPool: { T },
	itemsByRarity: { [string]: { T } }?,
	rarityConfig: { [string]: number }?,
	rarityTierMap: { [string]: number }?, -- Precomputed tier indices
	maxRarityTier: number?, -- Maximum tier index (for scaling)
	useWeightConfig: boolean?,

	previousRoll: T?,
	guaranteedRarities: { [string]: GuaranteedRarityData },
}

export type Probability<T> = self<T> & {
	SetRarityConfig: (self: Probability<T>, rarityConfig: { [string]: number }?) -> (),
	SetWeightConfig: (self: Probability<T>, enabled: boolean) -> (),
	SetLuckMultiplier: (self: Probability<T>, multiplier: number) -> (),
	AddItem: (self: Probability<T>, item: T) -> (),
	RemoveItem: (self: Probability<T>, item: T) -> (),
	Roll: (self: Probability<T>) -> T?,
	SetGuaranteedItemRarity: (self: Probability<T>, rarity: string, interval: number?) -> (),
	GetNextGuaranteedItemRarityTime: (self: Probability<T>, rarity: string) -> number?,
	DebugWeights: (self: Probability<T>) -> (),
}
local RNG = Random.new()

function Probability.new<T>(itemsPool: { T }): Probability<T>
	local self: self<T> = setmetatable({} :: self<T>, Probability)
	self.itemsPool = itemsPool
	self.guaranteedRarities = {}
	self.LuckMultiplier = 1
	return self :: Probability<T>
end

function Probability.SetRarityConfig<T>(self: Probability<T>, rarityConfig: { [string]: number }?)
	self.rarityConfig = rarityConfig

	if rarityConfig == nil then
		self.itemsByRarity = nil
		self.rarityTierMap = nil
		self.maxRarityTier = nil
		return
	end

	-- Assert every item has a Rarity field when enabling rarity-based rolls
	for i, item in self.itemsPool do
		assert(
			(item :: any).Rarity ~= nil,
			("[Probability] Item at index %d missing Rarity while rarity config is set"):format(i)
		)
	end

	local itemsByRarity: { [string]: { T } } = {}

	for _, item in self.itemsPool do
		local itemRarity = (item :: any).Rarity :: string
		if not itemsByRarity[itemRarity] then
			itemsByRarity[itemRarity] = {}
		end

		table.insert(itemsByRarity[itemRarity], item)
	end

	self.itemsByRarity = itemsByRarity

	-- Precompute rarity tiers (lower weight = better/rarer)
	local rarityTiers: { RarityTier } = {}
	for rarity, weight in rarityConfig do
		table.insert(rarityTiers, { rarity = rarity, baseWeight = weight })
	end
	table.sort(rarityTiers, function(a: RarityTier, b: RarityTier)
		return a.baseWeight < b.baseWeight -- Lower weight = better tier
	end)

	-- Create a map of rarity -> tier index (0-based, where 0 is best)
	local rarityTierMap: { [string]: number } = {}
	for i, entry in rarityTiers do
		rarityTierMap[entry.rarity] = i - 1 -- 0-based index
	end

	self.rarityTierMap = rarityTierMap
	self.maxRarityTier = #rarityTiers - 1
end

function Probability.SetWeightConfig<T>(self: Probability<T>, enabled: boolean)
	self.useWeightConfig = enabled

	if enabled then
		-- Assert every item has a Weight field when enabling weight-based rolls
		for i, item in self.itemsPool do
			local weight = (item :: any).Weight
			assert(
				weight ~= nil and type(weight) == "number" and weight > 0,
				`[Probability] Item at index {i} missing or invalid Weight while weight config is enabled!`
			)
		end
	end
end

function Probability.SetLuckMultiplier<T>(self: Probability<T>, multiplier: number)
	assert(multiplier > 0, "[Probability] Luck multiplier must be greater than 0")
	self.LuckMultiplier = multiplier
end

function Probability.AddItem<T>(self: Probability<T>, item: T)
	table.insert(self.itemsPool, item)

	-- Assert added item has Rarity when rarity-based rolls are enabled
	if self.rarityConfig then
		assert((item :: any).Rarity ~= nil, "[Probability] Added item missing Rarity while rarity config is set")
	end

	-- Keep itemsByRarity in sync when a rarity config exists
	if self.itemsByRarity and self.rarityConfig then
		local r = (item :: any).Rarity :: string
		if not self.itemsByRarity[r] then
			self.itemsByRarity[r] = {}
		end

		table.insert(self.itemsByRarity[r], item)
	end
end

function Probability.RemoveItem<T>(self: Probability<T>, item: T)
	-- Assert removed item has Rarity when rarity-based rolls are enabled
	if self.rarityConfig then
		assert((item :: any).Rarity ~= nil, "[Probability] Removed item missing Rarity while rarity config is set")
	end

	-- remove from itemsPool (first match)
	local poolIndex = table.find(self.itemsPool, item)
	if poolIndex then
		table.remove(self.itemsPool, poolIndex)
	end

	-- remove from itemsByRarity if present
	if self.itemsByRarity then
		local r = (item :: any).Rarity :: string
		local list = self.itemsByRarity[r]
		if list then
			local listIndex = table.find(list, item)
			if listIndex then
				table.remove(list, listIndex)
			end
			-- if list becomes empty, keep it as empty table (consumer may expect key)
		end
	end

	-- remove from previousRoll
	if self.previousRoll == item :: T? then
		self.previousRoll = nil
	end
end

function Probability.SetGuaranteedItemRarity<T>(self: Probability<T>, rarity: string, interval: number?)
	assert(self.rarityConfig ~= nil, "[Probability] Cannot set guaranteed item rarity without a rarity config")
	assert(self.rarityConfig[rarity] ~= nil, ("[Probability] Rarity '%s' not found in rarity config"):format(rarity))

	if interval == nil then
		-- Remove the guarantee
		self.guaranteedRarities[rarity] = nil
	else
		-- Set the guarantee
		self.guaranteedRarities[rarity] = {
			interval = interval,
			nextGuaranteedTime = tick() + interval,
		}
	end
end

function Probability.GetNextGuaranteedItemRarityTime<T>(self: Probability<T>, rarity: string): number?
	local data = self.guaranteedRarities[rarity]
	if not data then
		return nil
	end

	local timeRemaining = data.nextGuaranteedTime - tick()
	return math.max(0, timeRemaining)
end

function Probability.Roll<T>(self: Probability<T>): T?
	local rolledItem: T? = (function()
		if not self.itemsPool or #self.itemsPool == 0 then
			return nil
		end

		-- If we have rarity configuration and items grouped by rarity, do a two-step roll
		if self.itemsByRarity and self.rarityConfig then
			-- Check for guaranteed rarities first
			local currentTime = tick()
			for rarity, data in self.guaranteedRarities do
				if currentTime >= data.nextGuaranteedTime then
					-- This rarity is guaranteed on this roll
					local items = self.itemsByRarity[rarity]
					if items and #items > 0 then
						-- Schedule the next guaranteed roll
						data.nextGuaranteedTime = currentTime + data.interval

						-- Select a random item from this rarity
						local idx = RNG:NextInteger(1, #items)
						return items[idx]
					end
				end
			end

			-- No guaranteed rarity triggered, proceed with normal weighted roll
			-- build a list of valid rarities (those with items) and their weights
			local entries: { { rarity: string, weight: number, items: { T } } } = {}
			local totalWeight = 0
			local luckMultiplier = self.LuckMultiplier or 1

			for rarity, weight in self.rarityConfig do
				local items = self.itemsByRarity[rarity]
				if items and #items > 0 and weight and weight > 0 then
					local adjustedWeight = weight

					-- Apply luck multiplier scaling based on rarity tier
					-- Rarest item (tier 0) gets full multiplier, others get progressively less
					if luckMultiplier > 1 and self.rarityTierMap and self.rarityTierMap[rarity] then
						local tier = self.rarityTierMap[rarity]
						local maxTier = self.maxRarityTier or 0

						if tier == 0 then
							-- Rarest item: multiply weight directly by luck multiplier
							adjustedWeight = weight * luckMultiplier
						elseif maxTier > 0 then
							-- Other items: interpolate between 1x and luckMultiplier
							-- Items closer to rare get more boost, common items get less
							local scaleFactor = 1 - (tier / maxTier)
							local effectiveMultiplier = 1 + (luckMultiplier - 1) * scaleFactor
							adjustedWeight = weight * effectiveMultiplier
						end
					end

					table.insert(entries, { rarity = rarity, weight = adjustedWeight, items = items })
					totalWeight = totalWeight + adjustedWeight
				end
			end

			-- Fallback to flat pool if no valid rarity entries
			if totalWeight <= 0 or #entries == 0 then
				-- fallback to flat itemsPool roll below
			else
				local pick = RNG:NextNumber() * totalWeight
				local cumulative = 0
				for _, entry in entries do
					cumulative = cumulative + entry.weight
					if pick <= cumulative then
						local items = entry.items
						local idx = RNG:NextInteger(1, #items)
						return items[idx]
					end
				end
				-- defensive: if rounding issues occur, pick last entry
				local last = entries[#entries]
				local items = last and last.items
				if items and #items > 0 then
					return items[RNG:NextInteger(1, #items)]
				end
			end
		end

		-- Weight-based roll from itemsPool
		if self.useWeightConfig then
			-- Calculate total weight
			local totalWeight = 0
			for _, item in self.itemsPool do
				totalWeight = totalWeight + (item :: any).Weight
			end

			-- Pick a random value within the total weight
			local pick = RNG:NextInteger(1, totalWeight)
			local cumulative = 0

			-- Find the item that matches the pick
			for _, item in self.itemsPool do
				cumulative = cumulative + (item :: any).Weight
				if pick <= cumulative then
					return item
				end
			end

			return nil
		end

		-- Flat roll from itemsPool
		return self.itemsPool[RNG:NextInteger(1, #self.itemsPool)]
	end)()

	if #self.itemsPool > 1 and not self.AllowConsecutiveRolls then
		if self.previousRoll then
			self:AddItem(self.previousRoll)
		end

		if rolledItem then
			self:RemoveItem(rolledItem)
		end

		self.previousRoll = rolledItem
	end

	if rolledItem == nil then
		-- Shouldn't happen if everything is set up correctly
		warn("[Probability] Rolled nil item!")
	end

	return rolledItem
end

function Probability.DebugWeights<T>(self: Probability<T>)
	print("=== Probability Debug ===")
	print("LuckMultiplier:", self.LuckMultiplier)
	print("maxRarityTier:", self.maxRarityTier)

	if self.rarityTierMap then
		print("rarityTierMap:")
		for rarity, tier in pairs(self.rarityTierMap) do
			print("  ", rarity, "-> tier", tier)
		end
	else
		print("rarityTierMap: nil")
	end

	if self.rarityConfig then
		print("\nAdjusted Weights:")
		local luckMultiplier = self.LuckMultiplier or 1
		local totalWeight = 0

		for rarity, weight in pairs(self.rarityConfig) do
			local adjustedWeight = weight

			if luckMultiplier > 1 and self.rarityTierMap and self.rarityTierMap[rarity] then
				local tier = self.rarityTierMap[rarity]
				local maxTier = self.maxRarityTier or 0

				if tier == 0 then
					adjustedWeight = weight * luckMultiplier
				elseif maxTier > 0 then
					local scaleFactor = 1 - (tier / maxTier)
					local effectiveMultiplier = 1 + (luckMultiplier - 1) * scaleFactor
					adjustedWeight = weight * effectiveMultiplier
				end
			end

			print(string.format("  %s: base=%.1f, adjusted=%.2f", rarity, weight, adjustedWeight))
			totalWeight = totalWeight + adjustedWeight
		end

		print("\nProbabilities:")
		for rarity, weight in pairs(self.rarityConfig) do
			local adjustedWeight = weight

			if luckMultiplier > 1 and self.rarityTierMap and self.rarityTierMap[rarity] then
				local tier = self.rarityTierMap[rarity]
				local maxTier = self.maxRarityTier or 0

				if tier == 0 then
					adjustedWeight = weight * luckMultiplier
				elseif maxTier > 0 then
					local scaleFactor = 1 - (tier / maxTier)
					local effectiveMultiplier = 1 + (luckMultiplier - 1) * scaleFactor
					adjustedWeight = weight * effectiveMultiplier
				end
			end

			print(string.format("  %s: %.2f%%", rarity, (adjustedWeight / totalWeight) * 100))
		end
	end
end

return Probability
