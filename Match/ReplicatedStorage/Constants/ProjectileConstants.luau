--!strict
-- LOCATION: ReplicatedStorage/Constants/ProjectileConstants

export type Projectile = {
    Id: number,
    Owner: Player,
    Type: string,
    Damage: number,
    Range: number,
    Speed: number,
    Origin: Vector3,
    Direction: Vector3,
    SpawnTimestamp: number,
    DespawnTimestamp: number,
    Hit: boolean,
}

return {
    Events = {
        SPAWNED = "Projectiles.Spawned",
        DESTROYED = "Projectiles.Destroyed",
        -- HIT = "Projectiles.Hit",
    },

    ActorTopics = {
        PROJECTILE_SPAWNED = "ProjectileSpawned",
        PROJECTILE_DESTROYED = "ProjectileDestroyed",
    },

    OWN_PROJECTILES_FREQUENCY = Enum.StepFrequency.Hz60,
    OWN_PROJECTILES_PRIORITY = 2000,

    OTHERS_PROJECTILES_FREQUENCY = Enum.StepFrequency.Hz30,
    OTHERS_PROJECTILES_PRIORITY = 1000,

    PROJECTILES_FOLDER_NAME = "Projectiles",
}