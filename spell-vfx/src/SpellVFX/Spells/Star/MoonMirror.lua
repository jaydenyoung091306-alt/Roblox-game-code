--[[
	Moon Mirror (Star)
	Gesture  turn the palm toward the camera like a mirror.
	Shape    a thin silver crescent rolls along the mirror's edge toward the target, turns
	         face-on and reveals a simplified reflected silhouette.
	Contact  the real and mirrored outlines meet as the crescent closes. The reflection performs
	         the catch, and the crescent outline is kept through the peak (silver and pale blue,
	         never washed to white).
	Empower  1: a tighter crescent. 2: the reflection slides in with a parallax lag.
	         3: a second crescent rotates across the first for a brief eclipse.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Moon Mirror", school = "Star", order = 1, duration = 1.9 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local ARC = ctx:q(18, 14, 10)

	-- The palm mirror: a silver disc facing the camera with a pale rim.
	local mirror = ctx:part("Cylinder", pal.dark, { material = "glass", transparency = 0.2 })
	local mirrorRim = ctx:poly(ctx:q(17, 13, 9), X.silver, 0.04)
	ctx:motes(7, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.06) })

	-- Crescent: outer arc + inner arc whose centre is shifted toward the opening.
	local outer = ctx:poly(ARC, X.silver, 0.08)
	local inner = ctx:poly(ARC, pal.glow, 0.05)
	local outer2, inner2, shade = nil, nil, nil
	-- cf: vertical plane (XY) facing along its Z. span: outer arc angle (closing to 2pi).
	local function crescentPts(cf, R, span, phase)
		local a0 = phase - span / 2
		local off = R * 0.45 * (1 - span / (math.pi * 2)) -- the hollow shrinks as it closes
		local o = ctx.discPoints(cf, R, a0, a0 + span, ARC + 1)
		local icf = cf * CFrame.new(math.cos(phase + math.pi) * -off, math.sin(phase + math.pi) * -off, 0)
		local i = ctx.discPoints(icf, R * (0.82 + 0.16 * span / (math.pi * 2)), a0, a0 + span, ARC + 1)
		return o, i
	end
	local function drawCrescent(oP, iP, cf, R, span, phase, vis)
		local o, i = crescentPts(cf, R, span, phase)
		oP:draw(o, 1, vis)
		iP:draw(i, 1, vis)
	end

	ctx.main:span(0, P.RELEASE, function(_, a)
		local turn = Ease.outCubic(Ease.sub(a, 0.05, 0.4))
		local cf = ctx:fcf(CFrame.new(0, 0.2, 0)) * CFrame.Angles(0, math.pi * (1 - turn) * 0.5, 0)
		ctx:place(mirror, cf * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(0.04, 0.7, 0.7))
		ctx:show(mirror, Ease.sub(a, 0, 0.2))
		mirrorRim:draw(ctx.discPoints(cf, 0.36, 0, math.pi * 2, #mirrorRim.segs + 1), turn, 1)
		-- The crescent rolls along the mirror's edge, then leaves from the top.
		local roll = Ease.inOutSine(Ease.sub(a, 0.45, 1))
		drawCrescent(outer, inner, cf * CFrame.new(math.cos(roll * math.pi * 2) * 0.36, math.sin(roll * math.pi * 2) * 0.36, -0.02), 0.2, math.pi * 1.1, roll * math.pi * 2 + math.pi, Ease.sub(a, 0.45, 0.55))
		ctx:setLead(cf.Position)
	end)

	-- The creature's simplified silhouette outline (a rounded rectangle in the front plane),
	-- and its reflection which starts mirrored to the side.
	local real = ctx:poly(ctx:q(20, 16, 12), X.silver, 0.05)
	local mirrored = ctx:poly(ctx:q(20, 16, 12), pal.glow, 0.05)
	local function outlineFn(cf, w, h)
		return function(u)
			local a = u * math.pi * 2
			-- Superellipse: blocky like the game's characters.
			local c, s = math.cos(a), math.sin(a)
			local x = (math.abs(c) ^ 0.5) * (c < 0 and -1 or 1) * w
			local y = (math.abs(s) ^ 0.5) * (s < 0 and -1 or 1) * h
			return cf:PointToWorldSpace(Vector3.new(x, y, 0))
		end
	end
	local function frontCf(dx)
		return ctx:tcf(CFrame.new(dx or 0, ctx.cy, ctx.r * 0.35 + 0.1))
	end
	local function moonCf()
		return ctx:tcf(CFrame.new(0, ctx.cy, ctx.r * 0.35 + 0.15))
	end
	local function moonR()
		return math.max(ctx.r, ctx.h * 0.5) * 1.25 * (ctx.tier >= 1 and 0.92 or 1)
	end

	-- Travel: the crescent rolls forward (spinning in its own plane), then turns face-on.
	local trailPart = ctx:part("Ball", X.silver, { material = "neon" })
	local trail = ctx:trail(trailPart, pal.glow, 0.2, 0.3, { enabled = false })
	ctx.main:at(P.RELEASE, function()
		ctx:show(mirror, 0)
		mirrorRim:hide()
		trail.Enabled = true
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		ctx:show(mirror, 0)
		local e = Ease.inOutSine(a)
		local pos = ctx:path(e, { to = moonCf().Position, lift = 0.2 })
		local face = Ease.outCubic(Ease.sub(a, 0.6, 1))
		-- Rolling: the crescent's plane is vertical and edge-on to the camera, then turns face-on.
		local dir = (moonCf().Position - (ctx.launch or ctx.F.Position))
		local rollCf = ctx.look(pos, dir) * CFrame.Angles(0, math.pi / 2 * (1 - face), 0)
		local R = Ease.lerp(0.3, moonR(), Ease.outCubic(Ease.sub(a, 0.4, 1)))
		drawCrescent(outer, inner, rollCf, R, math.pi * 1.1, -a * 14 * (1 - face) + math.pi * face, 1)
		ctx:place(trailPart, CFrame.new(pos), Vector3.new(0.12, 0.12, 0.12))
		ctx:show(trailPart, 1 - face)
		ctx:setLead(pos)
		-- Inside the crescent, the reflection appears, offset and mirrored.
		local w, hh = ctx.r * 0.95, ctx.h * 0.55
		mirrored:drawFn(outlineFn(frontCf(-w * 1.6), -w, hh), face, face)
	end)

	ctx.main:at(P.TOUCH, function()
		trail.Enabled = false
		if ctx.tier >= 3 then
			outer2 = ctx:poly(ARC, pal.edge, 0.07)
			inner2 = ctx:poly(ARC, pal.edge, 0.04)
			shade = ctx:part("Cylinder", pal.dark, { material = "smooth", transparency = 0.35 })
		end
	end)
	local function hold(close, merge, vis, eclipse)
		local R = moonR()
		local span = Ease.lerp(math.pi * 1.1, math.pi * 2, close)
		drawCrescent(outer, inner, moonCf(), R, span, math.pi, vis)
		local w, hh = ctx.r * 0.95, ctx.h * 0.55
		local lag = ctx.tier >= 2 and 0.85 or 1
		local dx = Ease.lerp(-w * 1.6, 0, Ease.outCubic(math.clamp(merge / lag, 0, 1)))
		mirrored:drawFn(outlineFn(frontCf(dx), Ease.lerp(-w, w, merge), hh), 1, vis)
		real:drawFn(outlineFn(frontCf(0), w, hh), Ease.sub(merge, 0, 0.6), vis)
		if outer2 then
			-- The second crescent rotates across the first; a dark disc passes for the eclipse.
			local e = eclipse or 0
			local cf2 = moonCf() * CFrame.new(Ease.lerp(R * 2, -R * 2, e), 0, 0.05)
			drawCrescent(outer2, inner2, cf2, R * 0.95, math.pi * 1.2, e * math.pi * 2, vis * Ease.pulse(e, 0.5) * 1.5)
			ctx:place(shade, cf2 * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(0.03, R * 1.7, R * 1.7))
			ctx:show(shade, vis * Ease.pulse(e, 0.5) * 0.9)
		end
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		hold(Ease.inOutCubic(Ease.sub(a, 0.3, 1)), Ease.sub(a, 0.1, 0.9), 1, 0)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pins", moonCf().Position, 14, { color = pal.glow, essential = true })
	end)

	ctx:onPending(function()
		hold(1, 1, 1, 0)
	end)
	ctx:onSuccess(function(tr)
		local core = ctx:part("Ball", pal.glow, { material = "neon" })
		tr:span(0, 0.55, function(e)
			hold(1, 1, 1, Ease.inOutSine(Ease.sub(e, 0, 0.8)))
			-- A small bright core, never large enough to swallow the crescent outline.
			ctx:place(core, moonCf(), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(Ease.sub(e, 0.5, 1)))
			ctx:show(core, Ease.sub(e, 0.5, 0.7))
		end)
		tr:at(0.5, function()
			ctx:residual(core)
		end)
	end)
end

return Spell
