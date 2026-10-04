--!strict
-- LOCATION: ReplicatedStorage/Constants/MobConstants
return {
    TAG = "MobComponent",

    Attributes = {
        UUID = "Uuid",
        HEALTH = "Health",
        MAX_HEALTH = "MaxHealth",
        DAMAGE = "Damage",
        WALK_SPEED = "WalkSpeed",
        STATE = "State",
        MOB_ID = "MobId",
        DAMAGED_BY = "DamagedBy",
        ATTACK_COOLDOWN = "AttackCooldown",
    },

    AttributeValues = {
        State = {
            IDLE = "Idle",
            WALKING = "Walking",
            ATTACKING = "Attacking",
        },
    },

    ActorTopics = {
        MOB_TARGET_CHANGED = "MobTargetChanged",
        MOB_SPAWNED = "MobSpawned",
        MOB_DESTROYED = "MobDestroyed",
    },

    Animations = {
        IDLE = "Idle",
        WALK = "Walk",
        ATTACK = "Attack",
    },
    
    BIND_TO_SIMULATION_PRIORITY = 1998,
    MOB_DEATH_FALLTHROUGH_TIME = 3,
    MOB_DEATH_DESPAWN_TIME = 5,

    DEATH_SOUND_NAME = "DeathSound",
    DESTROY_PART_NAME = "MobDestroy",
    HUD_DISAPPEAR_TIME_AFTER_DAMAGE = 3,
}