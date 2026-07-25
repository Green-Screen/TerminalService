-- TerminalService V 2.0.0
-- @Patriots8800
-- Documentation https://example.com

--!strict

----------------------------------------------------------------------------------------------

local SecureClasses = require("../SecureClasses")
local RunContext = game:GetService("RunService"):IsServer()

--[=[
	@class Types
	All the types that are accessible to the user.
]=]

--[=[
	@within Types
	@type Receiver "Client" | "Server" | "Omni"
	The direction of which data is being sent **ie:**
	| Client | Direction | Server | Receiver |
	|:---------|:---:|-----------:|:-------:|
	| Client | **->**  | Server | **Server** |
	| Client | **<-**  | Server | **Client** |
	| Client | **<->** | Server | **Omni** |
]=]

--[=[
	@within Types
	@type EventType "Reliable" | "UnReliable" | "Function"
	The type of remote object that the station should use.
]=]

--[=[
	@within Types
	@type Context "Server" | "Client"
	The current **Run Context** of the script environment
	:::tip 
	The `Context` type has no effect on `runtime` out comes it is used for dynamic type assigning
	:::
]=]

--[=[
	@within Types
	@type CallbackFunction <P...>(P...) -> (string, ...any)
	:::info Return
	A callback function **MUST** return its event `Token` if the callback is being ran on the client.
	:::
]=]

--[=[
	@within Types
	@type UsableNetworkObjects RemoteEvent | UnreliableRemoteEvent
	:::info Remote Functions
	`RemoteFunctions` are not used in this module. The function behavior is done with a `ReliableRemoteEvent` object instead.
	:::
]=]

export type Receiver = "Client" | "Server" | "Omni"
export type EventType = "Reliable" | "UnReliable" | "Function"
export type Context = "Server" | "Client"
export type TSetInstuction = "Token" | "Ping" | "Event" | "Log" | "InitialConnection" | "InitializationComplete"
export type LoggerInstuction = "Log" | "Kick" | "LogKick" | "RateLimit"
export type Operations = "Send" | "Callback"

export type NetworkObjects = RemoteEvent | UnreliableRemoteEvent | RemoteFunction
export type UsableNetworkObjects = RemoteEvent | UnreliableRemoteEvent

type CallbackFunction = <P...>(P...) -> (string, ...any)

export type ServerEvent<P...> = {
	Direction: Receiver,
	Type : EventType,
	RateLimit : number,

	EventID: string,
	BindID: string,

	Connect : ((self:ServerEvent<P...>, (Player:Player, P...) -> (...any)) -> ()),
	Disconnect : (self:ServerEvent<P...>) -> (),
	DisconnectAll: (self:ServerEvent<P...>) -> (),
	
	Wait : (self:ServerEvent<P...>) -> (P...),
	
	DispatchToStation : (self:ServerEvent<P...>, Player:Player, P...) -> (),
	DispatchToAllStations : (self:ServerEvent<P...>, P...) -> (),
	DispatchToStationGroup : (self:ServerEvent<P...>, {Player}, P...) -> (),
	DispatchToAllStationsExcluding : (self:ServerEvent<P...>, {Player}, P...) -> (),
}

export type ClientEvent<P...> = {
	Direction: Receiver,
	Type : EventType,
	RateLimit : number,

	EventID: string,
	BindID: string,

	Connect : (self:ClientEvent<P...>, (P...) -> (...any)) -> (),
	Disconnect : (self:ClientEvent<P...>) -> (),
	DisconnectAll : (self:ClientEvent<P...>)->(),
	
	Wait : (self:ClientEvent<P...>) -> (P...),
	
	DispatchToHub : (self:ClientEvent<P...>, SecurityToken:string, P...) -> (),
}

type function GetEventFromContext(T:type, ST:type, CT:type)
	local Val = T:value()
	if Val == "Server" then
		return ST
	elseif Val == "Client" then
		return CT
	else
		return types.unknown
	end
end

type function TokenType(T:type)
	if T:value() == "Client" then
		return types.optional(types.string)
	else
		return types.singleton(nil)
	end
end

export type Station<P...> = SecureClasses.WrappedMetatable<{
	Direction : Receiver,
	Type : EventType,
	RateLimit : number,
	EventID:string,

	Register: <T>(self:Station<P...>, RunContext: T & Context) -> (GetEventFromContext<T, ServerEvent<P...>, ClientEvent<P...>>, TokenType<T>)
}>

export type TerminalService = {
	CreateStation : <T>(Direction: Receiver, Type: EventType & T, EventID:string, RequestsPerMinute:number?) -> setmetatable<Station<>, {Type:T}>
}

export type SecurityLog = {
	EventID:string,
	IsRequired : boolean,
	PlayerRequired : Player,
	SecurityCode : string,
}

--[[
export type ListenerLog = {
	Player:Player,
	EventID:string,
	ResponseTick:number, -- Time for response ping
	ScriptHosted:string, -- Should always be ClientTerminal
}
]]

return RunContext

-- Copy and paste this in your Stations directory to be able to type inference and Type annotate / cast
-- This also allows for autofill capabillites


--[[


		export type Station = TerminalService.Station
		export type ServerEvent = TerminalService.ServerEvent
		export type ClientEvent = TerminalService.ClientEvent

]]