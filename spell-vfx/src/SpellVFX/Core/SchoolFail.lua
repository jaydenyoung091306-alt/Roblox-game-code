--[[
	School-specific breakup for a failed catch. Each spell passes the pieces of its closure and
	the point where the break starts; spells add their own signature beat on top.

	Fire    fuel gutters out (colour drops to the dark midtone) and embers fall away.
	Nature  tendrils loosen and the pieces ride the escaping wind.
	Ice     a fault travels through the structure, then pieces slide apart.
	Death   the shadow slips its binding and wisps drain downward.
	Star    the alignment misses and the points drift back into the sky.
]]
local Ease = require(script.Parent.Ease)

local SchoolFail = {}

local function snapshot(ctx, parts)
	local list = {}
	for _, p in ipairs(parts) do
		if ctx:visOf(p) > 0.01 then
			table.insert(list, {
				p = p,
				cf = p.CFrame,
				size = p.Size,
				vis = ctx:visOf(p),
				color = p.Color,
				seed = ctx.rng:NextNumber(0, 1),
			})
		end
	end
	return list
end

function SchoolFail.run(ctx, track, parts, origin, duration, delay)
	duration = duration or 0.75
	delay = delay or 0
	local school = ctx.school
	local pal = ctx.pal
	local items
	local T = ctx.T
	local right = T.RightVector
	local up = Vector3.new(0, 1, 0)

	track:at(delay, function()
		items = snapshot(ctx, parts)
		origin = origin or ctx.center
		if school == "Fire" then
			ctx:burst("embers", origin, 14, { color = pal.glow, accel = Vector3.new(0, -14, 0), essential = true })
			ctx:burst("ash", origin, 8, { color = pal.dark })
		elseif school == "Nature" then
			ctx:burst("petals", origin, 12, { color = pal.body, dir = right + up * 0.6, essential = true })
			ctx:burst("pollen", origin, 10, { color = pal.glow })
		elseif school == "Ice" then
			ctx:burst("shards", origin, 12, { color = pal.edge, essential = true })
			ctx:burst("powder", origin, 8, { color = pal.glow })
		elseif school == "Death" then
			ctx:burst("drain", origin, 14, { color = pal.edge, essential = true })
		else
			ctx:burst("pins", origin, 14, { color = pal.glow, accel = Vector3.new(0, 5, 0), essential = true })
		end
	end)

	track:span(delay, delay + duration, function(_, a)
		if items == nil then
			return
		end
		for _, it in ipairs(items) do
			local p = it.p
			local away = it.cf.Position - origin
			if away.Magnitude < 1e-3 then
				away = up
			end
			away = away.Unit
			local fade = it.vis * (1 - Ease.sub(a, 0.35 + it.seed * 0.2, 1))
			if school == "Fire" then
				-- Gutter: cool to the dark midtone first, then drop with weight.
				local cool = Ease.sub(a, 0, 0.35)
				p.Color = it.color:Lerp(pal.dark, cool)
				local fall = Ease.inQuad(Ease.sub(a, 0.2 + it.seed * 0.15, 1))
				local pos = it.cf.Position + away * 0.6 * fall - up * 4 * fall
				ctx:place(p, CFrame.new(pos) * it.cf.Rotation * CFrame.Angles(fall * 2 * it.seed, 0, fall), it.size * (1 - 0.4 * fall))
			elseif school == "Nature" then
				-- Loosen, then ride the wind to the caster's right and upward.
				local w = Ease.inOutSine(Ease.sub(a, it.seed * 0.25, 1))
				local pos = it.cf.Position + (right * 5 + up * 2.2 + away * 1.2) * w
				ctx:place(p, CFrame.new(pos) * it.cf.Rotation * CFrame.Angles(w * 3 * (it.seed - 0.5), w * 4, w * 2), it.size)
			elseif school == "Ice" then
				-- Fault travels outward by distance from the origin, then pieces slide apart.
				local reach = (it.cf.Position - origin).Magnitude
				local crackAt = math.clamp(reach / 12, 0, 0.3)
				local flash = Ease.pulse(Ease.sub(a, crackAt, crackAt + 0.12), 0.3)
				p.Color = it.color:Lerp(pal.edge, flash)
				local slide = Ease.inQuad(Ease.sub(a, crackAt + 0.1, 1))
				local flatAway = Vector3.new(away.X, 0, away.Z)
				if flatAway.Magnitude < 1e-3 then
					flatAway = right
				end
				local pos = it.cf.Position + flatAway.Unit * 2.4 * slide - up * 1.6 * slide * slide
				ctx:place(p, CFrame.new(pos) * it.cf.Rotation * CFrame.Angles(0, 0, slide * 0.4 * (it.seed - 0.5)), it.size)
			elseif school == "Death" then
				-- Slip the binding: sink and thin out downward.
				local sink = Ease.inOutSine(Ease.sub(a, it.seed * 0.2, 1))
				local pos = it.cf.Position - up * 2.5 * sink + away * 0.4 * sink
				local s = it.size
				ctx:place(p, CFrame.new(pos) * it.cf.Rotation, Vector3.new(s.X * (1 - 0.7 * sink), s.Y * (1 + 0.5 * sink), s.Z * (1 - 0.7 * sink)))
			else
				-- Miss the alignment: a small sideways slip, then drift up into the sky.
				local slip = Ease.outCubic(Ease.sub(a, 0, 0.2))
				local drift = Ease.inQuad(Ease.sub(a, 0.15 + it.seed * 0.2, 1))
				local pos = it.cf.Position + right * 0.5 * slip * (it.seed - 0.5) * 2 + (away * 2 + up * 6) * drift
				ctx:place(p, CFrame.new(pos) * it.cf.Rotation, it.size * (1 - 0.5 * drift))
			end
			ctx:show(p, fade)
		end
	end)
end

return SchoolFail
