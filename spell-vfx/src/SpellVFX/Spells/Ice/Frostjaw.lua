--[[
	Frostjaw (Ice)
	Gesture  spread the arms to split a floating slab.
	Shape    the halves fly out and surface above and beneath the creature as stylized jaws.
	Contact  the jaws close; upper and lower teeth are offset so they interleave around open
	         space (they never touch the creature), with the front left open.
	Empower  1: a tighter bite. 2: the jaws twist a little against each other.
	         3: translucent cheek fins sweep backward on closure.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)
local Shapes = require(script.Parent.Parent.Parent.Core.Shapes)

local Spell = { name = "Frostjaw", school = "Ice", order = 5, duration = 1.7 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local TEETH = ctx:q(7, 6, 5)
	local GAP = math.rad(42) -- the open front of the bite

	-- The slab at the focus that splits in two.
	local slabA = ctx:part("Block", pal.body, { material = "ice", transparency = 0.05 })
	local slabB = ctx:part("Block", pal.body, { material = "ice", transparency = 0.05 })
	local seam = ctx:part("Block", pal.edge, { material = "neon" })
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.12, 0.12, 0.12) })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local split = Ease.outBack(Ease.sub(a, 0.7, 1))
		local cf = ctx:fcf(CFrame.new(0, 0.2, -0.2))
		ctx:place(slabA, cf * CFrame.new(0, 0.12 + 0.3 * split, 0), Vector3.new(0.9, 0.22, 0.6))
		ctx:place(slabB, cf * CFrame.new(0, -0.12 - 0.3 * split, 0), Vector3.new(0.9, 0.22, 0.6))
		ctx:place(seam, cf, Vector3.new(0.95, 0.03, 0.62))
		local v = Ease.sub(a, 0, 0.3)
		ctx:show(slabA, v)
		ctx:show(slabB, v)
		ctx:show(seam, v * (1 - split))
		ctx:setLead(cf.Position)
	end)

	-- Jaw: a horseshoe of gum blocks with teeth; upper teeth point down, lower point up.
	local function newJaw(color)
		local jaw = { gums = {}, teeth = {} }
		for i = 1, TEETH do
			jaw.gums[i] = ctx:part("Block", color, { material = "ice", transparency = 0.05 })
			jaw.teeth[i] = Shapes.crystal(ctx, pal.glow, { face = false, transparency = 0.1 })
		end
		return jaw
	end
	local upper, lower = newJaw(pal.body), newJaw(pal.dark)
	local fins = {}
	local function jawAngle(i, offset)
		local span = math.pi * 2 - GAP * 2
		return math.pi / 2 + GAP + span * (i - 0.5 + offset) / TEETH
	end
	-- y: height of the jaw ring; dir: +1 teeth up, -1 teeth down; reach: tooth length factor.
	local function poseJaw(jaw, y, dir, reach, offset, vis, twist)
		local R = (ctx.r + 0.45) * (ctx.tier >= 1 and 0.9 or 1)
		for i = 1, TEETH do
			local ang = jawAngle(i, offset) + twist
			local x, z = math.cos(ang) * R, math.sin(ang) * R
			local base = ctx:tcf(CFrame.new(x, y, z) * CFrame.Angles(0, -ang - math.pi / 2, 0))
			local w = 2 * math.pi * R / TEETH * 0.75
			ctx:place(jaw.gums[i], base, Vector3.new(w, 0.4, 0.5))
			ctx:show(jaw.gums[i], vis)
			local toothBase = base * CFrame.new(0, dir * 0.2, 0.08) * (dir < 0 and CFrame.Angles(math.pi, 0, 0) or CFrame.new())
			jaw.teeth[i]:pose(toothBase, reach, w * 0.55, vis)
		end
	end
	local function jawHeights(close)
		local top = ctx.cy + ctx.h * 0.55 + 0.5
		local reach = math.max(top * 0.62, 0.9)
		local upperY = Ease.lerp(top + 1.6, top, close)
		local lowerY = Ease.lerp(-1.2, 0.15, close)
		return upperY, lowerY, reach
	end

	-- Travel: each half flies to its side of the creature.
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local e = Ease.inOutSine(a)
		local pA = ctx:path(e, { to = ctx:tp(0, ctx.cy + ctx.h * 0.55 + 2, 0), lift = 0.3 })
		local pB = ctx:path(e, { to = ctx:tp(0, 0.1, ctx.r), lift = 0.0, side = 1.2 })
		local s = 1 + a
		ctx:place(slabA, CFrame.new(pA) * ctx.F.Rotation * CFrame.Angles(0, a * 3, 0), Vector3.new(0.9, 0.22, 0.6) * s)
		ctx:place(slabB, CFrame.new(pB) * ctx.F.Rotation * CFrame.Angles(0, -a * 3, 0), Vector3.new(0.9, 0.22, 0.6) * s)
		ctx:show(slabA, 1 - Ease.sub(a, 0.85, 1))
		ctx:show(slabB, 1 - Ease.sub(a, 0.85, 1))
		ctx:setLead(pA)
		-- The jaws surface in the last part of travel.
		local surf = Ease.sub(a, 0.7, 1)
		local uy, ly, reach = jawHeights(0)
		poseJaw(upper, uy, -1, reach * surf, 0, surf, 0)
		poseJaw(lower, ly + 1.2 * surf, 1, reach * surf, 0.5, surf, 0)
	end)
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			for i, side in ipairs({ -1, 1 }) do
				fins[i] = { part = ctx:part("Wedge", pal.glow, { material = "glass", transparency = 0.45 }), side = side }
			end
		end
	end)
	local function bite(close, vis, breathe)
		local uy, ly, reach = jawHeights(close)
		local tw = ctx.tier >= 2 and 0.08 * close or 0
		poseJaw(upper, uy + (breathe or 0), -1, reach, 0, vis, tw)
		poseJaw(lower, ly, 1, reach, 0.5, vis, -tw)
		local R = ctx.r + 0.45
		for _, fin in ipairs(fins) do
			-- Cheek fins sweep backward as the jaw closes.
			local sweep = Ease.outCubic(close)
			local cf = ctx:tcf(CFrame.new(fin.side * (R + 0.25), ctx.cy + 0.2, R * 0.2) * CFrame.Angles(0, fin.side * (0.2 + 1.1 * sweep), 0))
			ctx:place(fin.part, cf, Vector3.new(0.08, ctx.h * 0.8 + 0.5, R * 1.2))
			ctx:show(fin.part, vis * Ease.sub(close, 0.2, 0.6))
		end
	end
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		bite(-0.1 * Ease.outCubic(a), 1) -- jaws gape a touch wider before the snap
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("shards", ctx:tp(0, ctx.cy, 0), 14, { color = pal.edge, essential = true })
		ctx:burst("powder", ctx:tp(0, 0.2, 0), 10, { color = pal.edge })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		bite(e, 1)
	end, "snap")

	ctx:onPending(function(t)
		bite(1, 1, math.sin(t * 5) * 0.04)
	end)

	ctx:onSuccess(function(tr)
		local glint = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.4, function(e)
			bite(1, 1)
			local uy = jawHeights(1)
			ctx:place(glint, CFrame.new(ctx:tp(0, uy + 0.5, -ctx.r)), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(e))
			ctx:show(glint, e)
		end)
		tr:at(0.35, function()
			ctx:residual(glint)
		end)
	end)
end

return Spell
