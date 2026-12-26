--[[
	Gravity Well (Star)
	Gesture  squeeze a sparse cloud of pin lights into a dark marble, then flick it overhead.
	Shape    nearby star streaks bend toward an empty center; floating fragments hang briefly,
	         then fall inward in sequence.
	Contact  the dark disk collapses edge-on into a bright line.
	Empower  1: a tighter well. 2: the streaks curl further around the center.
	         3: a second plane of fragments bends at right angles to the first.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Gravity Well", school = "Star", order = 6, duration = 1.9 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local PINS = ctx:q(10, 8, 6)
	local STREAKS = ctx:q(8, 6, 4)
	local FRAGS = ctx:q(10, 8, 6)

	local pins = ctx:parts(PINS, "Ball", pal.glow, { material = "neon" })
	local marble = ctx:part("Ball", pal.dark, { material = "glass", transparency = 0.05 })
	local marbleRim = ctx:part("Ball", pal.body, { material = "neon", transparency = 0.7 })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local squeeze = Ease.inCubic(Ease.sub(a, 0.1, 0.7))
		for i, p in ipairs(pins) do
			local ang = i * 2.39996 + a * 2
			local r = Ease.lerp(0.8, 0.02, squeeze)
			local pos = ctx:fp(math.cos(ang) * r, 0.25 + math.sin(ang * 1.3) * r * 0.6, math.sin(ang) * r * 0.5)
			ctx:place(p, CFrame.new(pos), Vector3.new(0.07, 0.07, 0.07))
			ctx:show(p, Ease.sub(a, 0, 0.15) * (1 - Ease.sub(a, 0.65, 0.75)))
		end
		local m = Ease.outBack(Ease.sub(a, 0.6, 0.85))
		ctx:place(marble, CFrame.new(ctx:fp(0, 0.25, 0)), Vector3.new(0.28, 0.28, 0.28) * m)
		ctx:place(marbleRim, CFrame.new(ctx:fp(0, 0.25, 0)), Vector3.new(0.36, 0.36, 0.36) * m)
		ctx:show(marble, Ease.sub(a, 0.6, 0.65))
		ctx:show(marbleRim, Ease.sub(a, 0.6, 0.65))
		ctx:setLead(ctx:fp(0, 0.25, 0))
	end)

	-- The well: a dark disk behind the creature facing the caster, centred at the creature.
	local disk = ctx:part("Cylinder", pal.dark, { material = "smooth", transparency = 0.05 })
	local diskRim = ctx:poly(ctx:q(24, 18, 12), pal.body, 0.07)
	local line = ctx:part("Block", pal.edge, { material = "neon" })
	local function wellCf()
		return ctx:tcf(CFrame.new(0, ctx.cy, -ctx.r * 0.6 - 0.2))
	end
	local function wellR()
		return (math.max(ctx.r, ctx.h * 0.5) + 1.2) * (ctx.tier >= 1 and 0.9 or 1)
	end
	-- collapse: 0 face-on disk, 1 edge-on (a bright line).
	local function poseDisk(grow, collapse, vis)
		local Rr = wellR() * grow
		local cf = wellCf() * CFrame.Angles(0, collapse * math.pi / 2 * 0.98, 0)
		ctx:place(disk, cf * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(0.06, Rr * 2, Rr * 2))
		ctx:show(disk, vis * (1 - Ease.sub(collapse, 0.85, 1)))
		diskRim:draw(ctx.discPoints(cf, Rr, 0, math.pi * 2, #diskRim.segs + 1), 1, vis * (1 - Ease.sub(collapse, 0.9, 1)))
		-- Edge-on, the disk becomes a bright horizontal line through the creature's centre.
		local l = Ease.sub(collapse, 0.75, 1)
		ctx:place(line, wellCf(), Vector3.new(wellR() * 2.4 * l + 0.01, 0.16, 0.16))
		ctx:show(line, vis * l)
	end

	-- Streaks: star trails beyond the disk, bending toward the empty center.
	local streaks = {}
	for i = 1, STREAKS do
		streaks[i] = ctx:poly(6, pal.glow, 0.05)
	end
	local function drawStreaks(bend, vis)
		local c = wellCf()
		local Rr = wellR()
		local curl = ctx.tier >= 2 and 1.6 or 1.1
		for i, s in ipairs(streaks) do
			local a0 = (i - 1) / STREAKS * math.pi * 2
			s:drawFn(function(u)
				-- From far out, spiralling in toward the centre as the bend grows.
				local r = Rr * (1.9 - u * (0.9 + 0.6 * bend))
				local a = a0 + u * bend * curl
				return c:PointToWorldSpace(Vector3.new(math.cos(a) * r, math.sin(a) * r, 0.1))
			end, 1, vis)
		end
	end
	-- Fragments: shards hanging around the creature, then falling inward one after another.
	local frags = {}
	local function addFrags(plane)
		for i = 1, FRAGS do
			table.insert(frags, { part = ctx:part("Block", i % 2 == 0 and pal.body or pal.glow, { material = "glass", transparency = 0.1 }), i = i, plane = plane })
		end
	end
	addFrags(1)
	local function poseFrags(hang, fall, vis)
		local c = ctx:tcf(CFrame.new(0, ctx.cy, 0))
		local Rr = wellR() * 0.95
		for _, f in ipairs(frags) do
			local a = (f.i - 1) / FRAGS * math.pi * 2 + (f.plane == 2 and 0.3 or 0)
			local k = Ease.inCubic(Ease.sub(fall, (f.i - 1) / FRAGS * 0.6, (f.i - 1) / FRAGS * 0.6 + 0.35))
			local r = Rr * (1 - 0.75 * k)
			-- Plane 1 is the disk plane (XY, facing the caster); plane 2 is at right angles (YZ),
			-- tilted back so its front fragments stay clear of the face.
			local off = f.plane == 1 and Vector3.new(math.cos(a) * r, math.sin(a) * r, 0) or Vector3.new(0, math.sin(a) * r, -math.abs(math.cos(a)) * r)
			local pos = c:PointToWorldSpace(off) + Vector3.new(0, math.sin(ctx.time * 2 + f.i) * 0.08 * (1 - k), 0)
			ctx:place(f.part, CFrame.new(pos) * CFrame.Angles(f.i, ctx.time * (1 + k * 4), 0), Vector3.new(0.3, 0.18, 0.08) * (1 - 0.6 * k))
			ctx:show(f.part, vis * Ease.sub(hang, (f.i - 1) / FRAGS * 0.5, (f.i - 1) / FRAGS * 0.5 + 0.2) * (1 - Ease.sub(k, 0.9, 1)))
		end
	end

	ctx.main:at(P.RELEASE, function()
		ctx:showAll(pins, 0)
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		ctx:showAll(pins, 0)
		-- Flick overhead: the marble arcs high, then sinks into the well's centre.
		local pos = ctx:path(Ease.inOutSine(a), { to = wellCf().Position, lift = 0.6 })
		ctx:place(marble, CFrame.new(pos), Vector3.new(0.3, 0.3, 0.3))
		ctx:place(marbleRim, CFrame.new(pos), Vector3.new(0.4, 0.4, 0.4))
		local g = Ease.outCubic(Ease.sub(a, 0.55, 1))
		poseDisk(g, 0, Ease.sub(a, 0.55, 0.65))
		drawStreaks(g * 0.4, Ease.sub(a, 0.6, 0.8))
		poseFrags(Ease.sub(a, 0.6, 1), 0, 1)
		ctx:setLead(pos)
	end)
	ctx.main:at(P.TOUCH, function()
		ctx:show(marble, 0)
		ctx:show(marbleRim, 0)
		if ctx.tier >= 3 then
			addFrags(2)
		end
	end)
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		poseDisk(1, Ease.inExpo(Ease.sub(a, 0.55, 0.95)), 1)
		drawStreaks(0.4 + 0.6 * Ease.sub(a, 0, 0.6), 1 - Ease.sub(a, 0.7, 0.95))
		poseFrags(1, Ease.sub(a, 0.1, 0.9), 1)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pins", wellCf().Position, 14, { color = pal.glow, essential = true })
	end)
	ctx:onPending(function()
		poseDisk(1, 1, 1)
		poseFrags(1, 1, 1)
	end)
	ctx:onSuccess(function(tr)
		local dot = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.45, function(e)
			poseDisk(1, 1, 1 - Ease.sub(e, 0.5, 1) * 0.5)
			ctx:place(dot, wellCf(), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(Ease.sub(e, 0.2, 0.6)))
			ctx:show(dot, Ease.sub(e, 0.2, 0.3))
		end)
		tr:at(0.4, function()
			ctx:residual(dot)
		end)
	end)
end

return Spell
