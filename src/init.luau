-- TerminalService V 2.0.0
-- @Patriots8800
-- Documentation https://example.com


local IsServer = game:GetService("RunService"):IsServer()
local HttpService = game:GetService("HttpService")
local Types = require("@self/Types")
local SecureClasses = require("./Dependencies/SecureClasses")
local Logger = require("./Dependencies/Logger")

local TypeCheck = Logger.TypeCheck

-- For type Annotating Station is the default type
-- Server and Client get created when :Activate() is called and are created based on RunContext NOT CHOSEN

export type Station<P...> = Types.Station<P...>
export type ServerEvent<P...> = Types.ServerEvent<P...>
export type ClientEvent<P...> = Types.ClientEvent<P...>

local Terminal: Types.TerminalService = {}

function Terminal.CreateStation(
	Direction: Types.Receiver,
	Type: Types.EventType,
	EventID: string,
	RateLimit: number?
): Types.Station<>
	TypeCheck(Direction, 1, false, 3, true, "Client", "Server", "Omni")
	TypeCheck(Type, 2, false, 3, true, "Reliable", "UnReliable", "Function")
	TypeCheck(EventID, 3, false, 3, false, "string")
	TypeCheck(RateLimit, 4, true, 3, false, "number")

	local self = {} :: Types.Station<>

	self.Direction = Direction
	self.Type = Type
	self.RateLimit = RateLimit or math.huge
	self.EventID = EventID

	return SecureClasses(self, {
		__typeKey = HttpService:GenerateGUID(),
		__destroy = function(self: Types.Station<>, Nuke: boolean)
			return error("Cannot destroy station object", 0)
		end,

		Register = function(self: Types.Station<>, RunContext: "Server" | "Client")
			if IsServer then
				repeat
					task.wait()
				until script:GetAttribute("ServerInitialized")
				return require("@self/Operations/ServerTerminal").New(self)
			else
				repeat
					task.wait()
				until script:GetAttribute("ServerInitialized") and script:GetAttribute("ClientInitialized")
				return require("@self/Operations/ClientTerminal").New(self)
			end
		end,
	}, "Station")
end

if not script:FindFirstAncestorOfClass("ReplicatedStorage") then
	error("[TerminalService]: TerminalService must be placed in a Replicated Storage", 10)
end

return Terminal
