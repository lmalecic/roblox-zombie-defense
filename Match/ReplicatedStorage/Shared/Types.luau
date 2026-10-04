--!strict
-- LOCATION: ReplicatedStorage/Shared/Types
--[[
	Provides various type definitions for the project.
]]

-- Match data sent when teleporting players to a new match
export type MatchData = {
    mapName: string,
    numberOfPlayers: number
}

export type Mob = typeof(game.ReplicatedStorage.Templates.Mob)

-- Tool definition including the Handle part
export type Tool = typeof(script.Tool)

export type Promise = {
	andThen: (
		self: Promise,
		successHandler: (...any) -> (...any),
		failureHandler: (...any) -> (...any)?
	) -> Promise,
	catch: (
		self: Promise,
		failureHandler: (...any) -> (...any)
	) -> Promise,
	finally: (
		self: Promise,
		finallyHandler: (status: ("Started" | "Resolved" | "Rejected" | "Cancelled")?) -> (...any)
	) -> Promise
}

export type Component<T=Instance, I={}> = {
	Instance: T,
	
	FromInstance: (self: Component<T, I>, instance: T) -> Component<T, I>,
	GetAll: (self: Component<T, I>) -> { Component<T, I> },
	GetComponent: <R>(self: Component<T, I>, anotherComponent: R) -> R?,
	WaitForInstance: (self: Component<T, I>, instance: T, timeout: number?) -> Promise,
	
	Construct: (self: Component<T, I>) -> (),
	Start: (self: Component<T, I>) -> (),
	Stop: (self: Component<T, I>) -> (),
	HeartbeatUpdate: (self: Component<T, I>, dt: number) -> (),
	SteppedUpdate: (self: Component<T, I>, dt: number) -> (),
} & I

return true