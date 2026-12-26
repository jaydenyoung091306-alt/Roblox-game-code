--[[
	Dumps the simulated effect geometry at fixed moments of a cast to JSON, for
	tests/render_frames.py to draw as contact sheets. This shows silhouettes, timing and
	placement; it is NOT a Roblox render (no lighting, bloom, particles or materials).

	Usage: lune run spell-vfx/tests/capture.luau <outDir> [spellFilter] [empowerBeats] [outcome]
]]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")
local Vector3 = roblox.Vector3

local outDir = process.args[1] or "captures"
local filter = process.args[2]
local beats = tonumber(process.args[3] or "0") or 0
local outcome = process.args[4] or "success"

local SpellVFX = H.load("spell-vfx/src/SpellVFX")
H.install()
fs.writeDir(outDir)

local MOMENTS = {
	{ label = "anticipation", p = 0.10 },
	{ label = "formation", p = 0.30 },
	{ label = "release", p = 0.43 },
	{ label = "travel", p = 0.62 },
	{ label = "touch", p = 0.82 },
	{ label = "contact", p = 0.90 },
	{ label = "settle", p = 1.0 },
	{ label = "resolve", rt = 0.45 },
}

local function shapeOf(d)
	if d:IsA("WedgePart") then
		return "Wedge"
	elseif d:IsA("CornerWedgePart") then
		return "CornerWedge"
	elseif d:IsA("Part") then
		return d.Shape.Name
	end
	return "Block"
end

local function snapshot(cast, caster, pet)
	local parts = {}
	for _, d in ipairs(cast.ctx.folder:GetChildren()) do
		if d:IsA("BasePart") and d.Name ~= "Anchor" and d.Transparency < 0.98 then
			local cf = d.CFrame
			local c = d.Color
			table.insert(parts, {
				cf = { cf:GetComponents() },
				size = { d.Size.X, d.Size.Y, d.Size.Z },
				color = { c.R, c.G, c.B },
				alpha = 1 - d.Transparency,
				shape = shapeOf(d),
			})
		end
	end
	local beams = {}
	for _, b in ipairs(cast.ctx._beams) do
		if (b.vis or 0) > 0.02 then
			local a0, a1 = b.a0.CFrame, b.a1.CFrame
			local p0, p3 = a0.Position, a1.Position
			local p1 = p0 + a0.RightVector * b.beam.CurveSize0
			local p2 = p3 - a1.RightVector * b.beam.CurveSize1
			local c = b.beam.Color.Keypoints[1].Value
			table.insert(beams, {
				p = { { p0.X, p0.Y, p0.Z }, { p1.X, p1.Y, p1.Z }, { p2.X, p2.Y, p2.Z }, { p3.X, p3.Y, p3.Z } },
				w = { b.beam.Width0, b.beam.Width1 },
				color = { c.R, c.G, c.B },
				alpha = b.vis * (1 - b.base),
			})
		end
	end
	local function boxOf(m)
		local cf, size = m:GetBoundingBox()
		return { cf = { cf:GetComponents() }, size = { size.X, size.Y, size.Z } }
	end
	return {
		parts = parts,
		beams = beams,
		pet = boxOf(pet),
		caster = boxOf(caster),
		progress = cast.ctx.progress,
		state = cast.state,
		tier = cast.ctx.tier,
	}
end

local count = 0
for _, s in ipairs(SpellVFX.list()) do
	if filter == nil or filter == "" or string.find(string.lower(s.name), string.lower(filter), 1, true) then
		local caster = H.makeCaster(Vector3.new(-2, 3, 14))
		local pet = H.makePet(Vector3.new(0, 0, 0), Vector3.new(3, 3.2, 3))
		local cast = SpellVFX.cast({ spell = s.name, caster = caster, target = pet, quality = "High", seed = 7, camera = false })
		local frames = {}
		local mi = 1
		local resolveStart = nil
		for _ = 1, 60 * 12 do
			local p = cast.ctx.progress
			for b = 1, beats do
				if p >= 0.05 + b * 0.07 and cast.ctx.beats < b then
					cast:empower(b)
				end
			end
			if cast.state == "pending" then
				cast:resolve(outcome)
			end
			H.step(1 / 60)
			if cast.done or mi > #MOMENTS then
				break
			end
			if cast.state == "resolving" and resolveStart == nil then
				resolveStart = cast.ctx.time
			end
			local m = MOMENTS[mi]
			local hit = (m.p and cast.ctx.progress >= m.p and cast.state == "casting")
				or (m.p == 1.0 and cast.state ~= "casting")
				or (m.rt and resolveStart and cast.ctx.time - resolveStart >= m.rt)
			if hit then
				local snap = snapshot(cast, caster, pet)
				snap.label = m.label
				table.insert(frames, snap)
				mi += 1
			end
		end
		cast:destroy()
		caster:Destroy()
		pet:Destroy()
		local file = string.format("%s/%02d_%s.json", outDir, count + 1, (string.gsub(s.name, "[^%w]", "")))
		fs.writeFile(file, serde.encode("json", { name = s.name, school = s.school, beats = beats, outcome = outcome, frames = frames }))
		count += 1
	end
end
print(string.format("captured %d spells to %s", count, outDir))
