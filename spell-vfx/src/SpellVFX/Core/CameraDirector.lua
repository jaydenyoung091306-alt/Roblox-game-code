--[[
	Restrained, additive camera accents: a 3-5 degree field-of-view push on release and a short
	settle on contact. It never takes the camera over, never cuts and never shakes.

	Only one cast owns the accent at a time. The offset is applied on top of whatever FOV other
	systems set, and removed exactly, so the camera never drifts after hundreds of catches.
	A stale cast can never restore over a newer one.
]]
local Env = require(script.Parent.Env)
local Ease = require(script.Parent.Ease)

local CameraDirector = {
	owner = nil,
	applied = 0,
}

function CameraDirector.claim(token)
	if CameraDirector.owner ~= nil and CameraDirector.owner ~= token then
		CameraDirector._setOffset(0) -- previous cast loses the accent immediately
	end
	CameraDirector.owner = token
end

-- FieldOfView is stored as a 32-bit float, so adding and subtracting offsets would drift a
-- little every catch. Instead remember the exact base value and write base + offset. If some
-- other system changed the FOV since our last write, adopt its value as the new base.
function CameraDirector._setOffset(offset)
	local cam = Env.camera()
	if cam then
		local current = cam.FieldOfView
		if CameraDirector.base == nil or CameraDirector.applied == 0 then
			CameraDirector.base = current
		elseif CameraDirector.lastWritten == nil or math.abs(current - CameraDirector.lastWritten) > 0.01 then
			CameraDirector.base = current - CameraDirector.applied
		end
		local nextFov = math.clamp(CameraDirector.base + offset, 1, 120)
		cam.FieldOfView = nextFov
		CameraDirector.lastWritten = cam.FieldOfView
		if offset == 0 then
			CameraDirector.base = nil
		end
	end
	CameraDirector.applied = offset
end

-- profile: list of { t0, t1, from, to } in seconds since the accent started.
function CameraDirector.offsetAt(kick, elapsed)
	if kick == nil then
		return 0
	end
	local e = elapsed - kick.start
	if e < 0 then
		return 0
	end
	local rise, hold, fall = kick.rise, kick.hold, kick.fall
	if e < rise then
		return kick.amount * Ease.outCubic(e / rise)
	elseif e < rise + hold then
		return kick.amount
	elseif e < rise + hold + fall then
		return kick.amount * (1 - Ease.inOutSine((e - rise - hold) / fall))
	end
	return 0
end

function CameraDirector.update(token, offset)
	if CameraDirector.owner ~= token then
		return
	end
	if math.abs(offset - CameraDirector.applied) > 1e-4 then
		CameraDirector._setOffset(offset)
	end
end

function CameraDirector.release(token)
	if CameraDirector.owner ~= token then
		return -- a newer cast owns the camera; do not touch it
	end
	CameraDirector._setOffset(0)
	CameraDirector.owner = nil
end

return CameraDirector
