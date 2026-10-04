--!strict
-- LOCATION: ReplicatedStorage/Constants/UIStyle
return {
    Colors = {
        White = Color3.fromRGB(255, 255, 255)
    },

    StrokeColors = {
        BLACK = Color3.fromRGB(0, 0, 0),
        RED = Color3.fromRGB(70, 0, 0),
        GREEN = Color3.fromRGB(0, 70, 0),
        YELLOW = Color3.fromRGB(70, 70, 0)
    },

    Gradients = {
        RED = ColorSequence.new(Color3.fromRGB(255, 0, 0), Color3.fromRGB(255, 0, 166)),
        GREEN = ColorSequence.new(Color3.fromRGB(0,255,0), Color3.fromRGB(255, 255, 0)),
        YELLOW = ColorSequence.new(Color3.fromRGB(255,149,0), Color3.fromRGB(255, 255, 0))
    },
}