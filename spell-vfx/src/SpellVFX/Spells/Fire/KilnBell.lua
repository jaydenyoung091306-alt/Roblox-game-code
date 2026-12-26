--[[
	Kiln Bell (Fire)
	Gesture  lift both hands as clay-red plates assemble into a suspended bell.
	Shape    a bell of fired plates, with a glowing opening that faces the camera.
	Contact  a downward palm strike drops it over the creature; one pressure wave rolls out.
	Resolve  the bell breaks into cooling tiles.
	Empower  1: a narrower, taller bell. 2: the crown ring turns against the skirt.
	         3: an internal clapper swings and starts the wave.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Kiln Bell", school = "Fire", order = 3, duration = 1.8 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local N = ctx:q(12, 10, 8)
	local OPEN = math.rad(50) -- half-width of the glowing opening at the front (+Z)

	ctx:motes(8, { color = X.clay, material = "smooth", t0 = 0, t1 = P.FORM, size = Vector3.new(0.3, 0.05, 0.3) })

	-- Plates: a lower skirt ring and an upper shoulder ring, plus a crown cap.
	local plates = {}
	for tier = 1, 2 do
		for i = 1, N do
			local ang = math.pi / 2 + (i - 0.5) * (2 * math.pi / N)
			local d = math.abs(math.atan2(math.sin(ang - math.pi / 2), math.cos(ang - math.pi / 2)))
			if d >= OPEN * (tier == 1 and 1 or 0.8) then -- the window runs through both rings
				local p = ctx:part("Block", X.clay, { material = "brick" })
				table.insert(plates, {
					part = p,
					tier = tier,
					ang = ang,
					delay = ((i * 5) % N) / N * 0.5 + (tier - 1) * 0.15,
					from = Vector3.new(ctx.rng:NextNumber(-2, 2), ctx.rng:NextNumber(-1, 1.5), ctx.rng:NextNumber(-1, 1)),
				})
			end
		end
	end
	local crown = ctx:part("Cylinder", X.clay, { material = "brick" })
	local rim = ctx:poly(ctx:q(14, 10, 8), pal.glow, 0.14) -- glowing lip around the opening
	local clapper, rod = nil, nil

	local spin = 0
	-- Lays the bell out around frame `cf` (bottom-center of the mouth), radius R, height Hh.
	local function poseBell(cf, R, Hh, assemble, vis)
		local narrow = ctx.tier >= 1 and 0.86 or 1
		R *= narrow
		Hh *= 1 / narrow
		for _, pl in ipairs(plates) do
			local k = Ease.outBack(Ease.sub(assemble, pl.delay, pl.delay + 0.45))
			local ang = pl.ang + (pl.tier == 2 and ctx.tier >= 2 and spin or 0)
			local ringR = pl.tier == 1 and R or R * 0.72
			local y = pl.tier == 1 and Hh * 0.28 or Hh * 0.72
			local tilt = pl.tier == 1 and math.rad(12) or math.rad(28)
			local w = 2 * math.pi * ringR / N * 1.08
			-- Y rotation of -(ang + pi/2) puts local -Z at (cos ang, sin ang): the same angle convention as the rim.
			local home = cf * CFrame.Angles(0, -ang - math.pi / 2, 0) * CFrame.new(0, y, -ringR) * CFrame.Angles(tilt, 0, 0)
			local off = (1 - k) * Hh
			ctx:place(pl.part, home * CFrame.new(pl.from * off), Vector3.new(w, Hh * 0.5, 0.18 * Hh / 2 + 0.06))
			ctx:show(pl.part, vis * Ease.sub(k, 0, 0.3))
		end
		ctx:place(crown, cf * CFrame.new(0, Hh * 0.98, 0) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(Hh * 0.16, R * 1.0, R * 1.0))
		ctx:show(crown, vis * Ease.sub(assemble, 0.6, 0.9))
		-- Rim: arc across the opening, front of the skirt.
		local pts = {}
		local n = #rim.segs + 1
		for i = 1, n do
			local a = math.pi / 2 - OPEN + 2 * OPEN * (i - 1) / (n - 1)
			pts[i] = cf:PointToWorldSpace(Vector3.new(math.cos(a) * R, 0.06 + Hh * 0.78 * math.sin((i - 1) / (n - 1) * math.pi), math.sin(a) * R))
		end
		rim:draw(pts, Ease.sub(assemble, 0.5, 1), vis)
	end

	-- Formation: a small bell assembles above the raised hands.
	ctx.main:span(P.FORM * 0.5, P.RELEASE, function(_, a)
		spin = a * 1.5
		local lift = Ease.outCubic(a)
		local cf = ctx.look(ctx:fp(0, 0.6 + 0.4 * lift, 0), ctx.F.LookVector * Vector3.new(1, 0, 1))
		poseBell(cf, 0.55, 1.0, a, 1)
		ctx:setLead(cf.Position)
	end)

	-- Travel: the bell arcs high and grows to the creature's scale.
	local function mouthCF(drop)
		local R = ctx.r * 1.08
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 0.5, R * 1.3)
		local cf = ctx:tcf(CFrame.new(0, drop, 0))
		return cf, R, Hh
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		spin = 1.5 + a * 2
		local _, R, Hh = mouthCF(0)
		local hang = Hh * 0.9 + 1.5
		local pos = ctx:path(Ease.inOutSine(Ease.sub(a, 0, 0.75)), { to = ctx:tp(0, hang, 0), lift = 0.25 })
		local drop = Ease.inQuad(Ease.sub(a, 0.75, 1)) -- the palm strike drops it
		local cfTarget = ctx:tcf(CFrame.new(0, hang * (1 - drop), 0))
		local cf = a < 0.75 and (CFrame.new(pos) * ctx.T.Rotation) or cfTarget
		local s = Ease.lerp(0.55, R, Ease.outCubic(Ease.sub(a, 0, 0.7)))
		local hh = Ease.lerp(1.0, Hh, Ease.outCubic(Ease.sub(a, 0, 0.7)))
		poseBell(cf, s, hh, 1, 1)
		ctx:setLead(cf.Position)
	end)

	-- The wave: a ring that rolls outward along the ground from the bell's lip.
	local wave = ctx:poly(ctx:q(24, 18, 12), pal.glow, 0.18)
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			rod = ctx:part("Block", X.clay, { material = "brick" })
			clapper = ctx:part("Ball", pal.edge, { material = "neon" })
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		local cf, R, Hh = mouthCF(0)
		poseBell(cf, R, Hh, 1, 1)
		if clapper then
			-- The clapper swings into the wall exactly on the contact marker.
			local swing = math.sin(Ease.inCubic(a) * math.pi / 2) * math.rad(40)
			local pivot = cf * CFrame.new(0, Hh * 0.95, 0) * CFrame.Angles(swing, 0, 0)
			local tip = pivot:PointToWorldSpace(Vector3.new(0, -Hh * 0.75, 0))
			ctx:seg(rod, pivot.Position, tip, 0.12)
			ctx:place(clapper, CFrame.new(tip), Vector3.new(1, 1, 1) * R * 0.3)
			ctx:show(rod, 1)
			ctx:show(clapper, 1)
		end
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("dust", ctx:tp(0, 0.2, 0), 14, { color = X.clay, essential = true })
		ctx:burst("sparks", ctx:tp(0, 0.3, ctx.r), 12, { color = pal.edge, dir = ctx.T.LookVector * -1 + Vector3.new(0, 1, 0) })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		local cf, R, Hh = mouthCF(0)
		poseBell(cf, R * (1 + 0.04 * (1 - e)), Hh, 1, 1)
		local wr = R * (1 + 2.2 * e)
		wave:draw(ctx.ringPoints(ctx:tcf(CFrame.new(0, 0.08, 0)), wr, 0, math.pi * 2, #wave.segs + 1), 1, 1 - e, function()
			return 0.25 * (1 - e) + 0.05
		end)
		if clapper then
			ctx:show(clapper, 1 - e)
			ctx:show(rod, 1 - e)
		end
	end, "outCubic")

	ctx:onPending(function(t)
		local cf, R, Hh = mouthCF(0)
		poseBell(cf, R, Hh, 1, 1)
		rim:tint(pal.glow:Lerp(pal.body, 0.5 + 0.5 * math.sin(t * 5)))
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.7, function(e)
			-- Break into cooling tiles: plates drop outward, the clay cools from the top down.
			local cf, R, Hh = mouthCF(0)
			for _, pl in ipairs(plates) do
				local k = Ease.sub(e, pl.delay * 0.4, pl.delay * 0.4 + 0.6)
				local p = pl.part
				local ringR = pl.tier == 1 and R or R * 0.72
				local y = (pl.tier == 1 and Hh * 0.28 or Hh * 0.72) * (1 - Ease.inQuad(k)) + 0.1
				local rr = ringR * (1 + 0.35 * k)
				local home = cf * CFrame.Angles(0, -pl.ang - math.pi / 2, 0) * CFrame.new(0, y, -rr) * CFrame.Angles(math.rad(12) - k * 1.3, 0, 0)
				ctx:place(p, home)
				p.Color = X.clay:Lerp(pal.dark, k)
			end
			ctx:show(crown, 1 - Ease.sub(e, 0, 0.4))
			rim:draw({}, 0, 0)
		end)
		tr:at(0.3, function()
			ctx:burst("ash", ctx:tp(0, ctx.cy, 0), 8, { color = pal.dark })
			ctx:residual(crown)
		end)
	end)
end

return Spell
