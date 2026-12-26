-- Easing curves used by every spell. All take a linear 0..1 value and return an eased value.
local Ease = {}

local function clamp01(x)
	if x < 0 then
		return 0
	elseif x > 1 then
		return 1
	end
	return x
end
Ease.clamp01 = clamp01

function Ease.linear(t)
	return t
end

function Ease.inQuad(t)
	return t * t
end

function Ease.outQuad(t)
	return 1 - (1 - t) * (1 - t)
end

function Ease.inCubic(t)
	return t * t * t
end

function Ease.outCubic(t)
	local u = 1 - t
	return 1 - u * u * u
end

function Ease.inOutCubic(t)
	if t < 0.5 then
		return 4 * t * t * t
	end
	local u = -2 * t + 2
	return 1 - u * u * u / 2
end

function Ease.inOutSine(t)
	return -(math.cos(math.pi * t) - 1) / 2
end

function Ease.outExpo(t)
	if t >= 1 then
		return 1
	end
	return 1 - 2 ^ (-10 * t)
end

function Ease.inExpo(t)
	if t <= 0 then
		return 0
	end
	return 2 ^ (10 * t - 10)
end

-- Overshoot then settle: the "lock" feel for latches, clasps and crystal caps.
function Ease.outBack(t)
	local c1 = 1.70158
	local c3 = c1 + 1
	local u = t - 1
	return 1 + c3 * u * u * u + c1 * u * u
end

-- Small elastic recoil used for Nature growth (stems spring back once or twice).
function Ease.outElastic(t)
	if t <= 0 then
		return 0
	elseif t >= 1 then
		return 1
	end
	return 2 ^ (-9 * t) * math.sin((t * 10 - 0.75) * (2 * math.pi) / 3) + 1
end

-- Hard snap with one small overshoot: crowns, clasps, star alignments.
function Ease.snap(t)
	if t < 0.7 then
		return Ease.inCubic(t / 0.7) * 1.06
	end
	local u = (t - 0.7) / 0.3
	return 1.06 - 0.06 * Ease.outCubic(u)
end

function Ease.smooth(t)
	return t * t * (3 - 2 * t)
end

-- Remap a value from [a, b] to [0, 1], clamped. Used to stagger pieces inside one span.
function Ease.sub(t, a, b)
	if b <= a then
		return t >= b and 1 or 0
	end
	return clamp01((t - a) / (b - a))
end

-- A 0 -> 1 -> 0 pulse with the peak at `peak`.
function Ease.pulse(t, peak)
	peak = peak or 0.5
	if t <= peak then
		return Ease.smooth(clamp01(t / peak))
	end
	return 1 - Ease.smooth(clamp01((t - peak) / (1 - peak)))
end

function Ease.lerp(a, b, t)
	return a + (b - a) * t
end

function Ease.resolve(name)
	if type(name) == "function" then
		return name
	end
	if name == nil then
		return Ease.linear
	end
	local fn = Ease[name]
	assert(type(fn) == "function", "Unknown ease: " .. tostring(name))
	return fn
end

return Ease
