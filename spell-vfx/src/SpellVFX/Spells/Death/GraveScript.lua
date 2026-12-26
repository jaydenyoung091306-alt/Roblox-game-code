--[[
	Grave Script (Death)
	Gesture  write a hooked character in the air.
	Shape    the ink crawls over the ground, then rises behind the target as a narrow vertical
	         scroll.
	Contact  its top and bottom curl inward until a wax-like seal closes the gap.
	Empower  1: a narrower scroll. 2: the curls overlap further.
	         3: a second line of ghost writing appears in the wake of the first.
]]
local Ease = require(script.Parent.Parent.Parent.Core.Ease)

local Spell = { name = "Grave Script", school = "Death", order = 2, duration = 1.8 }

function Spell.build(ctx)
	local P, pal, X = ctx.P, ctx.pal, ctx.X
	local GSEG = ctx:q(14, 10, 8)
	local CURL = ctx:q(10, 8, 6)

	-- The hooked glyph: a stroke down, a hook, a crossbar, written in the air at the focus.
	local glyph = ctx:poly(GSEG, X.ink, 0.09, { material = "smooth" })
	local glyphGlow = ctx:poly(GSEG, pal.glow, 0.03)
	local cross = ctx:poly(3, X.ink, 0.08, { material = "smooth" })
	local function glyphCtrl(cf, s)
		return {
			cf:PointToWorldSpace(Vector3.new(0.05, 0.55, 0) * s),
			cf:PointToWorldSpace(Vector3.new(0, 0.2, 0) * s),
			cf:PointToWorldSpace(Vector3.new(-0.05, -0.2, 0) * s),
			cf:PointToWorldSpace(Vector3.new(0.12, -0.42, 0) * s),
			cf:PointToWorldSpace(Vector3.new(0.3, -0.3, 0) * s),
			cf:PointToWorldSpace(Vector3.new(0.28, -0.12, 0) * s),
		}
	end
	local function glyphPts(cf, s)
		local ctrl = glyphCtrl(cf, s)
		local pts = {}
		for i = 1, GSEG + 1 do
			pts[i] = ctx.spline(ctrl, (i - 1) / GSEG)
		end
		return pts
	end
	ctx:motes(6, { color = pal.glow, t0 = 0, t1 = P.FORM, size = Vector3.new(0.06, 0.06, 0.06) })
	ctx.main:span(0.05, P.RELEASE, function(_, a)
		local cf = ctx:fcf(CFrame.new(0, 0.3, -0.3)) * CFrame.Angles(0, math.pi, 0)
		local w = Ease.inOutSine(Ease.sub(a, 0, 0.75))
		local pts = glyphPts(cf, 1)
		glyph:draw(pts, w, 1)
		glyphGlow:draw(pts, w, 0.8)
		cross:draw({ cf:PointToWorldSpace(Vector3.new(-0.22, 0.25, 0)), cf:PointToWorldSpace(Vector3.new(0, 0.3, 0)), cf:PointToWorldSpace(Vector3.new(0.22, 0.27, 0)) }, Ease.sub(a, 0.75, 0.95), 1)
		ctx:setLead(pts[math.max(1, math.floor(w * GSEG) + 1)])
	end)

	-- Ink line crawling over the ground from the caster to behind the creature.
	local crawl = ctx:poly(ctx:q(16, 12, 8), X.ink, 0.22, { depth = 0.03, material = "smooth" })
	local crawlGlow = ctx:poly(ctx:q(16, 12, 8), pal.glow, 0.05, { depth = 0.04 })
	local ghost = nil
	local function crawlPts(offset)
		local from = ctx.launch or ctx.F.Position
		local start = Vector3.new(from.X, ctx.ground.Y + 0.04, from.Z)
		local sL = ctx.T:PointToObjectSpace(start)
		local behind = Vector3.new(0, 0.04, -ctx.r - 0.5)
		local side = (ctx.r + 0.9) * (offset or 1)
		local ctrl = {
			Vector3.new(sL.X, 0.04, sL.Z),
			Vector3.new(sL.X * 0.4 + side * 0.4, 0.04, sL.Z * 0.5),
			Vector3.new(side, 0.04, 0),
			behind,
		}
		local pts = {}
		local n = #crawl.segs + 1
		for i = 1, n do
			local p = ctx.spline(ctrl, (i - 1) / (n - 1))
			-- A calligraphic wobble along the crawl.
			p += Vector3.new(math.sin(i * 1.3) * 0.08, 0, 0)
			pts[i] = ctx:tp(p.X, p.Y, p.Z)
		end
		return pts
	end
	ctx.main:at(P.RELEASE, function()
		glyph:hide()
		glyphGlow:hide()
		cross:hide()
		ctx:burst("ash", ctx.launch or ctx.F.Position, 6, { color = X.ink })
		if ctx.tier >= 3 then
			ghost = ctx:poly(ctx:q(16, 12, 8), pal.glow, 0.08, { depth = 0.03, transparency = 0.4 })
		end
	end)
	ctx.main:span(P.RELEASE, P.TOUCH, function(_, a)
		local pts = crawlPts(1)
		crawl:draw(pts, a, 1)
		crawlGlow:draw(pts, a, 1)
		if ghost then
			ghost:draw(crawlPts(-1), Ease.sub(a, 0.2, 1), 1)
		end
		ctx:setLead(pts[math.max(1, math.floor(a * #crawl.segs) + 1)])
	end, "inOutSine")

	-- The scroll: a narrow vertical sheet behind the creature with ink rows, plus two curls
	-- (top and bottom) that roll forward toward the creature, and the seal.
	local sheet = ctx:part("Block", X.moth, { material = "smooth", transparency = 0.1 })
	local rows = ctx:parts(ctx:q(6, 4, 3), "Block", X.ink, { material = "smooth" })
	local topCurl = ctx:poly(CURL, X.moth, 0.12, { depth = 0.5, material = "smooth" })
	local botCurl = ctx:poly(CURL, X.moth, 0.12, { depth = 0.5, material = "smooth" })
	local tie = ctx:poly(4, pal.body, 0.05)
	local seal = ctx:part("Cylinder", pal.body, { material = "smooth" })
	local sealMark = ctx:part("Block", pal.glow, { material = "neon" })
	local function dims()
		local W = math.max(ctx.r * (ctx.tier >= 1 and 0.6 or 0.75), 0.8)
		local Hh = math.max(ctx.cy + ctx.h * 0.55 + 1.4, 2.4)
		local z = -ctx.r - 0.5
		return W, Hh, z
	end
	-- curl: 0..1 how far each end has rolled forward (an arc in the YZ plane).
	local function curlPts(fromY, dirY, curl, z)
		local over = ctx.tier >= 2 and 1.15 or 1
		local R = (ctx.r * 0.9 + 0.4)
		local pts = {}
		for i = 1, CURL + 1 do
			local u = (i - 1) / CURL
			local th = u * curl * math.pi * 0.62 * over
			-- Rolls forward (+Z) and inward (toward the creature's middle).
			local y = fromY + dirY * math.sin(th) * R * 0.5
			local zz = z + (1 - math.cos(th)) * R * 1.1
			pts[i] = ctx:tp(0, y, zz)
		end
		return pts
	end
	local function poseScroll(rise, curl, vis)
		local W, Hh, z = dims()
		local h = Hh * rise
		ctx:place(sheet, ctx:tcf(CFrame.new(0, h / 2, z)), Vector3.new(W, math.max(h, 0.05), 0.06))
		ctx:show(sheet, vis * Ease.sub(rise, 0, 0.1))
		for i, row in ipairs(rows) do
			local y = h * (i / (#rows + 1))
			local len = W * (0.4 + 0.4 * ((i * 3) % 4) / 3)
			ctx:place(row, ctx:tcf(CFrame.new(-W * 0.05, y, z + 0.05)), Vector3.new(len, 0.06, 0.03))
			ctx:show(row, vis * Ease.sub(rise, i / (#rows + 1), i / (#rows + 1) + 0.15))
		end
		local tp = curlPts(h, 1, curl, z)
		local bp = curlPts(0.06, 1, curl * 0.6, z)
		topCurl:draw(tp, Ease.sub(rise, 0.9, 1), vis, function()
			return 0.12
		end)
		botCurl:draw(bp, Ease.sub(rise, 0.9, 1), vis)
		-- Widen the curl strips to the scroll width.
		for _, s in ipairs(topCurl.segs) do
			s.Size = Vector3.new(W, s.Size.Y, s.Size.Z)
		end
		for _, s in ipairs(botCurl.segs) do
			s.Size = Vector3.new(W, s.Size.Y, s.Size.Z)
		end
		return tp[#tp], bp[#bp], W
	end
	ctx.main:span(P.TOUCH, P.SETTLE, function(_, a)
		crawl:draw(crawlPts(1), 1, 1 - Ease.sub(a, 0, 0.5))
		crawlGlow:draw(crawlPts(1), 1, 1 - Ease.sub(a, 0, 0.5))
		if ghost then
			ghost:draw(crawlPts(-1), 1, 1 - Ease.sub(a, 0.2, 0.6))
		end
		local rise = Ease.outBack(Ease.sub(a, 0, 0.45))
		local curl = Ease.inOutCubic(Ease.sub(a, 0.4, 1))
		local tEnd, bEnd, W = poseScroll(rise, curl, 1)
		-- The tie hangs at the side of the curls (keeping the face clear) with the seal on it.
		local sx = math.max(W * 0.5, ctx.r) + 0.3
		local t0 = tEnd + ctx.T.RightVector * sx
		local b0 = bEnd + ctx.T.RightVector * sx
		local close = Ease.sub(a, 0.75, 1)
		tie:draw({ t0, t0:Lerp(b0, 0.33), t0:Lerp(b0, 0.66), b0 }, close, 1)
		local mid = t0:Lerp(b0, 0.5)
		ctx:place(seal, CFrame.new(mid) * ctx.T.Rotation * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(0.12, 0.5, 0.5) * Ease.outBack(Ease.sub(a, 0.85, 1)))
		ctx:show(seal, Ease.sub(a, 0.85, 0.9))
		ctx:setLead(mid)
	end)
	ctx.main:at(P.CONTACT, function()
		ctx:burst("ash", ctx:tp(0, ctx.cy, -ctx.r), 10, { color = X.ink, essential = true })
	end)

	local function hold(vis)
		local tEnd, bEnd, W = poseScroll(1, 1, vis)
		local sx = math.max(W * 0.5, ctx.r) + 0.3
		local t0, b0 = tEnd + ctx.T.RightVector * sx, bEnd + ctx.T.RightVector * sx
		tie:draw({ t0, t0:Lerp(b0, 0.33), t0:Lerp(b0, 0.66), b0 }, 1, vis)
		return t0:Lerp(b0, 0.5)
	end
	ctx:onPending(function()
		hold(1)
	end)
	ctx:onSuccess(function(tr)
		tr:span(0, 0.45, function(e)
			local mid = hold(1)
			local cf = CFrame.new(mid) * ctx.T.Rotation * CFrame.Angles(0, math.pi / 2, 0)
			ctx:place(seal, cf, Vector3.new(0.12, 0.5, 0.5) * (1 + 0.2 * Ease.pulse(e, 0.3)))
			ctx:place(sealMark, cf * CFrame.new(0.07, 0, 0), Vector3.new(0.02, 0.28, 0.06) * Ease.outBack(e))
			ctx:show(sealMark, e)
		end)
		tr:at(0.4, function()
			ctx:residual(seal)
		end)
	end)
end

return Spell
