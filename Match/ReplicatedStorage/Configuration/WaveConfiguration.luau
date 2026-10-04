--!strict
-- LOCATION: ReplicatedStorage/Configuration/WaveConfiguration
--[[
    Wave configurations. You can set up waves and enemies spawned here.
    The Wave field indicates at what wave the wave config will be used, for example if you set Wave to 3, the wave config will be used starting from wave 3 until the next wave config is reached.
    If there are no more wave configs, the last wave config will be used for all remaining waves.
]]

return {
    {
        Wave = 1,
        Enemies = {
            {
                AssetId = "Noob", -- The asset id of the enemy to spawn
                BaseCount = 10, -- Base count of enemies to spawn, the actual count will be BaseCount * (1 + (CurrentWave - Wave - 1) * EnemyCountLinearMultiplierPerWave)
            }
        },
        EnemyCountLinearMultiplierPerWave = 0.2, -- The linear multplier applied to the enemy count per wave, for example if this is set to 0.2, at wave 5, the enemy count will be BaseCount * (1 + (5 - 1) * 0.2) = BaseCount * 1.8
        EnemySpawnInterval = 4, -- Time in seconds between enemy spawns
    },

    {
        Wave = 3,
        Enemies = {
            {
                AssetId = "Noob",
                BaseCount = 14,
            },

            {
                AssetId = "SpeedyNoob",
                BaseCount = 4,
            }
        },
        EnemySpawnInterval = 4,
    }
}