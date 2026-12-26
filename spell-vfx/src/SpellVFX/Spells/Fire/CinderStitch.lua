--[[
	Cinder Stitch (Fire)
	Gesture  pinch a hot filament between the hands and pull it taut.
	Shape    a needle of light that darts alternately left and right past the creature,
	         lacing a zigzag seam in the air.
	Contact  a finger snap: the seam draws shut like a drawstring.
	Empower  1: tighter lacing. 2: a second needle laces the opposite phase.
	         3: a returning stitch lights each crossing in reverse order.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Cinder Stitch", school = "Fire", order = 2, duration = 1.7 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local CROSS = ctx:q(7, 6, 5) -- crossings in the lace
	local LACE_START = 0.6

	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.1, 0.1, 0.3) })

	-- The filament between the two pinching hands.
	local filament = ctx:beam(pal.glow, 0.08, 0.08, { light = 0.9 })
	local knotL = ctx:part("Ball", pal.edge, { material = "neon" })
	local knotR = ctx:part("Ball", pal.edge, { material = "neon" })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local pull = Ease.outCubic(Ease.sub(a, 0.1, 0.85)) -- hands draw apart
		local l = ctx:fp(-0.25 - 0.55 * pull, 0.05, 0.1)
		local r = ctx:fp(0.25 + 0.55 * pull, 0.05, 0.1)
		local sag = (1 - pull) * 0.45 + 0.03 * math.sin(ctx.time * 30) * pull
		local mid = (l + r) / 2 - Vector3.new(0, sag, 0)
		filament:curve(l, l:Lerp(mid, 0.66), r:Lerp(mid, 0.66), r)
		local hot = Ease.sub(a, 0.15, 0.9)
		filament:show(hot, 0.05 + 0.07 * pull, 0.05 + 0.07 * pull)
		ctx:place(knotL, CFrame.new(l), Vector3.new(0.18, 0.18, 0.18))
		ctx:place(knotR, CFrame.new(r), Vector3.new(0.18, 0.18, 0.18))
		ctx:show(knotL, hot)
		ctx:show(knotR, hot)
	end)

	-- The needle.
	local needle = ctx:part("Block", pal.edge, { material = "neon" })
	local needleTrail = ctx:trail(needle, pal.glow, 0.25, 0.2, { enabled = false })

	-- Lace points around the creature in target space: alternate sides, front/back, rising.
	local function lacePoints(radiusScale, phase)
		local pts = {}
		local top = ctx.cy + ctx.h * 0.5 + 0.3
		local R = (ctx.r + 0.5) * radiusScale
		for k = 0, CROSS do
			local side = ((k + phase) % 2 == 0) and -1 or 1
			local depth = ((k % 2 == 0) and 0.55 or -0.55)
			local y = 0.3 + (top - 0.3) * k / CROSS
			table.insert(pts, Vector3.new(side * R, y, depth * R))
		end
		return pts
	end
	local function toWorld(list, squeeze)
		local out = {}
		for i, v in ipairs(list) do
			-- The drawstring pulls every point toward the creature's axis.
			local pulled = Vector3.new(v.X * (1 - squeeze), v.Y, v.Z * (1 - squeeze))
			out[i] = ctx:tp(pulled.X, pulled.Y, pulled.Z)
		end
		return out
	end

	local seam = ctx:poly(CROSS + 1, pal.body, 0.13)
	local seam2 = nil
	local knots = {}
	ctx.main:at(P.RELEASE, function()
		filament:show(0)
		ctx:show(knotL, 0)
		ctx:show(knotR, 0)
		needleTrail.Enabled = true
		if ctx.tier >= 2 then
			seam2 = ctx:poly(CROSS + 1, pal.glow, 0.09)
		end
		for k = 1, CROSS + 1 do
			knots[k] = ctx:part("Ball", pal.edge, { material = "neon" })
		end
	end)

	local function scale()
		return ctx.tier >= 1 and 0.85 or 1
	end

	-- Travel: the needle flies to the first crossing.
	ctx.main:span(P.RELEASE, LACE_START, function(_, a)
		local first = toWorld(lacePoints(scale(), 0), 0)[1]
		local pos, tan = ctx:path(Ease.inOutSine(a), { to = first, lift = 0.08, side = 1.5 })
		ctx:place(needle, ctx.look(pos, tan), Vector3.new(0.09, 0.09, 1.1))
		ctx:show(needle, 1)
		ctx:setLead(pos)
	end)

	-- Lacing: the needle darts across, the seam is written behind it.
	local lace = 0
	ctx.main:span(LACE_START, P.TOUCH, function(_, a)
		lace = a
		local pts = toWorld(lacePoints(scale(), 0), 0)
		seam:draw(pts, a, 1)
		if seam2 then
			seam2:draw(toWorld(lacePoints(scale() * 0.92, 1), 0), Ease.sub(a, 0.1, 1), 1)
		end
		-- Needle sits at the drawn tip, pointing along the current stitch.
		local f = a * CROSS
		local i = math.min(math.floor(f) + 1, CROSS)
		local tip = pts[i]:Lerp(pts[i + 1], f - (i - 1))
		ctx:place(needle, ctx.look(tip, pts[i + 1] - pts[i]), Vector3.new(0.09, 0.09, 1.1))
		ctx:setLead(tip)
		for k, knot in ipairs(knots) do
			ctx:place(knot, CFrame.new(pts[k]), Vector3.new(0.2, 0.2, 0.2))
			ctx:show(knot, (k - 1) / CROSS <= a and 0.9 or 0)
		end
	end, "linear")

	-- The snap: one sharp pop at the focus, then the seam cinches.
	local snap = ctx:part("Ball", pal.edge, { material = "neon" })
	ctx.main:at(P.TOUCH, function()
		needleTrail.Enabled = false
		ctx:show(needle, 0)
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		ctx:place(snap, CFrame.new(ctx:fp(0, 0.1, 0.2)), Vector3.new(1, 1, 1) * (0.2 + 0.5 * a))
		ctx:show(snap, (1 - a) * ctx.flashScale)
	end)
	local cinch = 0
	local function drawCinched(c, vis)
		local pts = toWorld(lacePoints(scale(), 0), c)
		seam:draw(pts, 1, vis)
		if seam2 then
			seam2:draw(toWorld(lacePoints(scale() * 0.92, 1), c), 1, vis)
		end
		for k, knot in ipairs(knots) do
			ctx:place(knot, CFrame.new(pts[k]), Vector3.new(0.24, 0.24, 0.24))
		end
	end
	ctx.main:at(P.CONTACT, function()
		ctx:burst("sparks", ctx.center, 16, { color = pal.edge, essential = true })
		seam:tint(pal.glow)
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		cinch = 0.3 * e
		drawCinched(cinch, 1)
	end, "outBack")

	local function lightKnots(a)
		-- Returning stitch: crossings light top-down, in reverse order.
		for k, knot in ipairs(knots) do
			local order = (#knots - k) / #knots
			local on = Ease.pulse(Ease.sub(a, order * 0.7, order * 0.7 + 0.3), 0.3)
			knot.Color = pal.edge:Lerp(pal.glow, on)
			ctx:show(knot, 0.6 + 0.4 * on)
		end
	end

	ctx:onPending(function(t)
		drawCinched(0.3 + 0.02 * math.sin(t * 8), 1)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.4, function(e)
			drawCinched(0.3 + 0.12 * e, 1)
			if ctx.tier >= 3 then
				lightKnots(e)
			end
		end, "outCubic")
		tr:span(0.4, 0.75, function(e)
			seam:draw(toWorld(lacePoints(scale(), 0), 0.42), 1 - e, 1 - e * 0.5)
			if seam2 then
				seam2:draw(toWorld(lacePoints(scale() * 0.92, 1), 0.42), 1 - e, 1 - e * 0.5)
			end
			for k, knot in ipairs(knots) do
				if k < #knots then
					ctx:show(knot, 1 - e)
				end
			end
		end)
		tr:at(0.5, function()
			ctx:residual(knots[#knots])
		end)
	end)
end

return Spell
