--[[
	Phoenix Pyre (Fire) - hero spell
	Gesture  cross the forearms into folded wings, then throw them open.
	Shape    a lean firebird with articulated wings: shoulder, elbow and wrist open in sequence,
	         each feather group lagging the bone it hangs from.
	Path     folded launch, a readable glide, a banked turn, one powerful braking flap.
	Contact  the wings fold around the creature; on success the last gap closes and a single
	         feather survives the collapse as the hand-off to the reveal.
	Empower  1: a tighter wrap. 2: tail feathers counter-sweep.
	         3: a long gold wake catches up and completes the tail fan.

	Normalized keyframes (from the brief):
	0.00 forearms conceal an ember    0.18 feather rows draw behind the shoulders
	0.32 head emerges before chest    0.43 arms open, the bird separates
	0.58 clean bank, near wing raised 0.74 tail overshoots, chest pitches up
	0.84 braking flap kicks ash       0.94 primaries overlap around the target
	1.00 the last gap closes (success)
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Phoenix Pyre", school = "Fire", order = 7, duration = 2.1 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X

	-- Wing rig --------------------------------------------------------------------------------
	local GROUPS = {
		{ bone = 1, count = ctx:q(3, 2, 2), len = 0.55, fan = 0.05, lag = 0.04 }, -- coverts
		{ bone = 2, count = ctx:q(4, 3, 2), len = 0.95, fan = 0.25, lag = 0.08 }, -- secondaries
		{ bone = 3, count = ctx:q(5, 4, 3), len = 1.35, fan = 0.9, lag = 0.14 }, -- primaries
	}
	local BONES = { 0.65, 0.75, 0.6 } -- humerus, forearm, hand (unit lengths)

	local function newWing(side)
		local w = { side = side, bones = ctx:parts(3, "Block", pal.body, { material = "neon" }), feathers = {} }
		for gi, g in ipairs(GROUPS) do
			for f = 1, g.count do
				local col = gi == 3 and pal.glow or pal.body
				table.insert(w.feathers, { part = ctx:part("Wedge", col, { material = "neon" }), group = g, gi = gi, f = f })
			end
		end
		return w
	end
	local wings = { newWing(-1), newWing(1) }

	local bodyP = ctx:part("Block", pal.body, { material = "neon" })
	local chestP = ctx:part("Block", pal.glow, { material = "neon" })
	local headP = ctx:part("Block", pal.body, { material = "neon" })
	local beakP = ctx:part("Wedge", pal.edge, { material = "neon" })
	local crest = ctx:parts(3, "Wedge", pal.glow, { material = "neon" })
	local tail = {}
	for i = 1, ctx:q(5, 4, 3) do
		tail[i] = ctx:poly(5, i % 2 == 0 and pal.glow or pal.body, 0.2)
	end
	local goldTail = {}
	local bodyTrail = ctx:trail(bodyP, pal.glow, 0.5, 0.3, { enabled = false })

	--[[
		pose(B, scale, p) poses the bird in frame B (forward -Z, up +Y).
		p.spread 0 folded .. 1 open; p.flap -1 (down) .. 1 (up); p.wrap 0 .. 1 (wings forward
		around a target); p.time drives the per-group lag; p.vis, p.headOnly, p.tailFan.
	]]
	-- Where the wrapped wing's joints sit: an arc around the creature from behind toward the
	-- front, on the wing's own side. `reach` 0..1 is how far the tip has come around; the front
	-- gap only closes on success.
	local function wrapJoint(side, k, reach)
		local cover = ({ 0.06, 0.36, 0.66, 0.97 })[k] * reach
		local theta = -math.pi / 2 + side * math.pi * cover
		local R = ctx.r * 1.02
		local y = ctx.cy + ctx.h * 0.22 - (k - 1) * 0.1 * ctx.h
		return ctx:tp(math.cos(theta) * R, y, math.sin(theta) * R), Vector3.new(math.cos(theta), 0, math.sin(theta))
	end

	local function poseWing(w, B, s, p)
		local side = w.side
		local spread = p.spread
		local function boneRot(i)
			local fold = 1 - spread
			local yaw = ({ 1.25, 2.5, 2.3 })[i] * fold -- folded bones swing back along the body
			local elev = ({ 0.35, 0.1, -0.05 })[i] * p.flap * (i == 1 and 1 or 0.6)
			return CFrame.Angles(0, side * yaw, side * elev)
		end
		-- Forward kinematics: shoulder -> elbow -> wrist -> tip.
		local cf = B * CFrame.new(side * 0.22 * s, 0.12 * s, -0.25 * s)
		local frames, joints = {}, { cf.Position }
		for i = 1, 3 do
			cf = cf * boneRot(i)
			frames[i] = cf
			cf = cf * CFrame.new(side * BONES[i] * s, 0, 0)
			joints[i + 1] = cf.Position
		end
		-- Blend the joints onto the wrap arc.
		local wrap = p.wrap
		local outward = {}
		if wrap > 0 then
			for k = 1, 4 do
				local wp, out = wrapJoint(side, k, p.reach or 1)
				local wk = k == 1 and wrap * 0.4 or wrap
				joints[k] = joints[k]:Lerp(wp, wk)
				outward[k] = ctx.T:VectorToWorldSpace(out)
			end
		end
		for i = 1, 3 do
			ctx:seg(w.bones[i], joints[i], joints[i + 1], 0.14 * s, 0.1 * s)
			ctx:show(w.bones[i], p.vis)
		end
		-- Feathers hang off the trailing edge and fan toward the tip; when wrapped they turn down
		-- into a curtain around the creature (with the front gap left open).
		local down = Vector3.new(0, -1, 0)
		for _, fe in ipairs(w.feathers) do
			local g = fe.group
			local i = g.bone
			local u = (fe.f - 0.5) / g.count
			local lagFlap = math.sin(p.time * 2 * math.pi - g.lag * 20) * 0.25 * p.flapAmt
			local fan = g.fan * (0.4 + 0.6 * u) * (0.3 + 0.7 * spread)
			local fkDir = (frames[i] * CFrame.Angles(lagFlap * side, 0, 0)):VectorToWorldSpace(Vector3.new(side * math.sin(fan), 0, math.cos(fan)))
			local a = joints[i]:Lerp(joints[i + 1], u)
			local dir = fkDir
			local len = g.len * s * (0.75 + 0.25 * u) * (p.featherScale or 1)
			if wrap > 0 then
				local out = (outward[i] or down):Lerp(outward[i + 1] or down, u)
				dir = fkDir:Lerp(down * 0.9 + out * 0.35, wrap)
				dir = dir.Magnitude > 1e-3 and dir.Unit or down
				len = Ease.lerp(len, math.max(len, (ctx.cy + ctx.h * 0.2) * 0.75), wrap)
			end
			ctx:seg(fe.part, a, a + dir * len, 0.24 * s * (fe.gi == 3 and 0.8 or 1), 0.05 * s)
			ctx:show(fe.part, p.vis)
		end
	end

	local function pose(B, s, p)
		p.time = p.time or 0
		p.flapAmt = p.flapAmt or 0
		p.wrap = p.wrap or 0
		local vis = p.vis
		local headVis = p.headVis or vis
		ctx:place(bodyP, B * CFrame.new(0, 0, 0.15 * s), Vector3.new(0.38, 0.32, 1.0) * s)
		ctx:place(chestP, B * CFrame.new(0, -0.02 * s, -0.35 * s), Vector3.new(0.42, 0.4, 0.42) * s)
		local neck = B * CFrame.new(0, 0.18 * s, -0.6 * s) * CFrame.Angles(0.25, 0, 0)
		ctx:place(headP, neck * CFrame.new(0, 0, -0.18 * s), Vector3.new(0.26, 0.26, 0.36) * s)
		-- Hooked beak: a wedge tipped down at the front.
		ctx:place(beakP, neck * CFrame.new(0, -0.04 * s, -0.45 * s) * CFrame.Angles(0.3, math.pi, 0), Vector3.new(0.1, 0.16, 0.24) * s)
		for i, c in ipairs(crest) do
			ctx:place(c, neck * CFrame.new(0, 0.18 * s, (-0.05 + 0.12 * i) * s) * CFrame.Angles(-0.6 - 0.25 * i, 0, 0), Vector3.new(0.06, 0.12, 0.3 + 0.08 * i) * s)
			ctx:show(c, headVis)
		end
		ctx:show(bodyP, vis)
		ctx:show(chestP, vis)
		ctx:show(headP, headVis)
		ctx:show(beakP, headVis)
		for _, w in ipairs(wings) do
			poseWing(w, B, s, p)
		end
		local tailBase = B:PointToWorldSpace(Vector3.new(0, 0, 0.6 * s))
		local function drawTailSet(set, fanScale, lenScale, setVis)
			for i, t in ipairs(set) do
				local u = (#set == 1) and 0 or (i - 1) / (#set - 1) - 0.5
				local fanA = u * 1.1 * fanScale + (p.tailSway or 0)
				local pts = {}
				for k = 1, 5 do
					local d = (k - 1) / 4
					local lag = (p.tailLag or 0) * d * d
					pts[k] = B:PointToWorldSpace(Vector3.new(math.sin(fanA) * d * 1.3 * s, (lag + 0.05 * k) * s, (0.6 + math.cos(fanA) * d * 1.6 * lenScale) * s))
				end
				pts[1] = tailBase
				t:draw(pts, 1, setVis, function(uu)
					return (0.22 * (1 - uu) + 0.06) * s
				end)
			end
		end
		drawTailSet(tail, p.tailFan or 0.6, 1, vis)
		drawTailSet(goldTail, 1.4, (p.goldCatch or 0) * 1.25, vis * (p.goldCatch or 0))
	end

	-- Caster-side shapes ---------------------------------------------------------------------
	local ember = ctx:part("Ball", pal.edge, { material = "neon" })
	local rows = { ctx:poly(8, pal.body, 0.14), ctx:poly(8, pal.body, 0.14) }
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = 0.18, size = Vector3.new(0.14, 0.14, 0.14) })

	ctx.main:span(0, 0.43, function(_, a)
		-- 0.00 the crossed forearms conceal an ember (it glows through between 0 and 0.18).
		ctx:place(ember, ctx:fcf(CFrame.new(-0.3, 0.1, 0.25)), Vector3.new(0.22, 0.22, 0.22) * (1 + a))
		ctx:show(ember, Ease.sub(a, 0, 0.15) * (1 - Ease.sub(a, 0.7, 0.85)))
		-- 0.18 two curved feather rows draw behind the shoulders.
		local draw = Ease.outCubic(Ease.sub(a, 0.25, 0.6))
		for i, row in ipairs(rows) do
			local side = i == 1 and -1 or 1
			row:drawFn(function(u)
				local ang = u * 1.6
				return ctx:cp(side * (0.6 + math.sin(ang) * 1.3), 1.4 + math.cos(ang) * 0.9 - u * 0.4, 0.5 + u * 0.3)
			end, draw, 1 - Ease.sub(a, 0.85, 1))
		end
	end)

	-- 0.32 the head emerges in front of the chest before the body; 0.43 the bird separates.
	ctx.main:span(0.3, P.RELEASE + 0.03, function(_, a)
		local B = ctx.F * CFrame.new(0, 0.2, -0.3 - 0.4 * a)
		local headFirst = Ease.sub(a, 0, 0.25)
		local bodyIn = Ease.sub(a, 0.2, 0.55)
		pose(B, 0.6, { spread = 0, flap = 0, vis = bodyIn, headVis = headFirst, tailFan = 0.2, featherScale = 0.7 })
		ctx:setLead(B.Position)
	end)

	-- Flight ------------------------------------------------------------------------------------
	local scaleAt = function(a)
		return Ease.lerp(0.6, math.clamp(ctx.r * 0.55, 1.1, 3.2), Ease.outCubic(a))
	end
	-- Hover point: behind and above the creature, facing it, ready to fold the wings around it.
	local function hoverCF()
		local s = scaleAt(1)
		local pos = ctx:tp(0, ctx.cy + ctx.h * 0.3 + 0.25 * s, -ctx.r * 0.55)
		return ctx.look(pos, ctx.T.LookVector * -1 + Vector3.new(0, -0.15, 0)), s
	end
	ctx.main:at(P.RELEASE + 0.03, function()
		bodyTrail.Enabled = true
		ctx:burst("embers", ctx.F.Position, 8, { color = pal.glow })
		if ctx.tier >= 3 then
			for i = 1, ctx:q(7, 5, 4) do
				goldTail[i] = ctx:poly(5, X.gold, 0.16)
			end
		end
	end)
	ctx.main:span(P.RELEASE + 0.03, 0.84, function(_, a)
		local t = Ease.sub(a, 0, 1)
		-- Path: glide out wide on the caster's right, bank in, overshoot past and pitch up.
		local target = hoverCF()
		local pos, tan = ctx:path(Ease.inOutSine(t), { to = target.Position + ctx.T.LookVector * -1.2, lift = 0.22, side = 3.5 })
		local B = ctx.look(pos, tan)
		local s = scaleAt(t)
		-- 0.43-0.5 arms open: shoulder, elbow, wrist in sequence (spread eases with lag).
		local spread = Ease.outCubic(Ease.sub(t, 0, 0.25))
		-- 0.58 bank: near (left, toward the camera side) wing raised clear of the target.
		local bank = Ease.pulse(Ease.sub(t, 0.2, 0.75), 0.4) * 0.65
		-- 0.74 tail overshoots while the chest pitches up.
		local pitch = Ease.sub(t, 0.65, 0.95)
		B = B * CFrame.Angles(pitch * 0.7, 0, bank)
		local glideFlap = math.sin(t * math.pi * 3) * (1 - Ease.sub(t, 0.3, 0.6)) * 0.8
		pose(B, s, {
			spread = spread,
			flap = glideFlap + pitch * 0.6,
			flapAmt = 1 - pitch,
			time = t * 1.5,
			vis = 1,
			tailLag = pitch * 1.2,
			tailSway = ctx.tier >= 2 and math.sin(t * 9) * 0.25 or 0,
			tailFan = 0.6 + 0.4 * pitch,
			goldCatch = Ease.sub(t, 0.3, 1),
		})
		ctx:setLead(pos)
	end)

	-- 0.84 one powerful braking flap kicks a fan of ash along the ground.
	ctx.main:at(0.84, function()
		ctx:burst("ash", ctx:tp(0, 0.3, ctx.r * 0.6), 14, { color = pal.dark, dir = ctx.T.LookVector * -1 + Vector3.new(0, 0.3, 0), essential = true })
		ctx:burst("embers", ctx:tp(0, 0.4, 0), 10, { color = pal.glow })
	end)
	local function wrapPose(close, vis, breathe)
		local B, s = hoverCF()
		local tight = ctx.tier >= 1 and 0.9 or 1
		pose(B, s * tight, {
			spread = 1,
			reach = close,
			flap = -0.6 * close,
			flapAmt = 0.15 * (breathe or 0),
			wrap = math.min(1, close * 1.25),
			time = ctx.time,
			vis = vis,
			tailFan = 0.9,
			goldCatch = 1,
			featherScale = 1 + 0.15 * close,
		})
	end
	ctx.main:span(0.84, P.SETTLE, function(_, a)
		-- The brake: wings sweep forward (flap up then hard down), then wrap.
		local brake = Ease.pulse(Ease.sub(a, 0, 0.5), 0.35)
		local B, s = hoverCF()
		if a < 0.4 then
			pose(B * CFrame.new(0, 0, 1.2 * (1 - a / 0.4)) * CFrame.Angles(0.5 * (1 - a / 0.4), 0, 0), s, {
				spread = 1, flap = 1 - 2.2 * brake, flapAmt = 0.4, time = a, vis = 1, tailFan = 1, goldCatch = 1,
			})
		else
			-- 0.94 primaries overlap around the target, leaving the last gap open.
			wrapPose(Ease.outCubic(Ease.sub(a, 0.4, 1)) * 0.82, 1)
		end
		ctx:setLead(B.Position)
	end)

	ctx:onPending(function(t)
		wrapPose(0.82, 1, 1 + 0 * t)
	end)

	ctx:onSuccess(function(tr)
		-- 1.00 the last gap closes; a single feather survives the collapse.
		local feather = ctx:part("Wedge", pal.glow, { material = "neon" })
		tr:span(0, 0.25, function(e)
			wrapPose(0.82 + 0.18 * e, 1)
		end, "snap")
		tr:at(0.25, function()
			ctx:burst("embers", ctx.center, 12, { color = pal.edge, essential = true })
		end)
		tr:span(0.25, 0.75, function(e)
			wrapPose(1, 1 - e)
			local pos = ctx:tp(0.4 * math.sin(e * 5), ctx.cy + ctx.h * 0.6 + 0.8 - e * 0.8, 0.3)
			ctx:place(feather, CFrame.new(pos) * CFrame.Angles(e * 6, e * 2, e * 4), Vector3.new(0.08, 0.3, 0.9))
			ctx:show(feather, Ease.sub(e, 0, 0.2))
		end)
		tr:at(0.4, function()
			ctx:residual(feather)
		end)
	end)

	ctx:onFailure(function(tr)
		-- The bird flares back up and away before the fire gutters.
		local parts = {}
		for _, p in ipairs(ctx._parts) do
			table.insert(parts, p)
		end
		tr:span(0, 0.25, function(e)
			wrapPose(0.82 * (1 - e), 1)
		end, "outQuad")
		ctx:schoolFail(tr, parts, ctx.center, 0.8, 0.25)
	end)
end

return Spell
