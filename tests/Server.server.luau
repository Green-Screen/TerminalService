--!strict

local TPEvent = require(game:GetService("ReplicatedStorage").TerminalService.tests.Stations).ClickToTP:Register("Server")


TPEvent:Connect(function(Player: Player, a1: CFrame): ...any
    if Player.Character and Player.Character:FindFirstChild("HumanoidRootPart") then
        Player.Character.HumanoidRootPart.CFrame = a1
    end
end)

local Callback, Token = require(game:GetService("ReplicatedStorage").TerminalService.tests.Stations).CallBack:Register("Server")

Callback:Connect(function(Player: Player, num): ...any
    print(num)
    task.wait(5)
    print("Respond")
    return Player
end)