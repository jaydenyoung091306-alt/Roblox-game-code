--[[
	One running catch presentation.

	Lifecycle (driven only by your game's real events):

		casting --(progress reaches 1)--> pending --resolve()--> resolving --> fading --> done
		   |  \__ holdForRelease: idles at HOLD until release()
		   \__ resolve() early: outcome is stored and plays right after contact
		cancel() from any state: immediate unwind, then done

	The cast never decides success. It only shows the outcome you pass to resolve(), and only
	after contact, so a catch or rarity is never shown before the correct event.

	Everything the cast creates (parts, beams, trails, emitters, timers, the frame connection,
	the camera accent) is owned by the cast and removed in _dispose, whatever ended it:
	success, failure, cancel, target removal, caster removal or a script error.
]]
local Env = require(script.Parent.Env)
local Track = require(script.Parent.Track)
local Phases = require(script.Parent.Phases)
local Palette = require(script.Parent.Palette)
local Placement = require(script.Parent.Placement)
local Pool = require(script.Parent.Pool)
local Quality = require(script.Parent.Quality)
local CameraDirector = require(script.Parent.CameraDirector)
local Kit = require(script.Parent.Kit)
local SchoolFail = require(script.Parent.SchoolFail)
local Settings = require(script.Parent.Settings)
local Ease = require(script.Parent.Ease)

local Context = {}
for k, v in pairs(Kit) do
	Context[k] = v
end
Context.__index = Context

function Context:schoolFail(track, parts, origin, duration, delay)
	SchoolFail.run(self, track, parts, origin, duration, delay)
end

-- Runs fn(eased, linear) over `duration` seconds, independent of the cast's phase.
function Context:fx(duration, fn, ease)
	table.insert(self.cast._fx, { t = 0, d = math.max(duration, 1e-3), fn = fn, ease = Ease.resolve(ease) })
end

local Cast = {}
Cast.__index = Cast

local nextId = 0
local rootFolder = nil

local function getRoot()
	if rootFolder == nil or rootFolder.Parent == nil then
		rootFolder = Instance.new("Folder")
		rootFolder.Name = "SpellVFX_Effects"
		rootFolder.Parent = Env.workspace()
	end
	return rootFolder
end

local VALID_OUTCOME = { success = true, failure = true }

function Cast.new(spell, opts)
	nextId += 1
	local id = nextId
	local self = setmetatable({
		id = id,
		spell = spell,
		opts = opts,
		state = "casting",
		outcome = nil,
		released = not opts.holdForRelease,
		done = false,
		finishReason = nil,
		holdTime = 0,
		_fx = {},
		_rt = 0,
		_fadeT = 0,
		_kick = nil,
		_settle = nil,
	}, Cast)

	local folder = Instance.new("Folder")
	folder.Name = string.format("Cast_%d_%s", id, spell.name)
	folder.Parent = getRoot()

	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.05, 0.05, 0.05)
	anchor.CFrame = CFrame.new()
	anchor.Parent = folder

	local spectator = opts.spectator == true
	local quality = spectator and "Low" or Quality.normalize(opts.quality)
	local seed = opts.seed or (id * 7919 + 17)

	local ctx = setmetatable({
		cast = self,
		opts = opts,
		spell = spell,
		school = spell.school,
		pal = Palette[spell.school],
		X = Palette.extra,
		P = Phases,
		folder = folder,
		anchor = anchor,
		quality = quality,
		spectator = spectator,
		reducedMotion = opts.reducedMotion == true,
		flashScale = opts.reducedFlashes and 0.55 or 1,
		seed = seed,
		rng = Env.newRandom(seed),
		time = 0,
		progress = 0,
		tier = 0,
		beats = 0,
		maxBeats = math.max(1, opts.maxBeats or 3),
		main = Track.new("main"),
		lead = nil,
		launch = nil,
		seeking = false,
		disposed = false,
		_parts = {},
		_base = {},
		_vis = {},
		_partColor = {},
		_beams = {},
		_trails = {},
		_timers = {},
		_hooks = {},
		_residual = nil,
		stats = { particles = 0 },
	}, Context)
	self.ctx = ctx
	self._placeState = { folder = folder }

	if not self:_refresh() then
		self:_dispose("no_target")
		return self
	end

	local base = opts.duration or (spell.duration or 1.8) * math.clamp(0.9 + ctx.dist / 80, 0.9, 1.3)
	self.duration = math.max(base, 0.3)

	-- Engine markers: caster animations can sync to these through opts.onMarker.
	for _, m in ipairs(Phases.MARKERS) do
		ctx.main:at(m.at, function()
			if opts.onMarker then
				task.spawn(opts.onMarker, m.name, self)
			end
		end)
	end
	ctx.main:at(Phases.RELEASE, function()
		ctx.launch = ctx.F.Position
		self._kick = { start = ctx.time, amount = opts.fovKick or 4, rise = 0.1, hold = 0.06, fall = 0.5 }
	end)
	ctx.main:at(Phases.CONTACT, function()
		self._settle = { start = ctx.time, amount = -1.2, rise = 0.06, hold = 0, fall = 0.3 }
		if opts.onContact then
			task.spawn(opts.onContact, self)
		end
	end)

	local ok, err = pcall(spell.build, ctx)
	if not ok then
		Env.warn(string.format("[SpellVFX] %s failed to build: %s", spell.name, tostring(err)))
		self:_dispose("error")
		return self
	end

	self.ownsCamera = not spectator and not ctx.reducedMotion and opts.camera ~= false
	if self.ownsCamera then
		CameraDirector.claim(self)
	end

	self._conn = Env.onFrame(function(dt)
		self:_step(dt)
	end)
	return self
