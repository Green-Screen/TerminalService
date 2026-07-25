-- TerminalService V 2.0.0
-- @Patriots8800
-- Documentation https://example.com

--!strict

----------------------------------------------------------------------------------------------

-- 							[[ Dependencies ]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Secure = require("@self/Secure")
local Logger = require("../../Logger")
local SecureClasses = require("../../SecureClasses")
local SmartTable = require("../../SmartTable")
local Settings = require("../Settings")
local Types = require("../Types")
local ThreadHandler = require("./ThreadHandler")

local RunOnProtectedThread = ThreadHandler.RunCachedThread
local Display = Logger.Display
local LAssert = Logger.Assert
local TypeCheck = Logger.TypeCheck
local GenerateUID = SmartTable.Helper.GenerateUUID

----------------------------------------------------------------------------------------------

--[=[
	@class ServerEvent
	A Server event
]=]

--[=[
	@within ServerEvent
	@type ServerEvent<P...> SecuredClass <ServerEvent<P...>>
	The `ServerEvent` object is a remote object that is returned when `Station:Register("Server")` is called and the script's **RUNCONTEXT IS SERVER**
	
]=]

--[=[
	@within ServerEvent
	@prop _EventInstance Types.UsableNetworkObjects
	@private
	A non-indexable property that holds the `UsableNetworkObject` that is binded to the `EventID`
]=]

--[=[
	@within ServerEvent
	@prop BindID string
	An ID that is generated that allows individual events the abillity to assign different functions that will run under the same event invoke. 

	:::warning Callbacks
	If a `ServerEvent` is created from a `Station` with its `Type` property as `Function` **ALL EVENTS** created by `Register()` will have a `BindID` of `Callback`.
	:::
]=]

--[=[
	@within ServerEvent
	@prop Opertable boolean?
	@tag Inherited
	A boolean to check if the object has been destroyed or not.
]=]

-- 							[[ Types ]]
type Receiver = Types.Receiver
type EventType = Types.EventType

type InternalServerEvent<P...> = {
	Direction: Receiver,
	Type: EventType,
	RateLimit: number,
	EventID: string,

	_EventInstance: Types.UsableNetworkObjects,
	BindID: string,

	Connect: (self: InternalServerEvent<P...>, (Player: Player, P...) -> ()) -> (),
	Disconnect: (self: InternalServerEvent<P...>) -> nil,

	Wait: (self: InternalServerEvent<P...>) -> P...,

	DispatchToStation: (self: InternalServerEvent<P...>, Player: Player, P...) -> (),
	DispatchToAllStations: (self: InternalServerEvent<P...>, P...) -> (),
	DispatchToStationGroup: (self: InternalServerEvent<P...>, { Player }, P...) -> (),
	DispatchToAllStationsExcluding: (self: InternalServerEvent<P...>, { Player }, P...) -> (),
}

----------------------------------------------------------------------------------------------

-- 							[[ Service Header ]]

local SERVICE_NAME = "TerminalService"

LAssert(RunService:IsServer(), "This is an internal package do not require for external use", 4, SERVICE_NAME)

----------------------------------------------------------------------------------------------

-- 							[[ Private functions (helpers) ]]
local Hosted = false

local HostFolder = Instance.new("Folder", script.Parent.Parent)
HostFolder.Name = "Host"

local EventCache = {}
local InitialJoinResponses = {}

local PassivePingCache: { [Player]: number } = {}
local PassivePingThreads: { [Player]: thread } = {}

local YieldingThreads: { [string]: { [string]: thread } } = {}
local BindedFunctions: { [string]: { [string]: (...any) -> ...any } } = {}

local RateLimits = {}

local Key = game:GetService("HttpService"):GenerateGUID()

local TSet: RemoteFunction

local function TSetHandler()
	TSet = Instance.new("RemoteFunction", script.Parent.Parent)
	TSet.Name = "TerminalService_Encyption_Tunnel"

	TSet.OnServerInvoke = function(Plr: Player, Token: string?, Operation: Types.TSetInstuction, Data: any): ...any
		if Operation == "InitialConnection" then
			return Secure:GetTSetToken(Plr)
		elseif Operation == "InitializationComplete" then
			Secure:VerifyTSetToken(Plr, Token)
			local JoinTime = InitialJoinResponses[Plr]
			InitialJoinResponses[Plr] = nil

			return JoinTime
		elseif Operation == "Log" then
			Secure:Logger(Plr, "LogKick", Data.StationID, Data)
			return
		elseif Operation == "Event" then
			Secure:VerifyTSetToken(Plr, Token)
			return EventCache[Data]
		elseif Operation == "Token" then
			Secure:VerifyTSetToken(Plr, Token)
			return Secure:GetCode(Plr, Data)
		else
			return Display(
				"Emphasize",
				{ GivenOperation = Operation or "Nil" },
				"Undefined operation: {GivenOperation}",
				SERVICE_NAME
			)
		end
	end

	task.defer(function()
		while task.wait(60 / Settings.FailsBeforeKick) do
			for Plr, Thread in PassivePingThreads do
				if coroutine.status(Thread) == "dead" then
					Secure:Logger(Plr, "Kick", "TerminalService_Encyption_Tunnel", 810)
					Display("Emphasize", { Code = 810, Plr = Plr }, "Passive thread unexpectedly died", SERVICE_NAME)
				end
			end
		end
	end)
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
	Plr: Player,
	Operation: Types.Operations,
	Token: string,
	...
): ...any
	if Secure:VerifyCode(Plr, Station.EventID, Token) then
		local EventRateData = RateLimits[Station.EventID]

		if os.clock() >= EventRateData[Plr].ResetSegment then
			EventRateData[Plr].ResetSegment = os.clock() + 60
			EventRateData[Plr].CurrentRequests = 0
		end

		if EventRateData[Plr].CurrentRequests >= EventRateData.Limit then
			return Secure:Logger(
				Plr,
				"RateLimit",
				Station.EventID,
				{ RateLimit = RateLimits[Station.EventID][Plr].CurrentRequests, ErrorCode = 805 }
			)
		else
			EventRateData[Plr].CurrentRequests += 1
		end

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
					(Event :: RemoteEvent):FireClient(Plr, "Callback", BindedFunction(Plr, ...))
				else
					(Event :: RemoteEvent):FireClient(Plr, "Callback")
				end
			end
		else
			RunBindedFunctions(Station.EventID, Plr, ...)
		end
	end
