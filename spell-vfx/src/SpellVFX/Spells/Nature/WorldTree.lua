--[[
	World Tree (Nature) - hero spell
	Gesture  plant the focus and lift both arms slowly.
	Shape    thick roots race outward from the planted focus, split, and converge under the
	         creature (follow one root: the player sees where the tree comes from).
	Contact  a trunk grows behind the creature, branches spread over it, and leaf clusters catch
	         the light in succession; roots and branches complete one tree-shaped seal with a
	         clear opening beneath the canopy.
	Empower  1: a tighter canopy. 2: the outer branches sway against the trunk.
	         3: a golden sun rises behind the canopy and traces light down branches to the roots.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "World Tree", school = "Nature", order = 7, duration = 2.1 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local ROOTS = ctx:q(3, 3, 2)
	local BRANCHES = ctx:q(6, 5, 4)
	local CLUSTERS = ctx:q(12, 9, 6)
	local RSEG = ctx:q(12, 9, 7)
	local LIGHT = X.gold

	-- The planted focus: a seed-spike driven into the ground, with a ring of growth.
	local spike = ctx:part("Wedge", X.bark, { material = "wood" })
	local plantRing = ctx:poly(13, pal.glow, 0.08)
	ctx:motes(7, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.12, 0.12, 0.12) })
	local function plantPoint()
		local f = ctx.launch or ctx.F.Position
		return Vector3.new(f.X, ctx.ground.Y + 0.05, f.Z)
	end
	ctx.main:span(0, P.RELEASE, function(_, a)
		local drive = Ease.inCubic(Ease.sub(a, 0.15, 0.55))
		local from = ctx.F.Position
		local to = Vector3.new(from.X, ctx.ground.Y + 0.25, from.Z)
		local pos = from:Lerp(to, drive)
		ctx:place(spike, CFrame.new(pos) * CFrame.Angles(math.pi, 0, 0), Vector3.new(0.25, 0.7, 0.25))
		ctx:show(spike, Ease.sub(a, 0, 0.2))
		local grow = Ease.outCubic(Ease.sub(a, 0.55, 1)) -- arms lift slowly: the ring widens slowly
		plantRing:draw(ctx.ringPoints(CFrame.new(to.X, ctx.ground.Y + 0.06, to.Z), 0.3 + 1.0 * grow, 0, math.pi * 2, 13), grow, 1)
		ctx:setLead(pos)
	end)

	-- Roots: race along the ground from the plant point, splitting and converging under the
	-- creature. Root 1 is the "followed" root: the widest, and first to arrive.
	local roots = {}
	for i = 1, ROOTS do
		roots[i] = {
			poly = ctx:poly(RSEG + 1, X.bark, 0.36 - (i - 1) * 0.06, { depth = 0.2, material = "wood" }),
			fork = ctx:poly(6, X.bark, 0.18, { depth = 0.12, material = "wood" }),
			side = (i == 1) and 0 or ((i == 2) and 1 or -1),
			delay = (i - 1) * 0.08,
		}
	end
	local function rootPts(rt)
		local start = plantPoint()
		local endL = ctx.T:PointToObjectSpace(start)
		local spread = rt.side * math.max(ctx.r, 1.5)
		local ctrl = {
			ctx:tp(endL.X, 0.06, endL.Z),
			ctx:tp(endL.X * 0.6 + spread * 0.8, 0.06, endL.Z * 0.6),
			ctx:tp(spread * 0.9, 0.06, ctx.r * 0.9),
			ctx:tp(spread * 0.25, 0.06, 0),
		}
		local pts = {}
		for k = 1, RSEG + 1 do
			pts[k] = ctx.spline(ctrl, (k - 1) / RSEG)
		end
		return pts
	end
	local function drawRoots(cover, vis, glowAt)
		for _, rt in ipairs(roots) do
			local pts = rootPts(rt)
			local c = Ease.sub(cover, rt.delay, 1)
			rt.poly:draw(pts, c, vis, function(u)
				return (0.36 - 0.18 * u) * (rt.side == 0 and 1.2 or 0.9)
			end)
			-- A side fork splits off two-thirds along and curls under the creature.
			local base = pts[math.floor(RSEG * 0.66) + 1]
			local fc = {}
			for k = 1, 6 do
				local u = (k - 1) / 5
				fc[k] = base:Lerp(ctx:tp(-rt.side * 0.4 + 0.3, 0.06, -ctx.r * 0.5), u) + ctx.T.RightVector * math.sin(u * math.pi) * 0.6 * (rt.side == 0 and 1 or rt.side)
			end
			rt.fork:draw(fc, Ease.sub(c, 0.7, 1), vis)
			if glowAt then
				rt.poly:tint(X.bark:Lerp(LIGHT, glowAt))
			end
		end
		return rootPts(roots[1])
	end
	ctx.main:at(P.RELEASE, function()
		ctx:burst("dust", plantPoint(), 10, { color = X.bark })
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		ctx:show(spike, 1 - Ease.sub(a, 0, 0.2))
		plantRing:hide()
		local pts = drawRoots(a, 1)
		ctx:setLead(pts[math.max(1, math.floor(a * RSEG) + 1)])
	end, "inOutSine")

	-- Trunk behind the creature; branches over it; leaf clusters last.
	local trunk = ctx:poly(6, X.bark, 0.7, { depth = 0.6, material = "wood" })
	local branches = {}
	for i = 1, BRANCHES do
		local u = (i - 0.5) / BRANCHES
		branches[i] = {
			poly = ctx:poly(5, X.bark, 0.26, { material = "wood" }),
			ang = math.pi / 2 + (u - 0.5) * math.rad(260), -- fan toward the front and sides
			height = 0.72 + 0.22 * ((i % 2 == 0) and 1 or 0),
			delay = 0.15 + math.abs(u - 0.5) * 0.4, -- outer branches arrive later
			outer = math.abs(u - 0.5) > 0.3,
		}
	end
	local clusters = {}
	for i = 1, CLUSTERS do
		clusters[i] = {
			part = ctx:part("Ball", i % 3 == 0 and pal.glow or pal.body, { material = "grass" }),
			branch = ((i - 1) % BRANCHES) + 1,
			u = 0.6 + 0.4 * ((i * 7) % 5) / 5,
			delay = 0.45 + (i / CLUSTERS) * 0.45,
		}
	end
	local sun = nil

	local function treeGeom()
		local tight = ctx.tier >= 1 and 0.88 or 1
		local R = (ctx.r + 0.8) * tight
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 1.6, 3)
		local trunkBase = Vector3.new(0, 0, -ctx.r - 0.5)
		return R, Hh, trunkBase
	end
	local function branchPts(br, sway)
		local R, Hh, tb = treeGeom()
		local start = Vector3.new(tb.X, Hh * br.height, tb.Z)
		local dir = Vector3.new(math.cos(br.ang), 0, math.sin(br.ang))
		local pts = {}
		for k = 1, 5 do
			local u = (k - 1) / 4
			local reach = R * 1.2 * u
			local droop = math.sin(u * math.pi) * 0.5 - u * u * 0.9
			local sw = br.outer and sway or 0
			local p = start + dir * reach + Vector3.new(0, droop + sw * u, 0) + Vector3.new(0, 0, ctx.r * 0.9 * u)
			pts[k] = ctx:tp(p.X, p.Y, p.Z)
		end
		return pts
	end
	-- grow: 0..1 overall tree growth (trunk, then branches, then leaves).
	local function drawTree(grow, vis, light)
		local R, Hh, tb = treeGeom()
		local tpts = {}
		for k = 1, 6 do
			local u = (k - 1) / 5
			tpts[k] = ctx:tp(tb.X + math.sin(u * 2.5) * 0.25, Hh * u, tb.Z)
		end
		trunk:draw(tpts, Ease.sub(grow, 0, 0.4), vis, function(u)
			return 0.8 - 0.4 * u
		end)
		local sway = ctx.tier >= 2 and math.sin(ctx.time * 4) * 0.3 or 0
		for _, br in ipairs(branches) do
			local g = Ease.sub(grow, br.delay, br.delay + 0.4)
			br.poly:draw(branchPts(br, sway), g, vis, function(u)
				return 0.3 - 0.18 * u
			end)
			if light then
				br.poly:tint(X.bark:Lerp(LIGHT, light(br)))
			end
		end
		for _, cl in ipairs(clusters) do
			local br = branches[cl.branch]
			local pts = branchPts(br, sway)
			local f = cl.u * 4
			local i = math.min(math.floor(f) + 1, 4)
			local pos = pts[i]:Lerp(pts[i + 1], f - (i - 1)) + Vector3.new(0, 0.35, 0)
			local g = Ease.outBack(Ease.sub(grow, cl.delay, cl.delay + 0.2))
			local s = (0.8 + 0.4 * ((cl.branch % 3) / 2)) * math.clamp(ctx.r * 0.75, 1.1, 3.4)
			ctx:place(cl.part, CFrame.new(pos), Vector3.new(s, s, s) * g)
			ctx:show(cl.part, vis * Ease.sub(g, 0, 0.3))
		end
		if sun then
			local rise = Ease.outCubic(Ease.sub(grow, 0.6, 1))
			ctx:place(sun, CFrame.new(ctx:tp(0, Hh * (0.6 + 0.5 * rise), tb.Z - 1.2)), Vector3.new(1, 1, 1) * R * 0.9)
			ctx:show(sun, vis * rise * 0.85)
		end
	end

	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			sun = ctx:part("Ball", LIGHT, { material = "neon", transparency = 0.2 })
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		drawRoots(1, 1)
		drawTree(0.12 * a, 1)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pollen", ctx:tp(0, ctx.cy, -ctx.r), 14, { color = pal.glow, essential = true })
		ctx:burst("dust", ctx:tp(0, 0.2, 0), 8, { color = X.bark })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		drawRoots(1, 1)
		drawTree(0.12 + 0.8 * e, 1)
	end, "outCubic")

	ctx:onPending(function()
		drawRoots(1, 1)
		drawTree(0.92, 1)
	end)

	ctx:onSuccess(function(tr)
		local seedLight = ctx:part("Ball", LIGHT, { material = "neon" })
		tr:span(0, 0.6, function(e)
			-- Light travels down the branches, then along the roots (with the sun at tier 3;
			-- otherwise a softer glow).
			local strength = ctx.tier >= 3 and 1 or 0.45
			drawTree(0.92 + 0.08 * Ease.sub(e, 0, 0.3), 1, function(br)
				return Ease.pulse(Ease.sub(e, br.delay * 0.5, br.delay * 0.5 + 0.4), 0.4) * strength
			end)
			drawRoots(1, 1, Ease.pulse(Ease.sub(e, 0.4, 0.9), 0.4) * strength)
			local _, Hh = treeGeom()
			ctx:place(seedLight, CFrame.new(ctx:tp(0, Hh + 0.6, -ctx.r * 0.3)), Vector3.new(0.35, 0.35, 0.35) * Ease.outBack(Ease.sub(e, 0.5, 1)))
			ctx:show(seedLight, Ease.sub(e, 0.5, 0.7))
		end)
		tr:at(0.55, function()
			ctx:residual(seedLight)
		end)
	end)
end

return Spell
