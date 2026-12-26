--[[
	Pale Ferryman (Death)
	Gesture  pull a spectral oar across the body.
	Shape    a narrow strip of dark water rolls forward carrying a small lantern boat.
	Contact  the bow passes behind the pet, the wake lifts into curved sides, and the lantern
	         draws the silhouette aboard.
	Empower  1: a tighter hull. 2: the hull sides rock against the wake.
	         3: a second reflection rows in the opposite direction beneath the surface.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Pale Ferryman", school = "Death", order = 5, duration = 1.9 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local WSEG = ctx:q(16, 12, 8)
	local SIDE = ctx:q(9, 7, 5)

	-- The oar: a shaft and blade sweeping across the body at the focus.
	local oar = ctx:part("Cylinder", X.silver, { material = "glass", transparency = 0.3 })
	local blade = ctx:part("Block", pal.edge, { material = "neon", transparency = 0.2 })
	ctx:motes(6, { color = pal.edge, t0 = 0, t1 = P.FORM, size = Vector3.new(0.07, 0.07, 0.07) })
	ctx.main:span(0, P.RELEASE, function(_, a)
		local pull = Ease.inOutSine(Ease.sub(a, 0.3, 1))
		local cf = ctx:cp(0, 0.6, -0.9)
		local ang = Ease.lerp(-0.9, 0.9, pull)
		local frame = CFrame.new(cf) * ctx.C.Rotation * CFrame.Angles(0, ang, 0) * CFrame.Angles(0.5, 0, 0)
		ctx:place(oar, frame * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(2.2, 0.08, 0.08))
		ctx:place(blade, frame * CFrame.new(0, -1.15, 0), Vector3.new(0.05, 0.5, 0.25))
		ctx:show(oar, Ease.sub(a, 0, 0.2))
		ctx:show(blade, Ease.sub(a, 0, 0.2))
		ctx:setLead(frame.Position)
	end)

	-- The water strip: rolls forward from the caster's feet toward the creature and curves
	-- around behind it (left side), so the boat's bow passes behind the pet.
	local water = ctx:poly(WSEG, X.water, 0.9, { depth = 0.05, material = "glass", transparency = 0.15 })
	local shine = ctx:poly(WSEG, pal.edge, 0.06, { depth = 0.06 })
	local function waterPts(width)
		local from = ctx.launch or ctx.F.Position
		local sL = ctx.T:PointToObjectSpace(Vector3.new(from.X, ctx.ground.Y, from.Z))
		local R = (ctx.r + 0.7) * (ctx.tier >= 1 and 0.92 or 1)
		local ctrl = {
			Vector3.new(sL.X, 0.05, sL.Z),
			Vector3.new(sL.X * 0.5 - R * 0.4, 0.05, sL.Z * 0.5),
			Vector3.new(-R, 0.05, R * 0.3),
			Vector3.new(-R * 0.3, 0.05, -R),
			Vector3.new(R * 0.6, 0.05, -R * 0.7),
		}
		local pts = {}
		for i = 1, WSEG + 1 do
			local p = ctx.spline(ctrl, (i - 1) / WSEG)
			pts[i] = ctx:tp(p.X, p.Y + (width or 0), p.Z)
		end
		return pts
	end
	-- The boat: a small hull (two wedges + a slab) with a lantern on a crooked pole.
	local hull = ctx:part("Block", X.ink, { material = "wood" })
	local bow = ctx:part("Wedge", X.ink, { material = "wood" })
	local pole = ctx:part("Block", X.silver, { material = "smooth" })
	local lantern = ctx:part("Ball", X.lantern, { material = "neon" })
	ctx:light(lantern, X.lantern, 8, 1.2)
	local function poseBoat(pos, dir, s, vis, mirror)
		local m = mirror and -1 or 1
		local cf = ctx.look(pos, dir)
		if mirror then
			cf = cf * CFrame.Angles(0, 0, math.pi)
		end
		ctx:place(hull, cf * CFrame.new(0, 0.1 * s * m, 0.1 * s), Vector3.new(0.5, 0.2, 0.8) * s)
		ctx:place(bow, cf * CFrame.new(0, 0.1 * s * m, -0.5 * s) * CFrame.Angles(0, math.pi, 0), Vector3.new(0.5, 0.2, 0.25) * s)
		ctx:place(pole, cf * CFrame.new(0, 0.45 * s * m, 0.3 * s) * CFrame.Angles(-0.25, 0, 0), Vector3.new(0.04, 0.6, 0.04) * s)
		local lp = cf * CFrame.new(0, 0.8 * s * m, 0.2 * s)
		ctx:place(lantern, lp, Vector3.new(0.18, 0.22, 0.18) * s)
		for _, p in ipairs({ hull, bow, pole, lantern }) do
			ctx:show(p, vis)
		end
		return lp.Position
	end
	local reflection = nil
	local function poseReflection(pos, dir, s, vis)
		if not reflection then
			return
		end
		local cf = ctx.look(pos - Vector3.new(0, 0.12, 0), dir) * CFrame.Angles(0, 0, math.pi)
		ctx:place(reflection.hull, cf * CFrame.new(0, 0.1 * s, 0), Vector3.new(0.5, 0.2, 0.8) * s)
		ctx:place(reflection.lantern, cf * CFrame.new(0, 0.6 * s, 0.2 * s), Vector3.new(0.14, 0.18, 0.14) * s)
		ctx:show(reflection.hull, vis * 0.6)
		ctx:show(reflection.lantern, vis * 0.6)
	end

	ctx.main:at(P.RELEASE, function()
		ctx:show(oar, 0)
		ctx:show(blade, 0)
		if ctx.tier >= 3 then
			reflection = { hull = ctx:part("Block", pal.body, { material = "glass", transparency = 0.5 }), lantern = ctx:part("Ball", pal.edge, { material = "neon", transparency = 0.4 }) }
		end
	end)
	local function along(pts, u)
		local f = math.clamp(u, 0, 1) * WSEG
		local i = math.min(math.floor(f) + 1, WSEG)
		return pts[i]:Lerp(pts[i + 1], f - (i - 1)), (pts[i + 1] - pts[i])
	end
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local pts = waterPts()
		local roll = Ease.outCubic(a)
		water:draw(pts, roll, 1)
		shine:draw(waterPts(0.03), roll * 0.95, 1)
		local pos, dir = along(pts, roll * 0.55)
		poseBoat(pos, dir, 0.9 + 0.3 * a, 1)
		local rp, rd = along(pts, 1 - roll * 0.45)
		poseReflection(rp, -rd, 0.9, 1)
		ctx:setLead(pos)
	end)

	-- Wake sides: curved hull walls lifting either side of the creature.
	local sides = { ctx:poly(SIDE, X.water, 0.12, { depth = 0.1, material = "glass", transparency = 0.2 }), ctx:poly(SIDE, X.water, 0.12, { depth = 0.1, material = "glass", transparency = 0.2 }) }
	local crests = { ctx:poly(SIDE, pal.edge, 0.06), ctx:poly(SIDE, pal.edge, 0.06) }
	local outline = ctx:poly(ctx:q(18, 14, 10), X.lantern, 0.05)
	local function poseHull(lift, vis, rock)
		local R = (ctx.r + 0.5) * (ctx.tier >= 1 and 0.92 or 1)
		local Hh = math.max(ctx.cy * 0.9, 0.7) * lift
		for k, side in ipairs({ -1, 1 }) do
			local tilt = (rock or 0) * side
			local bottom, top = {}, {}
			for i = 1, SIDE + 1 do
				local u = (i - 1) / SIDE
				local z = Ease.lerp(-R * 1.15, R * 0.75, u)
				local bulge = math.sin(u * math.pi)
				local x = side * (R * 0.55 + R * 0.45 * bulge)
				bottom[i] = ctx:tp(x, 0.05, z)
				top[i] = ctx:tp(x + side * (0.25 + tilt) * lift, 0.05 + Hh * (0.75 + 0.25 * (1 - bulge)), z)
			end
			sides[k]:draw(bottom, 1, vis * Ease.sub(lift, 0, 0.1))
			crests[k]:draw(top, lift, vis)
			-- Stretch the side strips vertically up to their crest.
			for i, s in ipairs(sides[k].segs) do
				local mid = (bottom[i] + bottom[i + 1]) / 2
				local tmid = (top[i] + top[i + 1]) / 2
				local len = (bottom[i + 1] - bottom[i]).Magnitude
				ctx:place(s, CFrame.lookAt((mid + tmid) / 2, (mid + tmid) / 2 + (bottom[i + 1] - bottom[i]).Unit, (tmid - mid).Unit), Vector3.new(0.1, math.max((tmid - mid).Magnitude, 0.05), len + 0.05))
			end
		end
	end
	local function drawOutline(f, vis)
		-- A lantern-light outline traced around the creature's silhouette (front plane).
		local cf = ctx:tcf(CFrame.new(0, ctx.cy, ctx.r * 0.3))
		local w, hh = ctx.r * 0.95, ctx.h * 0.55
		outline:drawFn(function(u)
			local a = u * math.pi * 2 - math.pi / 2
			return cf:PointToWorldSpace(Vector3.new(math.cos(a) * w, math.sin(a) * hh, 0))
		end, f, vis)
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		local pts = waterPts()
		water:draw(pts, 1, 1 - Ease.sub(a, 0.5, 1) * 0.6)
		shine:draw(waterPts(0.03), 0.95, 1 - Ease.sub(a, 0.5, 1))
		-- The bow continues behind the pet, then the lantern rises over it.
		local u = 0.55 + 0.25 * Ease.outCubic(Ease.sub(a, 0, 0.6))
		local pos, dir = along(pts, u)
		local lp = poseBoat(pos, dir, 1.2, 1)
		local rock = ctx.tier >= 2 and math.sin(ctx.time * 3) * 0.12 or 0
		poseHull(Ease.outBack(Ease.sub(a, 0.25, 0.75)), 1, rock)
		drawOutline(Ease.sub(a, 0.6, 1), 1)
		local rp, rd = along(pts, 0.55 - 0.2 * a)
		poseReflection(rp, -rd, 1, 1)
		ctx:setLead(lp)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("wisps", ctx:tp(0, ctx.cy, 0), 10, { color = pal.edge, essential = true })
	end)

	local function hold(vis, t)
		local pts = waterPts()
		water:draw(pts, 1, 0.4 * vis)
		local pos, dir = along(pts, 0.8)
		poseBoat(pos + Vector3.new(0, math.sin((t or 0) * 2) * 0.05, 0), dir, 1.2, vis)
		poseHull(1, vis, ctx.tier >= 2 and math.sin(ctx.time * 3) * 0.12 or 0)
		drawOutline(1, vis)
	end
	ctx:onPending(function(t)
		hold(1, t)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			hold(1)
			lantern.Color = X.lantern:Lerp(Color3.new(1, 1, 1), Ease.pulse(e, 0.4) * ctx.flashScale)
		end)
		tr:at(0.4, function()
			ctx:residual(lantern)
		end)
	end)
end

return Spell
