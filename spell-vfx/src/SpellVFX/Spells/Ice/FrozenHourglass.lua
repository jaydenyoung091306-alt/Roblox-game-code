--[[
	Frozen Hourglass (Ice)
	Gesture  turn one fist over the other.
	Shape    two hollow crystal cones meet tip to tip beside the focus (a small hourglass), then
	         fly apart to bracket the creature: one cupping from below, one capping from above.
	Contact  snow streams upward through the waist and freezes into a narrow locking bridge.
	Empower  1: tighter cones. 2: the cones turn against each other.
	         3: the flow reverses once, suspending single grains in stepped bands.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Frozen Hourglass", school = "Ice", order = 3, duration = 1.8 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal
	local RIBS = ctx:q(6, 5, 4)
	local GRAINS = ctx:q(14, 10, 6)

	-- A hollow cone: ribs from tip to rim plus a rim ring.
	local function newCone(color)
		return {
			ribs = ctx:parts(RIBS, "Block", color, { material = "ice", transparency = 0.1 }),
			rim = ctx:poly(RIBS * 2 + 1, pal.edge, 0.08),
		}
	end
	local upper, lower = newCone(pal.glow), newCone(pal.body)
	local spin = 0
	-- tip: world position of the point; dir: unit vector from tip to the rim's center.
	local function poseCone(cone, tip, dir, len, radius, vis, phase)
		local frame = ctx.look(tip, dir) * CFrame.Angles(0, 0, phase)
		local rimPts = {}
		local n = RIBS * 2 + 1
		for i = 1, n do
			local a = (i - 1) / (n - 1) * math.pi * 2
			rimPts[i] = frame:PointToWorldSpace(Vector3.new(math.cos(a) * radius, math.sin(a) * radius, -len))
		end
		for i, rib in ipairs(cone.ribs) do
			ctx:seg(rib, tip, rimPts[(i - 1) * 2 + 1], 0.1, 0.1)
			ctx:show(rib, vis)
		end
		cone.rim:draw(rimPts, 1, vis)
	end

	-- 0 - 0.40: the small hourglass turns over at the focus (fist over fist).
	ctx:motes(6, { color = pal.edge, t0 = 0, t1 = P.FORM, size = Vector3.new(0.08, 0.08, 0.08) })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local flip = Ease.inOutCubic(Ease.sub(a, 0.35, 0.85)) * math.pi
		local center = ctx:fcf(CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, flip))
		local up = center.UpVector
		local vis = Ease.sub(a, 0, 0.3)
		poseCone(upper, center.Position, up, 0.45, 0.28, vis, a * 2)
		poseCone(lower, center.Position, -up, 0.45, 0.28, vis, -a * 2)
		ctx:setLead(center.Position)
	end)

	-- Bracket geometry around the creature.
	local function bracket()
		local R = (ctx.r + 0.3) * (ctx.tier >= 1 and 0.9 or 1)
		local top = ctx.cy + ctx.h * 0.5 + 0.3
		local upTip = ctx:tp(0, top + R * 0.9, 0)
		local lowTip = ctx:tp(0, 0.05, 0)
		return R, top, upTip, lowTip
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		spin += ctx.tier >= 2 and 0.06 or 0.02
		local R, top, upTip, lowTip = bracket()
		local mid = ctx:path(Ease.inOutSine(Ease.sub(a, 0, 0.6)), { to = ctx:tp(0, ctx.cy, 0), lift = 0.18 })
		local apart = Ease.outBack(Ease.sub(a, 0.55, 1))
		local up = Vector3.new(0, 1, 0)
		local uTip = mid:Lerp(upTip, apart)
		local lTip = mid:Lerp(lowTip, apart)
		local len = Ease.lerp(0.45, R * 0.9, apart)
		local rad = Ease.lerp(0.28, R, apart)
		-- The upper cone points up (rim facing down onto the creature); the lower cone the reverse.
		poseCone(upper, uTip, -up, len, rad, 1, spin)
		poseCone(lower, lTip, up, math.max(len * 0.7, ctx.cy * 0.7 * apart), rad, 1, -spin)
		ctx:setLead(mid)
	end)

	-- Snow grains streaming up through the waist (behind the creature) and the frozen bridge.
	local grains = ctx:parts(GRAINS, "Block", pal.edge, { material = "neon" })
	-- Hourglass frame: three posts between the rims at the rear and sides (front stays clear),
	-- plus flat plates capping each cone, so the silhouette reads as an hourglass.
	local POST_ANGLES = { -math.pi / 2, math.pi / 2 + math.rad(150), math.pi / 2 - math.rad(150) }
	local posts = ctx:parts(3, "Cylinder", pal.dark, { material = "ice" })
	local plates = ctx:parts(2, "Cylinder", pal.body, { material = "ice", transparency = 0.15 })
	local function poseFrame(vis)
		local R, top, upTip = bracket()
		local topY = ctx.T:PointToObjectSpace(upTip).Y
		for i, pp in ipairs(posts) do
			local a = POST_ANGLES[i]
			local x, z = math.cos(a) * R * 1.12, math.sin(a) * R * 1.12
			ctx:seg(pp, ctx:tp(x, 0.05, z), ctx:tp(x, topY, z), 0.16, 0.16)
			ctx:show(pp, vis)
		end
		ctx:place(plates[1], ctx:tcf(CFrame.new(0, topY + 0.06, 0) * CFrame.Angles(0, 0, math.pi / 2)), Vector3.new(0.12, R * 2.4, R * 2.4))
		ctx:place(plates[2], ctx:tcf(CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.pi / 2)), Vector3.new(0.12, R * 2.4, R * 2.4))
		ctx:showAll(plates, vis)
	end
	local bridge = ctx:part("Block", pal.glow, { material = "ice", transparency = 0.15 })
	local bridgeEdge = ctx:part("Block", pal.edge, { material = "neon" })
	local function waist()
		local R, top = bracket()
		local lowRim = ctx:tp(0, math.max(ctx.cy * 0.7, 0.4), -R * 0.92)
		local upRim = ctx:tp(0, top, -R * 0.92)
		return lowRim, upRim
	end
	local frameVis = 0
	local function poseHold(flow, freeze, vis, reverse)
		local R, _, upTip, lowTip = bracket()
		local up = Vector3.new(0, 1, 0)
		poseCone(upper, upTip, -up, R * 0.9, R, vis, spin)
		poseCone(lower, lowTip, up, math.max(ctx.cy * 0.7, 0.4), R, vis, -spin)
		poseFrame(vis * frameVis)
		local a, b = waist()
		for i, gr in ipairs(grains) do
			local u = ((i - 1) / GRAINS + flow) % 1
			if reverse then
				u = 1 - u
			end
			-- Stepped bands when suspended: grains snap to rows.
			if reverse and freeze > 0 then
				u = math.floor(u * 5) / 5 + 0.1
			end
			local p = a:Lerp(b, u) + ctx.T.RightVector * math.sin(i * 2.4 + flow * 10) * 0.12
			ctx:place(gr, CFrame.new(p) * CFrame.Angles(i, i * 2, 0), Vector3.new(0.1, 0.1, 0.1))
			ctx:show(gr, vis * (1 - freeze * 0.85) * Ease.pulse(u, 0.5) * 1.6)
		end
		ctx:seg(bridge, a, a:Lerp(b, freeze), 0.22, 0.22)
		ctx:seg(bridgeEdge, a + ctx.T.RightVector * 0.11, a:Lerp(b, freeze) + ctx.T.RightVector * 0.11, 0.05, 0.05)
		ctx:show(bridge, vis * Ease.sub(freeze, 0, 0.1))
		ctx:show(bridgeEdge, vis * Ease.sub(freeze, 0, 0.1))
	end
	local flow = 0
	ctx.main:span(P.TOUCH, P.CONTACT, function(_, a)
		flow += 0.02
		frameVis = Ease.sub(a, 0, 0.6)
		poseHold(flow, 0, 1, false)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("powder", ctx:tp(0, ctx.cy * 0.6, 0), 12, { color = pal.edge, essential = true })
	end)
	ctx.main:span(P.CONTACT, P.SETTLE, function(e)
		flow += 0.03
		frameVis = 1
		poseHold(flow, e * 0.9, 1, false)
	end, "outExpo")

	ctx:onPending(function(t)
		poseHold(flow + t * 0.1, 0.9, 1, false)
	end)

	ctx:onSuccess(function(tr)
		tr:span(0, 0.5, function(e)
			local reverse = ctx.tier >= 3 and e > 0.2
			poseHold(flow + (reverse and -e * 0.3 or 0), 0.9 + 0.1 * e, 1, reverse)
		end)
		tr:at(0.45, function()
			ctx:residual(grains[1])
		end)
	end)
end

return Spell