end

local function Send(Event: Types.NetworkObjects, Player: Player, ServerEvent: InternalServerEvent<>, ...: any): ...any
	if InitialJoinResponses[Player] then
		return Display(
			"Emphasize",
			{ Player = Player.Name },
			"Cannot send data until {Player} has loaded",
			SERVICE_NAME
		)
	end

	if Event == TSet then
		local Operation: string = ServerEvent :: any

		return TSet:InvokeClient(Player, Operation, ...)
	elseif ServerEvent.Type == "Function" then
		YieldingThreads[ServerEvent.EventID]["Callback"] = coroutine.running();
		(Event :: RemoteEvent):FireClient(Player, "Send", ...)

		return coroutine.yield()
	else
		(Event :: RemoteEvent):FireClient(Player, "Send", ...)
	end
end

local function InitialConnection(Plr: Player)
	InitialJoinResponses[Plr] = workspace:GetServerTimeNow()

	task.delay(Settings.TimeOut + 5, ThreadHandler.GetCachedThread(), function()
		if InitialJoinResponses[Plr] then
			Secure:Logger(Plr, "Kick", {} :: any, 806)
		end
	end)

	if Settings.PassiveNetworkChecks then
		LAssert(
			Settings.FrequencyOfChecks > Settings.PassiveMaximumPing / 1000,
			("The passive maximum ping may not be greater then the frequency of checks: %d < %f"):format(
				Settings.FrequencyOfChecks,
				Settings.PassiveMaximumPing / 1000
			),
			0,
			SERVICE_NAME
		)
		LAssert(
			60 / Settings.FailsBeforeKick > Settings.FrequencyOfChecks,
			("The amount of fails in 60 seconds cannot exceed the frequency of pings: %d > %d"):format(
				Settings.FailsBeforeKick,
				Settings.FrequencyOfChecks
			),
			0,
			SERVICE_NAME
		)

		PassivePingThreads[Plr] = task.spawn(function()
			PassivePingCache[Plr] = 0
			local RandomRange = ((Settings.FrequencyOfChecks * 1.5) - Settings.FrequencyOfChecks)
			local ResetTime = os.clock() + 60

			while true do
				if os.clock() >= ResetTime then
					ResetTime = os.clock() + 60
					PassivePingCache[Plr] = 0
				end
				task.wait((RandomRange * math.random()) + Settings.FrequencyOfChecks)

				local SendTime = workspace:GetServerTimeNow()
				local Failed, MidPoint: number =
					RunOnProtectedThread(Send, Settings.PassiveMaximumPing / 1000, TSet, Plr, "Ping" :: any)

				if not MidPoint or MidPoint < SendTime or Failed then
					PassivePingCache[Plr] += 1
				end

				if PassivePingCache[Plr] >= Settings.FailsBeforeKick then
					Secure:Logger(Plr, "Kick", "TerminalService_Encyption_Tunnel", 804)
				end
			end
		end)
	end
