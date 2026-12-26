--[[
	Saturn's Lock (Star)
	Gesture  slide a tilted band off the wrist.
	Shape    it grows into a broad elliptical disk viewed nearly edge-on around the creature.
	Contact  a small moon moves around the rim and drops into a visible notch, snapping the disk
	         into a vertical clasp (a side-on ring, so the face stays clear).
	Empower  1: a tighter ring. 2: the disk bands counter-rotate.
	         3: a smaller moon travels the opposite way into a second notch.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Saturn's Lock", school = "Star", order = 4, duration = 1.9, aliases = { "Saturns Lock" } }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local SEG = ctx:q(28, 22, 16)
	local NOTCH = 0.22 -- radians of gap for each notch

	local bandA = ctx:poly(SEG, pal.body, 0.22, { depth = 0.04, material = "glass", transparency = 0.15 })
	local bandB = ctx:poly(SEG, pal.glow, 0.08, { depth = 0.05 })
	local moon = ctx:part("Ball", pal.edge, { material = "neon" })
	local moon2, notch2 = nil, nil
	ctx:light(moon, pal.edge, 6, 1)
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.06) })

	-- cf: ring centre frame; ring lies in cf's XZ plane. tilt about X. Notches at angle n1/n2.
	local spin = 0
	local function ringPts(cf, R, a0, a1, n, squash)
		local pts = {}
		for i = 1, n + 1 do
			local a = a0 + (a1 - a0) * (i - 1) / n
			pts[i] = cf:PointToWorldSpace(Vector3.new(math.cos(a) * R, 0, math.sin(a) * R * (squash or 1)))
		end
		return pts
	end
	local function drawRing(cf, R, vis, notched, width)
		-- With a notch at angle 0 (and pi at tier 3) the ring is drawn as an open arc.
		local a0 = notched and NOTCH / 2 or 0
		local a1 = math.pi * 2 - (notched and NOTCH / 2 or 0)
		bandA:draw(ringPts(cf * CFrame.Angles(0, spin, 0), R, a0, a1, SEG), 1, vis, function()
			return width or 0.22
		end)
		bandB:draw(ringPts(cf * CFrame.Angles(0, ctx.tier >= 2 and -spin or spin, 0), R * 1.06, a0, a1, SEG), 1, vis)
	end

	ctx.main:span(0, P.RELEASE, function(_, a)
		-- The band slides off the wrist (from the caster's hand toward the focus) tilted.
		local slide = Ease.outCubic(Ease.sub(a, 0.3, 0.9))
		local wrist = ctx:cp(0.5, 0.9, -0.3)
		local pos = wrist:Lerp(ctx.F.Position, slide)
		local cf = CFrame.new(pos) * ctx.F.Rotation * CFrame.Angles(math.rad(70), 0, math.rad(20))
		drawRing(cf, 0.2 + 0.1 * slide, Ease.sub(a, 0.1, 0.3), false, 0.06)
		ctx:setLead(pos)
	end)

	local function R()
		return (math.max(ctx.r, ctx.h * 0.5) + 0.9) * (ctx.tier >= 1 and 0.9 or 1)
	end
	local function centerCf()
		return ctx:tcf(CFrame.new(0, ctx.cy, 0))
	end
	-- Edge-on: a nearly horizontal tilt. Vertical clasp: rotate to a side-on (YZ) plane.
	local function diskCf(clasp)
		local edge = CFrame.Angles(math.rad(8), 0, math.rad(6))
		local vert = CFrame.Angles(0, 0, math.pi / 2)
		return centerCf() * edge:Lerp(vert, clasp)
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		spin += 0.03
		local e = Ease.inOutSine(a)
		local pos = ctx:path(e, { to = centerCf().Position, lift = 0.2 })
		local rot = (ctx.F.Rotation * CFrame.Angles(math.rad(70), 0, math.rad(20))):Lerp(diskCf(0).Rotation, e)
		drawRing(CFrame.new(pos) * rot, Ease.lerp(0.3, R(), Ease.outCubic(Ease.sub(a, 0.3, 1))), 1, false, Ease.lerp(0.06, 0.32, a))
		ctx:setLead(pos)
	end)

	-- The moon rides the rim (from the front, around), then drops into the notch at angle 0.
	local function rimPos(cf, Rr, ang, drop)
		local p = cf:PointToWorldSpace(Vector3.new(math.cos(ang) * Rr, 0, math.sin(ang) * Rr))
		return p + cf.UpVector * (1 - drop) * 0.35
	end
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			moon2 = ctx:part("Ball", pal.glow, { material = "neon" })
			notch2 = ctx:part("Block", pal.dark, { material = "smooth" })
		end
	end)
	local function hold(ride, clasp, vis, notchOpen)
		local cf = diskCf(clasp)
		local Rr = R()
		drawRing(cf, Rr, vis, notchOpen, 0.32)
		-- From the front (pi/2) clockwise around to the notch (0 = 2pi), with a drop at the end.
		local ang = math.pi / 2 + ride * (math.pi * 1.5)
		local drop = Ease.outBack(Ease.sub(ride, 0.85, 1))
		ctx:place(moon, CFrame.new(rimPos(cf * CFrame.Angles(0, spin, 0), Rr * 1.03, ang - spin, drop)), Vector3.new(0.35, 0.35, 0.35))
		ctx:show(moon, vis)
		if moon2 then
			-- The opposite way round, into a second notch at pi (marked by a dark keystone).
			local ang2 = math.pi / 2 - ride * (math.pi * 1.5)
			ctx:place(moon2, CFrame.new(rimPos(cf * CFrame.Angles(0, spin, 0), Rr * 1.03, ang2 - spin, drop)), Vector3.new(0.24, 0.24, 0.24))
			ctx:show(moon2, vis)
			ctx:place(notch2, cf * CFrame.Angles(0, spin, 0) * CFrame.new(-Rr * 1.03, 0, 0), Vector3.new(0.3, 0.36, 0.18))
			ctx:show(notch2, vis)
		end
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		spin = spin * (1 - Ease.sub(a, 0.4, 0.7)) -- the spin stops for a precise alignment
		local ride = Ease.inOutSine(Ease.sub(a, 0, 0.65))
		local clasp = Ease.outBack(Ease.sub(a, 0.68, 0.95))
		hold(ride, clasp, 1, true)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pins", centerCf().Position, 12, { color = pal.glow, essential = true })
	end)
	ctx:onPending(function()
		hold(1, 1, 1, true)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.4, function(e)
			hold(1, 1, 1, true)
			moon.Color = pal.edge:Lerp(Color3.new(1, 1, 1), Ease.pulse(e, 0.3) * 0.6 * ctx.flashScale)
		end)
		tr:at(0.35, function()
			ctx:residual(moon)
		end)
	end)
end

return Spell
