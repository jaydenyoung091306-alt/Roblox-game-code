--[[
	Comet Hook (Star)
	Gesture  wind the casting arm once and sling a bright stone past the creature.
	Shape    its tail bends into a long hook as gravity pulls it back.
	Contact  the hook pulls tight from the far side, leaving a pinpoint where the ends meet.
	Empower  1: a tighter hook. 2: the stone spins out a short second tail.
	         3: the tail splits into two arcs that braid on the return.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Comet Hook", school = "Star", order = 2, duration = 1.8 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local TSEG = ctx:q(22, 16, 11)

	local stone = ctx:part("Ball", pal.edge, { material = "neon" })
	local halo = ctx:part("Ball", pal.glow, { material = "neon", transparency = 0.6 })
	ctx:light(stone, pal.glow, 8, 1.2)
	local wind = ctx:poly(10, pal.glow, 0.05)
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.06) })
	-- 0 - 0.40: one full wind of the arm; the stone traces a circle at the focus.
	ctx.main:span(0.05, P.RELEASE, function(_, a)
		local w = Ease.inOutSine(Ease.sub(a, 0.2, 1))
		local ang = -math.pi / 2 + w * math.pi * 2
		local cf = ctx.F
		local pos = (cf * CFrame.new(0.15, 0.2, 0)):PointToWorldSpace(Vector3.new(0, math.sin(ang) * 0.6, math.cos(ang) * 0.6))
		ctx:place(stone, CFrame.new(pos), Vector3.new(0.18, 0.18, 0.18))
		ctx:place(halo, CFrame.new(pos), Vector3.new(0.35, 0.35, 0.35))
		ctx:show(stone, Ease.sub(a, 0, 0.2))
		ctx:show(halo, Ease.sub(a, 0, 0.2))
		wind:drawFn(function(u)
			local aa = -math.pi / 2 + u * w * math.pi * 2
			return (cf * CFrame.new(0.15, 0.2, 0)):PointToWorldSpace(Vector3.new(0, math.sin(aa) * 0.6, math.cos(aa) * 0.6))
		end, 1, Ease.sub(a, 0.2, 0.3) * (1 - Ease.sub(a, 0.9, 1)))
		ctx:setLead(pos)
	end)

	-- The comet's route in target space: sling past the creature's right side, overshoot
	-- beyond it, then gravity bends it around behind and back toward the left-front, where
	-- the ends meet.
	local function R()
		return (ctx.r + 0.8) * (ctx.tier >= 1 and 0.9 or 1)
	end
	local function hookPos(u, tight)
		-- u: 0 = launch, 0.45 = passing the creature, 1 = meeting point.
		local from = ctx.launch or ctx.F.Position
		local y = ctx.cy + ctx.h * 0.15
		local Rr = R() * Ease.lerp(1, 0.85, tight or 0)
		if u < 0.45 then
			local k = u / 0.45
			local pass = ctx:tp(math.cos(math.rad(30)) * Rr, y, math.sin(math.rad(30)) * Rr)
			return from:Lerp(pass, Ease.outQuad(k)) + Vector3.new(0, math.sin(k * math.pi) * 0.6, 0)
		end
		-- Around: angle a in target space (cos a, sin a), pi/2 = front. Start at the right-front
		-- (30 deg) and sweep clockwise through the back to the left-front (-240 deg).
		local k = (u - 0.45) / 0.55
		local ang = math.rad(30) - Ease.inOutSine(k) * math.rad(270)
		-- Overshoot: wide at the far side, pulling in as it returns.
		local swell = 1 + 0.45 * math.sin(k * math.pi) * (1 - (tight or 0))
		return ctx:tp(math.cos(ang) * Rr * swell, y + math.sin(k * math.pi) * 0.3, math.sin(ang) * Rr * swell)
	end
	local tail = ctx:poly(TSEG, pal.glow, 0.16)
	local core = ctx:poly(TSEG, pal.edge, 0.06)
	local braid = nil
	local tail2 = nil
	local function drawTail(head, len, tight, vis)
		local pts, pts2, pts3 = {}, {}, {}
		for i = 1, TSEG + 1 do
			local u = math.max(head - (i - 1) / TSEG * len, 0)
			pts[i] = hookPos(u, tight)
			if braid then
				local ph = (i / TSEG) * math.pi * 4 + ctx.time * 6
				local n = Vector3.new(0, 1, 0) * math.sin(ph) * 0.25
				pts2[i] = pts[i] + n
				pts3[i] = pts[i] - n
			end
			if tail2 then
				pts2[i] = pts2[i] or pts[i]
			end
		end
		tail:draw(pts, 1, vis, function(u)
			return 0.2 * (1 - u) + 0.03
		end)
		core:draw(pts, 1, vis)
		if braid then
			braid[1]:draw(pts2, 1, vis)
			braid[2]:draw(pts3, 1, vis)
		end
		if tail2 then
			local short = {}
			for i = 1, #tail2.segs + 1 do
				short[i] = pts[math.min(i, #pts)] + Vector3.new(0, -0.15, 0)
			end
			tail2:draw(short, 1, vis * 0.7)
		end
		return pts[1]
	end
	ctx.main:at(P.RELEASE, function()
		wind:hide()
		if ctx.tier >= 3 then
			braid = { ctx:poly(TSEG, pal.edge, 0.05), ctx:poly(TSEG, pal.body, 0.05) }
		end
		if ctx.tier >= 2 then
			tail2 = ctx:poly(6, pal.body, 0.05)
		end
	end)
	ctx.main:span(P.RELEASE, P.SETTLE, function()
		local p = ctx.progress
		local head = Ease.sub(p, P.RELEASE, P.CONTACT)
		head = Ease.inOutSine(head)
		local tight = Ease.outBack(Ease.sub(p, P.CONTACT, 1))
		local len = Ease.lerp(0.15, 0.62, Ease.sub(p, 0.55, P.CONTACT))
		local pos = drawTail(head, len, tight, 1)
		ctx:place(stone, CFrame.new(pos), Vector3.new(0.22, 0.22, 0.22))
		ctx:place(halo, CFrame.new(pos), Vector3.new(0.45, 0.45, 0.45))
		ctx:setLead(pos)
	end)
	local pin = ctx:part("Ball", pal.edge, { material = "neon" })
	local pinRays = ctx:parts(4, "Block", pal.edge, { material = "neon" })
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pins", hookPos(1, 0), 14, { color = pal.glow, essential = true })
	end)
	local function star(vis, s)
		local pos = hookPos(1, 1)
		ctx:place(pin, CFrame.new(pos), Vector3.new(0.2, 0.2, 0.2) * s)
		for i, r in ipairs(pinRays) do
			ctx:place(r, CFrame.new(pos) * ctx.T.Rotation * CFrame.Angles(0, 0, i * math.pi / 4), Vector3.new(0.04, 0.9 * s, 0.04))
		end
		ctx:show(pin, vis)
		ctx:showAll(pinRays, vis)
	end
	ctx:onPending(function(t)
		drawTail(1, 0.62, 1, 1)
		star(1, 0.8 + math.sin(t * 6) * 0.1)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			drawTail(1, 0.62, 1, 1)
			ctx:show(stone, 1 - Ease.sub(e, 0, 0.3))
			ctx:show(halo, 1 - Ease.sub(e, 0, 0.3))
			star(Ease.sub(e, 0, 0.2), Ease.outBack(e))
		end)
		tr:at(0.4, function()
			ctx:residual(pin)
		end)
	end)
end

return Spell
