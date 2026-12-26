--[[
	Ember Toss (Fire)
	Gesture  roll a coal across the palm, draw the elbow back, flick underhand.
	Shape    a tumbling coal on a low arc that skips once short of the creature.
	Contact  the second bounce splits into upward flame teeth that curve over the catch.
	Empower  1: teeth stand taller and tighter. 2: an inner ring counter-rotates.
	         3: two smaller coals ricochet in from opposite sides into the same closure.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = {
	name = "Ember Toss",
	school = "Fire",
	order = 1,
	duration = 1.6,
}

local function hop(a, b, height, u)
	local pos = a:Lerp(b, u)
	return pos + Vector3.new(0, height * 4 * u * (1 - u), 0)
end

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local BOUNCE = 0.66

	ctx:motes(7, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.16, 0.16, 0.16), radius = 2.2 })

	local coal = ctx:part("Block", pal.body, { material = "lava" })
	local core = ctx:part("Ball", pal.edge, { material = "neon", transparency = 0.15 })
	ctx:light(core, pal.glow, 6, 1.2)
	local trail = ctx:trail(coal, pal.glow, 0.5, 0.26, { enabled = false })

	-- 0 - 0.15: the coal rolls across the palm (focus X axis) while motes feed it.
	ctx.main:span(0, P.FORM, function(e, a)
		local x = -0.45 + 0.75 * e
		ctx:place(coal, ctx:fcf(CFrame.new(x, 0.05, 0) * CFrame.Angles(0, 0, -a * 5)), Vector3.new(0.36, 0.36, 0.36))
		ctx:show(coal, Ease.sub(a, 0, 0.4))
	end, "inOutSine")

	-- 0.15 - 0.40: heat builds, the elbow draws back, then a squash on the release marker.
	ctx.main:span(P.FORM, P.RELEASE, function(_, a)
		local back = Ease.outCubic(Ease.sub(a, 0, 0.7))
		local squash = Ease.pulse(Ease.sub(a, 0.72, 1), 0.6)
		local s = 0.36 + 0.08 * a
		local cf = ctx:fcf(CFrame.new(0.3 - 0.25 * back, -0.25 * back, 0.55 * back) * CFrame.Angles(a * 3, 0, -1.2 - a * 4))
		ctx:place(coal, cf, Vector3.new(s * (1 + 0.3 * squash), s * (1 - 0.35 * squash), s))
		ctx:place(core, cf, Vector3.new(0.2, 0.2, 0.2) * (0.5 + 0.8 * a))
		ctx:show(core, Ease.sub(a, 0.2, 0.6) * 0.9)
		ctx:setLead(cf.Position)
	end)

	-- Ground points in target space.
	local function bouncePoint()
		return ctx:tp(0, 0.18, ctx.r + 1.4)
	end
	local function landPoint()
		return ctx:tp(0, 0.25, ctx.r * 0.55)
	end
	local char = ctx:part("Block", X.char, { transparency = 0.1 })
	local charRim = ctx:part("Block", pal.body, { material = "neon", transparency = 0.45 })

	-- 0.40 - 0.66: underhand arc to the first skip. 0.66 - 0.80: a short second hop.
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
		ctx:burst("embers", ctx.F.Position, 6, { color = pal.glow })
	end)
	ctx.main:span(P.RELEASE, BOUNCE, function(_, a)
		local from = ctx.launch or ctx.F.Position
		local to = bouncePoint()
		local height = math.clamp((to - from).Magnitude * 0.14, 1.2, 5)
		local e = Ease.lerp(a, Ease.inQuad(a), 0.25)
		local pos = hop(from, to, height, e)
		local spin = CFrame.Angles(-a * 14, a * 3, 0)
		ctx:place(coal, CFrame.new(pos) * spin, Vector3.new(0.62, 0.62, 0.62))
		ctx:place(core, CFrame.new(pos), Vector3.new(0.42, 0.42, 0.42))
		ctx:setLead(pos)
	end)
	ctx.main:at(BOUNCE, function()
		local b = bouncePoint()
		ctx:burst("sparks", b, 14, { color = pal.glow, dir = ctx.T.LookVector + Vector3.new(0, 1.2, 0), essential = true })
		ctx:burst("ash", b, 4, { color = pal.dark })
	end)
	ctx.main:span(BOUNCE, P.SETTLE, function(_, a)
		-- The char mark scorches in at the skip and cools.
		local cf = ctx:tcf(CFrame.new(0, 0.03, ctx.r + 1.4) * CFrame.Angles(0, 0.3, 0))
		local grow = Ease.outExpo(Ease.sub(a, 0, 0.15))
		ctx:place(char, cf, Vector3.new(1.3 * grow, 0.04, 0.7 * grow))
		ctx:place(charRim, cf * CFrame.new(0, -0.01, 0), Vector3.new(1.55 * grow, 0.03, 0.95 * grow))
		ctx:show(char, grow * 0.9)
		ctx:show(charRim, grow * (1 - Ease.sub(a, 0.1, 0.7)))
	end)
	ctx.main:span(BOUNCE, P.TOUCH, function(_, a)
		local pos = hop(bouncePoint(), landPoint(), 0.9 + ctx.r * 0.25, Ease.outQuad(a))
		ctx:place(coal, CFrame.new(pos) * CFrame.Angles(-a * 8, 0, a * 2), Vector3.new(0.62, 0.62, 0.62))
		ctx:place(core, CFrame.new(pos), Vector3.new(0.42, 0.42, 0.42))
		ctx:setLead(pos)
	end)

	-- Flame teeth: tapered tongues that rise around the creature and hook over the top.
	local n = ctx:q(7, 6, 5)
	local teeth = {}
	for i = 1, n do
		teeth[i] = {
			poly = ctx:poly(ctx:q(7, 6, 5), pal.body, 0.34),
			angle = math.pi / 2 + (i - 0.5) * (2 * math.pi / n), -- no tooth exactly in front
			delay = ((i * 3) % n) / n * 0.25,
			flick = ctx.rng:NextNumber(0, math.pi * 2),
		}
	end
	local inner = {}
	local function toothFn(t, radius, reach, twist, sway)
		local top = ctx.cy + ctx.h * 0.55 + 0.4
		return function(u)
			local ang = t.angle + twist * u + sway * math.sin(u * 3)
			local rad = radius * (1 - 0.88 * Ease.inQuad(u))
			local y = top * reach * math.sin(u * math.pi / 2) * 1.12
			return ctx:tp(math.cos(ang) * rad, y + 0.1, math.sin(ang) * rad)
		end
	end
	local function taper(u)
		return 0.34 * (1 - u) + 0.05
	end

	local function drawTeeth(grow, vis, sway)
		local tight = ctx.tier >= 1 and 0.85 or 1
		for _, t in ipairs(teeth) do
			local g = Ease.sub(grow, t.delay, 1)
			local s = sway * math.sin(ctx.time * 9 + t.flick) * 0.12
			t.poly:drawFn(toothFn(t, ctx.r * tight, 0.55 + 0.45 * g, 0.35, s), g, vis, taper)
		end
		for _, t in ipairs(inner) do
			local g = Ease.sub(grow, 0.2 + t.delay, 1)
			local s = sway * math.sin(ctx.time * 11 + t.flick) * 0.1
			t.poly:drawFn(toothFn(t, ctx.r * 0.62, 0.45 + 0.4 * g, -0.6, s), g, vis * 0.95, function(u)
				return 0.22 * (1 - u) + 0.04
			end)
		end
	end

	-- Side coals for the strongest beat.
	local sideCoals = {}
	ctx.main:at(P.TOUCH, function()
		ctx:show(coal, 0)
		ctx:show(core, 0)
		trail.Enabled = false
		if ctx.tier >= 2 then
			for i = 1, ctx:q(5, 4, 3) do
				local t = {
					poly = ctx:poly(5, pal.glow, 0.22),
					angle = math.pi / 2 + i * (2 * math.pi / ctx:q(5, 4, 3)) + 0.3,
					delay = i * 0.05,
					flick = ctx.rng:NextNumber(0, 6),
				}
				table.insert(inner, t)
			end
		end
		if ctx.tier >= 3 then
			for side = -1, 1, 2 do
				local c = ctx:part("Block", pal.body, { material = "lava" })
				ctx:trail(c, pal.glow, 0.25, 0.18)
				table.insert(sideCoals, { part = c, side = side })
			end
		end
	end)
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		for _, sc in ipairs(sideCoals) do
			local from = ctx:tp(sc.side * (ctx.r + 3), 0.3, ctx.r * 0.6)
			local wall = ctx:tp(sc.side * (ctx.r + 1.2), 0.2, -ctx.r * 0.2)
			local to = ctx:tp(0, ctx.cy * 0.6, 0)
			local k = Ease.sub(a, 0, 0.75)
			local pos = k < 0.5 and hop(from, wall, 1.2, k * 2) or hop(wall, to, 1.6, (k - 0.5) * 2)
			ctx:place(sc.part, CFrame.new(pos) * CFrame.Angles(k * 10, 0, k * 6), Vector3.new(0.3, 0.3, 0.3))
			ctx:show(sc.part, 1 - Ease.sub(a, 0.75, 0.85))
		end
	end)

	-- The one peak: split into teeth at CONTACT; the environment answers more slowly.
	ctx.main:at(P.CONTACT, function()
		local c = landPoint()
		ctx:burst("sparks", c, 18, { color = pal.edge, essential = true })
		ctx:burst("embers", c, 10, { color = pal.glow })
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		-- Anticipation gap: the coal is gone, a hot seam spreads under the creature.
		drawTeeth(0.12 * a, a, 0)
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		drawTeeth(0.12 + 0.8 * e, 1, 1)
	end, "outCubic")

	ctx:onPending(function()
		drawTeeth(0.92, 1, 1)
	end)

	ctx:onSuccess(function(tr)
		local spark = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.35, function(e)
			drawTeeth(0.92 + 0.08 * e, 1, 1 - e)
			-- Tips fuse into one bright point above the creature.
			local top = ctx:tp(0, (ctx.cy + ctx.h * 0.55 + 0.4) * 1.12 + 0.1, 0)
			ctx:place(spark, CFrame.new(top), Vector3.new(1, 1, 1) * (0.2 + 0.5 * Ease.pulse(e, 0.85)))
			ctx:show(spark, Ease.sub(e, 0.6, 1) * ctx.flashScale)
		end, "outBack")
		tr:at(0.35, function()
			ctx:burst("embers", ctx:tp(0, ctx.cy + ctx.h * 0.5, 0), 10, { color = pal.glow })
		end)
		tr:span(0.35, 0.8, function(e)
			-- Teeth burn down from the tips; one ember survives as the residual.
			for _, t in ipairs(teeth) do
				for i, seg in ipairs(t.poly.segs) do
					ctx:show(seg, 1 - Ease.sub(e, 1 - i / #t.poly.segs, 1.15 - i / #t.poly.segs))
					seg.Color = pal.body:Lerp(pal.dark, e)
				end
			end
			for _, t in ipairs(inner) do
				t.poly:draw({}, 0, 0)
			end
			ctx:place(spark, CFrame.new(ctx:tp(0, ctx.cy + ctx.h * 0.55 + 1.2 - e * 0.4, 0)), Vector3.new(0.3, 0.3, 0.3))
		end)
		tr:at(0.5, function()
			ctx:residual(spark)
		end)
	end)

	ctx:onFailure(function(tr)
		local pieces = {}
		for _, t in ipairs(teeth) do
			for _, s in ipairs(t.poly.segs) do
				table.insert(pieces, s)
			end
		end
		for _, t in ipairs(inner) do
			for _, s in ipairs(t.poly.segs) do
				table.insert(pieces, s)
			end
		end
		ctx:schoolFail(tr, pieces, ctx:tp(0, ctx.cy, 0), 0.8)
	end)
end

return Spell
