--[[
	Bamboo Refrain (Nature)
	Gesture  tap the focus in a quick rhythmic pattern.
	Shape    segmented shoots pop up behind the creature in ascending heights, on the beat.
	Contact  the tips bend forward and weave into a springy basket over it.
	Empower  1: a tighter basket. 2: alternate shoots lean the other way and cross.
	         3: a falling leaf crosses the joints and sends a ripple of green highlights.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Bamboo Refrain", school = "Nature", order = 5, duration = 1.7 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local SHOOTS = ctx:q(9, 7, 5)
	local SEGS = ctx:q(5, 4, 3)
	local TAPS = { 0.04, 0.12, 0.2, 0.26, 0.3 } -- the rhythm, in main-track progress

	-- Tap rings at the focus on each beat of the rhythm.
	local tap = ctx:part("Cylinder", pal.glow, { material = "neon", transparency = 0.2 })
	for _, t in ipairs(TAPS) do
		ctx.main:span(t, t + 0.05, function(e)
			ctx:place(tap, ctx:fcf(CFrame.Angles(0, 0, math.pi / 2)), Vector3.new(0.04, 0.3 + 0.6 * e, 0.3 + 0.6 * e))
			ctx:show(tap, 1 - e)
		end, "outCubic")
	end
	ctx:motes(5, { color = pal.body, t0 = 0, t1 = P.HOLD, size = Vector3.new(0.1, 0.4, 0.1) })

	-- Shoots: a fan behind and beside the creature (none in front), heights ascending.
	local shoots = {}
	for i = 1, SHOOTS do
		local u = (i - 1) / (SHOOTS - 1)
		local ang = math.pi / 2 + math.rad(40) + u * math.rad(280) -- leaves a 80 degree window in front
		shoots[i] = {
			ang = ang,
			height = 0.7 + 0.3 * (0.5 - math.abs(u - 0.5)) * 2 + u * 0.15,
			joints = ctx:parts(SEGS, "Block", X.leafDark, { material = "smooth" }),
			segs = ctx:parts(SEGS, "Block", pal.body, { material = "wood" }),
			popAt = P.TRAVEL + (P.TOUCH - P.TRAVEL) * (i - 1) / SHOOTS,
		}
	end

	local function shootPoints(sh, grow, bend, spring)
		local tight = ctx.tier >= 1 and 0.88 or 1
		local R = (ctx.r + 0.35) * tight
		local Hh = (ctx.cy + ctx.h * 0.55 + 0.5) * sh.height
		local base = Vector3.new(math.cos(sh.ang) * R, 0, math.sin(sh.ang) * R)
		local inward = -base.Unit
		local cross = 0
		if ctx.tier >= 2 then
			cross = ((sh.ang * 3) % 2 > 1 and 1 or -1) * 0.35 * bend
		end
		local side = Vector3.new(-inward.Z, 0, inward.X) * cross
		local pts = {}
		local p = base
		pts[1] = ctx:tp(p.X, 0.02, p.Z)
		for k = 1, SEGS do
			local u = k / SEGS
			-- The upper segments arc inward over the creature (the weave), with a spring wobble.
			local arc = bend * u * u * (1.7 + spring)
			local dir = Vector3.new(0, math.cos(arc), 0) + (inward + side) * math.sin(arc)
			p += dir.Unit * (Hh / SEGS) * grow
			pts[k + 1] = ctx:tp(p.X, p.Y + 0.02, p.Z)
		end
		return pts
	end
	local function drawShoot(sh, grow, bend, spring, vis, glow)
		local pts = shootPoints(sh, grow, bend, spring)
		for k = 1, SEGS do
			local a, b = pts[k], pts[k + 1]
			ctx:seg(sh.segs[k], a, b:Lerp(a, 0.08), 0.26 - 0.03 * k, 0.26 - 0.03 * k)
			ctx:show(sh.segs[k], grow > 0.01 and vis or 0)
			ctx:seg(sh.joints[k], b:Lerp(a, 0.08), b, 0.32 - 0.03 * k, 0.32 - 0.03 * k)
			ctx:show(sh.joints[k], grow > 0.01 and vis or 0)
			local hl = glow and glow(k) or 0
			sh.segs[k].Color = pal.body:Lerp(pal.glow, hl)
		end
	end

	-- The rhythm continues after release: each shoot pops on its own beat.
	ctx.main:span(P.RELEASE, P.TOUCH, function()
		for _, sh in ipairs(shoots) do
			local g = Ease.outBack(Ease.sub(ctx.progress, sh.popAt, sh.popAt + 0.08))
			drawShoot(sh, g, 0, 0, 1)
		end
		ctx:setLead(ctx.center)
	end)
	for _, sh in ipairs(shoots) do
		ctx.main:at(sh.popAt, function()
			ctx:burst("dust", ctx:tp(math.cos(sh.ang) * ctx.r, 0.1, math.sin(sh.ang) * ctx.r), 3, { color = X.leafDark })
		end)
	end

	local leaf = nil
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			leaf = ctx:part("Block", pal.glow, { material = "grass" })
		end
	end)
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		-- Anticipation: every shoot leans back a touch before the weave.
		for _, sh in ipairs(shoots) do
			drawShoot(sh, 1, -0.15 * Ease.outCubic(a), 0, 1)
		end
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("pollen", ctx:tp(0, ctx.cy + ctx.h * 0.6, 0), 12, { color = pal.glow, essential = true })
	end)
	local function weave(bend, spring, vis, ripple)
		for i, sh in ipairs(shoots) do
			drawShoot(sh, 1, bend, spring * math.sin(ctx.time * 12 + i) * 0.1, vis, ripple and function(k)
				return ripple(i, k)
			end)
		end
	end
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		weave(e * 0.92, 1 - e, 1)
	end, "outElastic")

	ctx:onPending(function()
		weave(0.92, 0.3, 1)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.6, function(e)
			local ripple = nil
			if leaf then
				-- The leaf crosses the basket; joints flash green in its wake.
				local x = -ctx.r * 1.3 + 2.6 * ctx.r * e
				local top = ctx.cy + ctx.h * 0.55 + 0.6
				ctx:place(leaf, CFrame.new(ctx:tp(x, top + 0.4 - 0.3 * e, 0)) * CFrame.Angles(e * 2, 0, math.sin(e * 9) * 0.5), Vector3.new(0.5, 0.04, 0.25))
				ctx:show(leaf, 1)
				ripple = function(i, k)
					local u = (i - 1) / (SHOOTS - 1)
					return Ease.pulse(Ease.sub(e, u * 0.7, u * 0.7 + 0.3), 0.3) * (k / SEGS)
				end
			end
			weave(0.92 + 0.08 * Ease.outBack(Ease.sub(e, 0, 0.4)), 0, 1, ripple)
		end)
		tr:at(0.45, function()
			ctx:residual(leaf or shoots[1].joints[SEGS])
		end)
	end)
end

return Spell
