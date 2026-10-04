--!strict
-- LOCATION: ReplicatedStorage/Helpers/AnimationHelper
--[[
	Helper for loading and playing animations on models.
	Animations must be organized in groups under ReplicatedStorage/Configuration/AnimationGroups.

	Usage: 1. Load an animation group onto a model using AnimationHelper:LoadAnimations(model, animations)
		   2. Play an animation from that group using AnimationHelper:PlayAnimation(model, animationName)
		   3. Stop an animation using AnimationHelper:StopAnimation(model, animationName) or AnimationHelper:StopAllAnimations(model)
		   4. Check if an animation is playing using AnimationHelper:IsAnimationPlaying(model, animationName)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local animationTracks: { [Model]: { [string]: AnimationTrack } } = {}
local AnimationHelper = {}
AnimationHelper.LOOPED_ATTRIBUTE = "Looped"

type AnimationHelper = typeof(AnimationHelper)

local function getAnimator(Model: Model): Animator?
	local AnimatorParent: (Humanoid | AnimationController)?

	local Humanoid = Model:FindFirstChildOfClass("Humanoid")
	if Humanoid then
		AnimatorParent = Humanoid
	else
		AnimatorParent = Model:FindFirstChildOfClass("AnimationController")
	end

	if not AnimatorParent then
		warn(`[{script.Name}] Couldn't find Animator; missing AnimationTrack or Humanoid!`)
		return nil
	end

	local Animator: Animator? = AnimatorParent:FindFirstChildOfClass("Animator")
	if not Animator then
		warn(`[{script.Name}] Couldn't find Animator; missing in {AnimatorParent}!`)
	end
	
	return Animator
end

function AnimationHelper.LoadAnimations(Model: Model, Animations: { Animation })
	local Animator = getAnimator(Model)
	if not Animator then
		warn(`[{script.Name}] Failed to load animations!`)
		return
	end
	
	local tracks: { [string]: AnimationTrack } = {}
	for _, animation in Animations do
		if not animation:IsA("Animation") then
			continue
		end
		
		local success, track = pcall(Animator.LoadAnimation, Animator, animation)
		if not success then
			warn(`[{script.Name}] Failed to load animation {animation.Name}; {track}`)
			continue
		end

		track.Looped = animation:GetAttribute(AnimationHelper.LOOPED_ATTRIBUTE) :: boolean? or false
		
		if tracks[animation.Name] then
			warn(`[{script.Name}] Animation {animation.Name} is already loaded; overwriting! This can lead to unexpected behavior.`)
		end

		tracks[animation.Name] = track
	end
	
	Model.Destroying:Once(function()
		animationTracks[Model] = nil
		for _, track in tracks do
			if track.IsPlaying then
				track:Stop()
			end
			track:Destroy()
		end
	end)
	
	animationTracks[Model] = tracks
end

function AnimationHelper.UnloadAnimations(Model: Model)
	local tracks = animationTracks[Model]
	if tracks == nil then
		return
	end

	for _, track in tracks do
		if track.IsPlaying then
			track:Stop()
		end
		track:Destroy()
	end

	if animationTracks[Model] == tracks then
		animationTracks[Model] = nil
	end
end

function AnimationHelper.IsAnimationPlaying(Model: Model, animationName: string): boolean
	local modelTracks = animationTracks[Model]
	if not modelTracks then
		return false
	end

	local animationTrack = modelTracks[animationName]
	if not animationTrack then
		return false
	end
	
	return animationTrack.IsPlaying
end

function AnimationHelper.PlayAnimation(Model: Model, animationName: string, override: boolean?)
	local modelTracks = animationTracks[Model]
	if not modelTracks then
		return
	end
	
	local animationTrack = modelTracks[animationName]
	if not animationTrack then
		warn(`[{script.Name}] Failed to play animation {animationName}; not found in loaded animation group!`)
		return
	end

	if AnimationHelper.IsAnimationPlaying(Model, animationName) then
		if override then
			animationTrack:Stop()
		else
			return
		end
	end
	
	animationTrack:Play(0.1)
end

function AnimationHelper.StopAnimation(Model: Model, animationName: string)
	local modelTracks = animationTracks[Model]
	if not modelTracks then
		return
	end

	local animationTrack = modelTracks[animationName]
	if not animationTrack then
		warn(`[{script.Name}] Failed to stop animation {animationName}; not found in loaded animation group!`)
		return
	end
	
	if not animationTrack.IsPlaying then
		return
	end
	
	animationTrack:Stop(0.1)
end

function AnimationHelper.StopAllAnimations(Model: Model)
	local modelTracks = animationTracks[Model]
	if not modelTracks then
		return
	end
	
	for _, animTrack in modelTracks do
		if animTrack.IsPlaying then
			animTrack:Stop(0.1)
		end
	end
end

return AnimationHelper