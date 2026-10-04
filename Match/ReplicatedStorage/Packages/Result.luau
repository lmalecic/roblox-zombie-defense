--!strict
-- LOCATION: ReplicatedStorage/Packages/Result
--[[
	A module for representing the result of an operation, which can either be successful or an error.
	The Result type is a discriminated union that contains a success flag, an optional message, and the data associated with the result if it was successful.
	Useful for functions that may fail and need to provide error information without throwing exceptions.
]]

type Error = {
	success: false,
	message: string,
	data: nil?
}

export type Result<T> = {
	success: true,
	message: string?,
	data: T
} | Error

export type Empty = Result<nil>

local Result = {}

--[[
	Creates an empty successful Result with an optional message.
]]
function Result.Ok(message: string?): Empty
	return {
		success = true :: true,
		message = message,
		data = nil
	}
end

--[[
	Creates a successful Result with the given data and an optional message.
]]
function Result.OkWith<T>(data: T, message: string?): Result<T>
	return {
		success = true :: true,
		message = message,
		data = data
	}
end

--[[
	Creates an error Result with the given error message.
]]
function Result.Error(errorMessage: string): Error
	return {
		success = false,
		message = errorMessage,
		data = nil
	}
end

return Result