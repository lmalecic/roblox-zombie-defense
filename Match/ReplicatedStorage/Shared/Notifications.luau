--!strict
-- LOCATION: ReplicatedStorage/Shared/Notifications
--[[
    A plug'n'play notification manager for both client and server.
    Provides an interface for sending notifications to the player, and also handles displaying them in the UI.
    Also includes the style configuration for different types of notifications (Info, Success, Error) in the NotificationColors table, which can be easily extended to add more types or customize the existing ones.

    The client and server tables are separated and must be used appropriately, otherwise an error will be thrown.
    IMPORTANT: Before using the Client library, you must first initialize it by calling the Initialize function!
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local isServer = RunService:IsServer()
local isClient = RunService:IsClient()

local UIStyleConstants = require(ReplicatedStorage:WaitForChild("Constants"):WaitForChild("UIStyle"))

local Constants = {
	Types = {
		INFO = "Info",
		SUCCESS = "Success",
		ERROR = "Error"
	}
}

type NotificationType = string
type NotificationStyle = {
    TextColor: Color3?,
    Gradient: {
        Color: ColorSequence,
        Transparency: NumberSequence?,
        Rotation: number?,
        Offset: Vector2?,
    }?,
    StrokeColor: Color3?,
}

local NotificationColors: { [NotificationType]: NotificationStyle } = {
    Info = {
        StrokeColor = UIStyleConstants.StrokeColors.BLACK,
        TextColor = UIStyleConstants.Colors.White,
    },
    Success = {
        StrokeColor = UIStyleConstants.StrokeColors.GREEN,
        Gradient = {
            Color = UIStyleConstants.Gradients.GREEN,
        }
    },
    Error = {
        StrokeColor = UIStyleConstants.StrokeColors.RED,
        Gradient = {
            Color = UIStyleConstants.Gradients.RED,
        }
    },
}

local NotificationLabelTemplate = ReplicatedStorage:WaitForChild("Templates"):WaitForChild("NotificationLabel")

local NOTIFY_EVENT_NAME = `{script.Name}.NotifyEvent`
-- Setting SERVER_NOTIFICATIONS_ENABLED to false will tell the client to stop waiting for the remote that is created by the server
-- It is recommended to set this to false only if you won't be using this module from the server-side to improve performance
local SERVER_NOTIFICATIONS_ENABLED = true

-- CLIENT
local DEFAULT_DURATION_SECONDS = 3
local APPEAR_TIME_SECONDS = 0.2
local DISAPPEAR_TIME_SECONDS = 0.3

local AppearTweenInfo = TweenInfo.new(APPEAR_TIME_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local DisappearTweenInfo = TweenInfo.new(DISAPPEAR_TIME_SECONDS, Enum.EasingStyle.Exponential, Enum.EasingDirection.In)

local messageCounter: { [string]: number } = {}
local debris_cache: { [Instance]: thread } = {}
local tweens: {
    [Instance]: {
        Appear: Tween,
        Disappear: Tween
    }
} = {}

-- A simple debris function that destroys the instance after the given duration. If the same instance is added to debris multiple times, any previous debris will be cancelled.
local function debris(instance: Instance, duration: number)
    local existingThread = debris_cache[instance]
    if existingThread then
        task.cancel(existingThread)
    end

    debris_cache[instance] = task.delay(duration, function()
        instance:Destroy()
        debris_cache[instance] = nil
    end)
end

-- Helper function used to create a default gradient
local function createDefaultGradient(guiObject: GuiObject): UIGradient
    local gradient = Instance.new("UIGradient", guiObject)
    gradient.Rotation = -90
    return gradient
end

local function animateLabel(guiObject: GuiObject, duration: number)
    local scale = guiObject:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", guiObject)
    scale.Scale = 0

    if not tweens[scale] then
        tweens[scale] = {
            Appear = TweenService:Create(scale, AppearTweenInfo, { Scale = 1 }),
            Disappear = TweenService:Create(scale, DisappearTweenInfo, { Scale = 0 }),
        }

        tweens[scale].Disappear.Completed:Once(function()
            tweens[scale].Appear:Destroy()
            tweens[scale].Disappear:Destroy()
            tweens[scale] = nil
        end)
    end

    tweens[scale].Disappear:Cancel()
    tweens[scale].Appear:Cancel()
    tweens[scale].Appear:Play()
    
    -- cancel previous disappear delay
    if debris_cache[scale] then
        task.cancel(debris_cache[scale])
    end

    debris_cache[scale] = task.delay(duration - DISAPPEAR_TIME_SECONDS, function()
        tweens[scale].Disappear:Play()
    end)
end

local NotificationsClient = {}
NotificationsClient.Constants = Constants
NotificationsClient.Container = nil :: GuiObject?
NotificationsClient.Event = (nil :: any) :: RemoteEvent

--[[
    Initializes the client-side notifications system by setting the container for notifications and connecting to the remote event.
    Call this function before using any other functions in the Client library, otherwise an error will be thrown when using if not initialized.
]]
function NotificationsClient.Initialize(container: GuiObject)
    NotificationsClient.Container = container

    if NotificationsClient.Event or SERVER_NOTIFICATIONS_ENABLED == false then
        return
    end

    -- Spawn the event connection in a separate thread to avoid yielding
    task.spawn(function()
        NotificationsClient.Event = ReplicatedStorage:WaitForChild(NOTIFY_EVENT_NAME, 10) :: RemoteEvent
        if NotificationsClient.Event == nil then
            warn(`[{script.Name}] It seems that the Server does not use the {script.Name} library; if this is intentional, please set SERVER_NOTIFICATIONS_ENABLED to false to hide this warning and stop the client from waiting indefinitely for the remtoe event!`)
            repeat NotificationsClient.Event = ReplicatedStorage:WaitForChild(NOTIFY_EVENT_NAME, 1) :: RemoteEvent
            until NotificationsClient.Event
        end
        NotificationsClient.Event.OnClientEvent:Connect(NotificationsClient.Notify)
    end)
end

--[[
    Creates a notification with the given text, type and optional duration. If duration is not provided, it will default to DEFAULT_DURATION_SECONDS.
    Please note that you must first initialize the client-side by calling Initialize before you can use this function, otherwise an error will be thrown.
]]
function NotificationsClient.Notify(text: string, notificationType: NotificationType, duration: number?)
    if not NotificationsClient.Container then
        warn(`[{script.Name}] You must first initialize the NotificationsClient by calling NotificationsClient.Initialize(container) before you can send notifications!`)
        return
    end

    duration = duration or DEFAULT_DURATION_SECONDS

    local label = NotificationsClient.Container:FindFirstChild(text) :: typeof(NotificationLabelTemplate)
    if label then
        messageCounter[text] = (messageCounter[text] or 1) + 1
        label.Text = `{text} ({messageCounter[text]}x)`
    else
        label = NotificationLabelTemplate:Clone()
        label.Name = text
        label.Text = text
        messageCounter[text] = 1

        label.Destroying:Once(function()
            messageCounter[text] = nil
        end)
    end

    local style = NotificationColors[notificationType]
    if style.TextColor then
        label.TextColor3 = style.TextColor
    end

    local stroke = label:FindFirstChildOfClass("UIStroke")
    if style.StrokeColor and stroke then
        stroke.Color = style.StrokeColor
    end
    
    if style.Gradient then
        local gradient = label:FindFirstChildOfClass("UIGradient") or createDefaultGradient(label)
        if style.Gradient.Color then gradient.Color = style.Gradient.Color end
        if style.Gradient.Transparency then gradient.Transparency = style.Gradient.Transparency end
        if style.Gradient.Rotation then gradient.Rotation = style.Gradient.Rotation end
        if style.Gradient.Offset then gradient.Offset = style.Gradient.Offset end
    end

    animateLabel(label, duration)

    label.Parent = NotificationsClient.Container
    debris(label, duration)
end

-- SERVER
local NotificationsServer = {}
NotificationsServer.Constants = Constants
NotificationsServer.Event = (nil :: any) :: RemoteEvent

if isServer then
    NotificationsServer.Event = Instance.new("RemoteEvent", ReplicatedStorage)
    NotificationsServer.Event.Name = NOTIFY_EVENT_NAME
end

--[[
    Fires the notification event to the specified player with the given parameters.
    The notification will be handled by the client and displayed in the UI.
    Make sure that the client has initialized the notifications using the Initialize function, otherwise the notification will not be received by the client.
]]
function NotificationsServer.Notify(player: Player, text: string, notificationType: NotificationType, duration: number?)
    NotificationsServer.Event:FireClient(player, text, notificationType, duration)
end

-- Ensure proper usage of client and server tables by throwing an error if the wrong table is accessed from the wrong environment.
setmetatable(NotificationsClient, {
    __index = function(tbl, index)
        assert(isClient, `[{script.Name}] Attempted to access Client library from Server! You can only access the Client library from client-side scripts, please use the Server library instead.`)
        return rawget(tbl, index)
    end
})

setmetatable(NotificationsServer, {
    __index = function(tbl, index)
        assert(isServer, `[{script.Name}] Attempted to access Server library from Client! You can only access the Server library from server-side scripts, please use the Client library instead.`)
        return rawget(tbl, index)
    end
})

return {
    Client = NotificationsClient,
	Server = NotificationsServer,
}