end

------------------------------------------------------------------------------------------
-- Public controls
------------------------------------------------------------------------------------------

-- Call on every accepted empowerment beat with the total beats earned so far.
function Cast:empower(beats)
	if self.done or self.state == "cancelling" then
		return
	end
	local ctx = self.ctx
	beats = math.max(ctx.beats, math.floor(beats or (ctx.beats + 1)))
	if beats == ctx.beats then
		return
	end
	ctx.beats = beats
	local tier = 0
	if beats > 0 then
		tier = math.clamp(math.ceil(beats / ctx.maxBeats * 3), 1, 3)
	end
	ctx.tier = tier
	self:_beatPulse(tier)
	if ctx._hooks.empower then
		local ok, err = pcall(ctx._hooks.empower, tier, beats)
		if not ok then
			Env.warn("[SpellVFX] empower hook: " .. tostring(err))
		end
	end
end

-- With holdForRelease, the cast idles at the end of formation until this is called.
function Cast:release()
	self.released = true
end

-- outcome: "success" or "failure", from the server's authoritative result.
function Cast:resolve(outcome)
	if self.done or self.state == "cancelling" or self.state == "resolving" or self.state == "fading" then
		return
	end
	if not VALID_OUTCOME[outcome] then
		Env.warn("[SpellVFX] resolve() expects 'success' or 'failure', got " .. tostring(outcome))
		return
	end
	if self.outcome ~= nil then
		return
	end
	self.outcome = outcome
	self.released = true -- the result is already known; never wait on input that no longer matters
	if self.state == "pending" then
		self:_beginResolve(outcome)
	end
end

function Cast:cancel(reason)
	if self.done or self.state == "cancelling" then
		return
	end
	self.state = "cancelling"
	self.finishReason = reason or "cancelled"
	if self.ownsCamera then
		CameraDirector.release(self)
	end
	local ctx = self.ctx
	local track = Track.new("cancel")
	self.track = track
	self._rt = 0
	if ctx._hooks.cancel then
		ctx._hooks.cancel(track)
	end
	-- Unwind immediately: everything collapses toward where it is and disappears.
	local snap = {}
	for _, p in ipairs(ctx._parts) do
		local v = ctx:visOf(p)
		if v > 0.01 then
			table.insert(snap, { p = p, v = v, size = p.Size, cf = p.CFrame })
		end
	end
	track:span(0, 0.18, function(e)
		for _, s in ipairs(snap) do
			ctx:show(s.p, s.v * (1 - e))
			ctx:place(s.p, s.cf, s.size * (1 - 0.5 * e))
		end
		for _, b in ipairs(ctx._beams) do
			if (b.vis or 0) > 0 then
				b.beam.Transparency = NumberSequence.new(math.min(1, 1 - (b.vis or 0) * (1 - e)))
			end
		end
	end, "inQuad")
	for _, t in ipairs(ctx._trails) do
		t.Enabled = false
	end
