--[[
	Mothlight (Nature)
	Gesture  open cupped hands to free one luminous moth.
	Shape    it zigzags upward and calls a trail of smaller moths into a loose arch.
	Contact  their wings align into two enormous patterned wings that fold like a paper card
	         around the creature.
	Empower  1: a narrower card. 2: the small moths spiral against the fold.
	         3: paired eye spots appear and blink closed together.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Mothlight", school = "Nature", order = 4, duration = 1.9 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local SMALL = ctx:q(9, 7, 5)

	local function newMoth(scale, color)
		return {
			body = ctx:part("Block", pal.dark, { material = "smooth" }),
			wl = ctx:part("Block", color, { material = "neon", transparency = 0.15 }),
			wr = ctx:part("Block", color, { material = "neon", transparency = 0.15 }),
			scale = scale,
		}
	end
	local function poseMoth(m, cf, flap, vis)
		local s = m.scale
		ctx:place(m.body, cf, Vector3.new(0.08, 0.08, 0.32) * s)
		local beat = math.sin(flap) * 0.9
		ctx:place(m.wl, cf * CFrame.Angles(0, 0, beat) * CFrame.new(-0.2 * s, 0, 0), Vector3.new(0.4, 0.03, 0.34) * s)
		ctx:place(m.wr, cf * CFrame.Angles(0, 0, -beat) * CFrame.new(0.2 * s, 0, 0), Vector3.new(0.4, 0.03, 0.34) * s)
		ctx:show(m.body, vis)
		ctx:show(m.wl, vis)
		ctx:show(m.wr, vis)
	end

	local lead = newMoth(1.4, X.moth)
	ctx:light(lead.body, X.moth, 6, 1)
	local cupL = ctx:part("Block", pal.body, { material = "grass", transparency = 0.35 })
	local cupR = ctx:part("Block", pal.body, { material = "grass", transparency = 0.35 })

	-- 0 - 0.40: cupped hands (two leaf shells) open and free the moth.
	ctx.main:span(0, P.RELEASE, function(_, a)
		local open = Ease.outBack(Ease.sub(a, 0.45, 0.85))
		ctx:place(cupL, ctx:fcf(CFrame.new(-0.12, 0, 0) * CFrame.Angles(0, 0, 0.9 + 1.2 * open)), Vector3.new(0.35, 0.05, 0.5))
		ctx:place(cupR, ctx:fcf(CFrame.new(0.12, 0, 0) * CFrame.Angles(0, 0, -0.9 - 1.2 * open)), Vector3.new(0.35, 0.05, 0.5))
		ctx:show(cupL, Ease.sub(a, 0, 0.3) * (1 - Ease.sub(a, 0.85, 1)))
		ctx:show(cupR, Ease.sub(a, 0, 0.3) * (1 - Ease.sub(a, 0.85, 1)))
		local rise = Ease.outCubic(Ease.sub(a, 0.6, 1))
		poseMoth(lead, ctx:fcf(CFrame.new(0, 0.1 + 0.5 * rise, -0.1)), ctx.time * 20, Ease.sub(a, 0.5, 0.7))
	end)

	-- Travel: the lead moth zigzags up and forward; small moths join behind it.
	local smalls = {}
	for i = 1, SMALL do
		smalls[i] = { m = newMoth(0.8, i % 2 == 0 and pal.glow or X.moth), delay = i / SMALL * 0.5, off = ctx.rng:NextNumber(0, 6) }
	end
	local function arch(u, k)
		-- A loose arch over the creature (target space): from left-front, over, to right-front.
		local R = ctx.r + 0.6
		local top = ctx.cy + ctx.h * 0.55 + 1
		local ang = math.pi * u
		return ctx:tp(-math.cos(ang) * R, 0.4 + math.sin(ang) * top, (0.4 - 0.3 * math.sin(ang)) * R * k)
	end
	local trail = ctx:trail(lead.body, X.moth, 0.25, 0.3, { enabled = false })
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local base, tan = ctx:path(Ease.inOutSine(a), { to = arch(0.5, 1), lift = 0.3 })
		local zig = ctx.T.RightVector * math.sin(a * 14) * 0.8 * (1 - a)
		local pos = base + zig
		poseMoth(lead, ctx.look(pos, tan + zig * 0.5), ctx.time * 24, 1)
		ctx:setLead(pos)
		-- Small moths are called in behind, settling into the arch.
		for i, sm in ipairs(smalls) do
			local k = Ease.sub(a, sm.delay, 1)
			local home = arch((i - 0.5) / SMALL, 1)
			local spiral = ctx.tier >= 2 and math.sin(ctx.time * 6 + sm.off) * 0.4 or 0
			local start = pos + Vector3.new(math.sin(sm.off) * 2, -1, math.cos(sm.off) * 2)
			local p = start:Lerp(home, Ease.inOutSine(k)) + Vector3.new(spiral, math.sin(ctx.time * 9 + sm.off) * 0.15, 0)
			poseMoth(sm.m, ctx.look(p, home - start), ctx.time * 26 + sm.off, Ease.sub(k, 0, 0.2))
		end
	end)

	-- The card: two huge patterned wings hinged on a vertical line behind the creature.
	local PANELS = ctx:q(3, 2, 2)
	local card = {}
	for i, side in ipairs({ -1, 1 }) do
		card[i] = { side = side, panels = {}, spots = {} }
		for k = 1, PANELS do
			table.insert(card[i].panels, ctx:part("Block", k == 1 and X.moth or (k == 2 and pal.glow or pal.body), { material = "neon", transparency = 0.2 }))
		end
		table.insert(card[i].panels, ctx:part("Block", pal.dark, { material = "smooth" })) -- dark vein band
	end
	local function poseCard(fold, vis, blink)
		local Hh = ctx.cy + ctx.h * 0.55 + 0.8
		local W = (ctx.r + 0.6) * (ctx.tier >= 1 and 0.88 or 1) * 1.6
		local hinge = ctx:tcf(CFrame.new(0, 0, -ctx.r - 0.2))
		for _, wing in ipairs(card) do
			-- Fold angle: 0 = wings spread flat to the sides; 1 = folded forward around the creature.
			local ang = wing.side * (math.rad(5) + fold * math.rad(70))
			local frame = hinge * CFrame.Angles(0, -ang, 0)
			for k, panel in ipairs(wing.panels) do
				local inset = (k - 1) / #wing.panels
				local w = W * (1 - inset * 0.35)
				local h = Hh * (1 - inset * 0.3)
				local cf = frame * CFrame.new(wing.side * w / 2, h / 2 + inset * 0.3, 0.02 * k)
				ctx:place(panel, cf, Vector3.new(w, h, 0.06))
				ctx:show(panel, vis)
			end
			-- Eye spots: a ring and a pupil near the outer edge of each wing.
			for k, spot in ipairs(wing.spots) do
				local cf = frame * CFrame.new(wing.side * W * 0.62, Hh * 0.62, 0.2 + 0.02 * k)
				local s = (k == 1) and 0.9 or 0.45
				ctx:place(spot, cf, Vector3.new(s, s * (1 - blink), 0.05))
				ctx:show(spot, vis)
			end
		end
	end
	ctx.main:at(P.TOUCH, function()
		ctx:show(lead.body, 0)
		ctx:show(lead.wl, 0)
		ctx:show(lead.wr, 0)
		trail.Enabled = false
		if ctx.tier >= 3 then
			for _, wing in ipairs(card) do
				wing.spots[1] = ctx:part("Block", pal.dark, { material = "smooth" })
				wing.spots[2] = ctx:part("Block", pal.edge, { material = "neon" })
			end
		end
	end)
	-- Align: the small moths shoot to their places on the card as it forms.
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		for i, sm in ipairs(smalls) do
			local home = arch((i - 0.5) / SMALL, 1)
			local side = i <= SMALL / 2 and -1 or 1
			local onCard = ctx:tp(side * (ctx.r + 0.6) * 0.8, ctx.cy + ctx.h * 0.3, -ctx.r)
			local p = home:Lerp(onCard, Ease.inCubic(a))
			poseMoth(sm.m, CFrame.new(p), ctx.time * 30, 1 - Ease.sub(a, 0.7, 1))
		end
		poseCard(0, Ease.sub(a, 0.4, 1), 0)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pollen", ctx:tp(0, ctx.cy + ctx.h * 0.5, -ctx.r), 14, { color = X.moth, essential = true })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		poseCard(e * 0.85, 1, 0)
	end, "outBack")

	ctx:onPending(function(t)
		poseCard(0.85 + math.sin(t * 3) * 0.02, 1, 0)
	end)

	ctx:onSuccess(function(tr)
		local mote = newMoth(0.7, X.moth)
		tr:span(0, 0.4, function(e)
			poseCard(0.85 + 0.15 * e, 1, Ease.sub(e, 0.5, 0.8))
		end, "outCubic")
		tr:span(0.4, 0.8, function(e)
			poseCard(1, 1 - e * 0.5, 1)
			poseMoth(mote, CFrame.new(ctx:tp(math.sin(e * 6) * 0.5, ctx.cy + ctx.h * 0.6 + e * 1.2, 0.3)), ctx.time * 24, Ease.sub(e, 0, 0.2))
		end)
		tr:at(0.45, function()
			ctx:residual(mote.body)
		end)
	end)
end

return Spell
