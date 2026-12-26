--[[
	A Track is a small timeline. Time only moves forward (advance), and:

	* at(time, fn)            fires fn exactly once when time is crossed, even if a slow frame
	                          jumps straight past it. Events fire in time order.
	* span(t0, t1, fn, ease)  calls fn(eased, linear) every frame while inside [t0, t1]. If a
	                          frame skips past t1 the span still gets one last call with 1, so
	                          every shape lands on its end pose.
	* every(t0, fn)           calls fn(elapsedSinceT0, dt) every frame after t0 (idle loops).

	The main cast timeline uses normalized progress (0..1 = cast to contact). Resolution
	tracks (success / failure / cancel) use seconds.
]]
local Ease = require(script.Parent.Ease)

local Track = {}
Track.__index = Track

function Track.new(name)
	return setmetatable({
		name = name or "track",
		t = -1e-9,
		events = {},
		spans = {},
		loops = {},
		length = 0,
		order = 0,
	}, Track)
end

function Track:at(time, fn)
	self.order += 1
	table.insert(self.events, { time = time, fn = fn, done = false, order = self.order })
	if time > self.length then
		self.length = time
	end
	return self
end

function Track:span(t0, t1, fn, ease)
	self.order += 1
	table.insert(self.spans, {
		t0 = t0,
		t1 = math.max(t1, t0),
		fn = fn,
		ease = Ease.resolve(ease),
		done = false,
		order = self.order,
	})
	if t1 > self.length then
		self.length = t1
	end
	return self
end

function Track:every(t0, fn)
	table.insert(self.loops, { t0 = t0, fn = fn })
	return self
end

-- Fires every due event in time order. Events may schedule new events; those are picked up
-- in the same pass if they are already due.
function Track:_fireEvents(now)
	while true do
		local best = nil
		for _, ev in ipairs(self.events) do
			if not ev.done and ev.time <= now then
				if best == nil or ev.time < best.time or (ev.time == best.time and ev.order < best.order) then
					best = ev
				end
			end
		end
		if best == nil then
			return
		end
		best.done = true
		best.fn()
	end
end

function Track:advance(now, dt)
	if now < self.t then
		now = self.t -- time never runs backwards
	end
	self.t = now
	self:_fireEvents(now)

	local i = 1
	while i <= #self.spans do
		local s = self.spans[i]
		if not s.done and now >= s.t0 then
			local a
			if s.t1 <= s.t0 then
				a = 1
			else
				a = Ease.clamp01((now - s.t0) / (s.t1 - s.t0))
			end
			if a >= 1 then
				s.done = true
				a = 1
			end
			s.fn(s.ease(a), a)
		end
		i += 1
	end

	for _, loop in ipairs(self.loops) do
		if now >= loop.t0 then
			loop.fn(now - loop.t0, dt or 0)
		end
	end
end

function Track:isFinished()
	if self.t < self.length then
		return false
	end
	for _, s in ipairs(self.spans) do
		if not s.done then
			return false
		end
	end
	return true
end

return Track
