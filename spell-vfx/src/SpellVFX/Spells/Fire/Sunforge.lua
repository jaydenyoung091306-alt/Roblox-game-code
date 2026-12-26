--[[
	Sunforge (Fire)
	Gesture  brace an invisible hammer across one shoulder.
	Shape    a glowing billet flies forward and flattens above the pet into a suspended brand.
	Contact  a projected hammer strikes it; the design stamps onto the ground and extrudes into
	         a clasp of standing rays.
	Empower  1: tighter clasp. 2: a second ring of rays turns against the first.
	         3: the brand unfolds into interlocking sun rays before the strike.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Sunforge", school = "Fire", order = 6, duration = 1.8 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local RAYS = ctx:q(10, 8, 6)

	-- The hammer outline over the shoulder (projected: translucent, edge-lit).
	local haft = ctx:part("Block", pal.glow, { material = "neon", transparency = 0.45 })
	local head = ctx:part("Block", pal.body, { material = "neon", transparency = 0.35 })
	local function poseHammer(cf, scale, vis)
		ctx:place(haft, cf * CFrame.new(0, -1.1 * scale, 0), Vector3.new(0.14, 2.2, 0.14) * scale)
		ctx:place(head, cf, Vector3.new(0.6, 0.5, 1.1) * scale)
		ctx:show(haft, vis)
		ctx:show(head, vis)
	end
	ctx.main:span(0, P.HOLD, function(_, a)
		local brace = Ease.outCubic(Ease.sub(a, 0, 0.6))
		local cf = ctx.C * CFrame.new(0.9, 1.6 + 0.9 * brace, 0.9) * CFrame.Angles(-1.1 * brace, 0, 0.2)
		poseHammer(cf * CFrame.new(0, 1.1, 0), 0.7, Ease.sub(a, 0, 0.4) * (1 - Ease.sub(a, 0.85, 1)))
	end)

	-- The billet heats in the hand.
	local billet = ctx:part("Block", pal.body, { material = "lava" })
	local trail = ctx:trail(billet, pal.glow, 0.4, 0.22, { enabled = false })
	ctx:motes(6, { color = pal.glow, t0 = 0.05, t1 = P.HOLD, size = Vector3.new(0.12, 0.12, 0.12) })
	ctx.main:span(P.FORM, P.RELEASE, function(_, a)
		local cf = ctx:fcf(CFrame.new(0, 0, -0.1) * CFrame.Angles(0, a * 2, 0))
		ctx:place(billet, cf, Vector3.new(0.3, 0.22, 0.7) * (0.6 + 0.4 * a))
		ctx:show(billet, Ease.sub(a, 0, 0.3))
		billet.Color = pal.dark:Lerp(pal.body, a)
	end)

	-- Brand geometry: a central disc and rays, laid out in a horizontal plane.
	local disc = ctx:part("Cylinder", pal.glow, { material = "neon" })
	local rays = ctx:parts(RAYS, "Wedge", pal.body, { material = "neon" })
	local rays2 = {}
	local function brandHeight()
		return ctx.cy + ctx.h * 0.5 + 1.6
	end
	local function clampR()
		return (ctx.r + 0.2) * (ctx.tier >= 1 and 0.9 or 1)
	end
	-- t: 0 brand flat in the air, 1 stamped on the ground; ext: rays extruded upward 0..1.
	local spin = 0
	local function poseBrand(y, scale, ext, vis, unfold)
		local R = clampR() * scale
		local cf = ctx:tcf(CFrame.new(0, y, 0))
		ctx:place(disc, cf * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.18, R * 0.7, R * 0.7))
		ctx:show(disc, vis)
		local top = ctx.cy + ctx.h * 0.5 + 0.3
		for i, ray in ipairs(rays) do
			local ang = (i - 0.5) / RAYS * math.pi * 2 + spin
			local flatLen = R * 0.75 * (0.6 + 0.4 * unfold)
			-- Flat: a wedge pointing outward. Extruded: a standing blade leaning in at the top.
			local base = cf * CFrame.Angles(0, -ang, 0) * CFrame.new(0, 0, -R * 0.4)
			local hgt = Ease.lerp(0.16, math.max(top - y, 0.5), ext)
			local flatCf = base * CFrame.new(0, 0, -flatLen / 2) * CFrame.Angles(-math.pi / 2, 0, 0)
			local standCf = base * CFrame.new(0, hgt / 2, -R * 0.35) * CFrame.Angles(-0.18 * ext, 0, 0)
			local cfR = flatCf:Lerp(standCf, ext)
			ctx:place(ray, cfR, Vector3.new(0.35 * scale + 0.1, Ease.lerp(flatLen, hgt, ext), Ease.lerp(0.14, 0.3, ext)))
			ctx:show(ray, vis)
		end
		for i, ray in ipairs(rays2) do
			local ang = (i / #rays2) * math.pi * 2 - spin * 1.6
			local base = cf * CFrame.Angles(0, -ang, 0) * CFrame.new(0, 0, -R * 0.95)
			local hgt = Ease.lerp(0.12, math.max(top - y, 0.5) * 0.7, ext)
			ctx:place(ray, base * CFrame.new(0, hgt / 2, 0), Vector3.new(0.22, hgt, 0.22))
			ctx:show(ray, vis * 0.9)
		end
	end

	-- Travel: the billet arcs up to its hanging point above the creature.
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local pos, tan = ctx:path(Ease.inOutSine(a), { to = ctx:tp(0, brandHeight(), 0), lift = 0.3 })
		ctx:place(billet, ctx.look(pos, tan) * CFrame.Angles(0, 0, a * 8), Vector3.new(0.5, 0.36, 1.1))
		ctx:setLead(pos)
	end)

	-- Touch: the billet flattens into the brand; the hammer raises above and behind.
	local hammerScale = function()
		return math.clamp(ctx.r * 0.7, 1, 3)
	end
	-- The hammer pivots behind the brand: raised straight up (0) .. head landing on the brand (1).
	local function poseStrike(swing, vis)
		local L = 2.2 * hammerScale()
		local pivot = ctx:tcf(CFrame.new(0, brandHeight(), -L)) * CFrame.Angles(swing * math.pi / 2, 0, 0)
		poseHammer(pivot * CFrame.new(0, L, 0), hammerScale(), vis)
	end
	ctx.main:at(P.TOUCH, function()
		trail.Enabled = false
		ctx:show(billet, 0)
		if ctx.tier >= 2 then
			for i = 1, ctx:q(8, 6, 5) do
				rays2[i] = ctx:part("Block", pal.glow, { material = "neon" })
			end
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		local flat = Ease.outBack(Ease.sub(a, 0, 0.6))
		local unfold = ctx.tier >= 3 and Ease.outCubic(a) or 0
		spin = unfold * 0.6
		poseBrand(brandHeight(), 0.4 + 0.6 * flat, 0, 1, unfold)
		-- The projected hammer swings down from behind onto the brand at CONTACT.
		poseStrike(Ease.inCubic(a), 0.8)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("sparks", ctx:tp(0, brandHeight(), 0), 20, { color = pal.edge, essential = true })
		ctx:burst("dust", ctx:tp(0, 0.2, 0), 10, { color = X.char })
	end)
	-- Stamp to the ground, then extrude into the clasp.
	ctx.main:span(P.CONTACT, P.SETTLE, function(_, a)
		local drop = Ease.inQuad(Ease.sub(a, 0, 0.3))
		local y = Ease.lerp(brandHeight(), 0.12, drop)
		local ext = Ease.outBack(Ease.sub(a, 0.3, 1))
		spin += 0.01
		poseBrand(y, 1, ext, 1, ctx.tier >= 3 and 1 or 0)
		poseStrike(1, 0.8 * (1 - Ease.sub(a, 0.1, 0.5)))
	end)

	ctx:onPending(function(t)
		poseBrand(0.12, 1, 1, 1, ctx.tier >= 3 and 1 or 0)
		disc.Color = pal.glow:Lerp(pal.edge, 0.5 + 0.5 * math.sin(t * 6))
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			-- The rays bend in and lock; the metal cools from the base up.
			spin += 0.004
			poseBrand(0.12, 1 - 0.1 * e, 1 + 0.15 * e, 1, ctx.tier >= 3 and 1 or 0)
			for _, ray in ipairs(rays) do
				ray.Color = pal.body:Lerp(pal.dark, e * 0.7)
			end
		end, "outBack")
		tr:at(0.3, function()
			ctx:residual(disc)
		end)
	end)
end

return Spell
