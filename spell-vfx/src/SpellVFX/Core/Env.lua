--[[
	Every engine service the pack touches goes through here, so the headless test harness can
	swap in a manual frame clock, a fake camera and a stub raycast without changing spell code.
]]
local Env = {
	overrides = {},
	frameHook = nil, -- function(callback) -> connection-like { Disconnect = fn }
}

function Env.service(name)
	local o = Env.overrides[name]
	if o then
		return o
	end
	return game:GetService(name)
end

function Env.workspace()
	return Env.service("Workspace")
end

function Env.camera()
	if Env.overrides.Camera then
		return Env.overrides.Camera
	end
	local ws = Env.workspace()
	return ws and ws.CurrentCamera or nil
end

-- Calls fn(dt) once per rendered frame (Heartbeat), or through the test clock.
function Env.onFrame(fn)
	if Env.frameHook then
		return Env.frameHook(fn)
	end
	return Env.service("RunService").Heartbeat:Connect(fn)
end

function Env.raycast(origin, direction, params)
	if Env.overrides.raycast then
		return Env.overrides.raycast(origin, direction, params)
	end
	return Env.workspace():Raycast(origin, direction, params)
end

function Env.newRaycastParams()
	if Env.overrides.newRaycastParams then
		return Env.overrides.newRaycastParams()
	end
	return RaycastParams.new()
end

function Env.newRandom(seed)
	if Env.overrides.newRandom then
		return Env.overrides.newRandom(seed)
	end
	return Random.new(seed)
end

function Env.isStudio()
	local ok, result = pcall(function()
		return Env.service("RunService"):IsStudio()
	end)
	return ok and result == true
end

function Env.warn(...)
	if Env.overrides.warn then
		Env.overrides.warn(...)
		return
	end
	warn(...)
end

return Env
