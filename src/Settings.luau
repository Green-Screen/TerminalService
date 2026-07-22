-- TerminalService V 2.0.0
-- @Patriots8800
-- Documentation https://example.com


local Logger = require("../Dependencies/Logger")
local Settings = {}

-- Path for Stations Table
Settings.StationsDirectory = game:GetService("ReplicatedStorage").TerminalService.tests.Stations :: ModuleScript

-- A property of workspace, the default is Deferred. TO INCREASE SECURITY of the protections TerminalService provides. It is recommended to switch Workspace.SignalBehavior to `Immediate` instead of `Deferred` then switch the enum to reflect the current option selected.
Settings.SignalBehavior = "Immediate" :: "Deferred" | "Immediate"

-- Timeout used in yielding functions
Settings.TimeOut = 5 :: number

-- Should Anaylitics service be used as a logger this will allow you to see all kick errors and their meanings with extra information all in one location
Settings.UseLogger = true :: boolean

-- Should the player be kicked if they hit the rate limit
Settings.KickOnRateLimit = false :: boolean

-- Periodically Ping the client and if the response ping is higher then the allowed ping the player will be disconnected for "Unstable connection"
Settings.PassiveNetworkChecks = true :: boolean 

-- Amount of time in seconds for a round of "checks" to be sent to all players in the server, "Only enabled if PassiveNetworkChecks is true"
Settings.FrequencyOfChecks = 5 ::  number

-- The amount of times in (60 seconds) a ping must fail in order kick the player with an error code of 804
Settings.FailsBeforeKick = 3 :: number

-- Maximum amount of time in milliseconds the client has to respond to the servers Passive pings, "Only enabled if PassiveNetworkChecks is true"
Settings.PassiveMaximumPing = 2000 :: number





if game["Run Service"]:IsServer() then
	Logger.Display("Info", Settings, "Active settings", "TerminalService")
end
return Settings :: typeof(Settings)