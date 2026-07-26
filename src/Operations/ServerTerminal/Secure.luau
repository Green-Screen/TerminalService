-- TerminalService_Security V 2.2.1 (Sub Module of TerminalService in charge of security, punishments, and logging)
-- @Patriots8800
-- Documentation https://example.com

--!strict

----------------------------------------------------------------------------------------------

-- 							[[ Dependencies ]]

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Logger = require("../../../Logger")
local Settings = require("../../Settings")
local Types = require("../../Types")

----------------------------------------------------------------------------------------------

-- 							[[ Types ]]

----------------------------------------------------------------------------------------------

-- 							[[ Service Header ]]

local SERVICE_NAME = "TerminalService_Security"
local KickMessage = "[%s]\nAUTOMATED RESPONSE\nReason Code: %d\nPlease Rejoin!"

Logger.Assert(RunService:IsServer(), "This is an internal package do not require for external use", 4, SERVICE_NAME)

----------------------------------------------------------------------------------------------

-- 							[[ Private functions (helpers) ]]

local ErrorDescriptions = {
	[801] = "Token Mismatch",
	[802] = "Parent Signed Without Scheduling",
	[803] = "Missing Event (Deleted)",
	[804] = "Unstable Connection (PPE)",
	[805] = "Too Many Requests (RateLimit)",
	[806] = "T-Set Failed To Ping",
	[807] = "Missing Event (Failed Replication)",

	[810] = "Undefined Internal Error",
}

local Codes: { [Player]: { [string]: Types.SecurityLog } } = {}

local function GenerateCodeLog(Station: Types.Station<>, PlayerBinded: Player): Types.SecurityLog
	return {
		EventID = Station.EventID,
		IsRequired = false,
		PlayerRequired = PlayerBinded,
		SecurityCode = HttpService:GenerateGUID(false),
	}
end

local function GenerateTSetCodeLog(PlayerBinded: Player): Types.SecurityLog
	return {
		EventID = "TerminalService_Encyption_Tunnel",
		IsRequired = false,
		PlayerRequired = PlayerBinded,
		SecurityCode = HttpService:GenerateGUID(true),
	}
end

local function PublishGlobalLog(Plr: Player, ErrorCode: number, Data1: string, Data2: string)
	if not Settings.UseLogger then
		return
	end
	AnalyticsService:LogCustomEvent(Plr, SERVICE_NAME, ErrorCode, {
		[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = Data1, -- Error Description
		[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = Data2, -- EventID responsible for the log
		--[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = nil, Misc
	})
end

----------------------------------------------------------------------------------------------
--					 		[[ MetaData (MetaTable) ]]

----------------------------------------------------------------------------------------------
--					 		[[ Public service (constructor) ]]

local TerminalServiceSecurity = {}

function TerminalServiceSecurity:Logger(
	Plr: Player,
	LogInstuction: Types.LoggerInstuction,
	StationID: string,
	Data: any
)
	if LogInstuction == "Kick" then
		Plr:Kick(KickMessage:format(SERVICE_NAME, Data))
		Logger.Display("Info", { ID = StationID, Data = Data }, "Logger activated on station: {ID}", SERVICE_NAME)
	elseif LogInstuction == "Log" then
		Logger.Display("Emphasize", { ID = StationID, Data = Data }, "Logger activated on station: {ID}", SERVICE_NAME)
		PublishGlobalLog(Plr, Data.ErrorCode, ErrorDescriptions[Data.ErrorCode], StationID)
	elseif LogInstuction == "LogKick" then
		Logger.Display("Emphasize", { ID = StationID, Data = Data }, "Logger activated on station: {ID}", SERVICE_NAME)
		Plr:Kick(KickMessage:format(SERVICE_NAME, Data.ErrorCode))
		PublishGlobalLog(Plr, Data.ErrorCode, ErrorDescriptions[Data.ErrorCode], StationID)
	elseif LogInstuction == "RateLimit" then
		Logger.Display("Emphasize", { ID = StationID, Data = Data }, "Rate limit reached on Event: {ID}", SERVICE_NAME)
		if Settings.KickOnRateLimit then
			Plr:Kick(KickMessage:format(SERVICE_NAME, Data.ErrorCode))
		end
		PublishGlobalLog(Plr, Data.ErrorCode, ErrorDescriptions[Data.ErrorCode], StationID)
	end
end

function TerminalServiceSecurity:GetTSetToken(Plr: Player): string?
	if Codes[Plr]["TerminalService_Encyption_Tunnel"].IsRequired then
		TerminalServiceSecurity:Logger(Plr, "LogKick", "TerminalService_Encyption_Tunnel", { ErrorCode = 810 })
		return nil
	else
		Codes[Plr]["TerminalService_Encyption_Tunnel"].IsRequired = true
		return Codes[Plr]["TerminalService_Encyption_Tunnel"].SecurityCode
	end
end

function TerminalServiceSecurity:VerifyTSetToken(Plr: Player, Token: string?): boolean
	if Codes[Plr]["TerminalService_Encyption_Tunnel"].SecurityCode ~= Token then
		TerminalServiceSecurity:Logger(
			Plr,
			"LogKick",
			"TerminalService_Encyption_Tunnel",
			{
				ErrorCode = 801,
				TokenExpected = Codes[Plr]["TerminalService_Encyption_Tunnel"].SecurityCode,
				TokenGiven = tostring(Token),
			}
		)
		return false
	end
	return true
end

function TerminalServiceSecurity:GetCode(Player: Player, EventID: string): string?
	local Code = Codes[Player][EventID]
	if Code.IsRequired then
		return nil
	end
	Code.IsRequired = true
	return Code.SecurityCode
end

function TerminalServiceSecurity:VerifyCode(player: Player, EventID: string, CodePassed: string?)
	if Codes[player][EventID].SecurityCode ~= CodePassed then
		TerminalServiceSecurity:Logger(
			player,
			"LogKick",
			EventID,
			{ ErrorCode = 801, TokenExpected = Codes[player][EventID].SecurityCode, TokenGiven = tostring(CodePassed) }
		)
		return false
	end
	return true
end

function TerminalServiceSecurity.JoinLogger(Plr: Player)
	Codes[Plr] = {}
	for Event, Station in require(Settings.StationsDirectory) :: { [string]: Types.Station<> } do
		Codes[Plr][Station.EventID] = GenerateCodeLog(Station, Plr)
	end
	Codes[Plr]["TerminalService_Encyption_Tunnel"] = GenerateTSetCodeLog(Plr)
end

function TerminalServiceSecurity.LeaveLogger(Plr: Player)
	if Codes[Plr] then
		table.clear(Codes[Plr])
	end
end

return TerminalServiceSecurity :: typeof(TerminalServiceSecurity)
----------------------------------------------------------------------------------------------

-- 801 : Token mismatch
-- 802 : Parent signed without scheduling
-- 803 : Missing event "Deleted"
-- 804 : Kick on passive ping excceded -- Not logged
-- 805 : Hit Rate limit
-- 806 : T-Set failed to ping
-- 807 : Event Failed to replicate
-- 808 : Player joined before server completed initializations

-- 810 : Generic Internal Error

-- Event log constructed

--Field 1 -> the event error identifier "Matches with error code"
--Field 2 -> the remote event/function that was linked to the event
--Field 3 -> extra data linked to the event
