--[[
	Wisp Toll (Death)
	Gesture  beckon with one hand.
	Shape    a mint wisp emerges from a dark coin, drifts past the creature, then snaps back
	         through the coin's cutout.
	Contact  the returning thread pulls a shadow pouch closed beneath the creature.
	Empower  1: a tighter pouch. 2: the pouch lobes twist as they close.
	         3: the coin flips edge-on and reveals a second face that seals the pouch.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Wisp Toll", school = "Death", order = 1, duration = 1.8 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local LOBES = ctx:q(7, 6, 5)

	-- The coin: a dark disc with a mint rim and a square cutout.
	local coin = ctx:part("Cylinder", pal.dark, { material = "metal" })
	local rim = ctx:poly(ctx:q(17, 13, 9), pal.edge, 0.05)
	local hole = ctx:part("Block", pal.glow, { material = "neon", transparency = 0.3 })
	local face2 = ctx:part("Cylinder", pal.body, { material = "neon", transparency = 0.2 })
	local wisp = ctx:part("Ball", pal.edge, { material = "neon" })
	local wispTrail = ctx:trail(wisp, pal.edge, 0.25, 0.5, { enabled = false })
	ctx:light(wisp, pal.edge, 6, 1)
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.08, 0.08, 0.08), swirl = -2 })

	local coinCf = ctx.F
	local flip = 0
	local function poseCoin(cf, s, vis)
		coinCf = cf
		-- Cylinder axis is X; the coin faces along the focus look (-Z) unless flipped edge-on.
		local face = cf * CFrame.Angles(0, math.pi / 2 + flip * math.pi / 2, 0)
		ctx:place(coin, face, Vector3.new(0.08 * s, 0.7 * s, 0.7 * s))
		ctx:place(hole, face * CFrame.new(0.045 * s, 0, 0), Vector3.new(0.02, 0.18 * s, 0.18 * s))
		rim:draw(ctx.ringPoints(face * CFrame.Angles(0, 0, math.pi / 2), 0.36 * s, 0, math.pi * 2, #rim.segs + 1), 1, vis)
		ctx:show(coin, vis)
		ctx:show(hole, vis)
	end

	-- 0 - 0.40: the coin rises into the beckoning hand; the wisp curls once inside the cutout.
	ctx.main:span(0, P.RELEASE, function(_, a)
		local cf = ctx:fcf(CFrame.new(0, 0.1 + 0.2 * Ease.outCubic(a), -0.1) * CFrame.Angles(0, 0, a * 0.6))
		poseCoin(cf, 0.6 + 0.4 * Ease.outBack(Ease.sub(a, 0, 0.5)), Ease.sub(a, 0, 0.25))
		ctx:place(wisp, CFrame.new(cf.Position), Vector3.new(0.12, 0.12, 0.12))
		ctx:show(wisp, Ease.sub(a, 0.6, 1))
		ctx:setLead(cf.Position)
	end)

	-- The coin flies out to hang in front of the creature at eye height.
	local function hangCf()
		local pos = ctx:tp(0, ctx.cy + ctx.h * 0.35, ctx.r + 1.2)
		return ctx.look(pos, ctx:tp(0, ctx.cy + ctx.h * 0.35, 0) - pos)
	end
	-- Wisp loop: out of the coin, drifting around behind the creature, and back to the coin.
	local function loopPos(u)
		local R = ctx.r + 0.9
		local ang = math.pi / 2 - u * math.pi * 2 -- start front, sweep right, behind, left
		local y = ctx.cy + ctx.h * 0.35 + math.sin(u * math.pi) * (ctx.h * 0.25 + 0.4)
		return ctx:tp(math.cos(ang) * R, y, math.sin(ang) * R * 1.1 + 0.2)
	end
	local thread = ctx:poly(ctx:q(16, 12, 8), pal.edge, 0.04)
	local history = {}
	ctx.main:at(P.RELEASE, function()
		wispTrail.Enabled = true
	end)
	local LOOP0, LOOP1 = 0.58, P.TOUCH
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local fly = Ease.inOutSine(Ease.sub(a, 0, 0.45))
		local hc = hangCf()
		local pos = ctx:path(fly, { to = hc.Position, lift = 0.25 })
		poseCoin(CFrame.new(pos) * hc.Rotation * CFrame.Angles(0, 0, (1 - fly) * 6), 1, 1)
		local p = ctx.progress
		if p < LOOP0 then
			ctx:place(wisp, CFrame.new(pos), Vector3.new(0.18, 0.18, 0.18))
			ctx:setLead(pos)
		else
			-- Drift slowly, then snap back (inExpo) through the cutout.
			local u = Ease.sub(p, LOOP0, LOOP1)
			local drift = u < 0.75 and (u / 0.75) * 0.8 or 0.8 + 0.2 * Ease.inExpo((u - 0.75) / 0.25)
			local wp = drift < 0.999 and loopPos(drift) or hc.Position
			if drift > 0.8 then
				wp = loopPos(0.8):Lerp(hc.Position, (drift - 0.8) / 0.2)
			end
			ctx:place(wisp, CFrame.new(wp), Vector3.new(0.22, 0.22, 0.22))
			table.insert(history, 1, wp)
			if #history > #thread.segs + 1 then
				table.remove(history)
			end
			ctx:setLead(wp)
		end
	end)

	-- The pouch: dark lobes rising from the ground under the creature, cinched by the thread.
	local lobes = ctx:parts(LOBES, "Block", pal.dark, { material = "smooth", transparency = 0.15 })
	local lobeEdges = ctx:parts(LOBES, "Block", pal.body, { material = "neon", transparency = 0.2 })
	local cinch = ctx:poly(LOBES * 2 + 1, pal.edge, 0.06)
	local function posePouch(close, vis)
		local tight = ctx.tier >= 1 and 0.9 or 1
		local R = (ctx.r + 0.35) * tight
		local L = math.max(ctx.cy * 0.9 + 0.3, 0.8)
		local twist = ctx.tier >= 2 and close * 0.35 or 0
		local neck = Ease.lerp(R * 1.15, R * 0.92, close)
		for i, lobe in ipairs(lobes) do
			local ang = (i - 0.5) / LOBES * math.pi * 2 + twist
			local tilt = Ease.lerp(math.rad(-80), math.rad(8), close)
			local cf = ctx:tcf(CFrame.Angles(0, -ang - math.pi / 2, 0) * CFrame.new(0, 0.05, -R) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, L / 2, 0))
			local w = 2 * math.pi * R / LOBES * 1.08
			ctx:place(lobe, cf, Vector3.new(w, L, 0.1))
			ctx:place(lobeEdges[i], cf * CFrame.new(0, L / 2, 0), Vector3.new(w, 0.06, 0.12))
			ctx:show(lobe, vis)
			ctx:show(lobeEdges[i], vis)
		end
		local cinchY = math.max(ctx.cy * 0.9 + 0.3, 0.8) * Ease.lerp(0.1, 0.95, close)
		cinch:draw(ctx.ringPoints(ctx:tcf(CFrame.new(0, cinchY, 0)), neck, 0, math.pi * 2, #cinch.segs + 1), close, vis)
	end
	ctx.main:at(P.TOUCH, function()
		wispTrail.Enabled = false
		ctx:burst("wisps", hangCf().Position, 8, { color = pal.edge })
	end)
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local hc = hangCf()
		poseCoin(hc, 1, 1)
		-- The thread runs from the coin back around the creature and tightens.
		local pull = Ease.outBack(Ease.sub(a, 0.15, 0.8))
		posePouch(pull, Ease.sub(a, 0, 0.2))
		thread:drawFn(function(u)
			local lp = loopPos(u * 0.8)
			local low = Vector3.new(lp.X, ctx.ground.Y + math.max(ctx.cy * 0.9 + 0.3, 0.8) * 0.95, lp.Z)
			return lp:Lerp(low, pull)
		end, 1 - pull * 0.6, 1 - Ease.sub(a, 0.7, 1))
		ctx:show(wisp, 1 - Ease.sub(a, 0, 0.3))
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("drain", ctx:tp(0, ctx.cy, 0), 12, { color = pal.glow, essential = true })
	end)

	ctx:onPending(function(t)
		poseCoin(hangCf() * CFrame.new(0, math.sin(t * 2) * 0.05, 0), 1, 1)
		posePouch(1, 1)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.5, function(e)
			local hc = hangCf()
			-- Tier 3: the coin flips edge-on, revealing its second face, and drops onto the pouch.
			if ctx.tier >= 3 then
				flip = Ease.outBack(Ease.sub(e, 0, 0.4))
				local drop = Ease.inCubic(Ease.sub(e, 0.4, 0.8))
				local pos = hc.Position:Lerp(ctx:tp(0, math.max(ctx.cy * 0.9 + 0.3, 0.8) + 0.2, ctx.r * 0.9), drop)
				local cf = CFrame.new(pos) * hc.Rotation
				poseCoin(cf, 1, 1)
				ctx:place(face2, cf * CFrame.Angles(0, math.pi / 2 + flip * math.pi / 2, 0) * CFrame.new(-0.05, 0, 0), Vector3.new(0.02, 0.6, 0.6))
				ctx:show(face2, Ease.sub(e, 0.1, 0.3))
			else
				poseCoin(hc, 1, 1)
			end
			posePouch(1, 1)
		end)
		tr:at(0.45, function()
			ctx:burst("drain", ctx:tp(0, 0.5, 0), 8, { color = pal.edge })
			ctx:residual(coin)
		end)
	end)
end

return Spell
