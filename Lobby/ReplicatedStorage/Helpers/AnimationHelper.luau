--!strict
-- LOCATION: ReplicatedStorage/Helpers/AnimationHelper
--[[
	Helper for loading and playing animations on models.
	Animations must be organized in groups under ReplicatedStorage/Configuration/AnimationGroups.

	Usage: 1. Load an animation group onto a model using AnimationHelper:LoadAnimations(model, groupName)
		   2. Play an animation from that group using AnimationHelper:PlayAnimation(model, animationName)
		   3. Stop an animation using AnimationHelper:StopAnimation(model, animationName) or AnimationHelper:StopAllAnimations(model)
		   4. Check if an animation is playing using AnimationHelper:IsAnimationPlaying(model, animationName)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimationGroups = ReplicatedStorage:WaitForChild("Configuration"):WaitForChild("AnimationGroups")

local animationTracks: { [Model]: { [string]: AnimationTrack } } = {}
local AnimationHelper = {}
AnimationHelper.LOOPED_ATTRIBUTE = "Looped"

type AnimationHelper = typeof(AnimationHelper)

local function getAnimator(Model: Model): Animator?
	local AnimatorParent: (Humanoid | AnimationController)?
	local Animator: Animator?

	local Humanoid = Model:FindFirstChildOfClass("Humanoid")
	if Humanoid then
		AnimatorParent = Humanoid
	else
		AnimatorParent = Model:FindFirstChildOfClass("AnimationController")
	end

	if not AnimatorParent then
		warn(`[AnimationHelper] Couldn't find Animator; missing AnimationTrack or Humanoid!`)
		return nil
	end

	Animator = AnimatorParent:FindFirstChildOfClass("Animator")

	if not Animator then
		warn(`[AnimationHelper] Couldn't find Animator; missing in {AnimatorParent}!`)
	end
	
	return Animator
end

function AnimationHelper:LoadAnimations(Model: Model, group: string)
	local Animator = getAnimator(Model)
	if not Animator then
		warn(`[AnimationHelper] Failed to load animations!`)
		return
	end
	
	local groupAnimations = AnimationGroups:FindFirstChild(group)
	if not groupAnimations then
		warn(`[AnimationHelper] Failed to load animations; invalid Animation Group {group}!`)
		return
	end
	
	local tracks: { [string]: AnimationTrack } = {}
	for _, animation in groupAnimations:GetChildren() do
		if not animation:IsA("Animation") then
			continue
		end
		
		local success, track = pcall(Animator.LoadAnimation, Animator, animation)
		if not success then
			warn(`[AnimationHelper] Failed to load animation {animation.Name}; {track}`)
			continue
		end

		track.Looped = animation:GetAttribute(AnimationHelper.LOOPED_ATTRIBUTE) :: boolean? or false
		
		if tracks[animation.Name] then
			warn(`[AnimationHelper] Animation {animation.Name} is already loaded; overwriting! This can lead to unexpected behavior.`)
		end

		tracks[animation.Name] = track
	end
	
	Model.Destroying:Once(function()
		animationTracks[Model] = nil
	end)
	
	animationTracks[Model] = tracks
end

function AnimationHelper:IsAnimationPlaying(Model: Model, animationName: string): boolean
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

function AnimationHelper:PlayAnimation(Model: Model, animationName: string, override: boolean?)
	local modelTracks = animationTracks[Model]
	if not modelTracks then
		return
	end
	
	local animationTrack = modelTracks[animationName]
	if not animationTrack then
		warn(`[AnimationHelper] Failed to play animation {animationName}; not found in loaded animation group!`)
		return
	end

	if self:IsAnimationPlaying(Model, animationName) then
		if override then
			animationTrack:Stop()
		else
			return
		end
	end
	
	animationTrack:Play(0.1)
end

function AnimationHelper:StopAnimation(Model: Model, animationName: string)
	local modelTracks = animationTracks[Model]
	if not modelTracks then
		return
	end

	local animationTrack = modelTracks[animationName]
	if not animationTrack then
		warn(`[AnimationHelper] Failed to stop animation {animationName}; not found in loaded animation group!`)
		return
	end
	
	if not animationTrack.IsPlaying then
		return
	end
	
	animationTrack:Stop(0.1)
end

function AnimationHelper:StopAllAnimations(Model: Model)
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