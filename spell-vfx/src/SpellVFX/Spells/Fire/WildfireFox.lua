--[[
	Wildfire Fox (Fire)
	Gesture  a curled flame unwinds from the caster's shoulder into a lean fox.
	Shape    a running fox of flame on a low, hooked path.
	Contact  it plants its forepaws and skids around the creature; the sweeping tail finishes a
	         burning enclosure while the ears stay visible.
	Empower  1: tighter circle. 2: an inner ring turns against the tail.
	         3: the tail splits into three staggered brushstrokes.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Wildfire Fox", school = "Fire", order = 4, duration = 1.8 }

function Spell.build(ctx)
	local P, pal = ctx.P, ctx.pal

	-- The curl at the shoulder (a tightening spiral).
	local curl = ctx:poly(ctx:q(14, 10, 8), pal.body, 0.16)

	-- Fox rig: body, chest, head, snout, two ears, four legs, a tail polyline.
	local body = ctx:part("Block", pal.body, { material = "neon" })
	local chest = ctx:part("Block", pal.glow, { material = "neon" })
	local head = ctx:part("Block", pal.body, { material = "neon" })
	local snout = ctx:part("Wedge", pal.glow, { material = "neon" })
	local earL = ctx:part("Wedge", pal.edge, { material = "neon" })
	local earR = ctx:part("Wedge", pal.edge, { material = "neon" })
	local legs = ctx:parts(4, "Block", pal.body, { material = "neon" })
	local tail = ctx:poly(6, pal.glow, 0.32)
	local foxParts = { body, chest, head, snout, earL, earR, legs[1], legs[2], legs[3], legs[4] }
	local trail = ctx:trail(body, pal.body, 0.6, 0.25, { enabled = false })

	local tailHistory = {}
	local function poseFox(cf, scale, gait, vis, lean)
		local s = scale
		lean = lean or 0
		local bob = math.abs(math.sin(gait)) * 0.12 * s
		local root = cf * CFrame.new(0, 0.55 * s + bob, 0) * CFrame.Angles(0, 0, lean)
		ctx:place(body, root, Vector3.new(0.42, 0.38, 1.3) * s)
		ctx:place(chest, root * CFrame.new(0, -0.02 * s, -0.55 * s), Vector3.new(0.46, 0.46, 0.4) * s)
		local h = root * CFrame.new(0, 0.32 * s, -0.85 * s) * CFrame.Angles(-0.1, 0, 0)
		ctx:place(head, h, Vector3.new(0.4, 0.34, 0.42) * s)
		ctx:place(snout, h * CFrame.new(0, -0.06 * s, -0.36 * s) * CFrame.Angles(0, math.pi, 0), Vector3.new(0.22, 0.18, 0.34) * s)
		ctx:place(earL, h * CFrame.new(-0.13 * s, 0.3 * s, 0.05 * s), Vector3.new(0.1, 0.3, 0.16) * s)
		ctx:place(earR, h * CFrame.new(0.13 * s, 0.3 * s, 0.05 * s), Vector3.new(0.1, 0.3, 0.16) * s)
		for i, leg in ipairs(legs) do
			local front = i <= 2
			local side = (i % 2 == 0) and 1 or -1
			local phase = gait + (front and 0 or math.pi) + (side > 0 and 0.4 or 0)
			local swing = math.sin(phase) * 0.7
			local hip = root * CFrame.new(side * 0.16 * s, -0.12 * s, (front and -0.45 or 0.45) * s) * CFrame.Angles(swing, 0, 0)
			ctx:place(leg, hip * CFrame.new(0, -0.25 * s, 0), Vector3.new(0.12, 0.5, 0.12) * s)
		end
		for _, p in ipairs(foxParts) do
			ctx:show(p, vis)
		end
		-- Tail follows the body's recent path (overlap), with a flick.
		local base = root:PointToWorldSpace(Vector3.new(0, 0.1 * s, 0.65 * s))
		table.insert(tailHistory, 1, base)
		if #tailHistory > 12 then
			table.remove(tailHistory)
		end
		local pts = {}
		for i = 1, 6 do
			local hp = tailHistory[math.min(#tailHistory, 1 + (i - 1) * 2)]
			local rest = root:PointToWorldSpace(Vector3.new(math.sin(gait * 0.5 + i) * 0.1 * s, (0.1 + 0.12 * i) * s, (0.65 + 0.28 * i) * s))
			pts[i] = rest:Lerp(hp, 0.5)
		end
		tail:draw(pts, 1, vis, function(u)
			return (0.34 * (1 - u) + 0.1) * s
		end)
		return root
	end

	-- 0 - 0.35: the curl unwinds at the shoulder and becomes the fox.
	ctx.main:span(0, P.FORM + 0.08, function(_, a)
		local c = ctx.C * CFrame.new(1.0, 1.6, 0.3)
		local unwind = Ease.sub(a, 0.55, 1)
		curl:drawFn(function(u)
			local ang = u * (5 - 4 * unwind)
			local rad = 0.15 + 0.35 * u
			return c:PointToWorldSpace(Vector3.new(math.cos(ang) * rad, math.sin(ang) * rad + unwind * u, -u * unwind))
		end, Ease.sub(a, 0, 0.6), 1 - unwind)
	end)
	ctx.main:span(P.FORM, P.RELEASE, function(_, a)
		local c = ctx.C * CFrame.new(1.2, 1.4 - 0.4 * a, -0.4 - 0.4 * a)
		local cf = CFrame.new(c.Position) * ctx.F.Rotation
		poseFox(cf * CFrame.new(0, -0.55 * 0.7, 0), 0.7, a * 6, Ease.sub(a, 0, 0.4), 0)
		ctx:setLead(cf.Position)
	end)

	-- Travel: low and fast on a hooked path to the creature's right.
	local orbitR = function()
		return (ctx.r + 0.8) * (ctx.tier >= 1 and 0.88 or 1)
	end
	local entry = function()
		return ctx:tp(orbitR(), 0, ctx.r * 0.4)
	end
	ctx.main:at(P.RELEASE, function()
		trail.Enabled = true
		curl:hide()
	end)
	local gait = 0
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a, dt)
		gait = a * 26
		local from = ctx.launch or ctx.F.Position
		local ground = Vector3.new(from.X, ctx.ground.Y, from.Z)
		local pos, tan = ctx:path(a, { from = ground, to = entry(), lift = 0, side = -2.5 })
		pos = Vector3.new(pos.X, ctx.ground.Y + 0.05, pos.Z)
		local flat = Vector3.new(tan.X, 0, tan.Z)
		local s = Ease.lerp(0.7, math.clamp(ctx.r * 0.55, 0.9, 2.4), Ease.outCubic(a))
		poseFox(ctx.look(pos, flat), s, gait, 1, -0.1)
		ctx:setLead(pos)
	end)

	-- Skid: plant the forepaws and sweep around the back of the creature.
	local rings = {}
	ctx.main:at(P.TOUCH, function()
		ctx:burst("dust", entry(), 10, { color = pal.dark })
		local count = ctx.tier >= 3 and 3 or 1
		for i = 1, count do
			table.insert(rings, { poly = ctx:poly(ctx:q(22, 16, 12), i == 1 and pal.body or pal.glow, 0.3), delay = (i - 1) * 0.12, y = (i - 1) * 0.35 })
		end
		if ctx.tier >= 2 then
			table.insert(rings, { poly = ctx:poly(ctx:q(16, 12, 10), pal.glow, 0.16), delay = 0.2, y = 0.2, inner = true })
		end
	end)
	local START = -0.35 -- radians: the fox enters on the front-right
	local function ringPoints(ring, cover, flick)
		local R = ring.inner and orbitR() * 0.7 or orbitR()
		local dir = ring.inner and -1 or 1
		local pts = {}
		local n = #ring.poly.segs + 1
		for i = 1, n do
			local u = (i - 1) / (n - 1)
			local ang = START + dir * u * math.pi * 2 * cover
			local flame = 0.35 + 0.25 * math.sin(ctx.time * 10 + i) * flick
			pts[i] = ctx:tp(math.cos(ang) * R, ring.y + flame, math.sin(ang) * R)
		end
		return pts
	end
	local function drawRings(sweep, vis, flick)
		for _, ring in ipairs(rings) do
			local cover = Ease.sub(sweep, ring.delay, 1)
			ring.poly:draw(ringPoints(ring, 1, flick), cover, vis, function()
				return 0.3 + 0.1 * flick
			end)
		end
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(e, a)
		gait += 0.25
		local ang = START + e * math.pi * 2 * 0.92
		local R = orbitR()
		local pos = ctx:tp(math.cos(ang) * R, 0.05, math.sin(ang) * R)
		local tangent = ctx.T:VectorToWorldSpace(Vector3.new(-math.sin(ang), 0, math.cos(ang)))
		local brake = Ease.sub(a, 0, 0.3) -- the forepaws plant at the touch
		local s = math.clamp(ctx.r * 0.55, 0.9, 2.4)
		poseFox(ctx.look(pos, tangent), s, gait * (1 - 0.6 * brake), 1, -0.35)
		drawRings(e, 1, 1)
		ctx:setLead(pos)
	end, "inOutSine")
	ctx.main:at(P.CONTACT, function()
		ctx:burst("embers", ctx:tp(0, 0.4, 0), 14, { color = pal.glow, essential = true })
	end)

	ctx:onPending(function()
		drawRings(1, 1, 1)
	end)

	ctx:onSuccess(function(tr)
		local ember = ctx:part("Ball", pal.edge, { material = "neon" })
		tr:span(0, 0.45, function(e)
			-- The fox curls up beside the ring and sinks into it; its tail tip survives.
			local s = math.clamp(ctx.r * 0.55, 0.9, 2.4) * (1 - 0.6 * e)
			local ang = START + math.pi * 2 * 0.92
			local pos = ctx:tp(math.cos(ang) * orbitR(), 0.05 - e * 0.4, math.sin(ang) * orbitR())
			poseFox(ctx.look(pos, ctx.T.LookVector), s, 0, 1 - e, 0)
			drawRings(1, 1, 1 - e)
			ctx:place(ember, CFrame.new(ctx:tp(0, ctx.cy + ctx.h * 0.5 + 0.6, 0)), Vector3.new(0.3, 0.3, 0.3))
			ctx:show(ember, Ease.sub(e, 0.5, 1))
		end, "inOutSine")
		tr:at(0.45, function()
			ctx:residual(ember)
		end)
	end)
end

return Spell
