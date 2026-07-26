-- TerminalService V 2.2.1
-- @Patriots8800
-- Documentation https://example.com

--!strict
--!nolint ImplicitReturn

local Logger = require("../../Logger")
local ThreadCache: { thread } = {}

-- Runs the yielded function then resets it
local function Run<T..., V...>(FN: (T...) -> V..., ...: T...)
	FN(...)

	table.insert(ThreadCache, coroutine.running())
	Run(coroutine.yield())
end

-- Creates a thread then yields it and allows you to "inject a function into it"
local function PrimeThread(): thread
	local function Prime()
		return Run(coroutine.yield())
	end

	return task.spawn(Prime)
end

-- Returns a thread that is primed to run a function but not return its result
local function GetPrimedThread(): thread
	local Thread
	if ThreadCache[1] then
		Thread = ThreadCache[#ThreadCache]
		ThreadCache[#ThreadCache] = nil
	else
		Thread = PrimeThread()
	end

	if coroutine.status(Thread) ~= "suspended" then
		Logger.Display("Emphasize", ThreadCache, "Junk thread found in thread pool (Non fatal)")
		return GetPrimedThread()
	end

	return Thread
end

-- Adds a timeout to callback functions
local function TimeoutFunction<T..., V...>(Time: number, FN: (T...) -> V..., ...: T...): (boolean, V...)
	local MainThread, RunThread, CancelThread, Data = coroutine.running(), GetPrimedThread(), GetPrimedThread(), nil
	Time = math.clamp(Time, 1, 20)

	task.defer(RunThread, function(...)
		task.delay(Time, CancelThread, function()
			if coroutine.status(MainThread) == "suspended" then
				task.spawn(MainThread, true)
			end
		end)

		Data = { FN(...) }

		if coroutine.status(CancelThread) ~= "normal" then
			task.cancel(CancelThread)
		end
		if coroutine.status(MainThread) == "suspended" then
			task.spawn(MainThread, false, table.unpack(Data))
		end
	end, ...)

	return coroutine.yield()
end

-- Runs the function pased on a cached thread
local function RunCachedThread<T..., V...>(FN: (T...) -> V..., Timeout: number?, ...: T...): (boolean?, V...)
	if Timeout then
		return TimeoutFunction(Timeout, FN, ...)
	else
		task.spawn(GetPrimedThread(), FN, ...)
	end
	return nil :: any
end

return {
	RunCachedThread = RunCachedThread,
	GetCachedThread = GetPrimedThread,
}
