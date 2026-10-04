--!strict
-- LOCATION: ServerScriptService/CollisionGroupsHandler
--[[
	Sets up collision groups and who can collide with them based on the configuration defined in CollisionGroupsConfig.
	Uses the CollisionGroups module from ReplicatedStorage/Constants so that there is a centralized definition of collision groups.
]]

local PhysicsService = game:GetService("PhysicsService")

local CollisionGroups = require(game:GetService("ReplicatedStorage").Constants.CollisionGroups)

local CollisionGroupsConfig = {
	Groups = { CollisionGroups.PLAYERS },
	Collisions = {
		[CollisionGroups.PLAYERS] = {
			[CollisionGroups.PLAYERS] = false,
			Default = true,
		},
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