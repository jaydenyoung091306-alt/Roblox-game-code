--[[
	Briar Latch (Nature)
	Gesture  hook two fingers or angle the wand like a crook.
	Shape    two thorn runners zip past either side of the creature, turn back behind it and
	         climb to interlock overhead.
	Contact  the stems bow under tension, then the latch clicks.
	Empower  1: a tighter latch. 2: thin secondary runners wind the opposite way.
	         3: small roses sprout exactly at the locked joints.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Briar Latch", school = "Nature", order = 2, duration = 1.7 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local SEG = ctx:q(14, 11, 8)
	local THORNS = ctx:q(6, 4, 3)

	-- The crook at the focus.
	local crook = ctx:poly(7, pal.body, 0.1)
	ctx:motes(6, { color = pal.body, material = "grass", t0 = 0, t1 = P.FORM, size = Vector3.new(0.14, 0.14, 0.22) })
	ctx.main:span(P.FORM * 0.5, P.RELEASE, function(_, a)
		local hook = Ease.outBack(Ease.sub(a, 0, 0.6))
		crook:drawFn(function(u)
			local ang = u * 2.4 * hook
			return ctx:fp(0.35 * math.sin(ang), 0.6 * u - 0.2 + 0.2 * (1 - math.cos(ang)), -0.1)
		end, Ease.sub(a, 0, 0.5), 1 - Ease.sub(a, 0.85, 1))
	end)

	-- Runner control points in target space for side s (+1 right, -1 left).
	local function runnerCtrl(side, tight, bow)
		local R = (ctx.r + 0.5) * tight
		local top = ctx.cy + ctx.h * 0.55 + 0.6
		local from = ctx.launch or ctx.F.Position
		local start = ctx.T:PointToObjectSpace(Vector3.new(from.X, ctx.ground.Y + 0.15, from.Z))
		return {
			start,
			Vector3.new(side * R * 0.9, 0.2, R * 0.9),
			Vector3.new(side * R * 1.05, 0.25, -R * 0.2),
			Vector3.new(side * R * 0.65, top * 0.55, -R * 0.75),
			Vector3.new(side * R * 0.25, top - bow, -R * 0.1),
			Vector3.new(-side * 0.35, top + 0.15 - bow * 0.5, R * 0.2),
		}
	end
	local function worldPts(ctrl)
		local w = {}
		for i, v in ipairs(ctrl) do
			w[i] = ctx:tp(v.X, v.Y, v.Z)
		end
		local pts = {}
		for i = 1, SEG + 1 do
			pts[i] = ctx.spline(w, (i - 1) / SEG)
		end
		return pts
	end

	local runners = {}
	for i, side in ipairs({ -1, 1 }) do
		runners[i] = {
			side = side,
			poly = ctx:poly(SEG + 1, pal.dark, 0.2),
			thorns = ctx:parts(THORNS, "Wedge", pal.body, { material = "smooth" }),
			delay = (i - 1) * 0.08,
		}
	end
	local minor = {}
	local roses = {}

	local function drawRunner(rn, cover, vis, bow, tight)
		local pts = worldPts(runnerCtrl(rn.side, tight, bow))
		rn.poly:draw(pts, cover, vis, function(u)
			return 0.24 * (1 - 0.5 * u) + 0.06
		end)
		-- Thorns along the runner, alternating sides, only where it has been drawn.
		for k, th in ipairs(rn.thorns) do
			local u = (k + 0.5) / (THORNS + 1)
			if u > cover then
				ctx:show(th, 0)
			else
				local f = u * SEG
				local i = math.min(math.floor(f) + 1, SEG)
				local a, b = pts[i], pts[i + 1]
				local pos = a:Lerp(b, f - (i - 1))
				local cf = ctx.look(pos, b - a) * CFrame.Angles(0, 0, (k % 2 == 0) and 0 or math.pi) * CFrame.new(0, 0.16, 0)
				ctx:place(th, cf * CFrame.Angles(-0.4, 0, 0), Vector3.new(0.08, 0.24, 0.16))
				ctx:show(th, vis)
			end
		end
		return pts
	end

	local function tightness()
		return ctx.tier >= 1 and 0.88 or 1
	end

	ctx.main:at(P.RELEASE, function()
		crook:hide()
		ctx:burst("dust", ctx.F.Position - Vector3.new(0, 1, 0), 6, { color = pal.dark })
		if ctx.tier >= 2 then
			for i, side in ipairs({ 1, -1 }) do
				minor[i] = { side = side, poly = ctx:poly(SEG + 1, pal.body, 0.08), thorns = {}, delay = 0.15 }
			end
		end
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		for _, rn in ipairs(runners) do
			local pts = drawRunner(rn, Ease.sub(a, rn.delay, 1) * 0.92, 1, 0, tightness())
			ctx:setLead(pts[math.max(1, math.floor(a * SEG))])
		end
		for _, rn in ipairs(minor) do
			drawRunner(rn, Ease.sub(a, rn.delay, 1) * 0.85, 0.9, 0, tightness() * 0.82)
		end
	end, "inOutSine")

	-- Tension: the stems bow down, then the latch clicks with an overshoot.
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		local bow = Ease.outCubic(a) * 0.5
		for _, rn in ipairs(runners) do
			drawRunner(rn, 0.92 + 0.08 * a, 1, bow, tightness())
		end
		for _, rn in ipairs(minor) do
			drawRunner(rn, 0.85 + 0.15 * a, 0.9, bow, tightness() * 0.82)
		end
	end)
	ctx.main:at(P.CONTACT, function()
		local top = ctx:tp(0, ctx.cy + ctx.h * 0.55 + 0.7, 0)
		ctx:burst("pollen", top, 12, { color = pal.glow, essential = true })
		ctx:burst("petals", top, 6, { color = pal.body })
		if ctx.tier >= 3 then
			for i = 1, 3 do
				roses[i] = ctx:parts(4, "Block", i == 2 and X.petalDeep or X.petal, { material = "smooth" })
			end
		end
	end)
	local function drawLatched(e, vis)
		local bow = 0.5 * (1 - Ease.outBack(e))
		for _, rn in ipairs(runners) do
			drawRunner(rn, 1, vis, bow, tightness())
		end
		for _, rn in ipairs(minor) do
			drawRunner(rn, 1, vis * 0.9, bow, tightness() * 0.82)
		end
		-- Roses bloom exactly at the joints where the two runners lock.
		local top = ctx.cy + ctx.h * 0.55 + 0.6
		for i, rose in ipairs(roses) do
			local x = (i - 2) * 0.45
			local center = ctx:tp(x, top + 0.15, (i - 2) * 0.1)
			local bloom = Ease.outBack(Ease.sub(e, 0.2 + i * 0.12, 0.7 + i * 0.1))
			for k, petal in ipairs(rose) do
				local ang = k / #rose * math.pi * 2
				local cf = CFrame.new(center) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -0.1 * bloom) * CFrame.Angles(0.7 * bloom, 0, 0)
				ctx:place(petal, cf, Vector3.new(0.18, 0.05, 0.22) * (0.3 + 0.9 * bloom))
				ctx:show(petal, vis * Ease.sub(bloom, 0, 0.2))
			end
		end
	end
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		drawLatched(e, 1)
	end)

	ctx:onPending(function(t)
		drawLatched(1, 1)
		for _, rn in ipairs(runners) do
			rn.poly:tint(pal.dark:Lerp(pal.body, 0.25 + 0.25 * math.sin(t * 5)))
		end
	end)

	ctx:onSuccess(function(tr)
		local bud = ctx:part("Ball", pal.glow, { material = "neon" })
		tr:span(0, 0.45, function(e)
			drawLatched(1, 1)
			for _, rn in ipairs(runners) do
				rn.poly:tint(pal.dark:Lerp(pal.body, e))
			end
			local pos = ctx:tp(0, ctx.cy + ctx.h * 0.55 + 1.0 + 0.3 * e, 0.1)
			ctx:place(bud, CFrame.new(pos), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(e))
			ctx:show(bud, e)
		end)
		tr:at(0.35, function()
			ctx:residual(bud)
		end)
	end)
end

return Spell