end

local function CreateRateLimitCache(Plr: Player)
	for _, Data in RateLimits do
		Data[Plr] = {
			CurrentRequests = 0,
			ResetSegment = os.clock() + 60,
		}
	end
end

local function RemoveRateLimitCache(Plr: Player)
	for _, Data in RateLimits do
		Data[Plr] = nil
	end
end

----------------------------------------------------------------------------------------------
--					 		[[ MetaData (MetaTable) ]]

local ServerMetaData = {}

ServerMetaData.ClassName = "ServerEvent"
ServerMetaData.__typeKey = Key

--[=[
	@within ServerEvent
	@method Connect

	@param Fn (P...)->(...any)

	Inserts or Overwrites the function that is attached to the same `EventID` and `BindID` that will be ran when the event is Invoked
	
	:::info To Connect
	A function **CANNOT** be binded if the `ServerEvent.Direction == "Client"` and will **error** if true.
	:::
]=]
function ServerMetaData:Connect(Fn: (...any) -> ...any)
	TypeCheck(Fn, 1, false, 4, false, "function")
	LAssert(self.Direction ~= "Client", "Cannot bind function to event that is directed to a client", 3, SERVICE_NAME)
	BindedFunctions[self.EventID :: string][self.BindID] = Fn
end

--[=[
	@within ServerEvent

	Removes the function that is attached to the same `EventID` and `BindID`.

	:::info To Disconnect
	A function **CANNOT** be disconnect if the `ServerEvent.Direction == "Client"` and will **error** if true.
	:::
]=]
function ServerMetaData:Disconnect()
	LAssert(self.Direction ~= "Client", "Cannot unbind function to event that is directed to a client", 3, SERVICE_NAME)
	BindedFunctions[self.EventID :: string][self.BindID] = nil
end

--[=[
	@within ServerEvent

	Removes **ALL** the functions that are attached to the same `EventID` **regardless** of their `BindID's`.

	:::info To DisconnectALL
	A function **CANNOT** be disconnect if the `ServerEvent.Direction == "Server"` and will **error** if true.
	:::
]=]
function ServerMetaData:DisconnectAll()
	LAssert(self.Direction ~= "Client", "Cannot unbind function to event that is directed to a client", 3, SERVICE_NAME)
	table.clear(BindedFunctions[self.EventID :: string])
