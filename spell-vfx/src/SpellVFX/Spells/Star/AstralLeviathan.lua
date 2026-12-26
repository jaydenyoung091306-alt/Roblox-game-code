--[[
	Astral Leviathan (Star) - hero spell
	Gesture  trace a long rising curve.
	Shape    points connect into the spine of a vast celestial whale that swims beneath a
	         translucent patch of sky.
	Contact  its head surfaces behind the target, fins turn and the tail sweeps overhead,
	         enclosing the creature in the negative space of its body.
	Empower  1: a tighter arch. 2: the fins beat a second time against the tail sweep.
	         3: the ribs light in a traveling sequence from head to tail and a tiny
	         constellation rises from the blowhole.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Astral Leviathan", school = "Star", order = 7, duration = 2.2 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local SEGS = ctx:q(14, 11, 8) -- body segments
	local SAMPLES = 64

	-- The traced curve at the focus: pin points joined one by one.
	local tracePts = ctx:parts(7, "Ball", pal.edge, { material = "neon" })
	local trace = ctx:poly(6, pal.glow, 0.04)
	ctx.main:span(0, P.RELEASE, function(_, a)
		local pts = {}
		local w = Ease.inOutSine(Ease.sub(a, 0.1, 0.9))
		for i = 1, 7 do
			local u = (i - 1) / 6
			pts[i] = ctx:fp(-0.6 + 1.2 * u, -0.3 + 0.9 * u * u, -0.1 - 0.1 * math.sin(u * math.pi))
			ctx:place(tracePts[i], CFrame.new(pts[i]), Vector3.new(0.09, 0.09, 0.09))
			ctx:show(tracePts[i], Ease.sub(w, u - 0.1, u))
		end
		trace:draw(pts, w, 1)
		ctx:setLead(pts[math.clamp(math.floor(w * 6) + 1, 1, 7)])
	end)

	-- Route in world space, sampled by arc length. Travel high over the field beneath the
	-- sky patch, pass overhead, dive down behind the creature; the head ends behind it, low.
	local function dims()
		local top = ctx.cy + ctx.h * 0.5
		local A = math.max(ctx.r, ctx.h * 0.5) * (ctx.tier >= 1 and 1.15 or 1.3) + 1.2 -- arch radius
		return top, A
	end
	local route, routeLen = nil, 0
	local function buildRoute()
		local top, A = dims()
		local from = ctx.launch or ctx.F.Position
		local fromL = ctx.T:PointToObjectSpace(from)
		local hi = top + A + 2.5
		local ctrl = {
			fromL,
			Vector3.new(fromL.X * 0.7, hi, fromL.Z * 0.75),
			Vector3.new(fromL.X * 0.3 + A * 0.4, hi + 0.5, fromL.Z * 0.4),
			-- The arch crosses the caster's view so the creature sits in its negative space:
			-- in from the right-front, over the top, down behind-left where the head surfaces.
			Vector3.new(A * 0.95, ctx.cy * 0.4 + A * 0.5, A * 0.3),
			Vector3.new(A * 0.45, ctx.cy + A * 0.95, 0),
			Vector3.new(-A * 0.4, ctx.cy + A * 0.95, -A * 0.2),
			Vector3.new(-A * 0.95, ctx.cy * 0.5 + A * 0.35, -A * 0.5),
			Vector3.new(-A * 0.75, 0.3, -A * 0.65),
		}
		route = {}
		local cum = { 0 }
		local prev = nil
		for i = 1, SAMPLES + 1 do
			local p = ctx.spline(ctrl, (i - 1) / SAMPLES)
			local w = ctx:tp(p.X, p.Y, p.Z)
			route[i] = w
			if prev then
				cum[i] = cum[i - 1] + (w - prev).Magnitude
			end
			prev = w
		end
		routeLen = cum[#cum]
		route.cum = cum
	end
	local function at(s)
		s = math.clamp(s, 0, routeLen)
		local cum = route.cum
		local lo, hi = 1, #cum
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if cum[mid] <= s then
				lo = mid
			else
				hi = mid
			end
		end
		local span = cum[hi] - cum[lo]
		local f = span > 1e-6 and (s - cum[lo]) / span or 0
		return route[lo]:Lerp(route[hi], f), (route[hi] - route[lo])
	end

	-- The whale: spine-linked body segments (tapering), head, jaw line, pectoral fins, tail
	-- flukes, and rib rings.
	local body = {}
	for i = 1, SEGS do
		body[i] = ctx:part("Ball", i % 3 == 0 and pal.body or pal.dark, { material = "glass", transparency = 0.15 })
	end
	local spine = ctx:poly(SEGS, pal.edge, 0.06)
	local head = ctx:part("Ball", pal.dark, { material = "glass", transparency = 0.1 })
	local eye = ctx:part("Ball", pal.edge, { material = "neon" })
	local fins = ctx:parts(2, "Wedge", pal.body, { material = "glass", transparency = 0.2 })
	local flukes = ctx:parts(2, "Wedge", pal.body, { material = "glass", transparency = 0.2 })
	local ribs = {}
	local spots = ctx:parts(ctx:q(10, 8, 5), "Ball", pal.edge, { material = "neon" })
	local function lengthOf()
		local _, A = dims()
		return A * math.pi * 1.05 -- long enough to fill the arch
	end
	local function radiusAt(u)
		-- u: 0 head .. 1 tail. A whale profile: thick behind the head, thin to the tail.
		local _, A = dims()
		local base = math.clamp(A * 0.22, 0.45, 3)
		return base * (0.75 + 0.45 * math.sin(math.min(u * 1.6, 1) * math.pi * 0.9)) * (1 - 0.75 * u ^ 1.5)
	end
	local finBeat, tailSweep = 0, 0
	-- headS: arc position of the head along the route.
	local function poseWhale(headS, vis, ribLight)
		local L = lengthOf()
		local pts = {}
		for i = 1, SEGS do
			local u = (i - 1) / (SEGS - 1)
			local pos, dir = at(headS - u * L)
			-- Tail sweep: the last third swings up and over (an extra lift toward the front).
			if u > 0.65 then
				local k = (u - 0.65) / 0.35
				pos += (ctx.T.RightVector * 0.5 + Vector3.new(0, 0.8, 0)) * k * k * tailSweep
			end
			pts[i] = pos
			local r = radiusAt(u)
			ctx:place(body[i], ctx.look(pos, dir), Vector3.new(r * 2, r * 1.7, r * 2.4))
			ctx:show(body[i], vis)
		end
		spine:draw(pts, 1, vis)
		local hp, hd = at(headS)
		local hcf = ctx.look(hp, hd)
		local hr = radiusAt(0) * 1.15
		ctx:place(head, hcf * CFrame.new(0, 0, -hr * 0.6), Vector3.new(hr * 2, hr * 1.7, hr * 2.6))
		ctx:place(eye, hcf * CFrame.new(hr * 0.75, hr * 0.2, -hr * 0.9), Vector3.new(0.14, 0.14, 0.14) * math.max(hr, 0.6))
		ctx:show(head, vis)
		ctx:show(eye, vis)
		-- Pectoral fins at ~20% of the body; they turn (pitch) with the beat.
		local fp, fd = at(headS - 0.2 * L)
		local fcf = ctx.look(fp, fd)
		local fr = radiusAt(0.2)
		for k, f in ipairs(fins) do
			local side = k == 1 and -1 or 1
			local turn = math.sin(finBeat) * 0.6
			ctx:place(f, fcf * CFrame.new(side * fr * 1.2, -fr * 0.3, 0) * CFrame.Angles(0, 0, side * (0.4 + turn)) * CFrame.new(side * fr * 0.8, 0, 0) * CFrame.Angles(0, 0, side * math.pi / 2), Vector3.new(0.08, fr * 1.6, fr * 1.4))
			ctx:show(f, vis)
		end
		-- Tail flukes.
		local tp, td = pts[SEGS], (pts[SEGS] - pts[SEGS - 1])
		local tcf = ctx.look(tp, td)
		local tr = math.max(radiusAt(0) * 0.9, 0.4)
		for k, f in ipairs(flukes) do
			local side = k == 1 and -1 or 1
			ctx:place(f, tcf * CFrame.new(side * tr * 0.6, 0, tr * 0.2) * CFrame.Angles(0, side * 0.5, side * math.pi / 2), Vector3.new(0.08, tr * 1.2, tr * 1.1))
			ctx:show(f, vis)
		end
		-- Star spots along the back.
		for i, sp in ipairs(spots) do
			local u = (i - 0.5) / #spots * 0.85
			local pos, dir = at(headS - u * L)
			local r = radiusAt(u)
			ctx:place(sp, ctx.look(pos, dir) * CFrame.new(0, r * 0.85, 0), Vector3.new(0.1, 0.1, 0.1) * math.max(r, 0.6))
			ctx:show(sp, vis)
		end
		-- Rib rings light from head to tail.
		for i, rb in ipairs(ribs) do
			local u = 0.12 + (i - 1) / #ribs * 0.6
			local pos, dir = at(headS - u * L)
			local r = radiusAt(u) * 1.05
			local cf = ctx.look(pos, dir)
			rb:draw(ctx.discPoints(cf, r, 0, math.pi * 2, #rb.segs + 1), 1, vis * 0.35 + vis * 0.65 * Ease.pulse(math.clamp((ribLight or 0) * 1.4 - u, 0, 1), 0.5))
		end
		return hp, hcf
	end

	-- The sky patch: a translucent sheet high above the route with pin lights in it.
	local sky = ctx:part("Block", pal.dark, { material = "glass", transparency = 0.6 })
	local skyPins = ctx:parts(ctx:q(8, 6, 4), "Ball", pal.glow, { material = "neon" })
	local function poseSky(vis)
		local top, A = dims()
		local c = ctx:tp(A * 0.3, top + A + 4, -A * 0.3)
		local w = A * 2.2
		ctx:place(sky, CFrame.new(c) * ctx.T.Rotation, Vector3.new(w, 0.1, w * 1.2))
		ctx:show(sky, vis)
		for i, p in ipairs(skyPins) do
			local a = i * 2.39996
			ctx:place(p, CFrame.new(c + ctx.T:VectorToWorldSpace(Vector3.new(math.cos(a) * w * 0.4, -0.1, math.sin(a) * w * 0.45))), Vector3.new(0.12, 0.12, 0.12))
			ctx:show(p, vis)
		end
	end

	ctx.main:at(P.RELEASE, function()
		buildRoute()
		trace:hide()
		ctx:showAll(tracePts, 0)
		if ctx.tier >= 3 then
			for i = 1, ctx:q(6, 5, 3) do
				ribs[i] = ctx:poly(ctx:q(12, 10, 8), pal.edge, 0.04)
			end
		end
	end)
	-- Travel: the whale swims along the route; its head reaches the end (behind the creature)
	-- at CONTACT. Before that, only the part of the body already on the route is shown.
	ctx.main:span(P.RELEASE, P.CONTACT, function(_, a)
		if not route then
			buildRoute()
		end
		ctx:showAll(tracePts, 0)
		finBeat += 0.12
		local headS = Ease.inOutSine(a) * routeLen
		local grow = Ease.outCubic(Ease.sub(a, 0, 0.3))
		local hp = poseWhale(math.max(headS, 0.01), Ease.sub(a, 0, 0.12) * grow)
		poseSky(Ease.sub(a, 0, 0.2) * (1 - Ease.sub(a, 0.7, 1) * 0.7))
		ctx:setLead(hp)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pins", ctx:tp(0, ctx.cy * 0.5, -ctx.r - 1), 16, { color = pal.glow, essential = true })
	end)
	local function hold(sweep, vis, ribLight, beat)
		finBeat = beat or finBeat
		tailSweep = sweep
		return poseWhale(routeLen, vis, ribLight)
	end
	ctx.main:span(P.CONTACT, P.SETTLE, function(_, a)
		-- Head surfaces (already behind), fins turn, tail sweeps overhead.
		local beats = ctx.tier >= 2 and 2 or 1
		hold(Ease.outBack(Ease.sub(a, 0.2, 1)), 1, 0, Ease.sub(a, 0, 1) * math.pi * beats)
		poseSky(0.3 * (1 - a))
	end)

	ctx:onPending(function(t)
		hold(1 + math.sin(t * 1.5) * 0.04, 1, 0)
	end)
	ctx:onSuccess(function(tr)
		local blow = {}
		if ctx.tier >= 3 then
			blow = ctx:parts(5, "Ball", pal.edge, { material = "neon" })
		end
		local blowLink = ctx:poly(4, pal.glow, 0.03)
		local mark = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.6, function(e)
			local _, hcf = hold(1, 1, Ease.sub(e, 0, 0.7))
			local hole = hcf * CFrame.new(0, radiusAt(0) * 1.2, -radiusAt(0) * 0.2)
			local pts = {}
			for i, b in ipairs(blow) do
				local k = Ease.outCubic(Ease.sub(e, 0.35 + i * 0.04, 0.75 + i * 0.04))
				local p = hole.Position + Vector3.new(math.sin(i * 2.1) * 0.6 * k, (0.6 + i * 0.35) * k, math.cos(i * 2.1) * 0.4 * k)
				ctx:place(b, CFrame.new(p), Vector3.new(0.12, 0.12, 0.12))
				ctx:show(b, Ease.sub(e, 0.35 + i * 0.04, 0.4 + i * 0.04))
				pts[i] = p
			end
			if #pts >= 2 then
				blowLink:draw(pts, Ease.sub(e, 0.6, 1), 1)
			end
			ctx:place(mark, hole, Vector3.new(0.25, 0.25, 0.25) * Ease.outBack(Ease.sub(e, 0.3, 0.6)))
			ctx:show(mark, Ease.sub(e, 0.3, 0.4))
		end)
		tr:at(0.55, function()
			ctx:residual(mark)
		end)
	end)
end

return Spell
