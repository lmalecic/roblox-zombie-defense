--!strict
-- LOCATION: ServerScriptService/CollisionGroupsHandler
--[[
	Sets up collision groups and who can collide with them based on the configuration defined in CollisionGroupsConfig.
	Uses the CollisionGroups module from ReplicatedStorage/Constants so that there is a centralized definition of collision groups.
]]

local PhysicsService = game:GetService("PhysicsService")

local CollisionGroups = require(game:GetService("ReplicatedStorage").Constants.CollisionGroups)

local CollisionGroupsConfig = {
	Groups = {
		CollisionGroups.PLAYERS,
		CollisionGroups.TARGET_HITBOXES,
		CollisionGroups.HITBOXES,
		CollisionGroups.MOBS,
		CollisionGroups.PROJECTILES,
		CollisionGroups.MAP_WALL,
		CollisionGroups.DEAD_MOBS,
	},
	Collisions = {
		[CollisionGroups.PLAYERS] = {
			[CollisionGroups.PLAYERS] = false,
			[CollisionGroups.TARGET_HITBOXES] = false,
			[CollisionGroups.MAP_WALL] = true,
			Default = true,
		},
		[CollisionGroups.TARGET_HITBOXES] = {
			[CollisionGroups.PLAYERS] = false,
			[CollisionGroups.TARGET_HITBOXES] = true,
			[CollisionGroups.MOBS] = true,
			[CollisionGroups.MAP_WALL] = false,
			[CollisionGroups.DEAD_MOBS] = false,
			Default = false,
		},
		[CollisionGroups.HITBOXES] = {
			[CollisionGroups.HITBOXES] = true,
			[CollisionGroups.MOBS] = true,
			[CollisionGroups.PLAYERS] = false,
			[CollisionGroups.TARGET_HITBOXES] = false,
			[CollisionGroups.MAP_WALL] = false,
			[CollisionGroups.DEAD_MOBS] = false,
			Default = true,
		},
		[CollisionGroups.MOBS] = {
			[CollisionGroups.MOBS] = false,
			[CollisionGroups.HITBOXES] = true,
			[CollisionGroups.PLAYERS] = false,
			[CollisionGroups.TARGET_HITBOXES] = true,
			[CollisionGroups.MAP_WALL] = true,
			Default = true,
		},
		[CollisionGroups.PROJECTILES] = {
			[CollisionGroups.PLAYERS] = false,
			[CollisionGroups.PROJECTILES] = false,
			[CollisionGroups.MAP_WALL] = false,
			[CollisionGroups.DEAD_MOBS] = false,
			Default = true,
		},
		[CollisionGroups.MAP_WALL] = {
			[CollisionGroups.PLAYERS] = true,
			[CollisionGroups.MOBS] = true,
			Default = false
		},
		[CollisionGroups.DEAD_MOBS] = {
			[CollisionGroups.PLAYERS] = false,
			[CollisionGroups.MOBS] = false,
			[CollisionGroups.HITBOXES] = false,
			[CollisionGroups.TARGET_HITBOXES] = false,
			[CollisionGroups.PROJECTILES] = false,
			[CollisionGroups.MAP_WALL] = false,
			[CollisionGroups.DEAD_MOBS] = false,
			Default = true,
		}
	}
}

for _, collisionGroup in CollisionGroupsConfig.Groups do
	if not PhysicsService:IsCollisionGroupRegistered(collisionGroup) then
		PhysicsService:RegisterCollisionGroup(collisionGroup)
	end
end

for collisionGroup, collidesWith in CollisionGroupsConfig.Collisions do
	for otherGroup, canCollideWith in collidesWith do
		PhysicsService:CollisionGroupSetCollidable(collisionGroup, otherGroup, canCollideWith)
	end
end