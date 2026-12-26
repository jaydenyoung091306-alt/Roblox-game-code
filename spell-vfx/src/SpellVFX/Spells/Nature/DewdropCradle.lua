--[[
	Dewdrop Cradle (Nature)
	Gesture  scoop a bead of dew off a projected leaf.
	Shape    the bead stretches in flight, then separates into droplets that land on the tips
	         of two growing leaves.
	Contact  the leaves rock once and cup the creature; the beads merge into a clear curved lid.
	Empower  1: the leaves cup tighter. 2: a ring of droplets orbits against the cup.
	         3: a tiny upside-down canopy reflection draws across the lid.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Dewdrop Cradle", school = "Nature", order = 3, duration = 1.7 }

local DEW = Color3.fromRGB(196, 240, 255)

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X

	-- The projected leaf at the hand and the bead rolling along it.
	local handLeaf = ctx:part("Block", pal.body, { material = "grass", transparency = 0.25 })
	local bead = ctx:part("Ball", DEW, { material = "glass", transparency = 0.25 })
	local beadCore = ctx:part("Ball", pal.edge, { material = "neon", transparency = 0.3 })
	ctx:light(beadCore, DEW, 5, 1)
	ctx.main:span(0, P.RELEASE, function(_, a)
		local leafCf = ctx:fcf(CFrame.new(0, -0.25, -0.1) * CFrame.Angles(0.25 - 0.5 * Ease.sub(a, 0.7, 1), 0, 0))
		ctx:place(handLeaf, leafCf, Vector3.new(0.55, 0.05, 1.1))
		ctx:show(handLeaf, Ease.sub(a, 0, 0.3) * (1 - Ease.sub(a, 0.9, 1)))
		-- The bead gathers at the leaf's base and is scooped toward its tip.
		local roll = Ease.inOutSine(Ease.sub(a, 0.3, 0.95))
		local cf = leafCf * CFrame.new(0, 0.12, 0.4 - 0.85 * roll)
		local s = 0.1 + 0.2 * Ease.sub(a, 0.1, 0.5)
		ctx:place(bead, cf, Vector3.new(s, s, s))
		ctx:place(beadCore, cf, Vector3.new(s, s, s) * 0.5)
		ctx:show(bead, Ease.sub(a, 0.1, 0.3))
		ctx:show(beadCore, Ease.sub(a, 0.1, 0.3))
	end)

	-- Two leaves grow up beside the creature; their tips are the landing points.
	local leaves = {}
	for i, side in ipairs({ -1, 1 }) do
		leaves[i] = {
			side = side,
			stem = ctx:poly(6, X.leafDark, 0.14),
			blade = ctx:parts(4, "Block", pal.body, { material = "grass" }),
			drop = ctx:part("Ball", DEW, { material = "glass", transparency = 0.25 }),
		}
	end
	-- grow 0..1, cup 0..1 (0 = leaves open outward, 1 = cupped over the creature), rock offset.
	local function leafPose(lf, grow, cup, rock, vis)
		local side = lf.side
		local tight = ctx.tier >= 1 and 0.9 or 1
		local R = (ctx.r + 0.3) * tight
		local top = ctx.cy + ctx.h * 0.55 + 0.4
		-- Walk up the stem in small steps; each step bends further toward the creature as the
		-- leaf cups (and leans slightly outward while open, rocking with the landing drop).
		local open = (1 - cup) * 0.3 + rock
		local L = (top + R * 0.3) * math.max(grow, 0.02)
		local p = Vector3.new(side * R * 1.05, 0.05, 0)
		local pts = { ctx:tp(p.X, p.Y, p.Z) }
		for k = 2, 6 do
			local u = (k - 1.5) / 5
			local th = u * (0.5 + 1.7 * cup) - open * 0.5
			p += Vector3.new(-side * math.sin(th), math.cos(th), 0) * (L / 5)
			pts[k] = ctx:tp(p.X, p.Y, p.Z)
		end
		lf.stem:draw(pts, grow, vis, function(u)
			return 0.16 * (1 - u) + 0.05
		end)
		-- Blade panels along the stem, widening then tapering: a leaf, cupped toward the creature.
		for k, bl in ipairs(lf.blade) do
			local u = k / (#lf.blade + 1)
			local f = u * 5
			local i = math.min(math.floor(f) + 1, 5)
			local a, b = pts[i], pts[i + 1]
			local pos = a:Lerp(b, f - (i - 1))
			local width = R * 1.1 * math.sin(u * math.pi) * (0.4 + 0.6 * grow)
			local cf = ctx.look(pos, b - a) * CFrame.Angles(0, 0, side * 0.25 * cup)
			ctx:place(bl, cf, Vector3.new(width, 0.06, (b - a).Magnitude * 1.3 + 0.1))
			ctx:show(bl, vis * Ease.sub(grow, u * 0.6, u * 0.6 + 0.3))
		end
		return pts[6]
	end

	-- Travel: the bead stretches along its velocity, then splits into droplets.
	local trail = ctx:trail(bead, DEW, 0.18, 0.2, { enabled = false, transparency = 0.4 })
	local SPLIT = 0.68
	local tipPts = {}
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
		ctx:show(beadCore, 0)
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local grow = Ease.outElastic(Ease.sub(a, 0.15, 0.95))
		for i, lf in ipairs(leaves) do
			tipPts[i] = leafPose(lf, grow, 0, 0, 1)
		end
		local pos, tan = ctx:path(Ease.inOutSine(Ease.sub(a, 0, 0.8)), { to = ctx:tp(0, ctx.cy + ctx.h * 0.55 + 1.2, 0), lift = 0.22 })
		local speed = Ease.pulse(a, 0.4)
		if a < SPLIT then
			ctx:place(bead, ctx.look(pos, tan), Vector3.new(0.3, 0.3, 0.3 + 0.9 * speed))
		else
			-- Droplets peel away toward each leaf tip.
			ctx:show(bead, 1 - Ease.sub(a, SPLIT, SPLIT + 0.1))
			local k = Ease.inOutSine(Ease.sub(a, SPLIT, 1))
			for i, lf in ipairs(leaves) do
				local d = pos:Lerp(tipPts[i] + Vector3.new(0, 0.15, 0), k)
				ctx:place(lf.drop, CFrame.new(d), Vector3.new(0.26, 0.26, 0.26))
				ctx:show(lf.drop, 1)
			end
		end
		ctx:setLead(pos)
	end)
	ctx.main:at(SPLIT, function()
		trail.Enabled = false
		ctx:burst("pollen", ctx:tp(0, ctx.cy + ctx.h * 0.55 + 1.2, 0), 6, { color = DEW })
	end)

	-- The lid: an arc of clear glass from leaf tip to leaf tip, filling as the beads merge.
	local lid = ctx:poly(ctx:q(9, 7, 5), DEW, 0.28, { material = "glass", transparency = 0.45 })
	local reflection = nil
	local orbit = {}
	local function lidPts(cupAmt)
		local R = (ctx.r + 0.3) * (ctx.tier >= 1 and 0.9 or 1)
		local top = ctx.cy + ctx.h * 0.55 + 0.4
		local pts = {}
		local n = #lid.segs + 1
		for k = 1, n do
			local ang = math.pi * (k - 1) / (n - 1)
			pts[k] = ctx:tp(math.cos(ang) * R * (1 - 0.4 * cupAmt), top * (0.7 + 0.3 * cupAmt) + math.sin(ang) * R * 0.45, 0)
		end
		return pts
	end
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 2 then
			for i = 1, ctx:q(6, 4, 3) do
				orbit[i] = ctx:part("Ball", DEW, { material = "glass", transparency = 0.3 })
			end
		end
		if ctx.tier >= 3 then
			reflection = ctx:poly(6, pal.dark, 0.05, { transparency = 0.3 })
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		-- The leaves rock once under the landing drops (the anticipation beat).
		local rock = math.sin(a * math.pi) * 0.25
		for i, lf in ipairs(leaves) do
			local tip = leafPose(lf, 1, 0, rock, 1)
			ctx:place(lf.drop, CFrame.new(tip + Vector3.new(0, 0.15, 0)), Vector3.new(0.28, 0.28, 0.28))
		end
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pollen", ctx.center, 12, { color = pal.glow, essential = true })
	end)
	local function cupPose(cup, vis, wobble)
		for _, lf in ipairs(leaves) do
			local tip = leafPose(lf, 1, cup, wobble or 0, vis)
			ctx:place(lf.drop, CFrame.new(tip), Vector3.new(0.28, 0.28, 0.28) * (1 - cup))
			ctx:show(lf.drop, vis * (1 - Ease.sub(cup, 0.6, 1)))
		end
		lid:draw(lidPts(cup), Ease.sub(cup, 0.4, 1), vis)
		for i, o in ipairs(orbit) do
			local ang = -ctx.time * 2 + i / #orbit * math.pi * 2
			ctx:place(o, CFrame.new(ctx:tp(math.cos(ang) * ctx.r * 0.8, ctx.cy * 0.4, math.sin(ang) * ctx.r * 0.8)), Vector3.new(0.2, 0.2, 0.2))
			ctx:show(o, vis * Ease.sub(cup, 0.3, 0.6))
		end
		if reflection then
			-- An inverted tree-line drawn faintly across the top of the lid.
			local top = lidPts(cup)
			local mid = top[math.ceil(#top / 2)]
			reflection:drawFn(function(u)
				local x = (u - 0.5) * ctx.r * 1.2
				return mid + ctx.T:VectorToWorldSpace(Vector3.new(x, -0.05 - 0.18 * math.abs(math.sin(u * 9)), 0.12))
			end, Ease.sub(cup, 0.7, 1), vis)
		end
	end
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		cupPose(e * 0.9, 1)
	end, "outBack")

	ctx:onPending(function(t)
		cupPose(0.9, 1, math.sin(t * 4) * 0.04)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.4, function(e)
			cupPose(0.9 + 0.1 * e, 1)
		end, "outCubic")
		tr:at(0.35, function()
			ctx:residual(leaves[1].drop)
		end)
		tr:span(0.35, 0.7, function(e)
			local d = leaves[1].drop
			ctx:place(d, CFrame.new(ctx:tp(0, ctx.cy + ctx.h * 0.55 + 1 + 0.5 * e, 0.3)), Vector3.new(0.24, 0.24, 0.24))
			ctx:show(d, 1)
		end)
	end)
end

return Spell
