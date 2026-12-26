--[[
	Headless test harness for SpellVFX, run with Lune (https://lune-org.github.io):

		lune run spell-vfx/tests/run.luau

	It loads the real module files into a Roblox-like instance tree, swaps the frame clock,
	camera and raycast for test doubles (through Core/Env), and steps casts frame by frame.
	It checks logic, math and cleanup. It does not render, so it cannot judge how an effect
	looks or measure Roblox frame times; those need Studio (see README).
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local H = {}

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

------------------------------------------------------------------------------------------
-- Engine methods Lune does not implement
------------------------------------------------------------------------------------------

H.emitted = 0
roblox.implementMethod("ParticleEmitter", "Emit", function(_self, n)
	H.emitted += n
end)
roblox.implementMethod("Trail", "Clear", function() end)
roblox.implementMethod("Model", "GetBoundingBox", function(self)
	local minV, maxV
	for _, d in ipairs(self:GetDescendants()) do
		if d:IsA("BasePart") then
			local half = d.Size / 2
			local p = d.CFrame.Position
			local lo, hi = p - half, p + half
			minV = minV and Vector3.new(math.min(minV.X, lo.X), math.min(minV.Y, lo.Y), math.min(minV.Z, lo.Z)) or lo
			maxV = maxV and Vector3.new(math.max(maxV.X, hi.X), math.max(maxV.Y, hi.Y), math.max(maxV.Z, hi.Z)) or hi
		end
	end
	if not minV then
		return CFrame.new(), Vector3.new()
	end
	return CFrame.new((minV + maxV) / 2), maxV - minV
end)

------------------------------------------------------------------------------------------
-- Deterministic Random (Lune's roblox library has no Random)
------------------------------------------------------------------------------------------

local function newRandom(seed)
	local state = math.floor(math.abs(seed or 1)) % 2147483647
	if state == 0 then
		state = 1
	end
	local r = {}
	local function nextFloat()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
	function r:NextNumber(a, b)
		a = a or 0
		b = b or 1
		return a + (b - a) * nextFloat()
	end
	function r:NextInteger(a, b)
		return math.floor(a + (b - a + 1) * nextFloat())
	end
	return r
end
H.newRandom = newRandom

------------------------------------------------------------------------------------------
-- Module loader: mirrors src/ into ModuleScripts, require() resolves through `script`
------------------------------------------------------------------------------------------

local game = Instance.new("DataModel")
local workspace = game:GetService("Workspace")
H.game = game
H.workspace = workspace

local sources = {} -- ModuleScript -> file path
local cache = {}

local function stripExt(name)
	return (string.gsub(name, "%.luau?$", ""))
end

local function mirror(dirPath, parent)
	for _, name in ipairs(fs.readDir(dirPath)) do
		local full = dirPath .. "/" .. name
		if fs.isDir(full) then
			local initPath = nil
			for _, n in ipairs({ "init.lua", "init.luau" }) do
				if fs.isFile(full .. "/" .. n) then
					initPath = full .. "/" .. n
				end
			end
			local inst = Instance.new(initPath and "ModuleScript" or "Folder")
			inst.Name = name
			inst.Parent = parent
			if initPath then
				sources[inst] = initPath
			end
			mirror(full, inst)
		elseif string.match(name, "%.luau?$") and not string.match(name, "^init%.") then
			local inst = Instance.new("ModuleScript")
			inst.Name = stripExt(name)
			inst.Parent = parent
			sources[inst] = full
		end
	end
end

H.warnings = {}

local baseEnv = {}
local function customRequire(target)
	if type(target) == "string" then
		return require(target)
	end
	if cache[target] ~= nil then
		return cache[target]
	end
	local path = sources[target]
	assert(path, "require: unknown module " .. tostring(target))
	local env = setmetatable({ script = target }, { __index = baseEnv })
	local chunk = luau.load(fs.readFile(path), { debugName = path, environment = env, injectGlobals = false })
	local result = chunk()
	cache[target] = result
	return result
end

for k, v in pairs({
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	ColorSequence = roblox.ColorSequence,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	NumberRange = roblox.NumberRange,
	Enum = roblox.Enum,
	game = game,
	workspace = workspace,
	require = customRequire,
	typeof = typeof,
	task = require("@lune/task"),
	math = math,
	string = string,
	table = table,
	os = os,
	print = print,
	pcall = pcall,
	xpcall = xpcall,
	error = error,
	assert = assert,
	ipairs = ipairs,
	pairs = pairs,
	next = next,
	select = select,
	type = type,
	tostring = tostring,
	tonumber = tonumber,
	setmetatable = setmetatable,
	getmetatable = getmetatable,
	rawget = rawget,
	rawset = rawset,
	rawequal = rawequal,
	unpack = table.unpack,
	warn = function(...)
		table.insert(H.warnings, table.concat({ ... }, " "))
	end,
	UserSettings = function()
		error("UserSettings is not available headless")
	end,
	Random = { new = newRandom },
}) do
	baseEnv[k] = v
end

function H.load(srcRoot)
	local rs = game:GetService("ReplicatedStorage")
	local root = Instance.new("ModuleScript")
	root.Name = "SpellVFX"
	root.Parent = rs
	sources[root] = srcRoot .. "/init.lua"
	mirror(srcRoot, root)
	H.root = root
	local SpellVFX = customRequire(root)
	H.Env = customRequire(root.Core.Env)
	H.Pool = customRequire(root.Core.Pool)
	H.Settings = customRequire(root.Core.Settings)
	return SpellVFX
end

------------------------------------------------------------------------------------------
-- Test doubles: frame clock, camera, ground
------------------------------------------------------------------------------------------

local listeners = {}
local function frameHook(fn)
	local entry = { fn = fn, alive = true }
	table.insert(listeners, entry)
	return {
		Disconnect = function()
			entry.alive = false
		end,
	}
end

function H.connectionCount()
	local n = 0
	for _, e in ipairs(listeners) do
		if e.alive then
			n += 1
		end
	end
	return n
end

function H.step(dt)
	local snapshot = table.clone(listeners)
	for _, e in ipairs(snapshot) do
		if e.alive then
			e.fn(dt)
		end
	end
	-- drop dead listeners so the list cannot grow forever
	local keep = {}
	for _, e in ipairs(listeners) do
		if e.alive then
			table.insert(keep, e)
		end
	end
	listeners = keep
end

H.groundFn = function(_x, _z)
	return 0
end

function H.install()
	local Env = H.Env
	Env.frameHook = frameHook
	local cam = Instance.new("Camera")
	cam.FieldOfView = 70
	cam.Parent = workspace
	H.camera = cam
	Env.overrides.Camera = cam
	Env.overrides.Workspace = workspace
	Env.overrides.newRandom = newRandom
	Env.overrides.newRaycastParams = function()
		return {}
	end
	Env.overrides.raycast = function(origin, direction)
		local gy = H.groundFn(origin.X, origin.Z)
		if gy == nil then
			return nil -- open air / void
		end
		if origin.Y >= gy and origin.Y + direction.Y <= gy then
			return { Position = Vector3.new(origin.X, gy, origin.Z) }
		end
		return nil
	end
	Env.overrides.warn = function(...)
		table.insert(H.warnings, table.concat({ ... }, " "))
	end
end

------------------------------------------------------------------------------------------
-- Scene helpers
------------------------------------------------------------------------------------------

function H.makeCaster(pos)
	local m = Instance.new("Model")
	m.Name = "Caster"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(pos)
	root.Parent = m
	local hand = Instance.new("Part")
	hand.Name = "RightHand"
	hand.Size = Vector3.new(0.4, 0.8, 0.4)
	hand.CFrame = CFrame.new(pos + Vector3.new(1.4, 0, -0.4))
	hand.Parent = m
	m.PrimaryPart = root
	m.Parent = workspace
	return m
end

function H.makePet(pos, size)
	local m = Instance.new("Model")
	m.Name = "Pet"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = size
	body.CFrame = CFrame.new(pos + Vector3.new(0, size.Y / 2, 0))
	body.Parent = m
	m.PrimaryPart = body
	m.Parent = workspace
	return m
end

local function finite(n)
	return n == n and n > -1e7 and n < 1e7
end

-- Inspects every visible effect part; returns stats and problems.
function H.inspect(cast, center, casterPos)
	local folder = cast.ctx.folder
	local visible, nearTarget, nearFocus = 0, 0, 0
	local problems = {}
	if folder == nil or folder.Parent == nil then
		return { visible = 0, nearTarget = 0, nearFocus = 0 }, problems
	end
	local focus = cast.ctx.F and cast.ctx.F.Position or casterPos
	for _, d in ipairs(folder:GetChildren()) do
		if d:IsA("BasePart") and d.Name ~= "Anchor" then
			local p = d.CFrame.Position
			local s = d.Size
			if not (finite(p.X) and finite(p.Y) and finite(p.Z) and finite(s.X) and finite(s.Y) and finite(s.Z)) then
				if d.Transparency < 1 then
					table.insert(problems, "non-finite geometry on a visible part")
				end
			elseif d.Transparency < 0.98 then
				visible += 1
				if (p - center).Magnitude < cast.ctx.r * 2.6 + cast.ctx.h then
					nearTarget += 1
				end
				if (p - focus).Magnitude < 4 then
					nearFocus += 1
				end
				local far = math.max((p - center).Magnitude, 0)
				local span = (center - casterPos).Magnitude + 30 + cast.ctx.r * 4
				if far > span then
					table.insert(problems, string.format("visible part %.0f studs from the target", far))
				end
			end
		end
	end
	for _, b in ipairs(cast.ctx._beams or {}) do
		for _, a in ipairs({ b.a0, b.a1 }) do
			local p = a.CFrame.Position
			if (b.vis or 0) > 0 and not (finite(p.X) and finite(p.Y) and finite(p.Z)) then
				table.insert(problems, "non-finite beam attachment")
			end
		end
	end
	return { visible = visible, nearTarget = nearTarget, nearFocus = nearFocus }, problems
end

function H.effectRootChildren()
	local root = workspace:FindFirstChild("SpellVFX_Effects")
	return root and #root:GetChildren() or 0
end

function H.exit(code)
	process.exit(code)
end

return H