end

--[=[
	@within ServerEvent
	@yields

	Yields the current thread **until** the event is invoked and will return the paramaters sent in the invoke

	:::info To Yield
	**CANNOT** yield a event if the `ServerEvent.Direction == "Client"` and will **error** if true.
	:::
	:::danger Cannot Yield Callbacks
	Do **NOT** call this function if the `ServerEvent.Type == "Function`
	:::
]=]
function ServerMetaData:Wait(): ...any
	self = self :: InternalServerEvent<>
	LAssert(self.Direction ~= "Client", "Function will yield indefinitely", 3, SERVICE_NAME)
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

--[=[
	@within ServerEvent
	@yields

	@method DispatchToStation
	@param Plr Player
	@param Data P...

	@return boolean, ...any

	Sends the data to the Player specified client to be ran

	:::info To Dispatch
	**CANNOT** Dispatch a event if the `ServerEvent.Direction == "Server"` and will **error** if true.
	:::

	:::info Yielding
	`DispatchToStation` will only yield if the `ServerEvent.Type == "Function"` and will yield until either the server responds **OR** the time elapsed is > `settings.Timeout`
	:::

	:::tip Invoke Returns
	If `DispatchToStation` is called and `ServerEvent.Type == "Function"` then the first Return will be a `boolean` indicating if the callback exhausted the `settings.Timeout` limit followed by the data returned. **See:**
	:::
]=]
function ServerMetaData:DispatchToStation(Plr: Player, ...): ...any
	self = self :: InternalServerEvent<>
	LAssert(self.Direction ~= "Server", "Cannot fire event that is directed to the server", 3, SERVICE_NAME)

	if self.Type == "Function" then
		return RunOnProtectedThread(
			Send,
			Settings.TimeOut,
			((self :: any)[Key] :: InternalServerEvent<>)._EventInstance,
			Plr,
			self,
			...
		)
	else
		Send(((self :: any)[Key] :: InternalServerEvent<>)._EventInstance, Plr, self, ...)
	end
end

--[=[
	@within ServerEvent

	@method DispatchToAllStations
	@param Data P...

	Sends the data to all Clients to be ran

	:::info To Dispatch
	**CANNOT** Dispatch a event if the `ServerEvent.Direction == "Server"` and will **error** if true.
	:::

	:::danger Invokes
	**CANNOT** invoke multiple clients at one time.
	:::
]=]
function ServerMetaData:DispatchToAllStations(...): ...any
	self = self :: InternalServerEvent<>
	LAssert(self.Direction ~= "Server", "Cannot fire event that is directed to the server", 3, SERVICE_NAME)

	if self.Type == "Function" then
		Display("Error", {}, "Cannot invoke multiple players in a callback", SERVICE_NAME, true, 3)
	else
		for _, Plr: Player in Players:GetPlayers() do
			Send(((self :: any)[Key] :: InternalServerEvent<>)._EventInstance, Plr, self, ...)
		end
	end
end

--[=[
	@within ServerEvent

	@method DispatchToStationGroup
	@param PlayersToSend { Player }
	@param Data P...

	Sends the data to the specified Clients to be ran

	:::info To Dispatch
	**CANNOT** Dispatch a event if the `ServerEvent.Direction == "Server"` and will **error** if true.
	:::

	:::danger Invokes
	**CANNOT** invoke multiple clients at one time.
	:::
]=]
function ServerMetaData:DispatchToStationGroup(PlayersToSend: { Player }, ...): ...any
	self = self :: InternalServerEvent<>
	LAssert(self.Direction ~= "Server", "Cannot fire event that is directed to the server", 3, SERVICE_NAME)

	if self.Type == "Function" then
		Display("Error", {}, "Cannot invoke multiple players in a callback", SERVICE_NAME, true, 3)
	else
		for _, Plr: Player in PlayersToSend do
			Send(((self :: any)[Key] :: InternalServerEvent<>)._EventInstance, Plr, self, ...)
		end
	end
