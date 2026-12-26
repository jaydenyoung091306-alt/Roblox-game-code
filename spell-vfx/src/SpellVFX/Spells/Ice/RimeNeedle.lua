--[[
	Rime Needle (Ice)
	Gesture  draw back a fine crystal as though threading a bow.
	Shape    the needle cuts a straight line just above the creature and halts.
	Contact  six branching arms grow from its spine into a snowflake, which folds down at its
	         joints around the creature.
	Empower  1: a tighter fold. 2: the flake turns a sixth against the fold.
	         3: small fern-like branches zip outward only after the primary arms stop.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Rime Needle", school = "Ice", order = 2, duration = 1.6 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local ARMS = 6

	-- The needle and the "bowstring" lines from the drawing hand.
	local needle = ctx:part("Block", pal.edge, { material = "neon" })
	local sheath = ctx:part("Block", pal.glow, { material = "glass", transparency = 0.35 })
	local string1 = ctx:beam(pal.glow, 0.03, 0.03, { light = 0.8 })
	local string2 = ctx:beam(pal.glow, 0.03, 0.03, { light = 0.8 })
	local trail = ctx:trail(needle, pal.edge, 0.12, 0.25, { enabled = false })
	ctx:motes(6, { color = pal.edge, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.25) })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local draw = Ease.outCubic(Ease.sub(a, 0.2, 0.85))
		local snap = Ease.sub(a, 0.88, 1)
		local back = 0.9 * draw * (1 - snap)
		local cf = ctx:fcf(CFrame.new(0, 0.05, back - 0.3))
		ctx:place(needle, cf, Vector3.new(0.06, 0.06, 1.2 * Ease.sub(a, 0, 0.4) + 0.05))
		ctx:place(sheath, cf, Vector3.new(0.14, 0.14, 1.0 * Ease.sub(a, 0, 0.4) + 0.05))
		ctx:show(needle, Ease.sub(a, 0, 0.2))
		ctx:show(sheath, Ease.sub(a, 0, 0.2))
		local nock = cf:PointToWorldSpace(Vector3.new(0, 0, 0.6))
		local tipL = ctx:fp(-0.7, 0.4, -0.1)
		local tipR = ctx:fp(0.7, -0.3, -0.1)
		string1:line(tipL, nock)
		string2:line(tipR, nock)
		string1:show(draw * (1 - snap))
		string2:show(draw * (1 - snap))
		ctx:setLead(cf.Position)
	end)

	-- A straight cut: from the hand to a point just above the creature, halting at its center.
	local function hoverPoint()
		return ctx:tp(0, ctx.cy + ctx.h * 0.55 + 0.6, 0)
	end
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
		string1:show(0)
		string2:show(0)
		ctx:show(sheath, 0)
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local from = ctx.launch or ctx.F.Position
		local to = hoverPoint()
		local e = Ease.outExpo(a) -- fast cut, hard halt
		local pos = from:Lerp(to, e)
		ctx:place(needle, ctx.look(pos, to - from), Vector3.new(0.07, 0.07, 1.3))
		ctx:setLead(pos)
	end)

	-- Snowflake arms (each: spine segment, joint, folding outer segment, two barbs) + ferns.
	local arms = {}
	for i = 1, ARMS do
		arms[i] = {
			inner = ctx:part("Block", pal.glow, { material = "ice", transparency = 0.05 }),
			outer = ctx:part("Block", pal.body, { material = "ice", transparency = 0.05 }),
			joint = ctx:part("Ball", pal.edge, { material = "neon" }),
			barbs = ctx:parts(2, "Block", pal.edge, { material = "neon" }),
			ferns = {},
		}
	end
	local function poseFlake(grow, fold, vis, fern)
		local R = (ctx.r + 0.4) * (ctx.tier >= 1 and 0.9 or 1)
		local center = hoverPoint()
		local spin = ctx.tier >= 2 and fold * math.pi / ARMS or 0
		local frame = CFrame.new(center) * ctx.T.Rotation * CFrame.Angles(0, spin, 0)
		local drop = math.max(ctx.cy + ctx.h * 0.55 + 0.4, 1.5)
		for i, arm in ipairs(arms) do
			local ang = (i - 1) / ARMS * math.pi * 2 + math.pi / ARMS
			local g = Ease.outBack(Ease.sub(grow, (i % 2) * 0.12, 0.8 + (i % 2) * 0.12))
			local dirCf = frame * CFrame.Angles(0, -ang, 0)
			local jointPos = dirCf:PointToWorldSpace(Vector3.new(0, 0, -R * 0.55 * g))
			ctx:seg(arm.inner, frame.Position, jointPos, 0.2, 0.08)
			-- The outer segment folds down at the joint (0 = flat, 1 = hanging down to the ground).
			local f = Ease.outBack(Ease.sub(fold, (i - 1) / ARMS * 0.3, 0.7 + (i - 1) / ARMS * 0.3))
			local foldAng = f * math.rad(80)
			local outDir = dirCf:VectorToWorldSpace(Vector3.new(0, -math.sin(foldAng), -math.cos(foldAng)))
			local outerLen = Ease.lerp(R * 0.5, drop * 0.85, f) * g
			local tip = jointPos + outDir * outerLen
			ctx:seg(arm.outer, jointPos, tip, 0.16, 0.07)
			ctx:place(arm.joint, CFrame.new(jointPos), Vector3.new(0.18, 0.18, 0.18))
			for b, barb in ipairs(arm.barbs) do
				local side = b == 1 and -1 or 1
				local at = jointPos:Lerp(tip, 0.45)
				local bdir = (outDir + dirCf.RightVector * side * 0.9).Unit
				ctx:seg(barb, at, at + bdir * 0.35 * R * 0.5 * g, 0.06)
			end
			for k, fp in ipairs(arm.ferns) do
				local side = k % 2 == 0 and -1 or 1
				local at = jointPos:Lerp(tip, 0.2 + 0.2 * k)
				local bdir = (outDir + dirCf.RightVector * side * 1.2).Unit
				ctx:seg(fp, at, at + bdir * 0.25 * R * 0.5 * fern, 0.04)
				ctx:show(fp, vis * Ease.sub(fern, 0, 0.2))
			end
			ctx:show(arm.inner, vis * Ease.sub(g, 0, 0.1))
			ctx:show(arm.outer, vis * Ease.sub(g, 0, 0.1))
			ctx:show(arm.joint, vis * Ease.sub(g, 0, 0.1))
			ctx:showAll(arm.barbs, vis * Ease.sub(g, 0.5, 0.8))
		end
	end
	ctx.main:at(P.TOUCH, function()
		trail.Enabled = false
		ctx:burst("shards", hoverPoint(), 8, { color = pal.edge })
		if ctx.tier >= 3 then
			for _, arm in ipairs(arms) do
				arm.ferns = ctx:parts(3, "Block", pal.edge, { material = "neon" })
			end
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		-- Halt: a crisp pause, then the six arms grow from the spine.
		ctx:show(needle, 1 - a)
		poseFlake(Ease.sub(a, 0.3, 1) * 0.6, 0, 1, 0)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("powder", ctx:tp(0, ctx.cy * 0.5, 0), 12, { color = pal.edge, essential = true })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(_, a)
		poseFlake(0.6 + 0.4 * Ease.sub(a, 0, 0.4), Ease.sub(a, 0.3, 1) * 0.9, 1, 0)
	end)

	ctx:onPending(function(t)
		poseFlake(1, 0.9 + math.sin(t * 4) * 0.01, 1, 0)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			-- Ferns zip outward only after the primary arms stop.
			poseFlake(1, 0.9 + 0.1 * Ease.sub(e, 0, 0.3), 1, Ease.outExpo(Ease.sub(e, 0.35, 0.8)))
		end)
		tr:at(0.4, function()
			ctx:residual(arms[1].joint)
		end)
	end)
end

return Spell
