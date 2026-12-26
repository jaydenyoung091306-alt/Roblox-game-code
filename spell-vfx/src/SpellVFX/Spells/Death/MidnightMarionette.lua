--[[
	Midnight Marionette (Death)
	Gesture  raise a crossbar as slack silver strings fall into view.
	Shape    the strings attach to four corners of the creature's shadow.
	Contact  a sharp upward tug lifts the shadow like a curtain around the pet and knots it
	         overhead. The pet rig itself is never touched: only a shadow copy on the ground
	         is moved.
	Empower  1: a tighter curtain. 2: the crossbar tilts with the tug.
	         3: a delayed second set of strings pleats the curtain.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Midnight Marionette", school = "Death", order = 6, duration = 1.9 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local STRIPS = ctx:q(4, 3, 2) -- curtain strips per side

	local barA = ctx:part("Block", X.silver, { material = "metal" })
	local barB = ctx:part("Block", X.silver, { material = "metal" })
	local strings = {}
	for i = 1, 4 do
		strings[i] = ctx:poly(6, X.silver, 0.03)
	end
	ctx:motes(6, { color = X.silver, t0 = 0, t1 = P.FORM, size = Vector3.new(0.05, 0.05, 0.05) })

	-- The crossbar: two crossed bars; corners are the string anchors.
	local tilt = 0
	local function poseBar(cf, s, vis)
		local c = cf * CFrame.Angles(tilt, 0, tilt * 0.6)
		ctx:place(barA, c, Vector3.new(1.0 * s, 0.07, 0.07))
		ctx:place(barB, c, Vector3.new(0.07, 0.07, 1.0 * s))
		ctx:show(barA, vis)
		ctx:show(barB, vis)
		return {
			c:PointToWorldSpace(Vector3.new(-0.5 * s, 0, 0)),
			c:PointToWorldSpace(Vector3.new(0, 0, -0.5 * s)),
			c:PointToWorldSpace(Vector3.new(0.5 * s, 0, 0)),
			c:PointToWorldSpace(Vector3.new(0, 0, 0.5 * s)),
		}
	end
	-- A slack string: a catenary-ish sag between two points.
	local function drawString(poly, a, b, slack, vis, cover)
		poly:drawFn(function(u)
			local p = a:Lerp(b, u)
			return p - Vector3.new(0, math.sin(u * math.pi) * slack, 0)
		end, cover or 1, vis)
	end
	ctx.main:span(0, P.RELEASE, function(_, a)
		local raise = Ease.outCubic(Ease.sub(a, 0.1, 0.7))
		local cf = ctx:fcf(CFrame.new(0, 0.2 + 0.4 * raise, -0.1))
		local corners = poseBar(cf, 0.6, Ease.sub(a, 0, 0.2))
		local fall = Ease.outBack(Ease.sub(a, 0.4, 1))
		for i, s in ipairs(strings) do
			local tip = corners[i] - Vector3.new(0, 0.8 * fall, 0)
			drawString(s, corners[i], tip, 0.05, Ease.sub(a, 0.4, 0.5))
		end
		ctx:setLead(cf.Position)
	end)

	-- The shadow on the ground under the creature, as a dark square with four corners.
	local function dims()
		local R = (ctx.r + 0.35) * (ctx.tier >= 1 and 0.9 or 1)
		local knot = ctx.cy + ctx.h * 0.5 + 1.0
		return R, knot
	end
	local function corner(i)
		local R = dims()
		local sx = (i == 1 or i == 4) and -1 or 1
		local sz = (i == 1 or i == 2) and -1 or 1
		return Vector3.new(sx * R, 0, sz * R)
	end
	-- Curtain: per side, strips from the ground edge rising to converge at the knot.
	-- Sides: 1 rear (corners 1-2), 2 right (2-3), 3 front (3-4), 4 left (4-1).
	local strips = {}
	for sideIdx = 1, 4 do
		for k = 1, STRIPS do
			table.insert(strips, { side = sideIdx, k = k, part = ctx:part("Block", sideIdx % 2 == 0 and pal.dark or X.ink, { material = "smooth", transparency = sideIdx == 3 and 0.55 or 0.12 }) })
		end
	end
	local hem = ctx:poly(8, pal.glow, 0.05)
	local knot = ctx:part("Ball", pal.body, { material = "smooth" })
	local knotGlow = ctx:part("Ball", pal.glow, { material = "neon", transparency = 0.4 })
	local pleatStrings = {}

	-- lift: 0 flat shadow on the ground, 1 curtain knotted overhead.
	local function poseCurtain(lift, vis, pleat)
		local R, knotY = dims()
		local apex = Vector3.new(0, knotY, 0)
		local hemPts = {}
		for _, st in ipairs(strips) do
			local a = corner(st.side)
			local b = corner(st.side % 4 + 1)
			local u0 = (st.k - 1) / STRIPS
			local u1 = st.k / STRIPS
			local base = a:Lerp(b, (u0 + u1) / 2)
			local w = (b - a).Magnitude / STRIPS
			-- Flat: the strip lies inward on the ground (from the edge toward the center).
			-- Lifted: the strip runs from the edge up to the apex; the front side only rises
			-- part way (a window for the face).
			local frontWindow = st.side == 3 and 0.45 or 1
			local top = Vector3.new(base.X * 0.15, 0.04, base.Z * 0.15):Lerp(apex, lift * frontWindow)
			if st.side == 3 then
				top = Vector3.new(base.X * 0.15, 0.04, base.Z * 0.15):Lerp(Vector3.new(base.X * 0.8, knotY * 0.4, base.Z), lift)
			end
			-- Pleat: alternate strips pulled inward.
			local inward = (pleat or 0) * ((st.k % 2 == 0) and 0.25 or 0)
			local b0 = base * (1 - inward * 0.3)
			local mid = b0:Lerp(top, 0.5) * (1 - inward)
			local pa = ctx:tp(b0.X, b0.Y + 0.04, b0.Z)
			local pb = ctx:tp(top.X, top.Y, top.Z)
			local len = (pb - pa).Magnitude
			local center = ctx:tp(mid.X, mid.Y, mid.Z)
			local up = (pb - pa)
			local across = ctx.T:VectorToWorldSpace((b - a).Unit)
			if up.Magnitude > 1e-3 then
				ctx:place(st.part, CFrame.fromMatrix(center, across, up.Unit), Vector3.new(w * 1.04, len, 0.06))
			end
			ctx:show(st.part, vis)
			if st.k == 1 then
				table.insert(hemPts, ctx:tp(a.X, 0.06, a.Z))
			end
		end
		table.insert(hemPts, hemPts[1])
		while #hemPts < #hem.segs + 1 do
			table.insert(hemPts, hemPts[#hemPts])
		end
		hem:draw(hemPts, 1, vis * (1 - lift))
		ctx:place(knot, CFrame.new(ctx:tp(0, knotY, 0)), Vector3.new(0.45, 0.45, 0.45) * Ease.sub(lift, 0.7, 1))
		ctx:place(knotGlow, CFrame.new(ctx:tp(0, knotY, 0)), Vector3.new(0.65, 0.65, 0.65) * Ease.sub(lift, 0.8, 1))
		ctx:show(knot, vis * Ease.sub(lift, 0.7, 0.8))
		ctx:show(knotGlow, vis * Ease.sub(lift, 0.8, 0.9))
	end
	local function barOverhead(y)
		local _, knotY = dims()
		return ctx:tcf(CFrame.new(0, knotY + (y or 1.6), 0))
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		-- The crossbar sails up over the creature; the strings drop toward the shadow corners.
		local pos = ctx:path(Ease.inOutSine(a), { to = barOverhead().Position, lift = 0.3 })
		local corners = poseBar(CFrame.new(pos) * ctx.T.Rotation, 0.6 + 0.6 * a, 1)
		for i, s in ipairs(strings) do
			local c = corner(i)
			local target = ctx:tp(c.X, 0.05, c.Z)
			local hang = corners[i] - Vector3.new(0, 0.8, 0)
			drawString(s, corners[i], hang:Lerp(target, Ease.sub(a, 0.5, 1)), 0.4 * (1 - Ease.sub(a, 0.5, 1)) + 0.1, 1)
		end
		poseCurtain(0, Ease.sub(a, 0.4, 0.7), 0)
		ctx:setLead(pos)
	end)
	ctx.main:at(P.TOUCH, function()
		if ctx.tier >= 3 then
			for i = 1, 4 do
				pleatStrings[i] = ctx:poly(6, pal.glow, 0.025)
			end
		end
	end)
	local function hold(lift, vis, pleat, tug)
		tilt = ctx.tier >= 2 and 0.15 * (tug or 0) or 0
		local corners = poseBar(barOverhead(1.6 - 0.5 * (tug or 0)), 1.2, vis)
		local R, knotY = dims()
		for i, s in ipairs(strings) do
			-- Strings stay taut to the rising curtain corners.
			local c = corner(i)
			local cy = knotY * 0.5 * lift
			local target = ctx:tp(c.X * (1 - 0.6 * lift), 0.05 + cy, c.Z * (1 - 0.6 * lift))
			drawString(s, corners[i], target, 0.02, vis)
		end
		for i, s in ipairs(pleatStrings) do
			local mids = { Vector3.new(0, 0, -R), Vector3.new(R, 0, 0), Vector3.new(0, 0, R), Vector3.new(-R, 0, 0) }
			local m = mids[i] * (1 - 0.3 * (pleat or 0))
			drawString(s, corners[i], ctx:tp(m.X, knotY * 0.45 * lift, m.Z), 0.02, vis, pleat)
		end
		poseCurtain(lift, vis, pleat)
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		-- A small dip, then the sharp tug.
		local dip = Ease.pulse(Ease.sub(a, 0, 0.25), 0.5) * 0.05
		local lift = Ease.outBack(Ease.sub(a, 0.2, 0.6))
		hold(math.max(lift - dip, 0), 1, ctx.tier >= 3 and Ease.outCubic(Ease.sub(a, 0.65, 1)) or 0, Ease.pulse(Ease.sub(a, 0.15, 0.5), 0.3))
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("drain", ctx:tp(0, ctx.cy, 0), 12, { color = pal.glow, essential = true })
	end)

	ctx:onPending(function(t)
		hold(1, 1, ctx.tier >= 3 and 1 or 0, math.sin(t * 2) * 0.05)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			hold(1, 1, ctx.tier >= 3 and 1 or 0, 0)
			knotGlow.Color = pal.glow:Lerp(Color3.new(1, 1, 1), Ease.pulse(e, 0.4) * 0.5 * ctx.flashScale)
		end)
		tr:at(0.4, function()
			ctx:residual(knot)
		end)
	end)
end

return Spell