end

--[=[
	@within ServerEvent

	@method DispatchToAllStationsExcluding
	@param PlayerToNotSend { Player }
	@param Data P...

	Sends the data to every client but the ones passed.

	:::info To Dispatch
	**CANNOT** Dispatch a event if the `ServerEvent.Direction == "Server"` and will **error** if true.
	:::

	:::danger Invokes
	**CANNOT** invoke multiple clients at one time.
	:::
]=]
function ServerMetaData:DispatchToAllStationsExcluding(PlayerToNotSend: { Player }, ...): ...any
	self = self :: InternalServerEvent<>
	LAssert(self.Direction ~= "Server", "Cannot fire event that is directed to the server", 3, SERVICE_NAME)

	if self.Type == "Function" then
		Display("Error", {}, "Cannot invoke multiple players in a callback", SERVICE_NAME, true, 3)
	else
		for _, Plr: Player in Players:GetPlayers() do
			if table.find(PlayerToNotSend, Plr) then
				continue
			end
			Send(((self :: any)[Key] :: InternalServerEvent<>)._EventInstance, Plr, self, ...)
		end
	end
end

--[=[
	@within ServerEvent
	@tag Inherited

	@method Destroy
	@param Nuke boolean?

	@unreleased

	Destroys the ServerEvent object and any functions or threads binded to it.
]=]

----------------------------------------------------------------------------------------------
--					 		[[ Public service (constructor) ]]

local ServerTerminal = {}

function ServerTerminal.New(Station: Types.Station<>)
	local self = {} :: InternalServerEvent<>

	local Event = EventCache[Station.EventID]
	LAssert(Event ~= nil, ("Failed to get Token for Event: %s"):format(Station.EventID), 5, SERVICE_NAME)

	self.Direction = Station.Direction
	self.RateLimit = Station.RateLimit
	self.Type = Station.Type

	self.EventID = Station.EventID
	self.BindID = if Station.Type == "Function" then "Callback" else GenerateUID()

	self._EventInstance = Event

	return SecureClasses(self, ServerMetaData, ServerMetaData.ClassName)
end

function ServerTerminal:SetHost()
	LAssert(not Hosted, "TerminalService is hosted internally DO NOT CALL THIS FUNCTION", 4, SERVICE_NAME)
	Hosted = true

	TSetHandler()

	local Stations = require(Settings.StationsDirectory) :: { [string]: Types.Station<> }

	for _, Station in Stations do
		local Event

		if Station.Type == "UnReliable" then
			Event = Instance.new("UnreliableRemoteEvent")
		else
			Event = Instance.new("RemoteEvent")
		end
		Event.Name = Station.EventID
		Event.Parent = HostFolder

		EventCache[Station.EventID] = Event

		if Station.Direction == "Server" or Station.Direction == "Omni" or Station.Type == "Function" then
			Event.OnServerEvent:Connect(function(...)
				RunOnProtectedThread(Receiver, nil, Event :: RemoteEvent, Station, ...)
			end)

			BindedFunctions[Station.EventID] = {}
			YieldingThreads[Station.EventID] = {}

			RateLimits[Station.EventID] = {
				Limit = Station.RateLimit,
			}
		end
	end

	Players.PlayerAdded:Connect(function(Player: Player)
		InitialConnection(Player)
		Secure.JoinLogger(Player)
		CreateRateLimitCache(Player)
	end)

	Players.PlayerRemoving:Connect(function(Player: Player)
		Secure.LeaveLogger(Player)
		RemoveRateLimitCache(Player)

		PassivePingCache[Player] = nil
		task.cancel(PassivePingThreads[Player])
		PassivePingThreads[Player] = nil
	end)

	return script.Parent.Parent:SetAttribute("ServerInitialized", true)
end

return ServerTerminal

----------------------------------------------------------------------------------------------

