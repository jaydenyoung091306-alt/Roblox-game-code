--[[
	Orchard Keeper (Nature)
	Gesture  toss a seed high.
	Shape    the seed opens into a small hanging lantern fruit with a crooked stem; a branch
	         grows up behind the creature and catches the stem.
	Contact  the branch swings the fruit underneath in a pendulum arc; on the backswing the rind
	         opens into lobes that cup the creature.
	Empower  1: a tighter cup. 2: the lobes twist against the swing.
	         3: satellite buds along the branch pull it taut at the lock.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Orchard Keeper", school = "Nature", order = 6, duration = 1.8 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local LOBES = ctx:q(6, 5, 4)
	local FRUIT = Color3.fromRGB(255, 196, 92)

	local seed = ctx:part("Ball", X.bark, { material = "wood" })
	local fruit = ctx:part("Ball", FRUIT, { material = "neon", transparency = 0.1 })
	local stem = ctx:poly(4, X.bark, 0.07)
	ctx:light(fruit, pal.glow, 6, 1)
	local trail = ctx:trail(seed, pal.glow, 0.2, 0.25, { enabled = false })
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.1, 0.1, 0.1) })

	-- 0 - 0.40: the seed sits in the palm, then is tossed straight up.
	ctx.main:span(0, P.RELEASE, function(_, a)
		local toss = Ease.outCubic(Ease.sub(a, 0.7, 1))
		local cf = ctx:fcf(CFrame.new(0, 0.05 + 1.4 * toss, 0) * CFrame.Angles(a * 8, 0, 0))
		ctx:place(seed, cf, Vector3.new(0.24, 0.24, 0.24))
		ctx:show(seed, Ease.sub(a, 0.05, 0.3))
		ctx:setLead(cf.Position)
	end)

	-- The branch: grows from the ground behind the creature and arches over it.
	local branch = ctx:poly(ctx:q(9, 7, 5), X.bark, 0.3)
	local function branchPts()
		local R = ctx.r + 0.5
		local top = ctx.cy + ctx.h * 0.55 + 1.8
		local ctrl = {
			ctx:tp(0.3, 0, -R * 1.1),
			ctx:tp(0.2, top * 0.55, -R * 1.05),
			ctx:tp(0, top, -R * 0.4),
			ctx:tp(0, top + 0.1, 0),
		}
		local pts = {}
		local n = #branch.segs + 1
		for i = 1, n do
			pts[i] = ctx.spline(ctrl, (i - 1) / (n - 1))
		end
		return pts
	end
	local function pivot()
		local pts = branchPts()
		return pts[#pts]
	end

	-- Travel: the seed arcs high toward the branch tip and opens into the lantern fruit.
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
	end)
	local OPEN = 0.66
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		branch:draw(branchPts(), Ease.outCubic(Ease.sub(a, 0.1, 0.9)), 1, function(u)
			return 0.34 * (1 - u) + 0.1
		end)
		local hang = pivot() - Vector3.new(0, 0.9, 0)
		local pos = ctx:path(Ease.inOutSine(a), { to = hang, lift = 0.45 })
		local open = Ease.outBack(Ease.sub(a, (OPEN - P.RELEASE) / (P.TOUCH - P.RELEASE), 1))
		ctx:place(seed, CFrame.new(pos) * CFrame.Angles(a * 10, 0, 0), Vector3.new(0.26, 0.26, 0.26) * (1 - open))
		ctx:place(fruit, CFrame.new(pos), Vector3.new(1, 1, 1) * (0.3 + 0.5 * open))
		ctx:show(fruit, open)
		ctx:setLead(pos)
	end)
	ctx.main:at(OPEN, function()
		trail.Enabled = false
		ctx:show(seed, 0)
		ctx:burst("pollen", ctx:path(1, { to = pivot() }), 6, { color = pal.glow })
	end)

	-- Lobes of rind; closed they make the lantern, open they cup the creature.
	local lobes = ctx:parts(LOBES, "Block", FRUIT, { material = "smooth" })
	local buds, tethers = {}, {}
	local swingAng = 0
	local function fruitPos(ang)
		local pv = pivot()
		local L = ctx.cy + ctx.h * 0.55 + 1.9 - ctx.cy * 0.6
		local off = ctx.T:VectorToWorldSpace(Vector3.new(0, -math.cos(ang), math.sin(ang))) * L
		return pv + off, pv
	end
	-- open 0 = closed lantern; 1 = lobes wide, cupping the creature from below and around.
	local function poseLobes(center, open, vis)
		local tight = ctx.tier >= 1 and 0.88 or 1
		local twist = ctx.tier >= 2 and (1 - open) * 0.6 + math.sin(ctx.time * 3) * 0.05 or 0
		local R = Ease.lerp(0.35, (ctx.r + 0.2) * tight, open)
		local L = Ease.lerp(0.55, ctx.cy + 0.3, open) -- a cup holds from below; the creature stays visible
		local base = CFrame.new(center) * ctx.T.Rotation
		for i, lobe in ipairs(lobes) do
			local ang = (i - 0.5) / LOBES * math.pi * 2 + twist
			-- The lobe facing the camera leans out further so it never blocks the creature.
			local front = math.max(0, math.sin(ang)) ^ 4
			local tilt = Ease.lerp(math.rad(-30), math.rad(12) - front * math.rad(40), open)
			local cf = base * CFrame.Angles(0, -ang - math.pi / 2, 0) * CFrame.new(0, 0, -R * 0.55) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, L / 2 - L * 0.5 * (1 - open), 0)
			ctx:place(lobe, cf, Vector3.new(2 * math.pi * R / LOBES * 0.95, L, 0.1))
			ctx:show(lobe, vis)
		end
	end

	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			for i = 1, 3 do
				buds[i] = ctx:part("Ball", X.petal, { material = "smooth" })
				tethers[i] = ctx:poly(2, pal.body, 0.05)
			end
		end
	end)
	-- The branch catches the stem: the fruit swings underneath, forward then back.
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		branch:draw(branchPts(), 1, 1, function(u)
			return 0.34 * (1 - u) + 0.1
		end)
		-- Pendulum: swing out toward the caster (+Z), then the backswing carries it into place.
		swingAng = math.sin(Ease.sub(a, 0, 0.55) * math.pi) * 0.9
		local pos, pv = fruitPos(swingAng)
		stem:draw({ pv, pv:Lerp(pos, 0.4) + ctx.T.RightVector * 0.15, pv:Lerp(pos, 0.75), pos }, 1, 1)
		local open = Ease.outBack(Ease.sub(a, 0.5, 1))
		local home = ctx:tp(0, 0.1, 0)
		local center = pos:Lerp(home, Ease.inOutSine(Ease.sub(a, 0.45, 0.8)))
		ctx:place(fruit, CFrame.new(center), Vector3.new(1, 1, 1) * 0.8 * (1 - open))
		ctx:show(fruit, 1 - open)
		poseLobes(center, open * 0.88, Ease.sub(a, 0, 0.2))
		ctx:setLead(center)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("petals", ctx:tp(0, 0.6, 0), 12, { color = FRUIT, essential = true })
	end)

	local function hold(open, vis, taut)
		branch:draw(branchPts(), 1, vis, function(u)
			return 0.34 * (1 - u) + 0.1
		end)
		local pv = pivot()
		local home = ctx:tp(0, 0.1, 0)
		stem:draw({ pv, pv:Lerp(home, 0.3), pv:Lerp(home, 0.6), home + Vector3.new(0, ctx.cy + ctx.h * 0.45, 0) }, 1, vis)
		poseLobes(home, open, vis)
		local pts = branchPts()
		for i, bud in ipairs(buds) do
			local bp = pts[math.min(#pts, 1 + i * 2)]
			local anchor = ctx:tp((i - 2) * ctx.r * 0.9, 0, -ctx.r * 1.4)
			ctx:place(bud, CFrame.new(bp), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(taut))
			ctx:show(bud, vis * Ease.sub(taut, 0, 0.2))
			tethers[i]:draw({ bp, anchor }, taut, vis)
		end
	end
	ctx:onPending(function(t)
		hold(0.88 + math.sin(t * 3) * 0.02, 1, 0.4)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			hold(0.88 + 0.12 * e, 1, e)
		end, "outBack")
		tr:at(0.4, function()
			ctx:burst("pollen", ctx:tp(0, ctx.cy + ctx.h * 0.5, 0), 10, { color = pal.glow })
			ctx:residual(fruit)
		end)
		tr:span(0.4, 0.75, function(e)
			ctx:place(fruit, CFrame.new(ctx:tp(0, ctx.cy + ctx.h * 0.6 + 0.6 + 0.4 * e, 0.3)), Vector3.new(0.3, 0.3, 0.3))
			ctx:show(fruit, 1)
		end)
	end)
end

return Spell
