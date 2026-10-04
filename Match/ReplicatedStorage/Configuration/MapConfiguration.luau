--!strict
-- LOCATION: ReplicatedStorage/Configuration/MapConfiguration
--[[
	Configuration for the Maps in the game, this is where you can add new maps and set their properties such as difficulty, image and display name.
]]

export type Map = {
	Name: string, -- Custom name to display in UI, if not set the key from the table below will be used
	ImageId: string?, -- Image of the Map
}

return {
	{
		Name = "Tower",
		ImageId = "rbxassetid://85517364029556",
	},
} :: { Map }