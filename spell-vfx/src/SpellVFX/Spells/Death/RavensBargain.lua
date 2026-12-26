--[[
	Raven's Bargain (Death)
	Gesture  let a black feather balance on the focus.
	Shape    it tips into a diving raven whose shadow continues straight as the bird banks.
	Contact  bird and shadow cross around the target and flatten into a winged clasp.
	Empower  1: a tighter clasp. 2: the clasp wings beat once as they lock.
	         3: scattered quills return in reverse flight to finish the crest.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Raven's Bargain", school = "Death", order = 4, duration = 1.8, aliases = { "Ravens Bargain" } }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local FEATHERS = ctx:q(5, 4, 3)
	local QUILLS = ctx:q(7, 5, 4)

	-- The balanced feather: a shaft and a vane, tipping over at the end of anticipation.
	local shaft = ctx:part("Block", pal.glow, { material = "neon" })
	local vane = ctx:part("Wedge", X.ink, { material = "smooth" })
	ctx:motes(5, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.06) })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local wob = math.sin(a * 18) * 0.12 * (1 - a)
		local tip = Ease.inCubic(Ease.sub(a, 0.75, 1)) * math.rad(80)
		local cf = ctx:fcf(CFrame.new(0, 0.05, 0) * CFrame.Angles(tip, 0, wob)) * CFrame.new(0, 0.35, 0)
		ctx:place(shaft, cf, Vector3.new(0.03, 0.7, 0.03))
		ctx:place(vane, cf * CFrame.new(0, 0.05, -0.06), Vector3.new(0.02, 0.6, 0.12))
		ctx:show(shaft, Ease.sub(a, 0, 0.2))
		ctx:show(vane, Ease.sub(a, 0, 0.2))
		ctx:setLead(cf.Position)
	end)

	-- The raven: body, head, beak, tail and two jointed wings of feather slats.
	local body = ctx:part("Ball", X.ink, { material = "smooth" })
	local head = ctx:part("Ball", X.ink, { material = "smooth" })
	local beak = ctx:part("Wedge", pal.edge, { material = "neon" })
	local eye = ctx:part("Ball", pal.edge, { material = "neon" })
	local tail = ctx:part("Wedge", X.ink, { material = "smooth" })
	local wings = {}
	for w = 1, 2 do
		wings[w] = { arm = ctx:part("Block", X.ink, { material = "smooth" }), slats = ctx:parts(FEATHERS, "Block", pal.dark, { material = "smooth" }) }
	end
	local trail = ctx:trail(body, pal.body, 0.3, 0.3, { enabled = false })
	-- cf: body frame (-Z forward). flap: -1..1 wing stroke. spread: 0 folded .. 1 open.
	local function poseRaven(cf, s, flap, spread, vis)
		ctx:place(body, cf, Vector3.new(0.4, 0.35, 0.8) * s)
		ctx:place(head, cf * CFrame.new(0, 0.12 * s, -0.48 * s), Vector3.new(0.3, 0.3, 0.3) * s)
		ctx:place(beak, cf * CFrame.new(0, 0.1 * s, -0.72 * s) * CFrame.Angles(0, math.pi, 0), Vector3.new(0.08, 0.1, 0.24) * s)
		ctx:place(eye, cf * CFrame.new(0.12 * s, 0.18 * s, -0.55 * s), Vector3.new(0.07, 0.07, 0.07) * s)
		ctx:place(tail, cf * CFrame.new(0, 0, 0.55 * s), Vector3.new(0.35, 0.06, 0.45) * s)
		for _, p in ipairs({ body, head, beak, eye, tail }) do
			ctx:show(p, vis)
		end
		for w, wing in ipairs(wings) do
			local side = w == 1 and -1 or 1
			local span = Ease.lerp(0.35, 1.25, spread) * s
			local root = cf * CFrame.new(side * 0.15 * s, 0.08 * s, -0.05 * s) * CFrame.Angles(0, 0, side * flap * 0.7)
			ctx:place(wing.arm, root * CFrame.new(side * span / 2, 0, 0), Vector3.new(span, 0.06 * s, 0.12 * s))
			for k, sl in ipairs(wing.slats) do
				local u = (k - 0.5) / FEATHERS
				local len = (0.35 + 0.35 * u) * s * Ease.lerp(0.5, 1, spread)
				local at = root * CFrame.new(side * span * (0.3 + 0.7 * u), 0, 0) * CFrame.Angles(0, side * (0.1 + 0.5 * u) * spread, 0)
				ctx:place(sl, at * CFrame.new(0, 0, len / 2), Vector3.new(0.12 * s, 0.03 * s, len))
			end
			ctx:show(wing.arm, vis)
			ctx:showAll(wing.slats, vis)
		end
	end
	-- Shadow: a flat raven silhouette on the ground (two wedges for wings + a slab).
	local shadow = { body = ctx:part("Block", pal.dark, { material = "smooth", transparency = 0.25 }), wingL = ctx:part("Wedge", pal.dark, { material = "smooth", transparency = 0.25 }), wingR = ctx:part("Wedge", pal.dark, { material = "smooth", transparency = 0.25 }) }
	local function poseShadow(pos, dir, s, vis, lift)
		local cf = ctx.look(pos, dir) * CFrame.Angles(lift or 0, 0, 0)
		ctx:place(shadow.body, cf, Vector3.new(0.35, 0.03, 0.9) * s)
		ctx:place(shadow.wingL, cf * CFrame.new(-0.6 * s, 0, 0.1 * s) * CFrame.Angles(0, -math.pi / 2, 0), Vector3.new(0.03, 0.9 * s, 0.9 * s) * Vector3.new(1, 0.2, 1))
		ctx:place(shadow.wingR, cf * CFrame.new(0.6 * s, 0, 0.1 * s) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(0.03, 0.9 * s, 0.9 * s) * Vector3.new(1, 0.2, 1))
		for _, p in pairs(shadow) do
			ctx:show(p, vis)
		end
	end

	-- Travel: the raven dives and banks to the left around the creature; the shadow runs
	-- straight along the ground and swings around the right.
	local function aroundPt(side, u)
		local R = (ctx.r + 0.6) * (ctx.tier >= 1 and 0.9 or 1)
		local ang = math.pi / 2 + side * u * math.pi -- from the front, around one side to the back
		return Vector3.new(math.cos(ang) * R, 0, math.sin(ang) * R)
	end
	ctx.main:at(P.RELEASE, function()
		ctx:show(shaft, 0)
		ctx:show(vane, 0)
		trail.Enabled = true
		ctx:burst("ash", ctx.launch or ctx.F.Position, 5, { color = X.ink })
	end)
	local ARRIVE = 0.68
	local last = nil
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local p = ctx.progress
		local birdY = ctx.cy + ctx.h * 0.35 + 0.3
		local s = Ease.lerp(1, math.max(ctx.r * 0.55, 1.4), a)
		local pos, dir
		if p < ARRIVE then
			local u = Ease.sub(p, P.RELEASE, ARRIVE)
			local entry = ctx:tp(aroundPt(-1, 0).X, birdY, aroundPt(-1, 0).Z)
			pos = ctx:path(Ease.inQuad(u), { to = entry, lift = 0.35 })
			dir = entry - (ctx.launch or ctx.F.Position)
		else
			local u = Ease.outCubic(Ease.sub(p, ARRIVE, P.TOUCH))
			local l = aroundPt(-1, u)
			pos = ctx:tp(l.X, birdY, l.Z)
			local l2 = aroundPt(-1, u + 0.05)
			dir = ctx:tp(l2.X, birdY, l2.Z) - pos
		end
		local bank = p < ARRIVE and 0 or -0.7
		poseRaven(ctx.look(pos, dir) * CFrame.Angles(0, 0, bank), s, math.sin(ctx.time * 16) * (p < ARRIVE and 0.3 or 1), p < ARRIVE and 0.35 or 1, 1)
		last = pos
		ctx:setLead(pos)
		-- The shadow keeps going straight, then swings around the opposite side.
		local from = ctx.launch or ctx.F.Position
		local sStart = Vector3.new(from.X, ctx.ground.Y + 0.04, from.Z)
		local sp, sd
		local e = aroundPt(1, 0)
		local entry = ctx:tp(e.X, 0.04, e.Z)
		if p < ARRIVE then
			sp = sStart:Lerp(entry, Ease.inQuad(Ease.sub(p, P.RELEASE, ARRIVE)))
			sd = entry - sStart
		else
			local u = Ease.outCubic(Ease.sub(p, ARRIVE, P.TOUCH))
			local l = aroundPt(1, u)
			sp = ctx:tp(l.X, 0.04, l.Z)
			local l2 = aroundPt(1, u + 0.05)
			sd = ctx:tp(l2.X, 0.04, l2.Z) - sp
		end
		poseShadow(sp, sd, s, 1)
	end)

	-- Clasp: both meet behind the creature and flatten into wide wings arching over it.
	local quills = {}
	local crest = ctx:parts(3, "Wedge", pal.edge, { material = "neon" })
	local function clasp(f, vis, beat)
		local R = (ctx.r + 0.6) * (ctx.tier >= 1 and 0.9 or 1)
		local top = ctx.cy + ctx.h * 0.5 + 0.5
		local back = ctx:tp(0, top, -R * 0.8)
		local cf = CFrame.new(back) * ctx.T.Rotation * CFrame.Angles(math.rad(-20) * f, math.pi, 0)
		-- The raven faces the caster over the creature, wings spread wide and curved forward.
		poseRaven(cf, math.max(ctx.r * 0.55, 1.4) * (1 + 0.25 * f), (beat or 0) - 0.35 * f, 1, vis)
		-- The shadow climbs up from the ground behind and lies flat against the wings.
		local sp = ctx:tp(0, Ease.lerp(0.04, top - 0.25, f), -R * 0.8 - 0.1)
		poseShadow(sp, ctx.T.LookVector * -1, math.max(ctx.r * 0.55, 1.4) * (1 + 0.5 * f), vis * (1 - 0.3 * f), math.rad(-70) * f)
		for i, c in ipairs(crest) do
			local x = (i - 2) * 0.22
			ctx:place(c, CFrame.new(back + Vector3.new(0, 0.55 + 0.1 * (2 - math.abs(i - 2)), 0)) * ctx.T.Rotation * CFrame.new(x, 0, 0), Vector3.new(0.05, 0.4, 0.2) * f)
		end
	end
	ctx.main:at(P.TOUCH, function()
		trail.Enabled = false
	end)
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local f = Ease.outBack(Ease.sub(a, 0.1, 0.7))
		local beat = ctx.tier >= 2 and math.sin(Ease.sub(a, 0.6, 1) * math.pi) * 0.6 or 0
		clasp(f, 1, beat)
		ctx:showAll(crest, ctx.tier >= 3 and 0 or Ease.sub(a, 0.6, 0.8))
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("drain", ctx:tp(0, ctx.cy, 0), 12, { color = pal.glow, essential = true })
		if ctx.tier >= 3 then
			quills = ctx:parts(QUILLS, "Block", X.ink, { material = "smooth" })
			ctx:burst("ash", ctx:tp(0, ctx.cy + ctx.h * 0.5, -ctx.r), 6, { color = X.ink })
		end
	end)

	ctx:onPending(function()
		clasp(1, 1, 0)
		ctx:showAll(crest, 1)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.5, function(e)
			clasp(1, 1, 0)
			-- Quills scatter outward, then return in reverse flight to finish the crest.
			local top = ctx.cy + ctx.h * 0.5 + 0.5
			local R = (ctx.r + 0.6) * (ctx.tier >= 1 and 0.9 or 1)
			local home = ctx:tp(0, top + 0.7, -R * 0.8)
			for i, q in ipairs(quills) do
				local ang = (i - 1) / #quills * math.pi * 2
				local out = home + Vector3.new(math.cos(ang), 0.4, math.sin(ang)) * (1.5 + 0.3 * i % 2)
				local back = Ease.inCubic(Ease.sub(e, 0.1, 0.6))
				local pos = out:Lerp(home, back)
				ctx:place(q, ctx.look(pos, home - out) * CFrame.Angles(0, back * math.pi, 0), Vector3.new(0.04, 0.04, 0.45))
				ctx:show(q, 1 - Ease.sub(e, 0.6, 0.7))
			end
			ctx:showAll(crest, ctx.tier >= 3 and Ease.sub(e, 0.55, 0.7) or 1)
		end)
		tr:at(0.45, function()
			ctx:residual(crest[2])
		end)
	end)
end

return Spell
