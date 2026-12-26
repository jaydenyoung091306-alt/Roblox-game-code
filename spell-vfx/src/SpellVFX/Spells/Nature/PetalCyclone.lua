--[[
	Petal Cyclone (Nature)
	Gesture  rotate the wrist as three petals lift at different distances.
	Shape    a sideways gust gathers the petals into a tilted funnel with a hollow eye; single
	         petals show the wind direction before the broad ribbon forms.
	Contact  the vortex flattens into a flower around the creature, legible from above, and its
	         petals fold upright in alternating pairs.
	Empower  1: a tighter funnel. 2: the ribbon counter-spins. 3: a counter-rotating inner
	         blossom grows and closes last.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Petal Cyclone", school = "Nature", order = 1, duration = 1.8 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local N = ctx:q(12, 10, 8)

	local petals = {}
	for i = 1, N do
		petals[i] = {
			part = ctx:part("Block", i % 3 == 0 and X.petalDeep or X.petal, { material = "smooth" }),
			phase = (i - 1) / N * math.pi * 2,
			h = (i - 1) / N,
			lead = i <= 3, -- the three first petals
		}
	end
	local ribbon = ctx:beam(X.petal, 0.6, 0.1, { light = 0.2, transparency = 0.35, segments = 20 })
	local ribbon2 = ctx:beam(pal.body, 0.4, 0.05, { light = 0.2, transparency = 0.5, segments = 20 })
	local inner = {}

	local spin = 0
	-- Funnel in frame cf (axis = cf.UpVector), height Hh, top radius R, hollow eye radius.
	local function funnelPose(cf, Hh, R, k, vis)
		local tight = ctx.tier >= 1 and 0.85 or 1
		for _, pt in ipairs(petals) do
			local ang = pt.phase + spin * (1.6 - pt.h)
			local rad = (0.25 + pt.h) * R * tight
			local pos = cf:PointToWorldSpace(Vector3.new(math.cos(ang) * rad, pt.h * Hh, math.sin(ang) * rad))
			local tangent = cf:VectorToWorldSpace(Vector3.new(-math.sin(ang), 0.2, math.cos(ang)))
			ctx:place(pt.part, ctx.look(pos, tangent) * CFrame.Angles(0, 0, ang), Vector3.new(0.34, 0.05, 0.6) * k)
			ctx:show(pt.part, vis)
		end
	end

	-- 0 - 0.15: three petals lift at different distances; the wrist turns.
	ctx.main:span(0, P.FORM, function(_, a)
		for i, pt in ipairs(petals) do
			if pt.lead then
				local lift = Ease.outCubic(Ease.sub(a, (i - 1) * 0.2, 0.6 + (i - 1) * 0.2))
				local d = 0.6 + i * 0.45
				local pos = ctx:fp(math.cos(i * 2.1) * d * 0.5, -0.6 + lift * (0.6 + i * 0.25), -0.2 + math.sin(i * 2.1) * d * 0.4)
				ctx:place(pt.part, CFrame.new(pos) * CFrame.Angles(a * 3 + i, a * 4, 0), Vector3.new(0.34, 0.05, 0.6))
				ctx:show(pt.part, lift)
			end
		end
	end)

	-- 0.15 - 0.40: a sideways gust pulls all petals into a small tilted funnel at the focus.
	ctx.main:span(P.FORM, P.RELEASE, function(_, a)
		spin = a * 8
		local cf = ctx.F * CFrame.Angles(0, 0, 0.45) * CFrame.new(0, -0.6, 0)
		local gather = Ease.inOutSine(Ease.sub(a, 0, 0.7))
		funnelPose(cf, 1.2 * gather + 0.1, 0.7, 0.8, Ease.sub(a, 0, 0.5))
		ctx:setLead(cf.Position)
	end)

	-- Travel: the funnel leans into the wind and grows; the ribbon forms only after the petals.
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		spin += 0.25
		local pos = ctx:path(Ease.inOutSine(a), { lift = 0.05, side = -1.2 })
		local ground = Vector3.new(pos.X, math.min(pos.Y, ctx.ground.Y + 0.3 + (1 - a) * 1.5), pos.Z)
		local Hh = Ease.lerp(1.3, ctx.cy + ctx.h * 0.6 + 0.5, a)
		local R = Ease.lerp(0.7, ctx.r * 0.9, a)
		local cf = CFrame.new(ground) * CFrame.Angles(0, spin * 0.02, (1 - a) * 0.35)
		funnelPose(cf, Hh, R, 1 + a * 0.5, 1)
		-- The broad ribbon arrives only after single petals have shown the wind.
		local rv = Ease.sub(a, 0.35, 0.75)
		local p0 = cf:PointToWorldSpace(Vector3.new(0, 0.2, 0))
		local spinDir = ctx.tier >= 2 and -1 or 1
		local function ringPt(h, ang)
			return cf:PointToWorldSpace(Vector3.new(math.cos(ang) * R * h, Hh * h, math.sin(ang) * R * h))
		end
		ribbon:curve(p0, ringPt(0.4, spin * 0.3), ringPt(0.8, spin * 0.3 + 2), ringPt(1, spin * 0.3 + 3.5))
		ribbon:show(rv, 0.2 + 0.6 * a, 0.05)
		ribbon2:curve(p0, ringPt(0.5, -spin * 0.3 * spinDir + 1), ringPt(0.9, -spin * 0.3 * spinDir + 3), ringPt(1, -spin * 0.3 * spinDir + 4.5))
		ribbon2:show(rv * 0.8, 0.15 + 0.4 * a, 0.03)
		ctx:setLead(ground)
	end)

	-- Flower: petals laid radially around the creature, then folded upright in alternating pairs.
	local function flowerPose(flat, fold, vis, breathe)
		local R = ctx.r * 0.95
		for i, pt in ipairs(petals) do
			local ang = (i - 0.5) / N * math.pi * 2 + math.pi / 2
			local pair = math.floor((i - 1) / 2) % 2 -- alternating pairs fold at different times
			local f = Ease.outBack(Ease.sub(fold, pair * 0.3, 0.7 + pair * 0.3))
			local front = math.max(0, math.sin(ang)) ^ 3 -- 1 at the front (toward the caster)
			local L = math.max(ctx.cy + ctx.h * 0.4, 1.2) * 0.9 * (1 - 0.55 * front)
			local base = ctx:tcf(CFrame.Angles(0, -ang - math.pi / 2, 0) * CFrame.new(0, 0.1, -R * 1.02))
			-- Local -Z points outward, so a negative tilt lays the petal flat outward and a small
			-- positive tilt stands it upright leaning in over the creature.
			local tilt = Ease.lerp(math.rad(-85), math.rad(10 + (breathe or 0)) - front * math.rad(35), f)
			local cfp = base * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, L / 2, 0)
			local funnelCf = pt.part.CFrame
			ctx:place(pt.part, funnelCf:Lerp(cfp, flat), Vector3.new(Ease.lerp(0.5, 2 * math.pi * R / N * 1.15, flat), L, 0.08))
			ctx:show(pt.part, vis)
		end
		for i, pt in ipairs(inner) do
			local ang = (i - 0.5) / #inner * math.pi * 2 - spin * 0.5
			local base = ctx:tcf(CFrame.Angles(0, -ang - math.pi / 2, 0) * CFrame.new(0, 0.1, -R * 0.75))
			local f = Ease.outBack(Ease.sub(fold, 0.55, 1))
			local L = math.max(ctx.cy + ctx.h * 0.3, 1) * 0.75
			local tilt = Ease.lerp(math.rad(-85), math.rad(16), f)
			ctx:place(pt, base * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, L / 2, 0), Vector3.new(R * 0.45, L, 0.07))
			ctx:show(pt, vis * Ease.sub(fold, 0.45, 0.6))
		end
	end

	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			for i = 1, ctx:q(6, 5, 4) do
				inner[i] = ctx:part("Block", pal.edge, { material = "smooth" })
			end
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		spin += 0.3
		-- Anticipation gap: the vortex squashes down toward the ground.
		local cf = ctx:tcf(CFrame.new())
		funnelPose(cf, Ease.lerp(ctx.cy + ctx.h * 0.6 + 0.5, 0.3, Ease.inQuad(a)), ctx.r * 0.9 * (1 + 0.3 * a), 1.5, 1)
		ribbon:show(1 - a, 0.6 * (1 - a), 0.05)
		ribbon2:show(0.8 * (1 - a), 0.4 * (1 - a), 0.03)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("petals", ctx:tp(0, 0.3, 0), 16, { color = X.petal, essential = true })
		ctx:burst("pollen", ctx:tp(0, 0.5, 0), 10, { color = pal.glow })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(_, a)
		spin += 0.1
		flowerPose(Ease.outCubic(Ease.sub(a, 0, 0.35)), Ease.sub(a, 0.25, 1) * 0.85, 1)
	end)

	ctx:onPending(function(t)
		flowerPose(1, 0.85, 1, math.sin(t * 4) * 3)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.4, function(e)
			flowerPose(1, 0.85 + 0.15 * e, 1)
		end)
		tr:at(0.4, function()
			ctx:burst("pollen", ctx:tp(0, ctx.cy + ctx.h * 0.5, 0), 10, { color = pal.glow })
			-- One petal drifts free as the hand-off to the reveal.
			ctx:residual(petals[1].part)
		end)
		tr:span(0.4, 0.8, function(e)
			local p = petals[1].part
			ctx:place(p, CFrame.new(ctx:tp(math.sin(e * 4) * 0.6, ctx.cy + ctx.h * 0.6 + e, 0.5)) * CFrame.Angles(e * 3, e * 5, 0), Vector3.new(0.4, 0.05, 0.7))
		end)
	end)
end

return Spell