end

-- Jump forward after a late event without replaying bursts. progress is 0..1 of the cast.
function Cast:seek(progress)
	if self.done or self.state ~= "casting" then
		return
	end
	local ctx = self.ctx
	local p = math.clamp(progress, ctx.progress, 1)
	if not self.released then
		p = math.min(p, Phases.HOLD)
	end
	ctx.seeking = true
	ctx.progress = p
	local ok, err = pcall(function()
		ctx.main:advance(p, 0)
	end)
	ctx.seeking = false
	if not ok then
		Env.warn("[SpellVFX] seek: " .. tostring(err))
		self:_dispose("error")
	end
end

function Cast:isDone()
	return self.done
end

function Cast:getState()
	return self.state
end

function Cast:destroy()
	self:_dispose("destroyed")
end

------------------------------------------------------------------------------------------
-- Internals
------------------------------------------------------------------------------------------

function Cast:_refresh()
	local opts = self.opts
	local ctx = self.ctx
	local targetAlive = Placement.isAlive(opts.target)
	if not targetAlive then
		return false
	end
	local s = Placement.sample(self._placeState, opts)
	if s == nil then
		return false
	end
	ctx.T = s.T
	ctx.F = s.F
	ctx.C = s.C
	ctx.center = s.center
	ctx.ground = s.ground
	ctx.size = s.size
	ctx.r = s.r
	ctx.h = s.h
	ctx.cy = s.cy
	ctx.dist = s.dist
	if ctx.lead == nil then
		ctx.lead = s.F.Position
	end
	return true
end

function Cast:_beatPulse(tier)
	local ctx = self.ctx
	local pos = (ctx.progress < Phases.RELEASE) and ctx.F.Position or (ctx.lead or ctx.F.Position)
	local ring = ctx:part("Ball", ctx.pal.edge, { material = "neon", transparency = 0.2 })
	local size = 0.5 + 0.25 * tier
	ctx:fx(0.2, function(e)
		ctx:place(ring, CFrame.new(pos), Vector3.new(1, 1, 1) * size * (0.4 + 1.2 * e))
		ctx:show(ring, (1 - e) * ctx.flashScale)
	end, "outCubic")
	ctx:burst("pins", pos, 4 + tier * 2, { color = ctx.pal.edge, speed = { 3, 6 }, essential = true })
end

function Cast:_beginResolve(outcome)
	local ctx = self.ctx
	self.state = "resolving"
	self.finishReason = outcome
	local track = Track.new(outcome)
	self.track = track
	self._rt = 0
	local hook = ctx._hooks[outcome]
	if hook then
		hook(track)
	elseif outcome == "failure" then
		ctx:schoolFail(track, ctx._parts, ctx.center)
	end
	if track.length < 0.2 then
		track:at(0.2, function() end)
	end
	if self.opts.onResolved then
		task.spawn(self.opts.onResolved, outcome, self)
	end
end

function Cast:_startFade()
	local ctx = self.ctx
	self.state = "fading"
	self._fadeT = 0
	self._fadeSnap = {}
	for _, p in ipairs(ctx._parts) do
		local v = ctx:visOf(p)
		if v > 0.01 then
			table.insert(self._fadeSnap, { p = p, v = v, residual = p == ctx._residual })
		end
	end
	for _, b in ipairs(ctx._beams) do
		b._fadeFrom = b.vis or 0
	end
end

function Cast:_step(dt)
	if self.done then
		return
	end
	if Settings.paused then
		return
	end
	dt = math.min(dt, Settings.maxFrameStep) * Settings.timeScale * (self.opts.speed or 1)
	if dt <= 0 then
		return
	end
	local ok, err = pcall(self._advance, self, dt)
	if not ok then
		Env.warn(string.format("[SpellVFX] %s errored, cleaning up: %s", self.spell.name, tostring(err)))
		self:_dispose("error")
	end
end

