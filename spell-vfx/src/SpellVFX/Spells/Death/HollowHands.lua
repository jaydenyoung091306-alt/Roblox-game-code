--[[
	Hollow Hands (Death)
	Gesture  press palms together while their shadows separate.
	Shape    two long spectral hands slide along the ground, peel upright and gently cup the
	         creature.
	Contact  fingers curl from little finger to thumb with a small delay.
	Empower  1: a tighter cup. 2: the wrists turn inward as the fingers curl.
	         3: each hand drags a trailing shadow that catches up only when the fingertips meet.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Hollow Hands", school = "Death", order = 3, duration = 1.9 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local FINGERS = 5

	-- Palms pressing together at the focus; two shadow ellipses slide apart on the ground.
	local palmL = ctx:part("Block", pal.glow, { material = "neon", transparency = 0.35 })
	local palmR = ctx:part("Block", pal.glow, { material = "neon", transparency = 0.35 })
	local shadows = ctx:parts(2, "Cylinder", pal.dark, { material = "smooth", transparency = 0.2 })
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.08, 0.08, 0.08), swirl = -3 })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local press = Ease.outCubic(Ease.sub(a, 0.1, 0.6))
		local gap = 0.35 * (1 - press) + 0.03
		ctx:place(palmL, ctx:fcf(CFrame.new(-gap, 0.15, 0)), Vector3.new(0.05, 0.4, 0.25))
		ctx:place(palmR, ctx:fcf(CFrame.new(gap, 0.15, 0)), Vector3.new(0.05, 0.4, 0.25))
		ctx:show(palmL, Ease.sub(a, 0, 0.2))
		ctx:show(palmR, Ease.sub(a, 0, 0.2))
		local split = Ease.inOutSine(Ease.sub(a, 0.4, 1)) * 0.9
		local f = ctx.F.Position
		for i, sh in ipairs(shadows) do
			local side = i == 1 and -1 or 1
			local pos = Vector3.new(f.X, ctx.ground.Y + 0.03, f.Z) + ctx.F.RightVector * side * split
			ctx:place(sh, CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.04, 0.5, 0.8))
			ctx:show(sh, Ease.sub(a, 0.3, 0.5))
		end
		ctx:setLead(ctx:fp(0, 0.15, 0))
	end)

	-- A hand: palm slab + fingers of two phalanges each. Built flat on the ground, palm down,
	-- fingers pointing forward; then it peels upright on its outer edge beside the creature.
	local function newHand(color)
		local hand = { palm = ctx:part("Block", color, { material = "glass", transparency = 0.25 }), fingers = {} }
		hand.rim = ctx:part("Block", pal.edge, { material = "neon", transparency = 0.15 })
		for f = 1, FINGERS do
			hand.fingers[f] = {
				a = ctx:part("Block", color, { material = "glass", transparency = 0.25 }),
				b = ctx:part("Block", color, { material = "glass", transparency = 0.25 }),
				tip = ctx:part("Ball", pal.edge, { material = "neon" }),
			}
		end
		return hand
	end
	local hands = { newHand(pal.body), newHand(pal.body) }
	local trails = {}

	-- side: -1 left hand, +1 right. peel: 0 flat on the ground, 1 upright. curl: per-finger curl.
	local function poseHand(hand, side, base, peel, curl, vis, scale)
		local tight = ctx.tier >= 1 and 0.9 or 1
		local R = (ctx.r + 0.35) * tight
		local Hh = math.max(ctx.cy + ctx.h * 0.25, 1)
		local palmW, palmL = math.max(ctx.r * 1.3, 1.2), Hh * 1.05
		-- The palm stands beside the creature with its fingers pointing up; the
		-- "flat" pose lays it outward on the ground.
		local yaw = side < 0 and math.pi or 0 -- the palm faces the creature from its side
		local turn = ctx.tier >= 2 and side * 0.25 * curl[3] or 0
		local hinge = base * CFrame.new(side * R, 0.05, 0) * CFrame.Angles(0, yaw + turn, 0)
		-- Rotate about the hinge's Z axis: 0 = lying outward, pi/2 = upright.
		local cf = hinge * CFrame.Angles(0, 0, -(1 - peel) * math.pi / 2 * 0.98)
		local palmCf = cf * CFrame.new(0, palmL / 2, 0)
		ctx:place(hand.palm, palmCf, Vector3.new(0.12, palmL, palmW) * scale)
		ctx:place(hand.rim, palmCf * CFrame.new(0.07, 0, 0), Vector3.new(0.03, palmL * 0.95, 0.05) * scale)
		ctx:show(hand.palm, vis)
		ctx:show(hand.rim, vis)
		local tipPos = nil
		for f, fg in ipairs(hand.fingers) do
			-- f = 1 little finger (rear) .. 5 thumb (front, lower and shorter).
			local u = (f - 1) / (FINGERS - 1)
			local isThumb = f == FINGERS
			local z = Ease.lerp(-palmW * 0.42, palmW * 0.42, u)
			local len = (isThumb and 0.55 or (0.7 + 0.3 * math.sin(u * math.pi))) * palmL * 0.45
			local root = palmCf * CFrame.new(0, isThumb and -palmL * 0.2 or palmL / 2, z)
			-- Curl inward over the creature (toward local -X, which faces it).
			local c = curl[f]
			local k1 = root * CFrame.Angles(0, 0, c * math.rad(55))
			ctx:place(fg.a, k1 * CFrame.new(0, len / 2, 0), Vector3.new(0.12, len, 0.16) * scale)
			local k2 = k1 * CFrame.new(0, len, 0) * CFrame.Angles(0, 0, c * math.rad(60))
			ctx:place(fg.b, k2 * CFrame.new(0, len * 0.4, 0), Vector3.new(0.1, len * 0.8, 0.14) * scale)
			local tip = k2 * CFrame.new(0, len * 0.8, 0)
			ctx:place(fg.tip, tip, Vector3.new(0.14, 0.14, 0.14) * scale)
			ctx:show(fg.a, vis)
			ctx:show(fg.b, vis)
			ctx:show(fg.tip, vis)
			if f == 3 then
				tipPos = tip.Position
			end
		end
		return tipPos
	end
	local function curlSet(c)
		local t = {}
		for f = 1, FINGERS do
			-- Little finger first, thumb last, each with a small delay.
			t[f] = Ease.outBack(Ease.sub(c, (f - 1) * 0.12, (f - 1) * 0.12 + 0.5))
		end
		return t
	end
	local ZERO = curlSet(0)

	-- Travel: each hand slides flat along the ground from its shadow to beside the creature.
	ctx.main:at(P.RELEASE, function()
		ctx:show(palmL, 0)
		ctx:show(palmR, 0)
		ctx:showAll(shadows, 0)
		if ctx.tier >= 3 then
			for i = 1, 2 do
				trails[i] = newHand(pal.dark)
			end
		end
	end)
	local function slideBase(slide, side)
		local from = ctx.launch or ctx.F.Position
		local start = ctx.T:PointToObjectSpace(Vector3.new(from.X, ctx.ground.Y, from.Z))
		local p = Vector3.new(start.X + side * 0.5, 0, start.Z):Lerp(Vector3.zero, slide)
		return ctx:tcf(CFrame.new(p.X, 0, p.Z))
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		ctx:showAll(shadows, 0)
		for i, hand in ipairs(hands) do
			local side = i == 1 and -1 or 1
			local s = Ease.inOutSine(a)
			local tip = poseHand(hand, side, slideBase(s, side), 0, ZERO, 1, 0.5 + 0.5 * s)
			if i == 1 then
				ctx:setLead(tip)
			end
			if trails[i] then
				poseHand(trails[i], side, slideBase(Ease.inOutSine(Ease.sub(a, 0, 1) * 0.75), side), 0, ZERO, 0.8, 0.5 + 0.4 * s)
			end
		end
	end)
	local function both(peel, curl, vis, trailLag)
		local c = curlSet(curl)
		for i, hand in ipairs(hands) do
			local side = i == 1 and -1 or 1
			poseHand(hand, side, ctx.T, peel, c, vis, 1)
			if trails[i] then
				local lag = trailLag or 0
				poseHand(trails[i], side, slideBase(1 - lag * 0.1, side), peel * (1 - lag), curlSet(curl * (1 - lag)), vis * 0.8, 1)
			end
		end
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local peel = Ease.outBack(Ease.sub(a, 0, 0.45))
		local curl = Ease.sub(a, 0.35, 1)
		both(peel, curl, 1, 0.6 - 0.2 * a)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("drain", ctx:tp(0, ctx.cy, 0), 12, { color = pal.glow, essential = true })
	end)

	ctx:onPending(function(t)
		both(1, 1 + math.sin(t * 2) * 0.01, 1, 0.4)
	end)
	ctx:onSuccess(function(tr)
		local meet = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.45, function(e)
			-- The trailing shadows catch up only as the fingertips meet.
			both(1, 1, 1, 0.4 * (1 - Ease.inOutCubic(e)))
			ctx:place(meet, CFrame.new(ctx:tp(0, math.max(ctx.cy + ctx.h * 0.25, 1) * 1.05 + 0.4, 0)), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(Ease.sub(e, 0.5, 1)))
			ctx:show(meet, Ease.sub(e, 0.5, 0.7))
		end)
		tr:at(0.4, function()
			ctx:residual(meet)
		end)
	end)
end

return Spell
