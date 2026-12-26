--[[
	Constellation Loom (Star)
	Gesture  tap floating points in a deliberate rhythm.
	Shape    each point leaps to a new position around the pet and connects to its predecessor.
	Contact  the flat constellation turns in perspective and folds into a three-dimensional net.
	Empower  1: a tighter net. 2: the net turns a measured step as it folds.
	         3: a previously hidden central star lights and draws the net closed.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Constellation Loom", school = "Star", order = 3, duration = 1.9 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local N = ctx:q(8, 7, 6)

	local stars = ctx:parts(N, "Ball", pal.edge, { material = "neon" })
	local glints = ctx:parts(N, "Block", pal.glow, { material = "neon", transparency = 0.3 })
	local links = ctx:poly(N, pal.glow, 0.05)
	local cross = ctx:poly(N, pal.body, 0.035) -- second weave of the net, added on folding
	local spokes = {}
	local center = nil

	-- Points first float at the focus in a small cluster; taps send them out one by one.
	local function clusterPos(i)
		local a = i * 2.39996
		local r = 0.12 + 0.05 * (i % 3)
		return ctx:fp(math.cos(a) * r, 0.25 + math.sin(a) * r, -0.1)
	end
	-- Flat constellation: points on a vertical ring in front of the pet facing the caster.
	-- Folded: the same points lifted onto a dome around the pet.
	local function flatPos(i)
		local R = (ctx.r + 0.8) * (ctx.tier >= 1 and 0.9 or 1)
		local a = (i - 1) / N * math.pi * 2 + math.pi / 2
		local rr = R * (0.85 + 0.15 * ((i * 3) % 4) / 3)
		return Vector3.new(math.cos(a) * rr, ctx.cy + math.sin(a) * rr * 0.8, ctx.r + 0.6)
	end
	local function domePos(i, turn)
		local R = (ctx.r + 0.6) * (ctx.tier >= 1 and 0.9 or 1)
		local a = (i - 1) / N * math.pi * 2 + (turn or 0)
		local lat = (i % 2 == 0) and 0.35 or 0.95 -- two alternating latitudes make a woven net
		local top = ctx.cy + ctx.h * 0.5 + 0.4
		return Vector3.new(math.cos(a) * R * math.cos(lat * 0.9), 0.1 + top * math.sin(lat * 1.2 + 0.3), math.sin(a) * R * math.cos(lat * 0.9))
	end
	local function posAt(i, fold, turn)
		local f = flatPos(i)
		local d = domePos(i, turn)
		-- Turn in perspective: rotate the flat ring about the vertical axis as it folds.
		local l = f:Lerp(d, fold)
		return ctx:tp(l.X, l.Y, l.Z)
	end
	local function placeStar(i, pos, s, vis)
		ctx:place(stars[i], CFrame.new(pos), Vector3.new(0.16, 0.16, 0.16) * s)
		ctx:place(glints[i], CFrame.new(pos) * ctx.F.Rotation * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.03, 0.4 * s, 0.03))
		ctx:show(stars[i], vis)
		ctx:show(glints[i], vis * 0.8)
	end

	ctx.main:span(0, P.RELEASE, function(_, a)
		for i = 1, N do
			local pos = clusterPos(i) + Vector3.new(0, math.sin(ctx.time * 3 + i) * 0.03, 0)
			placeStar(i, pos, 0.6, Ease.sub(a, (i - 1) / N * 0.4, (i - 1) / N * 0.4 + 0.15))
		end
		ctx:setLead(ctx:fp(0, 0.25, 0))
	end)

	-- Travel: deliberate rhythm. Star i leaps at its own beat; a link draws from its
	-- predecessor once it lands.
	local beatAt = function(i)
		return (i - 1) / N * 0.8
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local pts = {}
		local landed = 0
		for i = 1, N do
			local b = beatAt(i)
			local k = Ease.sub(a, b, b + 0.2)
			local from = clusterPos(i)
			local to = posAt(i, 0)
			-- A leap: ballistic arc with a snap on landing.
			local pos = from:Lerp(to, Ease.outCubic(k)) + Vector3.new(0, math.sin(k * math.pi) * 1.2, 0)
			placeStar(i, pos, 0.6 + 0.4 * k + 0.4 * Ease.pulse(Ease.sub(k, 0.85, 1), 0.2), 1)
			pts[i] = pos
			if k >= 1 then
				landed = i
			end
		end
		pts[N + 1] = pts[1]
		links:draw(pts, math.max(landed - 1, 0) / N, 1)
		ctx:setLead(pts[math.max(landed, 1)])
	end)
	local function net(fold, vis, turn)
		local pts, cpts = {}, {}
		for i = 1, N do
			pts[i] = posAt(i, fold, turn)
			placeStar(i, pts[i], 1, vis)
		end
		pts[N + 1] = pts[1]
		links:draw(pts, 1, vis)
		-- Cross weave: connect every other star (skipping one) once folded.
		for i = 1, N do
			cpts[i] = pts[((i - 1) * 2) % N + 1]
		end
		cpts[N + 1] = cpts[1]
		cross:draw(cpts, Ease.sub(fold, 0.5, 1), vis)
		return pts
	end
	ctx.main:at(P.TOUCH, function()
		ctx:burst("pins", ctx:tp(0, ctx.cy, ctx.r), 8, { color = pal.glow })
		if ctx.tier >= 3 then
			center = ctx:part("Ball", pal.edge, { material = "neon" })
			for i = 1, N do
				spokes[i] = ctx:poly(2, pal.edge, 0.04)
			end
		end
	end)
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local fold = Ease.inOutCubic(Ease.sub(a, 0.05, 0.8))
		local turn = ctx.tier >= 2 and math.pi / N * fold or 0
		net(fold, 1, turn)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pins", ctx:tp(0, ctx.cy + ctx.h * 0.5, 0), 12, { color = pal.edge, essential = true })
	end)
	local function hold(vis, close)
		local turn = ctx.tier >= 2 and math.pi / N or 0
		local pts = net(1, vis, turn)
		if center then
			local top = ctx:tp(0, ctx.cy + ctx.h * 0.5 + 1.2, 0)
			ctx:place(center, CFrame.new(top), Vector3.new(0.35, 0.35, 0.35) * Ease.outBack(close))
			ctx:show(center, vis * Ease.sub(close, 0, 0.2))
			for i, sp in ipairs(spokes) do
				sp:draw({ top, pts[i] }, Ease.sub(close, 0.2 + i / N * 0.4, 0.4 + i / N * 0.4), vis)
			end
		end
	end
	ctx:onPending(function()
		hold(1, 0)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.5, function(e)
			hold(1, e)
		end)
		tr:at(0.45, function()
			ctx:residual(stars[1])
		end)
	end)
end

return Spell
