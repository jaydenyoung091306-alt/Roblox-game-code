--[[
	Skater's Edge (Ice)
	Gesture  sweep a low backhand.
	Shape    a thin blade carves a figure eight across the ground around the creature, banking
	         and throwing powder to the outside of each turn.
	Contact  at the crossover both tracks rise as folded ice ribbons and buckle together.
	Empower  1: a tighter eight. 2: the ribbons lean against each other harder.
	         3: a second, delayed blade bevels the tracks.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Skater's Edge", school = "Ice", order = 4, duration = 1.8, aliases = { "Skaters Edge" } }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local N = ctx:q(32, 24, 16) -- track samples

	-- The backhand: a low arc swept at the focus.
	local sweep = ctx:poly(8, pal.edge, 0.06)
	ctx:motes(5, { color = pal.edge, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.2) })
	ctx.main:span(P.FORM * 0.5, P.RELEASE, function(_, a)
		sweep:drawFn(function(u)
			local ang = -1.2 + u * 2.4
			return ctx:fp(math.sin(ang) * 0.9, -0.5 + 0.2 * math.cos(ang), math.cos(ang) * 0.4 - 0.2)
		end, Ease.outCubic(Ease.sub(a, 0.3, 1)), 1 - Ease.sub(a, 0.9, 1))
	end)

	local blade = ctx:part("Block", pal.edge, { material = "neon" })
	local bladeTrail = ctx:trail(blade, pal.glow, 0.2, 0.25, { enabled = false })
	-- Figure eight (lemniscate) on the ground: lobes left and right of the creature,
	-- crossing in front of it. u = 0..1 traces the whole eight starting at the crossover.
	local function eight(u, scale)
		local R = (ctx.r + 0.6) * (ctx.tier >= 1 and 0.88 or 1) * (scale or 1)
		local t = u * math.pi * 2
		local d = 1 + math.sin(t) ^ 2
		local x = R * 1.25 * math.cos(t) / d
		local z = R * 1.25 * math.sin(t) * math.cos(t) / d
		return Vector3.new(x * 1.05, 0, z * 1.4)
	end
	-- Shift the eight so its crossover sits in front of the creature and each lobe holds a side.
	local function trackPt(u, scale, rise, lobeFold)
		local v = eight((u + 0.25) % 1, scale)
		local lobe = v.X >= 0 and 1 or -1
		-- Fold: each lobe rotates up about the Z axis through the crossover, buckling inward.
		local ang = lobe * lobeFold
		local x = v.X * math.cos(ang)
		local y = math.abs(v.X) * math.sin(math.abs(ang))
		return ctx:tp(x, 0.06 + y + rise, v.Z)
	end

	local track = ctx:poly(N + 1, pal.glow, 0.18, { depth = 0.05, material = "ice" })
	local bevel = nil
	local blade2 = nil
	local function trackPoints(scale, fold)
		local pts = {}
		for i = 1, N + 1 do
			pts[i] = trackPt((i - 1) / N, scale, 0, fold)
		end
		return pts
	end

	ctx.main:at(P.RELEASE, function()
		sweep:hide()
		bladeTrail.Enabled = true
		if ctx.tier >= 3 then
			bevel = ctx:poly(N + 1, pal.edge, 0.08, { depth = 0.04 })
			blade2 = ctx:part("Block", pal.edge, { material = "neon" })
		end
	end)
	-- Travel to the entry (the front crossover), then carve.
	local CARVE = 0.56
	ctx.main:span(P.RELEASE, CARVE, function(_, a)
		local entry = trackPt(0, 1, 0, 0)
		local from = ctx.launch or ctx.F.Position
		local pos = from:Lerp(entry, Ease.inQuad(a))
		ctx:place(blade, ctx.look(pos, entry - from) * CFrame.Angles(0, 0, 0.6), Vector3.new(0.05, 0.25, 0.9))
		ctx:show(blade, 1)
		ctx:setLead(pos)
	end)
	local lastTurn = 0
	ctx.main:span(CARVE, P.TOUCH, function(_, a)
		local pts = trackPoints(1, 0)
		track:draw(pts, a, 1)
		local f = a * N
		local i = math.min(math.floor(f) + 1, N)
		local pos = pts[i]:Lerp(pts[i + 1], f - (i - 1))
		local dir = pts[i + 1] - pts[i]
		-- Bank into each turn: lean by curvature.
		local nxt = pts[math.min(i + 2, N + 1)] - pts[i + 1]
		local turn = dir:Cross(nxt).Y
		ctx:place(blade, ctx.look(pos + Vector3.new(0, 0.15, 0), dir) * CFrame.Angles(0, 0, -math.clamp(turn * 3, -0.8, 0.8)), Vector3.new(0.05, 0.3, 0.9))
		ctx:setLead(pos)
		if bevel then
			bevel:draw(trackPoints(0.92, 0), Ease.sub(a, 0.15, 1), 1)
			local b2 = math.max(Ease.sub(a, 0.15, 1), 0)
			local f2 = b2 * N
			local i2 = math.min(math.floor(f2) + 1, N)
			local pts2 = trackPoints(0.92, 0)
			ctx:place(blade2, CFrame.new(pts2[i2]:Lerp(pts2[i2 + 1], f2 - (i2 - 1)) + Vector3.new(0, 0.12, 0)), Vector3.new(0.04, 0.22, 0.6))
			ctx:show(blade2, Ease.sub(a, 0.15, 0.2))
		end
		-- Powder thrown to the outside of each turn.
		local seg = math.floor(a * 4)
		if seg ~= lastTurn and math.abs(turn) > 0.01 then
			lastTurn = seg
			local out = dir:Cross(Vector3.new(0, turn > 0 and -1 or 1, 0))
			ctx:burst("powder", pos, 5, { color = pal.edge, dir = out + Vector3.new(0, 0.6, 0) })
		end
	end)

	-- Contact: the tracks rise as folded ribbons and buckle together over the creature.
	local function ribbons(fold, vis, wobble)
		local strong = ctx.tier >= 2 and 1.1 or 1
		local f = math.rad(62) * fold * strong + (wobble or 0)
		track:draw(trackPoints(1, f), 1, vis, function()
			return 0.18 + 0.25 * fold
		end)
		if bevel then
			bevel:draw(trackPoints(0.92, f * 0.98), 1, vis)
		end
	end
	ctx.main:at(P.TOUCH, function()
		ctx:show(blade, 0)
		bladeTrail.Enabled = false
		if blade2 then
			ctx:show(blade2, 0)
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		ribbons(-0.05 * a, 1) -- the anticipation: the ice dips before it rises
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("shards", trackPt(0, 1, 0, 0), 14, { color = pal.edge, essential = true })
		ctx:burst("powder", ctx:tp(0, 0.2, 0), 10, { color = pal.glow })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		ribbons(e * 0.9, 1)
	end, "outBack")

	ctx:onPending(function(t)
		ribbons(0.9, 1, math.sin(t * 5) * 0.02)
	end)

	ctx:onSuccess(function(tr)
		local glint = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.4, function(e)
			ribbons(0.9 + 0.1 * e, 1)
			local top = trackPt(0.25, 1, 0, math.rad(62))
			ctx:place(glint, CFrame.new(top + Vector3.new(0, 0.2, 0)), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(e))
			ctx:show(glint, e)
		end, "snap")
		tr:at(0.35, function()
			ctx:residual(glint)
		end)
	end)
end

return Spell
