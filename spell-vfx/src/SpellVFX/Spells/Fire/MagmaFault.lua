--[[
	Magma Fault (Fire)
	Gesture  drive the focus downward.
	Shape    a narrow orange fissure advances along the ground under dark, lifting crust.
	Contact  two ridges tip inward over the creature like closing book covers; molten seams
	         seal from back to front.
	Empower  1: steeper, tighter covers. 2: crust plates counter-tilt along the fissure.
	         3: a perpendicular fault crosses the first and raises four corner slabs.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Magma Fault", school = "Fire", order = 5, duration = 1.7 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local SEGS = ctx:q(12, 9, 7)

	-- Focus: a dark crust spike with a hot tip, driven downward.
	local spike = ctx:part("Wedge", pal.dark, { material = "basalt" })
	local tip = ctx:part("Ball", pal.glow, { material = "neon" })
	ctx:motes(6, { color = pal.dark, material = "basalt", t0 = 0, t1 = P.FORM, size = Vector3.new(0.22, 0.22, 0.22) })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local drive = Ease.inCubic(Ease.sub(a, 0.7, 1))
		local cf = ctx:fcf(CFrame.new(0, 0.3 - 1.0 * drive, 0)) * CFrame.Angles(math.pi, 0, 0)
		ctx:place(spike, cf, Vector3.new(0.3, 0.7, 0.3))
		ctx:place(tip, cf * CFrame.new(0, 0.38, 0), Vector3.new(0.2, 0.2, 0.2) * (0.6 + a))
		ctx:show(spike, Ease.sub(a, 0, 0.3))
		ctx:show(tip, Ease.sub(a, 0.2, 0.6))
	end)

	-- Fissure along the ground from below the caster to under the creature.
	local fissure = ctx:poly(SEGS + 1, pal.body, 0.22, { depth = 0.06 })
	local crust = {}
	for i = 1, SEGS * 2 do
		crust[i] = ctx:part("Block", pal.dark, { material = "basalt" })
	end
	local function fissurePoints()
		local from = ctx.launch or ctx.F.Position
		local start = Vector3.new(from.X, ctx.ground.Y + 0.04, from.Z)
		local stop = ctx:tp(0, 0.04, -ctx.r * 0.3)
		local pts = {}
		for i = 0, SEGS do
			local u = i / SEGS
			local p = start:Lerp(stop, u)
			local side = ctx.T.RightVector * math.sin(u * 17 + ctx.seed) * 0.25 * (1 - u)
			pts[i + 1] = p + side
		end
		return pts
	end
	ctx.main:at(P.RELEASE, function()
		ctx:show(spike, 0)
		ctx:show(tip, 0)
		ctx:burst("dust", ctx.F.Position - Vector3.new(0, 1, 0), 8, { color = pal.dark })
	end)
	local function drawFissure(cover, vis, counter)
		local pts = fissurePoints()
		fissure:draw(pts, cover, vis, function(u)
			return 0.12 + 0.2 * u
		end)
		for i, c in ipairs(crust) do
			local k = math.ceil(i / 2)
			local side = (i % 2 == 0) and 1 or -1
			local a, b = pts[k], pts[k + 1]
			local local_ = Ease.sub(cover, (k - 1) / SEGS, k / SEGS + 0.1)
			if local_ <= 0 then
				ctx:show(c, 0)
			else
				local dir = (b - a)
				local mid = (a + b) / 2
				local tilt = (0.25 + 0.4 * local_) * side
				if counter then
					tilt += 0.25 * math.sin(ctx.time * 6 + k) * side
				end
				local cf = ctx.look(mid, dir) * CFrame.new(side * 0.35, 0.05, 0) * CFrame.Angles(0, 0, tilt)
				ctx:place(c, cf, Vector3.new(0.5, 0.16, dir.Magnitude * 1.05))
				ctx:show(c, vis * Ease.sub(local_, 0, 0.3))
			end
		end
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		drawFissure(a, 1, ctx.tier >= 2)
		local pts = fissurePoints()
		ctx:setLead(pts[math.max(1, math.floor(a * SEGS) + 1)])
	end, "inQuad")

	-- The covers: two slabs hinged at the ground on either side, tipping inward.
	local covers = {
		{ part = ctx:part("Block", pal.dark, { material = "basalt" }), side = -1 },
		{ part = ctx:part("Block", pal.dark, { material = "basalt" }), side = 1 },
	}
	local seams = { ctx:poly(ctx:q(8, 6, 4), pal.glow, 0.16), ctx:poly(ctx:q(8, 6, 4), pal.glow, 0.16) }
	local ridge = ctx:poly(ctx:q(8, 6, 4), pal.edge, 0.2)
	local corners, cross = {}, nil
	local function coverGeom(close)
		local R = ctx.r + 0.3
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 0.4, R)
		local depth = R * 2.1
		local steep = ctx.tier >= 1 and 0.92 or 1
		-- phi: 0 = lying flat, pointing outward; pi - lean = leaning in to meet overhead.
		local lean = math.atan2(Hh, R * steep)
		return R * steep, Hh, depth, close * (math.pi - lean)
	end
	local function poseCovers(close, sealAmt, vis)
		local R, Hh, depth, phi = coverGeom(close)
		local len = math.sqrt(R * R + Hh * Hh) * 1.02
		for i, c in ipairs(covers) do
			local hinge = ctx:tcf(CFrame.new(c.side * R, 0.05, 0))
			-- Rotate about the hinge's Z axis so local +X runs from the hinge along the cover:
			-- right cover direction (cos phi, sin phi), left cover (-cos phi, sin phi).
			local rot = CFrame.Angles(0, 0, c.side > 0 and phi or (math.pi - phi))
			local cf = hinge * rot * CFrame.new(len / 2, 0, 0)
			ctx:place(c.part, cf, Vector3.new(len, 0.3, depth))
			ctx:show(c.part, vis)
			-- Molten seam along the slab's free edge, sealing back (-Z) to front (+Z).
			local edge = hinge * rot * CFrame.new(len, 0.16, 0)
			local pts = {}
			local n = #seams[i].segs + 1
			for k = 1, n do
				local z = -depth / 2 + depth * (k - 1) / (n - 1)
				pts[k] = edge:PointToWorldSpace(Vector3.new(0, 0, z))
			end
			seams[i]:draw(pts, sealAmt, vis)
		end
		local top = {}
		local n = #ridge.segs + 1
		for k = 1, n do
			local z = -depth / 2 + depth * (k - 1) / (n - 1)
			top[k] = ctx:tp(0, Hh + 0.12, z)
		end
		ridge:draw(top, close >= 0.98 and sealAmt or 0, vis)
	end
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			cross = ctx:poly(SEGS + 1, pal.body, 0.2, { depth = 0.06 })
			for i = 1, 4 do
				corners[i] = ctx:part("Block", pal.dark, { material = "basalt" })
			end
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		drawFissure(1, 1, ctx.tier >= 2)
		-- Anticipation gap: the crust under the creature bulges.
		poseCovers(0.12 * a, 0, Ease.sub(a, 0, 0.4))
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("sparks", ctx:tp(0, 0.4, 0), 18, { color = pal.glow, essential = true })
		ctx:burst("ash", ctx:tp(0, 0.4, 0), 10, { color = pal.dark })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e, a)
		poseCovers(0.12 + 0.88 * e, Ease.sub(a, 0.3, 1), 1)
		drawFissure(1, 1 - Ease.sub(a, 0.4, 1) * 0.6, false)
		if cross then
			local pts = {}
			local n = #cross.segs + 1
			for k = 1, n do
				local x = -ctx.r * 2 + 4 * ctx.r * (k - 1) / (n - 1)
				pts[k] = ctx:tp(x, 0.05, 0.2 * math.sin(k * 1.7))
			end
			cross:draw(pts, Ease.sub(a, 0, 0.5), 1)
			for i, c in ipairs(corners) do
				local sx = (i <= 2) and -1 or 1
				local sz = (i % 2 == 0) and -1 or 1
				local rise = Ease.outBack(Ease.sub(a, 0.3 + i * 0.08, 0.8 + i * 0.05))
				local hgt = ctx.h * 0.6 + 0.6
				ctx:place(c, ctx:tcf(CFrame.new(sx * (ctx.r + 0.9), hgt * rise / 2, sz * (ctx.r + 0.9)) * CFrame.Angles(0, 0.6 * sx * sz, sx * 0.15)), Vector3.new(0.7, math.max(hgt * rise, 0.05), 0.7))
				ctx:show(c, Ease.sub(rise, 0, 0.2))
			end
		end
	end, "outBack")

	ctx:onPending(function(t)
		poseCovers(1, 1, 1)
		for _, s in ipairs(seams) do
			s:tint(pal.glow:Lerp(pal.body, 0.5 + 0.5 * math.sin(t * 6)))
		end
	end)

	ctx:onSuccess(function(tr)
		local drop = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.5, function(e)
			poseCovers(1, 1, 1)
			for _, s in ipairs(seams) do
				s:tint(pal.edge:Lerp(pal.dark, e))
			end
			ridge:tint(pal.edge:Lerp(pal.body, e))
			local _, Hh = coverGeom(1)
			ctx:place(drop, CFrame.new(ctx:tp(0, Hh + 0.3 + 0.4 * e, 0)), Vector3.new(0.3, 0.3, 0.3))
			ctx:show(drop, Ease.sub(e, 0.3, 0.6))
		end)
		tr:at(0.4, function()
			ctx:residual(drop)
		end)
	end)

	ctx:onFailure(function(tr)
		-- The covers fall back open before the school-wide gutter takes over.
		tr:span(0, 0.3, function(e)
			poseCovers(1 - 0.5 * e, 1 - e, 1)
		end, "inQuad")
		local pieces = {}
		for _, p in ipairs(ctx._parts) do
			table.insert(pieces, p)
		end
		ctx:schoolFail(tr, pieces, ctx:tp(0, 0.5, 0), 0.8, 0.3)
	end)
end

return Spell
