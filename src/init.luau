-- TerminalService V 2.2.1
-- @Patriots8800
-- Documentation https://example.com


local IsServer = game:GetService("RunService"):IsServer()
local HttpService = game:GetService("HttpService")
local Types = require(script.Types)
local Logger = require("./Logger")
local SecureClasses = require("./SecureClasses")

local TypeCheck = Logger.TypeCheck

-- For type Annotating Station is the default type
-- Server and Client get created when :Activate() is called and are created based on RunContext NOT CHOSEN

--[=[
	@class TerminalDirector
	The entry point to access remote events. This **SHOULD ONLY** be required by your Stations dictionary.
]=]


export type Station<P...> = Types.Station<P...>
export type ServerEvent<P...> = Types.ServerEvent<P...>
export type ClientEvent<P...> = Types.ClientEvent<P...>

local Terminal: Types.TerminalService = {}


--[=[
	@within TerminalDirector

	@return Station<P...>

	Creates a station object that acts as a storage object. Every Station object will have **1 Event binded to it**
]=]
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
				local _ServerLoaded = script:GetAttribute("ServerInitialized") or script:GetAttributeChangedSignal("ServerInitialized"):Wait()

				return require("@self/Operations/ServerTerminal").New(self)
			else
				local _ServerLoaded = script:GetAttribute("ServerInitialized") or script:GetAttributeChangedSignal("ServerInitialized"):Wait()
				local _ClientLoaded = script:GetAttribute("ClientInitialized") or script:GetAttributeChangedSignal("ClientInitialized"):Wait()

				return require("@self/Operations/ClientTerminal").New(self)
			end
		end,
	}, "Station")
end

if not script:FindFirstAncestorOfClass("ReplicatedStorage") then
	error("[TerminalService]: TerminalService must be placed in a Replicated Storage", 10)
end

return Terminal

--[=[
	@class Station
	A Networking object that holds data assigned to it and is binded to **1 Networking object**
]=]

--[=[
	@within Station
	@external SecuredClass https://green-screen.github.io/SecureClasses/api/SecuredMetatable#WrappedMetatable
	@type Station SecuredClass <Station<P...>>
	The `Station` object is the default end point. It is a container of a single remote events data and settings. Call `Register()` to transform it into a `ClientEvent<P...>` or `ServerEvent<P...>` respectivly. 
]=]

--[=[
	@within Station
	@prop Direction Types.Receiver
	The direction in where data is being sent **See: [Receiver's](Types#Receiver)** for more info.
]=]

--[=[
	@within Station
	@prop Type Types.EventType
	The type of Networking object binded to the station **See: [EventTypes](Types#EventType)** for more info.
]=]

--[=[
	@within Station
	@prop RateLimit number
	The amount of requests in **1 minute (_60 seconds_)** allowed **PER PLAYER**
]=]

--[=[
	@within Station
	@prop EventID string
	A string to differenciate between station objects
]=]

--[=[
	@within Station
	@prop Opertable boolean?
	@tag Inherited
	A boolean to check if the object has been destroyed or not.
]=]

--[=[
	@within Station
	@method Register

	@param Context Types.Context

	@return SecurityToken?, ClientEvent<P...> | ServerEvent<P...>

	The function that Transforms a Station object into a usable `Client or Server` event. This function **DOES NOT** create copies of `Client or Server` events. _Everytime `Register()` is called a new `Event Object` is created binded to the same event_.

	:::warning Event Assignment
	Events are assigned based on **script run context NOT the context param**
	:::

	:::danger Token
	If a station calls `Register()` **more then once** the token string **WILL NOT** be replicated. _Tokens are only replicated once and to the first `Station` to call `Station:Register()`_. See: [ClientEvent](ClientEvent) for more info
	:::
]=]

--[=[
	@within Station
	@method Destroy
	@tag Inherited

	@param Nuke Boolean?

	@return never

	A destroy function that is inherited from [SecureClasses](https://green-screen.github.io/SecureClasses/)

	:::danger DO NOT CALL
	Stations **CANNOT** be destroyed calling this function will result in an **error**
	:::
]=]