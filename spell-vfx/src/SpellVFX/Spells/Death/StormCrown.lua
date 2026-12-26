--[[
	Storm Crown (Death) - hero spell
	Gesture  raise the focus above the head.
	Shape    dark wing panels open behind the caster; forked gold lightning sketches an
	         incomplete crown between the tips.
	Contact  the crown travels forward on a descending diagonal and stops above the creature
	         as the wings sweep underneath. The crown snapping into place gets the highest
	         contrast of the cast (gold on ink); wing, lightning and target silhouettes stay
	         separate.
	Empower  1: a tighter crown. 2: secondary forks crackle between the points.
	         3: one controlled lightning strike forms the missing central point and locks the
	         crown to the creature's shadow.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Storm Crown", school = "Death", order = 7, duration = 2.1 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local GOLD = X.gold
	local PANELS = ctx:q(5, 4, 3)
	local POINTS = 5 -- crown points; the centre front one is missing until tier 3
	local JAG = ctx:q(7, 5, 4)

	-- Deterministic jitter for lightning (changes every few frames, not every frame).
	local function jitter(i, k, salt)
		local t = math.floor(ctx.time * 24)
		return math.sin(i * 12.9898 + k * 78.233 + t * 37.719 + (salt or 0)) * 0.5
	end
	-- A jagged bolt between a and b.
	local function bolt(poly, a, b, amp, cover, vis, salt)
		local n = #poly.segs + 1
		local d = b - a
		local side = d:Cross(Vector3.new(0, 1, 0))
		side = side.Magnitude > 1e-3 and side.Unit or Vector3.new(1, 0, 0)
		local up = side:Cross(d).Unit
		local pts = {}
		for i = 1, n do
			local u = (i - 1) / (n - 1)
			local env = math.sin(u * math.pi)
			pts[i] = a + d * u + (side * jitter(i, 1, salt) + up * jitter(i, 2, salt)) * amp * env
		end
		poly:draw(pts, cover, vis)
	end

	-- Wing panels behind the caster: long dark slabs fanning open from the spine.
	local wings = {}
	for w = 1, 2 do
		wings[w] = ctx:parts(PANELS, "Wedge", X.ink, { material = "smooth" })
	end
	local wingEdges = {}
	for w = 1, 2 do
		wingEdges[w] = ctx:parts(PANELS, "Block", pal.body, { material = "neon", transparency = 0.3 })
	end
	-- base: a CFrame for the wing root (-Z forward). open 0 folded .. 1 spread. sweep 0..1 curls
	-- the tips forward and down (used when they sweep under the crown). Returns the two tips.
	local function poseWings(base, open, sweep, s, vis)
		local tips = {}
		for w, panels in ipairs(wings) do
			local side = w == 1 and -1 or 1
			for k, p in ipairs(panels) do
				local u = (k - 0.5) / PANELS
				local fan = Ease.lerp(0.15, 0.25 + 1.05 * u, open) -- angle from vertical
				local len = (1.6 + 0.9 * math.sin(u * math.pi)) * s
				local curl = sweep * (0.9 + 0.6 * u)
				local cf = base * CFrame.Angles(0, -side * curl, 0) * CFrame.Angles(0, 0, -side * fan) * CFrame.new(0, len / 2, 0.1 * k)
				ctx:place(p, cf * CFrame.Angles(0, side > 0 and math.pi or 0, 0), Vector3.new(0.06, len, 0.45 * s))
				ctx:place(wingEdges[w][k], cf * CFrame.new(0, 0, -0.23 * s), Vector3.new(0.04, len * 0.95, 0.04))
				ctx:show(p, vis)
				ctx:show(wingEdges[w][k], vis * 0.8)
				if k == PANELS then
					tips[w] = (cf * CFrame.new(0, len / 2, 0)).Position
				end
			end
		end
		return tips
	end

	-- The crown: a ring with point spikes; built of gold lightning polys plus a solid core.
	local ring = ctx:poly(ctx:q(20, 16, 12), GOLD, 0.15)
	local spikes = {}
	for i = 1, POINTS do
		spikes[i] = ctx:poly(2, GOLD, 0.13)
	end
	local forks = {}
	local function crownGeom(cf, R)
		local pts = {}
		for i = 1, POINTS do
			-- Points spread around the ring; index 3 is the centre front.
			local a = math.pi / 2 + (i - 3) * (math.pi * 2 / POINTS)
			pts[i] = {
				base = cf:PointToWorldSpace(Vector3.new(math.cos(a) * R, 0, math.sin(a) * R)),
				tip = cf:PointToWorldSpace(Vector3.new(math.cos(a) * R * 1.08, R * (i == 3 and 0.95 or 0.7), math.sin(a) * R * 1.08)),
			}
		end
		return pts
	end
	-- sketch: 0..1 how much of the crown is drawn; complete: the centre point is present.
	local function poseCrown(cf, R, sketch, vis, complete, amp)
		local rpts = ctx.ringPoints(cf, R, math.pi / 2 + 0.35, math.pi / 2 + 0.35 + math.pi * 2 - 0.7 + (complete and 0.7 or 0), #ring.segs + 1)
		-- Lightning jitter on the ring while it is being sketched; still once it snaps.
		for i, p in ipairs(rpts) do
			rpts[i] = p + Vector3.new(0, jitter(i, 3) * (amp or 0), 0)
		end
		ring:draw(rpts, sketch, vis)
		local g = crownGeom(cf, R)
		for i, sp in ipairs(spikes) do
			if i == 3 and not complete then
				sp:hide()
			else
				local show = Ease.sub(sketch, (i - 1) / POINTS * 0.6, (i - 1) / POINTS * 0.6 + 0.4)
				bolt(sp, g[i].base, g[i].tip, amp or 0, show, vis, i)
			end
		end
		for i, fk in ipairs(forks) do
			local a = g[i].tip
			local b = g[(i % POINTS) + 1].tip
			bolt(fk, a, b, 0.3, 1, vis * (0.5 + 0.5 * jitter(i, 9)), i * 7)
		end
		return g
	end

	-- 0 - 0.40: the focus rises above the head; wings open; lightning sketches the crown
	-- between the wing tips.
	local sketchBolts = { ctx:poly(JAG, GOLD, 0.06), ctx:poly(JAG, GOLD, 0.06) }
	local orb = ctx:part("Ball", GOLD, { material = "neon" })
	ctx:light(orb, GOLD, 10, 1.5)
	ctx:motes(8, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.07, 0.07, 0.07) })
	local function wingBase()
		return CFrame.new(ctx:cp(0, 1.2, 0.5)) * ctx.C.Rotation
	end
	local function crownStart()
		return CFrame.new(ctx:cp(0, 3.4, -0.2)) * ctx.C.Rotation
	end
	ctx.main:span(0, P.RELEASE, function(_, a)
		local raise = Ease.outCubic(Ease.sub(a, 0, 0.4))
		local orbPos = ctx.F.Position:Lerp(ctx:cp(0, 3.0, -0.3), raise)
		ctx:place(orb, CFrame.new(orbPos), Vector3.new(0.25, 0.25, 0.25))
		ctx:show(orb, Ease.sub(a, 0, 0.15))
		local open = Ease.outBack(Ease.sub(a, 0.2, 0.65))
		local tips = poseWings(wingBase(), open, 0, 1, Ease.sub(a, 0.15, 0.3))
		local sk = Ease.sub(a, 0.55, 1)
		local cf = crownStart()
		local g = poseCrown(cf, 0.7, sk, 1, false, 0.08)
		for w, b in ipairs(sketchBolts) do
			bolt(b, tips[w], g[w == 1 and 1 or POINTS].tip, 0.35, sk, Ease.sub(a, 0.55, 0.6) * (1 - Ease.sub(a, 0.95, 1)), w)
		end
		ctx:setLead(orbPos)
	end)

	-- Travel: the crown descends on a diagonal to hover above the creature; the wings follow
	-- low and sweep underneath it around the creature.
	local function crownHover()
		local top = ctx.cy + ctx.h * 0.5
		return ctx:tcf(CFrame.new(0, top + 0.9, 0))
	end
	local function crownR()
		return math.clamp(ctx.r * 0.7, 0.6, 4) * (ctx.tier >= 1 and 0.9 or 1)
	end
	local trailPart = ctx:part("Ball", GOLD, { material = "neon" })
	local trail = ctx:trail(trailPart, GOLD, 0.3, 0.3, { enabled = false })
	ctx.main:at(P.RELEASE, function()
		for _, b in ipairs(sketchBolts) do
			b:hide()
		end
		ctx:show(orb, 0)
		trail.Enabled = true
		if ctx.tier >= 2 then
			for i = 1, POINTS do
				forks[i] = ctx:poly(4, pal.glow, 0.03)
			end
		end
	end)
	local function wingsAt(u, sweep, vis)
		local from = wingBase()
		-- Behind the creature at ground level; the sweep lays the panels forward, flat under it.
		local to = ctx:tcf(CFrame.new(0, 0.12, -ctx.r - 0.4)) * CFrame.Angles(0, math.pi, 0)
		local pos = from.Position:Lerp(to.Position, u) + Vector3.new(0, math.sin(u * math.pi) * 0.8, 0)
		local rot = from.Rotation:Lerp(to.Rotation, u)
		local s = Ease.lerp(1, math.max(ctx.r * 0.95, 1.3), u)
		return poseWings(CFrame.new(pos) * rot * CFrame.Angles(math.rad(-80) * sweep, 0, 0), 1, sweep, s, vis)
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		ctx:show(orb, 0)
		local e = Ease.inOutSine(a)
		local from, to = crownStart(), crownHover()
		local pos = from.Position:Lerp(to.Position, e)
		local cf = CFrame.new(pos) * from.Rotation:Lerp(to.Rotation, e)
		local R = Ease.lerp(0.7, crownR(), e)
		poseCrown(cf, R, 1, 1, false, 0.06)
		ctx:place(trailPart, cf, Vector3.new(0.2, 0.2, 0.2))
		ctx:show(trailPart, 1)
		wingsAt(Ease.sub(a, 0.3, 1) * 0.8, Ease.sub(a, 0.6, 1) * 0.5, 1 - Ease.sub(a, 0.1, 0.3) * 0.3)
		ctx:setLead(pos)
	end)

	-- Shadow + strike (tier 3).
	local shade = ctx:part("Cylinder", X.ink, { material = "smooth", transparency = 0.15 })
	local strike = ctx:poly(JAG + 2, Color3.new(1, 1, 1), 0.12)
	local flash = ctx:part("Ball", Color3.new(1, 1, 1), { material = "neon", transparency = 0.3 })
	local function hold(snap, sweep, vis, complete)
		local R = crownR()
		-- The stop: a slight overshoot downward then lock.
		local drop = Ease.outBack(snap) * 0.25
		local cf = crownHover() * CFrame.new(0, 0.25 - drop, 0)
		local g = poseCrown(cf, R, 1, vis, complete, 0.06 * (1 - snap))
		wingsAt(0.8 + 0.2 * sweep, sweep, vis)
		-- The shadow pools beneath the creature as the wings pass under.
		ctx:place(shade, ctx:tcf(CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.pi / 2)), Vector3.new(0.03, (ctx.r + 0.4) * 2 * sweep, (ctx.r + 0.4) * 2 * sweep))
		ctx:show(shade, vis * Ease.sub(sweep, 0, 0.3))
		return g, cf
	end
	ctx.main:at(P.TOUCH, function()
		trail.Enabled = false
		ctx:show(trailPart, 0)
	end)
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local sweep = 0.5 + 0.5 * Ease.inOutCubic(Ease.sub(a, 0, 0.7))
		local snap = Ease.sub(a, 0.4, 0.7)
		hold(snap, sweep, 1, false)
		-- Highest contrast at the snap: the ring flares white before settling to gold.
		local flare = Ease.pulse(Ease.sub(a, 0.4, 0.75), 0.25) * ctx.flashScale
		ring:tint(GOLD:Lerp(Color3.new(1, 1, 1), flare))
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("sparks", crownHover().Position, 16, { color = GOLD, essential = true })
	end)

	ctx:onPending(function()
		hold(1, 1, 1, false)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.55, function(e)
			local complete = ctx.tier >= 3 and e > 0.3
			local g = hold(1, 1, 1, complete)
			if ctx.tier >= 3 then
				-- One controlled strike from the sky through the missing point down to the shadow.
				local tip = g[3].tip
				local sky = tip + Vector3.new(0, 4, 0)
				local ground = ctx:tp(0, 0.05, ctx.r * 0.3)
				local k = Ease.sub(e, 0.15, 0.35)
				local fade = 1 - Ease.sub(e, 0.45, 0.7)
				bolt(strike, sky, ground, 0.25, k, fade * ctx.flashScale, 99)
				ctx:place(flash, CFrame.new(tip), Vector3.new(1, 1, 1) * 0.9 * Ease.pulse(Ease.sub(e, 0.25, 0.5), 0.3))
				ctx:show(flash, Ease.pulse(Ease.sub(e, 0.25, 0.5), 0.3) * ctx.flashScale)
			end
			ring:tint(GOLD:Lerp(Color3.new(1, 1, 1), Ease.pulse(Ease.sub(e, 0.25, 0.6), 0.3) * 0.6 * ctx.flashScale))
		end)
		tr:at(0.5, function()
			ctx:residual(orb)
		end)
	end)
end

return Spell
