--[[
	Winter Cathedral (Ice) - hero spell
	Gesture  raise both arms, then draw them down.
	Shape    glacial ribs rise around the creature in a pointed nave.
	Contact  a central rose window assembles from frozen petals behind the creature; arches
	         lock overhead with a clear entrance at the front.
	Empower  1: a tighter nave. 2: the ribs rise in counter-staggered pairs.
	         3: hanging icicles chime in staggered order, then align into a perfect crown.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Winter Cathedral", school = "Ice", order = 7, duration = 2.1 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local PAIRS = ctx:q(4, 3, 3)
	local PETALS = ctx:q(10, 8, 6)
	local RIBSEG = ctx:q(8, 6, 5)

	-- Arms raised, then drawn down: two slender spires at the focus rise then lower.
	local spires = { ctx:part("Wedge", pal.glow, { material = "ice" }), ctx:part("Wedge", pal.glow, { material = "ice" }) }
	ctx:motes(8, { color = pal.edge, t0 = 0, t1 = P.FORM, size = Vector3.new(0.07, 0.25, 0.07) })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local raise = Ease.outCubic(Ease.sub(a, 0.1, 0.6))
		local draw = Ease.inCubic(Ease.sub(a, 0.75, 1))
		local h = 0.9 * raise * (1 - draw * 0.7)
		for i, sp in ipairs(spires) do
			local side = i == 1 and -1 or 1
			ctx:place(sp, ctx:fcf(CFrame.new(side * 0.25, h / 2, 0) * CFrame.Angles(0, side > 0 and math.pi or 0, 0)), Vector3.new(0.1, h + 0.02, 0.3))
			ctx:show(sp, Ease.sub(a, 0.05, 0.25))
		end
		ctx:setLead(ctx:fp(0, h, 0))
	end)

	-- Geometry: ribs stand in pairs along the creature's left/right, each a pointed half-arch
	-- leaning inward to meet its partner overhead. The front pair is set back as an entrance.
	local function dims()
		local tight = ctx.tier >= 1 and 0.9 or 1
		local W = (ctx.r + 0.6) * tight
		local Lz = (ctx.r + 0.8) * tight
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 1.2, W * 1.6)
		return W, Lz, Hh
	end
	local ribs = {}
	for i = 1, PAIRS do
		for _, side in ipairs({ -1, 1 }) do
			table.insert(ribs, {
				poly = ctx:poly(RIBSEG + 1, i == 1 and pal.edge or pal.body, 0.3, { depth = 0.3, material = "ice" }),
				pair = i,
				side = side,
			})
		end
	end
	local function ribPts(rib, rise, lock)
		local W, Lz, Hh = dims()
		local z = Lz - (rib.pair - 1) / math.max(PAIRS - 1, 1) * Lz * 1.8 -- front (+Z) to rear
		local pts = {}
		for k = 1, RIBSEG + 1 do
			local u = (k - 1) / RIBSEG * rise
			-- Gothic pointed arch: x shrinks along a circular arc centered on the far side.
			local th = u * math.pi / 2
			local x = rib.side * (W - W * (1 - math.cos(th)) * (0.55 + 0.45 * lock))
			local y = Hh * math.sin(th) * (0.85 + 0.15 * u)
			pts[k] = ctx:tp(x, y, z)
		end
		return pts
	end
	local function stagger(rib)
		if ctx.tier >= 2 then
			-- Counter-staggered: left rises rear-first, right rises front-first.
			local order = rib.side < 0 and (PAIRS - rib.pair) or (rib.pair - 1)
			return order / PAIRS * 0.5
		end
		return (PAIRS - rib.pair) / PAIRS * 0.45 -- rear pairs first
	end
	local function poseRibs(rise, lock, vis)
		for _, rib in ipairs(ribs) do
			local s = stagger(rib)
			local r = Ease.outCubic(Ease.sub(rise, s, s + 0.5))
			rib.poly:draw(ribPts(rib, math.max(r, 0.01), lock), 1, vis * Ease.sub(r, 0, 0.1), function(u)
				return 0.34 - 0.16 * u
			end)
		end
	end

	-- Rose window: petals assembling behind the creature, a hub, and a rim.
	local petals = ctx:parts(PETALS, "Block", pal.glow, { material = "glass", transparency = 0.2 })
	local hub = ctx:part("Ball", pal.edge, { material = "neon" })
	local rim = ctx:poly(PETALS * 2 + 1, pal.edge, 0.09)
	local function windowFrame()
		local _, Lz, Hh = dims()
		local Rw = Hh * 0.28
		return ctx:tcf(CFrame.new(0, math.max(Hh * 0.62, ctx.cy + ctx.h * 0.5 + Rw * 0.75), -Lz * 1.05))
	end
	local function poseWindow(build, vis, spin)
		local _, _, Hh = dims()
		local Rw = Hh * 0.28
		local cf = windowFrame()
		for i, pt in ipairs(petals) do
			local g = Ease.outBack(Ease.sub(build, (i - 1) / PETALS * 0.6, (i - 1) / PETALS * 0.6 + 0.35))
			local ang = (i - 1) / PETALS * math.pi * 2 + (spin or 0)
			-- Petals fly in from further out and twist into place.
			local dist = Rw * 0.55 + (1 - g) * Rw * 1.5
			local pcf = cf * CFrame.Angles(0, 0, ang) * CFrame.new(0, dist, 0) * CFrame.Angles(0, (1 - g) * 2, 0)
			ctx:place(pt, pcf, Vector3.new(2 * math.pi * Rw * 0.55 / PETALS * 1.1, Rw * 0.85, 0.06))
			ctx:show(pt, vis * Ease.sub(g, 0, 0.3))
		end
		ctx:place(hub, cf, Vector3.new(1, 1, 1) * Rw * 0.4 * Ease.outBack(Ease.sub(build, 0.5, 0.8)))
		ctx:show(hub, vis * Ease.sub(build, 0.5, 0.6))
		rim:draw(ctx.discPoints(cf, Rw * 1.05, 0, math.pi * 2, #rim.segs + 1), Ease.sub(build, 0.7, 1), vis)
	end

	-- Icicles (tier 3) hang from the ridge.
	local icicles = {}
	local function poseIcicles(chime, align, vis)
		local _, Lz, Hh = dims()
		for i, ic in ipairs(icicles) do
			local u = (i - 0.5) / #icicles
			local z = Lz - u * Lz * 1.8
			local swing = (1 - align) * math.sin(ctx.time * 9 + i * 1.7) * 0.4 * Ease.sub(chime, (i % 3) * 0.15, 1)
			local len = 0.5 + 0.25 * ((i * 5) % 3) * (1 - align) + 0.35 * align
			local cf = ctx:tcf(CFrame.new(0, Hh * 0.98, z) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -len / 2, 0) * CFrame.Angles(math.pi, 0, 0))
			ctx:place(ic, cf, Vector3.new(0.15, len, 0.15))
			ctx:show(ic, vis * Ease.sub(chime, (i % 3) * 0.15, (i % 3) * 0.15 + 0.1))
		end
	end

	-- Travel: frost runs from the caster to the creature along a low, glittering line.
	local runner = ctx:part("Ball", pal.edge, { material = "neon" })
	local trail = ctx:trail(runner, pal.glow, 0.3, 0.35, { enabled = false })
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
		for _, sp in ipairs(spires) do
			ctx:show(sp, 0)
		end
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local pos = ctx:path(Ease.inOutSine(Ease.sub(a, 0, 0.55)), { to = ctx:tp(0, 0.2, 0), lift = 0.1 })
		ctx:place(runner, CFrame.new(pos), Vector3.new(0.3, 0.3, 0.3))
		ctx:show(runner, 1 - Ease.sub(a, 0.55, 0.65))
		ctx:setLead(pos)
		poseRibs(Ease.sub(a, 0.5, 1) * 0.8, 0, 1)
	end)
	ctx.main:at(P.TOUCH, function()
		trail.Enabled = false
		ctx:burst("shards", ctx:tp(0, 0.3, 0), 10, { color = pal.edge })
		if ctx.tier >= 3 then
			icicles = ctx:parts(ctx:q(7, 5, 4), "Wedge", pal.edge, { material = "ice", transparency = 0.05 })
		end
	end)
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local lock = Ease.outBack(Ease.sub(a, 0.45, 0.9))
		poseRibs(0.8 + 0.2 * Ease.sub(a, 0, 0.5), lock, 1)
		poseWindow(Ease.sub(a, 0.1, 1), 1)
		poseIcicles(Ease.sub(a, 0.6, 1), 0, 1)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("powder", ctx:tp(0, ctx.cy * 0.5, 0), 14, { color = pal.edge, essential = true })
	end)

	ctx:onPending(function(t)
		poseRibs(1, 1, 1)
		poseWindow(1, 1, math.sin(t * 1.5) * 0.04)
		poseIcicles(1, 0, 1)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.5, function(e)
			poseRibs(1, 1, 1)
			poseWindow(1, 1, Ease.outCubic(e) * math.pi / PETALS)
			poseIcicles(1, Ease.outBack(Ease.sub(e, 0.2, 0.7)), 1) -- the crown aligns
			hub.Color = pal.edge:Lerp(Color3.new(1, 1, 1), Ease.pulse(e, 0.5) * ctx.flashScale)
		end)
		tr:at(0.45, function()
			ctx:residual(hub)
		end)
	end)
end

return Spell
