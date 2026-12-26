--[[
	Polar Compass (Ice)
	Gesture  plant one finger downward.
	Shape    a frozen compass rose expands beneath the creature, its needle spinning wildly.
	Contact  the needle settles on the creature; the four cardinal arms flip upward into thin
	         crystal walls in sequence (north, east, south, west), the south (front) wall kept
	         low as a window.
	Empower  1: a tighter rose. 2: the ring rotates against the needle.
	         3: ordinal points add a second, star-shaped layer.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)
local Shapes = require(script.Parent.Parent.Parent.Core.Shapes)

local Spell = { name = "Polar Compass", school = "Ice", order = 6, duration = 1.8 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal

	-- The planted finger: a short drip of frost straight down from the focus.
	local drip = ctx:part("Cylinder", pal.edge, { material = "neon" })
	ctx:motes(5, { color = pal.edge, t0 = 0, t1 = P.FORM, size = Vector3.new(0.08, 0.08, 0.08) })
	ctx.main:span(P.FORM * 0.5, P.RELEASE, function(_, a)
		local from = ctx.F.Position
		local len = 0.8 * Ease.outCubic(a)
		local cf = CFrame.new(from - Vector3.new(0, len / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ctx:place(drip, cf, Vector3.new(len + 0.02, 0.07, 0.07))
		ctx:show(drip, Ease.sub(a, 0, 0.2))
	end)

	local function R()
		return (ctx.r + 0.7) * (ctx.tier >= 1 and 0.9 or 1)
	end
	-- Rose: outer ring, inner ring, four cardinal arms (diamond wedges pointing outward), needle.
	local ring = ctx:poly(ctx:q(25, 19, 13), pal.glow, 0.12, { depth = 0.05 })
	local inner = ctx:poly(ctx:q(17, 13, 9), pal.edge, 0.06, { depth = 0.04 })
	local cardinals = {}
	-- Cardinal angles in target space (pi/2 = front/south, toward the caster).
	local ORDER = { { -math.pi / 2, "N", 1.0 }, { 0, "E", 0.85 }, { math.pi / 2, "S", 0.35 }, { math.pi, "W", 0.85 } }
	for i, c in ipairs(ORDER) do
		cardinals[i] = {
			ang = c[1],
			hFrac = c[3],
			arm = ctx:part("Block", i == 1 and pal.edge or pal.body, { material = "ice", transparency = 0.08 }),
			edge = ctx:part("Block", pal.edge, { material = "neon" }),
		}
	end
	local ordinals = {}
	local needle = ctx:part("Block", pal.edge, { material = "neon" })
	local needleTail = ctx:part("Block", pal.dark, { material = "ice" })
	local ringSpin = 0

	-- Flip: an arm lying flat (pointing outward along the ground) rotates up about its outer
	-- end into a vertical wall facing the creature.
	local function poseArm(c, flip, vis, scale)
		local Rr = R() * (scale or 1)
		local len = Rr * 0.85
		local wallH = math.max(ctx.cy + ctx.h * 0.5, 1.2) * c.hFrac
		local w = Rr * 0.75
		local yaw = CFrame.Angles(0, -c.ang - math.pi / 2, 0)
		local hinge = ctx:tcf(yaw * CFrame.new(0, 0.06, -Rr))
		local h = Ease.lerp(len, wallH, flip)
		-- Flat: the arm extends inward from the hinge along +Z (toward the center).
		-- A negative X rotation carries +Z (inward) up toward +Y.
		local cf = hinge * CFrame.Angles(-flip * math.pi / 2, 0, 0) * CFrame.new(0, 0, h / 2)
		ctx:place(c.arm, cf, Vector3.new(w * (1 - 0.6 * (1 - flip)), 0.12, h))
		ctx:place(c.edge, cf * CFrame.new(0, 0.08, 0), Vector3.new(0.05, 0.05, h))
		ctx:show(c.arm, vis)
		ctx:show(c.edge, vis)
	end
	local function drawRose(expand, vis)
		local Rr = R() * expand
		local base = ctx:tcf(CFrame.new(0, 0.07, 0) * CFrame.Angles(0, ringSpin, 0))
		ring:draw(ctx.ringPoints(base, Rr, 0, math.pi * 2, #ring.segs + 1), 1, vis)
		inner:draw(ctx.ringPoints(base, Rr * 0.55, 0, math.pi * 2, #inner.segs + 1), 1, vis)
	end
	local function poseNeedle(ang, vis)
		local Rr = R()
		local cf = ctx:tcf(CFrame.new(0, 0.18, 0) * CFrame.Angles(0, -ang - math.pi / 2, 0))
		ctx:place(needle, cf * CFrame.new(0, 0, -Rr * 0.3), Vector3.new(0.12, 0.08, Rr * 0.6))
		ctx:place(needleTail, cf * CFrame.new(0, 0, Rr * 0.22), Vector3.new(0.1, 0.07, Rr * 0.44))
		ctx:show(needle, vis)
		ctx:show(needleTail, vis)
	end

	-- Travel: the frost runs from the finger to the ground under the creature.
	local runner = ctx:part("Ball", pal.edge, { material = "neon" })
	ctx.main:at(P.RELEASE, function()
		ctx:show(drip, 0)
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local from = ctx.launch or ctx.F.Position
		local start = Vector3.new(from.X, ctx.ground.Y + 0.1, from.Z)
		local pos = start:Lerp(ctx:tp(0, 0.1, 0), Ease.inOutSine(Ease.sub(a, 0, 0.5)))
		ctx:place(runner, CFrame.new(pos), Vector3.new(0.25, 0.25, 0.25))
		ctx:show(runner, 1 - Ease.sub(a, 0.5, 0.6))
		ctx:setLead(pos)
		-- The rose expands; the needle spins wildly.
		local ex = Ease.outBack(Ease.sub(a, 0.45, 1))
		drawRose(ex, Ease.sub(a, 0.45, 0.55))
		for _, c in ipairs(cardinals) do
			poseArm(c, 0, Ease.sub(a, 0.5, 0.65), math.max(ex, 0.05))
		end
		poseNeedle(ctx.time * 22, Ease.sub(a, 0.55, 0.7))
	end)
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			for i = 1, 4 do
				ordinals[i] = { part = ctx:part("Wedge", pal.glow, { material = "ice", transparency = 0.15 }), ang = math.pi / 4 + (i - 1) * math.pi / 2 }
			end
		end
	end)
	local function hold(settle, flips, vis)
		if ctx.tier >= 2 then
			ringSpin = -0.5 * settle
		end
		drawRose(1, vis)
		-- The needle decelerates and settles pointing north (into the creature from the front).
		local spinAng = ctx.time * 22 * (1 - settle) + (-math.pi / 2) * settle
		poseNeedle(spinAng, vis)
		for i, c in ipairs(cardinals) do
			poseArm(c, Ease.outBack(Ease.sub(flips, (i - 1) * 0.18, (i - 1) * 0.18 + 0.4)), vis)
		end
		for _, o in ipairs(ordinals) do
			local Rr = R()
			local cf = ctx:tcf(CFrame.Angles(0, -o.ang - math.pi / 2, 0) * CFrame.new(0, 0.09, -Rr * 0.9))
			local g = Ease.outBack(Ease.sub(flips, 0.6, 1))
			ctx:place(o.part, cf, Vector3.new(0.1, Rr * 0.5 * g + 0.02, Rr * 0.6 * g + 0.02) )
			ctx:show(o.part, vis * Ease.sub(g, 0, 0.2))
		end
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		hold(Ease.outCubic(Ease.sub(a, 0, 0.5)), Ease.sub(a, 0.35, 1), 1)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("powder", ctx:tp(0, 0.4, 0), 12, { color = pal.edge, essential = true })
	end)

	ctx:onPending(function()
		hold(1, 1, 1)
	end)

	ctx:onSuccess(function(tr)
		local mark = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.4, function(e)
			hold(1, 1, 1)
			local north = ctx:tp(0, math.max(ctx.cy + ctx.h * 0.5, 1.2) + 0.3, -R())
			ctx:place(mark, CFrame.new(north), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(e))
			ctx:show(mark, e)
		end)
		tr:at(0.35, function()
			ctx:residual(mark)
		end)
	end)
end

return Spell
