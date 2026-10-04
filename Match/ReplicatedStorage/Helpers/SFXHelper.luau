--!strict
-- LOCATION: ReplicatedStorage/Helpers/SFXHelper
--[[
	Helper for playing sound effects.
	Sounds must be parented to this module for it to work.
	Sound names should be unique, otherwise unexpected sounds may play.
]]

local sounds: { [string]: Sound } = {}

for _, desc in script:GetDescendants() do
	if desc:IsA("Sound") then
		if sounds[desc.Name] then
			warn(`[{script.Name}] Found duplicate sound name {desc.Name}! Sound names should be unique, otherwise unexpected sounds may play.`)
		end
		
		sounds[desc.Name] = desc
	end
end

local RNG = Random.new()

local SFXHelper = {}

function SFXHelper.GetSound(soundName: string): Sound?
	if not sounds[soundName] then
		warn(`[{script.Name}] Invalid sound {soundName}; not found!`, debug.traceback("\n"))
	end
	return sounds[soundName]
end

function SFXHelper.PlaySoundWithIncrementalPitch(soundName: string)
	
end

function SFXHelper.PlaySound(soundName: string)
	local sound = SFXHelper.GetSound(soundName)
	if not sound then
		return
	end
	
	sound:Play()
end

function SFXHelper.PlaySoundAt(object: Instance, soundName: string)
	local sound = SFXHelper.GetSound(soundName)
	if not sound then
		return
	end
	
	local clone = sound:Clone()
	clone.Parent = object
	clone.PlayOnRemove = true
	
	task.defer(clone.Destroy, clone)
end

function SFXHelper.PlayPitchedSoundAt(object: Instance, soundName: string, minPitch: number, maxPitch: number)
	local sound = SFXHelper.GetSound(soundName)
	if not sound then
		return
	end
	
	local clone = sound:Clone()
	clone.Parent = object
	clone.PlayOnRemove = true

	clone.PlaybackSpeed = RNG:NextNumber(minPitch, maxPitch)
	
	task.defer(clone.Destroy, clone)
end

--[[
	Clones the given sound and immediately destroys it, playing on remove.
]]
function SFXHelper.PlaySoundCloned(sound: Sound, parent: Instance)
	local clone = sound:Clone()
	clone.Parent = parent
	clone.PlayOnRemove = true
	clone:Destroy()
end

return SFXHelper