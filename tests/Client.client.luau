--!strict

local Player = game:GetService("Players").LocalPlayer
local UserInputService = game:GetService("UserInputService")
local Mouse = Player:GetMouse()
local TPEvent, TPToken = require(game:GetService("ReplicatedStorage").TerminalService.tests.Stations).ClickToTP:Register("Client")


UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessedEvent: boolean) 
	if gameProcessedEvent then return end
	
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		TPEvent:DispatchToHub(TPToken :: string, Mouse.Hit)
	end
end)
