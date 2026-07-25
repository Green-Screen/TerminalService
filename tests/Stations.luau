local TerminalDirector = require("../TerminalDirector")

return {
    TestNormal = TerminalDirector.CreateStation("Omni", "Reliable", "TestEvent1") :: TerminalDirector.Station<>,
    CallBack = TerminalDirector.CreateStation("Server", "Function", "Temp") :: TerminalDirector.Station<number>,
    --TestUnreliable = TerminalDirector.CreateStation("Server", "UnReliable", "TestEvent2") :: TerminalDirector.Station<string, CFrame, Color3>,
    --TestFunction = TerminalDirector.CreateStation("Client", "Function", "TestEvent1") :: TerminalDirector.Station<number>,

    ClickToTP = TerminalDirector.CreateStation("Server", "Reliable", "ClickToTP",  80) :: TerminalDirector.Station<CFrame>
}