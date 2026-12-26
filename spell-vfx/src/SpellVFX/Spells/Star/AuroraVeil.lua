--[[
	Aurora Veil (Star)
	Gesture  drag the focus sideways, pulling a pleated sheet of sky from its tip.
	Shape    a wave runs down the sheet toward the pet.
	Contact  the veil separates into two curtains that sweep past each other, leaving the
	         creature outlined in a luminous seam.
	Empower  1: a tighter sweep. 2: the pleats ripple against the wave.
	         3: stars run along the pleat crests as they overlap.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Aurora Veil", school = "Star", order = 5, duration = 1.9 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local PLEATS = ctx:q(14, 10, 8) -- panels per curtain
	local GREEN = Color3.fromRGB(120, 255, 200)

	-- Panels of each curtain alternate colour (pleats) and fade in height.
	local function newCurtain(c1, c2)
		local cur = { panels = {}, crest = ctx:poly(PLEATS, pal.edge, 0.05) }
		for i = 1, PLEATS do
			cur.panels[i] = ctx:part("Block", i % 2 == 0 and c1 or c2, { material = "neon", transparency = 0.45 })
		end
		return cur
	end
	local A = newCurtain(pal.body, GREEN)
	local B = newCurtain(pal.glow, pal.body)
	local crestStars = {}
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.06) })

	-- Pose a curtain along a list of base points (one per panel edge), height per panel,
	-- with a pleat zig-zag offset.
	local function poseCurtain(cur, base, heightFn, vis, pleat, phase)
		local crest = {}
		for i = 1, PLEATS do
			local a, b = base[i], base[i + 1]
			local mid = (a + b) / 2
			local along = b - a
			local len = along.Magnitude
			local h = heightFn(i)
			local zig = ((i % 2 == 0) and 1 or -1) * (pleat or 0.25)
			local normal = along.Magnitude > 1e-3 and along.Unit:Cross(Vector3.new(0, 1, 0)) or Vector3.new(0, 0, 1)
			local pos = mid + normal * zig * 0.3 + Vector3.new(0, h / 2, 0)
			if len > 1e-3 then
				ctx:place(cur.panels[i], CFrame.lookAt(pos, pos + normal) * CFrame.Angles(0, 0, math.sin((phase or 0) + i) * 0.05), Vector3.new(len * 1.05, math.max(h, 0.05), 0.05))
				ctx:show(cur.panels[i], vis * Ease.sub(h, 0, 0.1))
			else
				ctx:show(cur.panels[i], 0)
			end
			crest[i] = mid + normal * zig * 0.3 + Vector3.new(0, h, 0)
		end
		crest[PLEATS + 1] = crest[PLEATS]
		cur.crest:draw(crest, 1, vis)
		return crest
	end

	-- 0 - 0.40: the sheet pulled sideways from the tip, a short pleated strip.
	ctx.main:span(0.05, P.RELEASE, function(_, a)
		local drag = Ease.outCubic(Ease.sub(a, 0.2, 1))
		local base = {}
		for i = 1, PLEATS + 1 do
			local u = (i - 1) / PLEATS
			base[i] = ctx:fp(-0.2 + 1.6 * u * drag, -0.4, 0)
		end
		poseCurtain(A, base, function(i)
			return 0.9 * drag * (1 - math.abs((i - 1) / PLEATS - 0.5))
		end, Ease.sub(a, 0.2, 0.3), 0.15, ctx.time * 3)
		ctx:setLead(ctx:fp(1.4 * drag, 0, 0))
	end)

	-- Travel: the sheet stretches from the caster to the pet; a wave rolls down it.
	local function sheetBase(t)
		local from = ctx.launch or ctx.F.Position
		local start = Vector3.new(from.X, ctx.ground.Y, from.Z)
		local frontPt = ctx:tp(0, 0, ctx.r + 1.0)
		local base = {}
		for i = 1, PLEATS + 1 do
			local u = (i - 1) / PLEATS
			base[i] = start:Lerp(frontPt, u * t) + ctx.T.RightVector * math.sin(u * math.pi) * 1.2
		end
		return base
	end
	-- Curtains around the creature: A sweeps around the right side to the back-left; B around
	-- the left to the back-right; they pass each other behind it.
	local function wrapBase(side, sweep)
		local R = (ctx.r + 0.6) * (ctx.tier >= 1 and 0.9 or 1)
		local base = {}
		for i = 1, PLEATS + 1 do
			local u = (i - 1) / PLEATS
			-- Starts at the front (pi/2) and spreads around one side by up to 250 degrees.
			local ang = math.pi / 2 - side * (u * math.rad(230) * math.max(sweep, 0.12) + math.rad(40))
			base[i] = ctx:tp(math.cos(ang) * R, 0, math.sin(ang) * R)
		end
		return base
	end
	local Hmax = function()
		return ctx.cy + ctx.h * 0.5 + 0.8
	end
	ctx.main:at(P.RELEASE, function()
		B.crest:hide()
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local base = sheetBase(Ease.outCubic(a))
		local wave = a * 1.3
		local crest = poseCurtain(A, base, function(i)
			local u = (i - 1) / PLEATS
			return 0.6 + 1.6 * Ease.pulse(math.clamp((u - wave + 0.3) / 0.6, 0, 1), 0.5)
		end, 1, ctx.tier >= 2 and 0.3 + 0.1 * math.sin(ctx.time * 8) or 0.25, ctx.time * 3)
		for _, p in ipairs(B.panels) do
			ctx:show(p, 0)
		end
		ctx:setLead(crest[math.clamp(math.floor(wave * PLEATS) + 1, 1, PLEATS)])
	end)

	local seam = ctx:poly(ctx:q(20, 16, 12), pal.edge, 0.07)
	local function drawSeam(f, vis)
		local cf = ctx:tcf(CFrame.new(0, ctx.cy, ctx.r * 0.3 + 0.05))
		local w, hh = ctx.r * 0.95, ctx.h * 0.55
		seam:drawFn(function(u)
			local a = u * math.pi * 2 + math.pi / 2
			local c, s = math.cos(a), math.sin(a)
			return cf:PointToWorldSpace(Vector3.new((math.abs(c) ^ 0.6) * (c < 0 and -1 or 1) * w, (math.abs(s) ^ 0.6) * (s < 0 and -1 or 1) * hh, 0))
		end, f, vis)
	end
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			crestStars = ctx:parts(ctx:q(8, 6, 4), "Ball", pal.edge, { material = "neon" })
		end
	end)
	local function veil(split, sweep, vis, seamF)
		local H = Hmax()
		local function hf(i)
			local u = (i - 1) / PLEATS
			-- Pleats nearest the front stay low so the face is clear.
			return H * (0.3 + 0.7 * math.sin(math.min(u * 1.4, 1) * math.pi / 2)) * Ease.lerp(0.6, 1, split)
		end
		local ca = poseCurtain(A, wrapBase(1, sweep), hf, vis, 0.25, ctx.time * 3)
		local cb = poseCurtain(B, wrapBase(-1, sweep), hf, vis * Ease.sub(split, 0, 0.2), 0.25, -ctx.time * 3)
		drawSeam(seamF, vis)
		for i, st in ipairs(crestStars) do
			local list = i % 2 == 0 and ca or cb
			local u = ((i / #crestStars) + ctx.time * 0.3) % 1
			local k = math.clamp(math.floor(u * PLEATS) + 1, 1, PLEATS)
			ctx:place(st, CFrame.new(list[k]), Vector3.new(0.14, 0.14, 0.14))
			ctx:show(st, vis * Ease.sub(sweep, 0.5, 0.8))
		end
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local split = Ease.outCubic(Ease.sub(a, 0, 0.4))
		local sweep = Ease.inOutCubic(Ease.sub(a, 0.1, 0.85))
		veil(split, sweep, 1, Ease.sub(a, 0.55, 1))
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pins", ctx:tp(0, ctx.cy, 0), 12, { color = GREEN, essential = true })
	end)
	ctx:onPending(function()
		veil(1, 1, 1, 1)
	end)
	ctx:onSuccess(function(tr)
		local glint = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.45, function(e)
			veil(1, 1, 1, 1)
			ctx:place(glint, CFrame.new(ctx:tp(0, ctx.cy + ctx.h * 0.55, ctx.r * 0.3 + 0.05)), Vector3.new(0.3, 0.3, 0.3) * Ease.outBack(e))
			ctx:show(glint, e)
		end)
		tr:at(0.4, function()
			ctx:residual(glint)
		end)
	end)
end

return Spell
