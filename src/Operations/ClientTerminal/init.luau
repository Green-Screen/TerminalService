-- TerminalService V 2.0.0
-- @Patriots8800
-- Documentation https://example.com

--!strict

----------------------------------------------------------------------------------------------

-- 							[[ Dependencies ]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Logger = require("../../Dependencies/Logger")
local SecureClasses = require("../../Dependencies/SecureClasses")
local SmartTable = require("../../Dependencies/SmartTable")
local Settings = require("../Settings")
local Types = require("../Types")
local ThreadHandler = require("./ThreadHandler")

local RunOnProtectedThread = ThreadHandler.RunCachedThread
local Display = Logger.Display
local LAssert = Logger.Assert
local TypeCheck = Logger.TypeCheck
local GenerateUID = SmartTable.Helper.GenerateUUID

----------------------------------------------------------------------------------------------

-- 							[[ Types ]]

type InternalClientEvent<P...> = {
	Direction: Types.Receiver,
	Type: Types.EventType,
	RateLimit: number,

	_EventInstance: Types.UsableNetworkObjects,
	_Token: string?,

	BindID: string,
	EventID: string,

	Connect: (self: InternalClientEvent<P...>, (P...) -> ()) -> (),
	Disconnect: (self: InternalClientEvent<P...>) -> nil,

	Wait: (self: InternalClientEvent<P...>) -> P...,

	DispatchToHub: (self: InternalClientEvent<P...>, SecurityToken: string, P...) -> (),
}

----------------------------------------------------------------------------------------------

-- 							[[ Service Header ]]

local SERVICE_NAME = "TerminalService"

LAssert(RunService:IsClient(), "This is an internal package do not require for external use", 4, SERVICE_NAME)

----------------------------------------------------------------------------------------------

-- 							[[ Private functions (helpers) ]]
local Hosted = false
local Host = Players.LocalPlayer

local EventHost = script.Parent.Parent:WaitForChild("Host") :: Folder
local TSet: RemoteFunction
local TSetCode: string

local EventScheduler = {}

local YieldingThreads: { [string]: { [string]: thread } } = {}
local BindedFunctions: { [string]: { [string]: (...any) -> ...any } } = {}

local Key = game:GetService("HttpService"):GenerateGUID()

local function IsDestroyed(Object: Instance): boolean
	if Object.Parent == nil then
		local _, Error = pcall(function()
			Object.Parent = UserSettings() :: any
		end)

		return Error ~= "Not allowed to add that under settings"
	end

	return false
end

local function ScheduleEvent(Event: Types.NetworkObjects)
	if IsDestroyed(Event) then
		ScheduleEvent(TSet)
		TSet:InvokeServer(TSetCode, "Log", { Station = { EventID = Event.Name }, ErrorCode = 803 })
		Display("Error", { Event = Event.Name, ErrorCode = 803 }, "Event: {Event} is missing or destroyed: {ErrorCode}")
	end
	EventScheduler[Event.Name] = os.clock()
	if Settings.SignalBehavior == "Deferred" then
		RunService.Heartbeat:Wait()
	end
	Event.Parent = EventHost
end

local function ResolveEvent(Event: Types.NetworkObjects)
	if IsDestroyed(Event) then
		ScheduleEvent(TSet)
		TSet:InvokeServer(TSetCode, "Log", { Station = { EventID = Event.Name }, ErrorCode = 803 })
		Display("Error", { Event = Event.Name, ErrorCode = 803 }, "Event: {Event} is missing or destroyed: {ErrorCode}")
	end
	Event.Parent = nil
	if Settings.SignalBehavior == "Deferred" then
		RunService.Heartbeat:Wait()
	end
	EventScheduler[Event.Name] = nil
end

local function IsEventScheduled(Event: Types.NetworkObjects)
	if not EventScheduler[Event.Name] then
		ScheduleEvent(TSet)
		TSet:InvokeServer(TSetCode, "Log", { Station = { EventID = Event.Name }, ErrorCode = 802 })
		Display(
			"Error",
			{ Event = Event.Name, ErrorCode = 802 },
			"Event: {Event}'s parent was altered without scheduling: {ErrorCode}"
		)
	end
	return true
end

local function RunBindedFunctions(EventID: string, ...)
	for BindID: string, fn: () -> () in BindedFunctions[EventID] do
		RunOnProtectedThread(fn, nil, ...)
	end
	for BindID: string, Thread: thread in YieldingThreads[EventID] do
		task.spawn(Thread, ...)
	end
	table.clear(YieldingThreads[EventID])
end

local function Receiver(
	Event: Types.UsableNetworkObjects,
	Station: Types.Station<>,
	Operation: Types.Operations,
	...
): ...any
	if Station.Type == "Function" then
		local YieldingThread = YieldingThreads[Station.EventID]["Callback"]
		local BindedFunction = BindedFunctions[Station.EventID]["Callback"]

		if YieldingThread and Operation == "Callback" then
			if coroutine.status(YieldingThread) == "suspended" then -- If a nested invoke fails
				task.spawn(YieldingThread, ...)
			end
			YieldingThreads[Station.EventID]["Callback"] = nil :: never
		else
			if BindedFunction then
				ScheduleEvent(Event);
				(Event :: RemoteEvent):FireServer("Callback", BindedFunction(...))
				ResolveEvent(Event)
			else
				ScheduleEvent(Event);
				(Event :: RemoteEvent):FireServer("Callback")
				ResolveEvent(Event)
			end
		end
	else
		RunBindedFunctions(Station.EventID, ...)
	end
end

local function Send(Event: Types.NetworkObjects, ClientEvent: InternalClientEvent<>?, ...: any): ...any
	if Event == TSet then
		ScheduleEvent(TSet)
		local Data = table.pack(TSet:InvokeServer(...))
		ResolveEvent(TSet)

		return table.unpack(Data)
	elseif (ClientEvent :: InternalClientEvent<>).Type == "Function" then
		YieldingThreads[ClientEvent.EventID][ClientEvent.BindID] = coroutine.running()

		ScheduleEvent(Event);
		(Event :: RemoteEvent):FireServer("Send", ...)
		ResolveEvent(Event)

		return coroutine.yield()
	else
		ScheduleEvent(Event);
		(Event :: RemoteEvent):FireServer("Send", ...)
		ResolveEvent(Event)
	end
end

local function TSetHandler()
	TSet = script.Parent.Parent:WaitForChild("TerminalService_Encyption_Tunnel", Settings.TimeOut + 5) :: RemoteFunction
	local Failed: boolean?, Code: string =
		RunOnProtectedThread(TSet.InvokeServer, Settings.TimeOut, TSet, nil, "InitialConnection")
	TSetCode = Code

	if Failed then
		Display("Error", {}, "[T-SET] Failed to connect: Please rejoin", SERVICE_NAME)
	end

	TSet.Parent = nil

	TSet.OnClientInvoke = function(Operation: Types.TSetInstuction): any
		if Operation == "Ping" then
			return workspace:GetServerTimeNow()
		end
		return
	end

	TSet:GetPropertyChangedSignal("Parent"):Connect(function()
		IsEventScheduled(TSet)
	end)
end

----------------------------------------------------------------------------------------------
--					 		[[ MetaData (MetaTable) ]]

local ClientMetaData = {}

ClientMetaData.ClassName = "ClientEvent"
ClientMetaData.__typeKey = Key

function ClientMetaData:Connect(Fn: (...any) -> ...any)
	TypeCheck(Fn, 1, false, 4, false, "function")
	LAssert(self.Direction ~= "Server", "Cannot bind function to event that is directed to the Server", 3, SERVICE_NAME)
	BindedFunctions[self.EventID :: string][self.BindID] = Fn
end

function ClientMetaData:Disconnect()
	LAssert(self.Direction ~= "Server", "Cannot unbind function to event that is directed to a client", 3, SERVICE_NAME)
	BindedFunctions[self.EventID :: string][self.BindID] = nil
end

function ClientMetaData:DisconnectAll()
	LAssert(self.Direction ~= "Server", "Cannot unbind function to event that is directed to a client", 3, SERVICE_NAME)
	table.clear(BindedFunctions[self.EventID :: string])
end

function ClientMetaData:Wait(): ...any
	self = self :: InternalClientEvent<>
	LAssert(self.Direction ~= "Server", "Function will yield indefinitely", 3, SERVICE_NAME)
	LAssert(self.Type ~= "Function", "Callbacks cannot yield", 3, SERVICE_NAME)
	LAssert(
		YieldingThreads[self.EventID][self.BindID] == nil,
		"Attempt to yield thread that is already yielding",
		3,
		SERVICE_NAME
	)

	YieldingThreads[self.EventID][self.BindID] = coroutine.running()

	return coroutine.yield()
end

function ClientMetaData:DispatchToHub(Token: string?, ...)
	TypeCheck(Token, 1, true, 4, false, "string")
	LAssert(self.Direction ~= "Client", "Cannot fire event that is directed to the Client", 3, SERVICE_NAME)
	return RunOnProtectedThread(
		Send,
		Settings.TimeOut,
		((self :: any)[Key] :: InternalClientEvent<>)._EventInstance,
		self,
		Token,
		...
	)
end

----------------------------------------------------------------------------------------------
--					 		[[ Public service (constructor) ]]

local ClientTerminal = {}

function ClientTerminal.New(Station: Types.Station<>)
	local self = {} :: InternalClientEvent<>

	local EventFailed: boolean?, Event: Types.UsableNetworkObjects =
		RunOnProtectedThread(Send, Settings.TimeOut, TSet, nil, TSetCode, "Event", Station.EventID)

	if EventFailed or not Event then
		Send(TSet, nil, TSetCode, "Log", { StationID = Station.EventID, ErrorCode = 807 })
		Display(
			"Error",
			{ EventFailed = Station.EventID, Error = 807 },
			"Event: {EventFailed} failed to be replicated Error Code: {Error}",
			SERVICE_NAME,
			false,
			5
		)
	end

	local TokenFailed: boolean?, Token: string? =
		RunOnProtectedThread(Send, Settings.TimeOut, TSet, nil, TSetCode, "Token", Station.EventID)

	if TokenFailed then
		Send(TSet, nil, TSetCode, "Log", { StationID = Station.EventID, ErrorCode = 810 })
		Display(
			"Error",
			{ EventFailed = Station.EventID, ErrorCode = 810 },
			"Failed to get Token for Event: {EventFailed}"
		)
	end

	self.Direction = Station.Direction
	self.RateLimit = Station.RateLimit
	self.Type = Station.Type

	self._EventInstance = Event

	self.EventID = Station.EventID
	self.BindID = if Station.Type == "Function" then "Callback" else GenerateUID()

	return SecureClasses(self, ClientMetaData, ClientMetaData.ClassName), Token
end

function ClientTerminal:SetHost()
	LAssert(not Hosted, "TerminalService is hosted internally DO NOT CALL THIS FUNCTION", 3, SERVICE_NAME)
	Hosted = true

	TSetHandler()

	local Stations = require(Settings.StationsDirectory) :: { [string]: Types.Station<> }

	for _, Station in Stations do
		local Failed: boolean?, Event: Types.UsableNetworkObjects =
			RunOnProtectedThread(Send, Settings.TimeOut, TSet, nil, TSetCode, "Event", Station.EventID)

		if Failed or not Event then
			Send(TSet, nil, TSetCode, "Log", { Station = Station, ErrorCode = 807 })
			Display(
				"Error",
				{ EventFailed = Station.EventID, Error = 807 },
				"Event: {EventFailed} failed to be replicated Error Code: {Error}"
			)
		end

		if Station.Direction == "Omni" or Station.Direction == "Client" or Station.Type == "Function" then
			Event.OnClientEvent:Connect(function(...)
				Receiver(Event, Station, ...)
			end)

			BindedFunctions[Station.EventID] = {}
			YieldingThreads[Station.EventID] = {}
		end

		Event.Parent = nil

		Event:GetPropertyChangedSignal("Parent"):Connect(function()
			IsEventScheduled(Event)
		end)
	end

	local Failed: boolean?, JoinTime: number =
		RunOnProtectedThread(Send, Settings.TimeOut, TSet, nil, TSetCode, "InitializationComplete")

	if Failed then
		Send(TSet, nil, TSetCode, "Log", { Station = TSet.Name, ErrorCode = 806 })
		Display(
			"Error",
			{ Error = 806, Player = Host.Name },
			"T-Set: Client {player} failed to complete T-Set onboarding process: {Error}"
		)
	else
		local JoinTimeFormatted = math.ceil((workspace:GetServerTimeNow() - JoinTime) * 1000)
		Display("Info", { Join = JoinTimeFormatted }, "[T-SET] Successfully Connected in {Join} MS", SERVICE_NAME)
	end
	return script.Parent.Parent:SetAttribute("ClientInitialized", true)
end

return ClientTerminal

----------------------------------------------------------------------------------------------

-- Tags: https://eryn.io/moonwave/docs/TagList/

--[=[ 
    @class TEMPLATECLASS
    A class template
]=]

--[=[
    @within TEMPLATECLASS
    @type TEMPLATETYPE Test

    Template type
]=]

--[=[
    @within TEMPLATECLASS
    @interface TEMPLATEINTERFACE

    .T1 TEMPLATETYPE
    .T2 TEMPLATETYPE
    .T3 TEMPLATETYPE

    Template type
]=]

--[=[
    @within TEMPLATECLASS
    @function TEMPLATEFUNCTION

    @param T1 TEMPLATETYPE
    @return TEMPLATEINTERFACE

    Template type

]=]

--[=[
    @within TEMPLATECLASS
    @method TEMPLATEMETHOD

    @param T1 TEMPLATETYPE
    @return TEMPLATEINTERFACE

    Template type

    :::tip
        Tip Container
    :::
    :::info
        info Container
    :::
    :::caution
        caution Container
    :::
    :::danger
        danger Container
    :::

    | Head1 | Head2 | Head3 |
    |-------|-------|-------|
    | Prop1 | Prop2 | Prop3 |
]=]

--[=[
    @within TEMPLATECLASS
    
    @prop TEMPLATEPROPERTY1 boolean

]=]