function Cast:_advance(dt)
	local ctx = self.ctx
	ctx.time += dt

	-- Cast-scoped timers.
	local i = 1
	while i <= #ctx._timers do
		local tm = ctx._timers[i]
		if ctx.time >= tm.at then
			table.remove(ctx._timers, i)
			tm.fn()
		else
			i += 1
		end
	end

	-- Fire-and-forget effects (beat pulses etc.).
	i = 1
	while i <= #self._fx do
		local f = self._fx[i]
		f.t += dt
		local a = math.min(f.t / f.d, 1)
		f.fn(f.ease(a), a)
		if a >= 1 then
			table.remove(self._fx, i)
		else
			i += 1
		end
	end
	if self.done then
		return
	end

	-- Anchors follow a moving creature right through contact.
	local preContact = self.state == "casting"
	local casterGone = typeof(self.opts.caster) == "Instance" and self.opts.caster.Parent == nil
	if not self:_refresh() or (casterGone and preContact) then
		if preContact then
			self:cancel(casterGone and "caster_removed" or "target_removed")
		end
		-- After contact the presentation finishes on the last known frame.
	end

	local state = self.state
	if state == "casting" then
		local p = ctx.progress + dt / self.duration
		if not self.released and p >= Phases.HOLD then
			p = Phases.HOLD
			self.holdTime += dt
		end
		ctx.progress = math.min(p, 1)
		ctx.main:advance(ctx.progress, dt)
		if ctx.progress >= 1 and self.state == "casting" then
			if self.outcome then
				self:_beginResolve(self.outcome)
			else
				self.state = "pending"
				self._pendingStart = ctx.time
			end
		end
	elseif state == "pending" then
		ctx.main:advance(1, dt)
		local waited = ctx.time - self._pendingStart
		if ctx._hooks.pending then
			ctx._hooks.pending(waited, dt)
		end
		-- Never invent an outcome: if the result never arrives, quietly unwind instead.
		if waited > (self.opts.pendingTimeout or 10) then
			self:cancel("timeout")
		end
	elseif state == "resolving" then
		self._rt += dt
		self.track:advance(self._rt, dt)
		if self.track:isFinished() and self._rt >= self.track.length + (self.opts.linger or 0.35) then
			self:_startFade()
		end
	elseif state == "fading" then
		self._fadeT += dt
		local dur = 0.35
		local a = math.min(self._fadeT / dur, 1)
		for _, s in ipairs(self._fadeSnap) do
			local local_a = s.residual and Ease.sub(a, 0.5, 1) or a
			ctx:show(s.p, s.v * (1 - Ease.inOutSine(local_a)))
		end
		for _, b in ipairs(ctx._beams) do
			if (b._fadeFrom or 0) > 0 then
				b:show(b._fadeFrom * (1 - a))
			end
		end
		if a >= 1 then
			self:_dispose(self.finishReason or "finished")
		end
	elseif state == "cancelling" then
		self._rt += dt
		self.track:advance(self._rt, dt)
		if self._rt >= 0.2 and self.track:isFinished() then
			self:_dispose(self.finishReason or "cancelled")
		end
	end

	-- Camera accent (additive and owned; see CameraDirector).
	if self.ownsCamera and not self.done then
		local offset = CameraDirector.offsetAt(self._kick, ctx.time) + CameraDirector.offsetAt(self._settle, ctx.time)
		CameraDirector.update(self, offset)
	end
end

function Cast:_dispose(reason)
	if self.done then
		return
	end
	self.done = true
	self.state = "done"
	self.finishReason = self.finishReason or reason
	local ctx = self.ctx
	ctx.disposed = true
	if self._conn then
		self._conn:Disconnect()
		self._conn = nil
	end
	CameraDirector.release(self)
	for _, p in ipairs(ctx._parts) do
		Pool.release(p)
	end
	ctx._parts = {}
	ctx._base = {}
	ctx._vis = {}
	ctx._beams = {}
	ctx._trails = {}
	ctx._timers = {}
	ctx._hooks = {}
	self._fx = {}
	if ctx.folder then
		ctx.folder:Destroy()
	end
	if self.onDisposed then
		self.onDisposed(self)
	end
	if self.opts.onFinished then
		task.spawn(self.opts.onFinished, reason, self)
	end
end

return Cast
