--!strict

local Player = game:GetService("Players").LocalPlayer
local UserInputService = game:GetService("UserInputService")
local Mouse = Player:GetMouse()
local TPEvent, TPToken = require(game:GetService("ReplicatedStorage").TerminalService.tests.Stations).ClickToTP:Register("Client")
print(TPToken)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessedEvent: boolean) 
	if gameProcessedEvent then return end
	
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		print(TPToken)
		TPEvent:DispatchToHub(TPToken :: string, Mouse.Hit)
	end
end)

local Callback, Token = require(game:GetService("ReplicatedStorage").TerminalService.tests.Stations).CallBack:Register("Client")

print(Callback:DispatchToHub(Token :: string, 3))