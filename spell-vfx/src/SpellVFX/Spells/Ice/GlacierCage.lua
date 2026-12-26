--[[
	Glacier Cage (Ice) - hero spell
	Gesture  raise a flat palm.
	Shape    a frost line runs ahead along the ground and forks into a polygon under the pet.
	Contact  rear pillars punch up first, side pairs follow, the two front blades stay short
	         (a window, so the creature stays visible); slanted tips lock overhead.
	Empower  1: a tighter cage. 2: the pillars twist a few degrees against the lock.
	         3: a distinct fracture climbs each pillar into a single capstone.

	Keyframes (from the brief): 0.10 a hairline splits the focus crystal; 0.35 a sharp hand
	lift releases it; 0.53 the ground line arrives; 0.66 the rear wall punches up; 0.74 and
	0.80 the side pairs rise; 0.88 powder drifts outward below the creature's eyes; 0.96 the
	capstone drops into the roof; 1.00 one narrow glint runs along the completed edge.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)
local Shapes = require(script.Parent.Parent.Parent.Core.Shapes)

local Spell = { name = "Glacier Cage", school = "Ice", order = 1, duration = 1.9 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local SIDES = 6

	-- Focus crystal with its hairline crack.
	local focus = Shapes.crystal(ctx, pal.glow, { face = false })
	local crack = ctx:poly(4, pal.edge, 0.03)
	ctx:motes(7, { color = pal.edge, t0 = 0, t1 = P.FORM, size = Vector3.new(0.1, 0.1, 0.1), swirl = 2 })
	ctx.main:span(0, 0.38, function(_, a)
		local lift = Ease.outExpo(Ease.sub(a, 0.86, 1)) -- 0.35: the sharp lift
		local cf = ctx:fcf(CFrame.new(0, 0.1 + 0.6 * lift, 0))
		focus:pose(cf, 0.7, 0.22, Ease.sub(a, 0, 0.2))
		-- 0.10: a hairline splits the crystal.
		local c = Ease.sub(a, 0.25, 0.45)
		crack:draw({
			cf:PointToWorldSpace(Vector3.new(0, 0.05, 0.12)),
			cf:PointToWorldSpace(Vector3.new(0.04, 0.25, 0.12)),
			cf:PointToWorldSpace(Vector3.new(-0.03, 0.4, 0.12)),
			cf:PointToWorldSpace(Vector3.new(0.02, 0.62, 0.12)),
		}, c, c)
		ctx:setLead(cf.Position)
	end)

	-- Ground line from under the caster to the polygon under the pet (0.40 - 0.53), forking.
	local line = ctx:poly(ctx:q(10, 8, 6), pal.edge, 0.12, { depth = 0.04 })
	local forkL = ctx:poly(4, pal.edge, 0.1, { depth = 0.04 })
	local forkR = ctx:poly(4, pal.edge, 0.1, { depth = 0.04 })
	local poly = ctx:poly(SIDES + 1, pal.glow, 0.14, { depth = 0.05 })
	local function tight()
		return ctx.tier >= 1 and 0.88 or 1
	end
	local function R()
		return (ctx.r + 0.35) * tight()
	end
	local function polyPts()
		return Shapes.polygon(ctx:tcf(CFrame.new(0, 0.05, 0)), R(), SIDES, math.pi / 2 + math.pi / SIDES)
	end
	local function drawGround(a, vis)
		local from = ctx.launch or ctx.F.Position
		local start = Vector3.new(from.X, ctx.ground.Y + 0.05, from.Z)
		local frontPt = ctx:tp(0, 0.05, R())
		local pts = {}
		local n = #line.segs + 1
		for i = 1, n do
			local u = (i - 1) / (n - 1)
			pts[i] = start:Lerp(frontPt, u) + ctx.T.RightVector * math.sin(u * 13) * 0.12 * (1 - u)
		end
		line:draw(pts, Ease.sub(a, 0, 0.55), vis)
		-- The fork wraps around both sides into the polygon.
		local pp = polyPts()
		local f = Ease.sub(a, 0.55, 1)
		forkL:draw({ frontPt, pp[1], pp[2], pp[3] }, f, vis)
		forkR:draw({ frontPt, pp[6], pp[5], pp[4] }, f, vis)
		poly:draw(pp, Ease.sub(a, 0.8, 1), vis)
	end
	ctx.main:at(P.RELEASE, function()
		focus:hide()
		crack:hide()
	end)
	ctx.main:span(P.RELEASE, 0.6, function(_, a)
		drawGround(a, 1)
		ctx:setLead(ctx:tp(0, 0.1, R()))
	end, "outCubic")

	-- Pillars: rear three first (0.66), side pairs (0.74, 0.80), two short front blades.
	local pillars = {}
	local function addPillar(idx, at, hFrac, front)
		table.insert(pillars, {
			cr = Shapes.crystal(ctx, front and pal.glow or pal.body, { transparency = front and 0.25 or 0.05, edge = true }),
			idx = idx,
			at = at,
			hFrac = hFrac,
			front = front,
		})
	end
	-- Hexagon vertices (target space, +Z = front): 1 = 120 deg (front-left), 2 = 180 (left),
	-- 3 = 240 (rear-left), 4 = 300 (rear-right), 5 = 0 (right), 6 = 60 (front-right).
	addPillar(3, 0.66, 1.0, false) -- the rear wall punches up first
	addPillar(4, 0.66, 0.92, false)
	addPillar(2, 0.74, 0.84, false) -- side pair
	addPillar(5, 0.74, 0.8, false)
	addPillar(1, 0.80, 0.4, true) -- the two front blades stay short: a window
	addPillar(6, 0.80, 0.36, true)
	local cap = Shapes.crystal(ctx, pal.edge, { face = false })
	local fractures = {}
	local twist = 0
	local function poseCage(rise, lock, vis)
		local pp = polyPts()
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 1.3, R() * 1.4)
		for _, pl in ipairs(pillars) do
			local k = Ease.outBack(Ease.sub(rise, pl.at, pl.at + 0.08))
			local base = pp[pl.idx]
			local inward = (ctx:tp(0, 0.05, 0) - base)
			inward = Vector3.new(inward.X, 0, inward.Z).Unit
			local lean = 0.06 + 0.22 * lock * (pl.front and 0.3 or 1)
			-- Local -Z points inward, so a negative X rotation leans the pillar in.
			local cf = ctx.look(base, inward) * CFrame.Angles(-lean, twist, 0)
			local hgt = Hh * pl.hFrac * (0.9 + 0.1 * math.sin(pl.idx * 2.3)) * k
			pl.cr:pose(cf, hgt, math.clamp(R() * 0.3, 0.55, 1.6) * (pl.front and 0.8 or 1), vis * Ease.sub(k, 0, 0.15), -0.35 * lock)
			pl.base = base
			pl.top = cf:PointToWorldSpace(Vector3.new(0, hgt, 0))
		end
		return Hh
	end
	ctx.main:span(0.6, P.SETTLE, function()
		local p = ctx.progress
		drawGround(1, 1 - Ease.sub(p, 0.8, 1) * 0.5)
		twist = ctx.tier >= 2 and -0.12 * Ease.sub(p, 0.86, 1) or 0
		poseCage(p, Ease.sub(p, 0.82, 0.92), 1)
	end)
	ctx.main:at(0.66, function()
		ctx:burst("shards", ctx:tp(0, 0.4, -R()), 8, { color = pal.edge })
	end)
	ctx.main:at(P.CONTACT, function()
		-- 0.88 powder drifts outward below the creature's eyes.
		ctx:burst("powder", ctx:tp(0, ctx.cy * 0.5, 0), 16, { color = pal.edge, essential = true })
		if ctx.tier >= 3 then
			for i = 1, #pillars do
				fractures[i] = ctx:poly(5, pal.edge, 0.06)
			end
		end
	end)

	local function capPose(drop, vis)
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 1.3, R() * 1.4)
		local y = Hh * 0.98 + 1.5 * (1 - drop)
		cap:pose(ctx:tcf(CFrame.new(0, y, 0)), 0.9, 0.7, vis)
		return y
	end
	ctx.main:span(0.94, P.SETTLE, function(e)
		-- 0.96 the capstone drops into the roof.
		capPose(e, Ease.sub(e, 0, 0.3))
	end, "inQuad")

	local glint = ctx:part("Block", pal.edge, { material = "neon" })
	local function drawFractures(f, vis)
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 1.3, R() * 1.4)
		local capPos = ctx:tp(0, Hh, 0)
		for i, fr in ipairs(fractures) do
			local pl = pillars[i]
			if pl.base and pl.top then
				local pts = {}
				for k = 1, 5 do
					local u = (k - 1) / 4
					local p = pl.base:Lerp(pl.top, math.min(u * 1.25, 1))
					if u > 0.8 then
						p = pl.top:Lerp(capPos, (u - 0.8) / 0.2)
					end
					pts[k] = p + ctx.T.RightVector * ((k % 2 == 0) and 0.08 or -0.08)
				end
				fr:draw(pts, f, vis)
			end
		end
	end

	ctx:onPending(function(t)
		poseCage(1, 1, 1)
		capPose(1, 1)
		drawFractures(0, 0)
		for _, pl in ipairs(pillars) do
			pl.cr.edge.Color = pal.edge:Lerp(pal.glow, 0.5 + 0.5 * math.sin(t * 5 + pl.idx))
		end
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			poseCage(1, 1, 1)
			capPose(1, 1)
			drawFractures(Ease.sub(e, 0, 0.6), 1)
			-- 1.00 one narrow glint runs along the completed edge (a rear pillar's lit edge).
			local pl = pillars[1]
			if pl.base and pl.top then
				local g = Ease.inOutSine(Ease.sub(e, 0.3, 1))
				ctx:place(glint, CFrame.new(pl.base:Lerp(pl.top, g)), Vector3.new(0.12, 0.5, 0.12))
				ctx:show(glint, Ease.pulse(Ease.sub(e, 0.3, 1), 0.5) * ctx.flashScale)
			end
		end)
		tr:at(0.4, function()
			ctx:residual(cap.capA)
		end)
	end)

	ctx:onFailure(function(tr)
		-- A fault travels through the structure; the shared Ice breakup slides the pieces apart.
		local parts = {}
		for _, p in ipairs(ctx._parts) do
			table.insert(parts, p)
		end
		ctx:schoolFail(tr, parts, ctx:tp(0, ctx.cy, -R()), 0.85)
	end)
end

return Spell
