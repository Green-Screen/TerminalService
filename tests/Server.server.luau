--!strict

local TPEvent = require(game:GetService("ReplicatedStorage").TerminalService.tests.Stations).ClickToTP:Register("Server")


TPEvent:Connect(function(Player: Player, a1: CFrame): ...any
    if Player.Character and Player.Character:FindFirstChild("HumanoidRootPart") then
        Player.Character.HumanoidRootPart.CFrame = a1
    end
end)