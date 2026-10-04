--!strict

export type FireRequestPayload = {
    Origin: Vector3,
    Direction: Vector3,
    Timestamp: number,
}

return {
    TAG = "WeaponTool",
    WEAPON_MODEL_NAME = "WeaponModel",
    Attributes = {
        DAMAGE = "Damage",
        FIRE_RATE = "FireRate",
        PROJECTILE = "Projectile",
        PROJECTILE_COUNT = "ProjectileCount",
        SPREAD_ANGLE = "SpreadAngle",
        MAX_RANGE = "MaxRange",
        PROJECTILE_SPEED = "ProjectileSpeed",
    },
    Events = {
        FIRE = "Fire",
    },
    Animations = {
        IDLE = "Idle",
        FIRE = "Fire",
    }
}