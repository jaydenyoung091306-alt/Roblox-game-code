--[[
	Composite shapes shared by several spells. Each returns an object with pose() and parts.
]]
local Shapes = {}

--[[
	A crystal: a rectangular body with a ridged, pointed cap (two wedges back to back), and an
	optional translucent inner face so opaque and glass facets alternate.
	pose(baseCf, height, width, vis, capTilt): baseCf is the bottom center, growing along its
	UpVector. capTilt leans the cap (radians) for slanted tips that lock together.
]]
function Shapes.crystal(ctx, color, opts)
	opts = opts or {}
	local obj = {
		body = ctx:part("Block", color, { material = opts.material or "ice", transparency = opts.transparency or 0.1 }),
		capA = ctx:part("Wedge", opts.capColor or color, { material = opts.material or "ice", transparency = opts.transparency or 0.1 }),
		capB = ctx:part("Wedge", opts.capColor or color, { material = opts.material or "ice", transparency = opts.transparency or 0.1 }),
		face = opts.face ~= false and ctx:part("Block", opts.faceColor or ctx.pal.glow, { material = "glass", transparency = 0.45 }) or nil,
		edge = opts.edge and ctx:part("Block", ctx.pal.edge, { material = "neon", transparency = 0.1 }) or nil,
	}
	obj.parts = { obj.body, obj.capA, obj.capB }
	if obj.face then
		table.insert(obj.parts, obj.face)
	end
	if obj.edge then
		table.insert(obj.parts, obj.edge)
	end
	function obj:pose(baseCf, height, width, vis, capTilt)
		height = math.max(height, 0.05)
		width = math.max(width, 0.05)
		local capH = math.min(width * 1.1, height * 0.6)
		local bodyH = math.max(height - capH, 0.03)
		ctx:place(self.body, baseCf * CFrame.new(0, bodyH / 2, 0), Vector3.new(width, bodyH, width))
		local capBase = baseCf * CFrame.new(0, bodyH, 0) * CFrame.Angles(capTilt or 0, 0, 0)
		-- Two wedges whose tall faces meet in the middle make a ridged point.
		ctx:place(self.capA, capBase * CFrame.new(0, capH / 2, -width / 4), Vector3.new(width, capH, width / 2))
		ctx:place(self.capB, capBase * CFrame.new(0, capH / 2, width / 4) * CFrame.Angles(0, math.pi, 0), Vector3.new(width, capH, width / 2))
		ctx:show(self.body, vis)
		ctx:show(self.capA, vis)
		ctx:show(self.capB, vis)
		if self.face then
			ctx:place(self.face, baseCf * CFrame.new(width * 0.18, bodyH * 0.5, width * 0.18) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(width * 0.9, bodyH * 0.92, 0.05))
			ctx:show(self.face, vis)
		end
		if self.edge then
			ctx:place(self.edge, baseCf * CFrame.new(width / 2, bodyH / 2, width / 2), Vector3.new(0.06, bodyH, 0.06))
			ctx:show(self.edge, vis)
		end
	end
	function obj:hide()
		for _, p in ipairs(self.parts) do
			ctx:show(p, 0)
		end
	end
	return obj
end

-- Points of a regular polygon (n sides) in the XZ plane of cf, starting at angle a0.
function Shapes.polygon(cf, radius, n, a0)
	local pts = {}
	for i = 0, n do
		local a = (a0 or 0) + i / n * math.pi * 2
		pts[i + 1] = cf:PointToWorldSpace(Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius))
	end
	return pts
end

return Shapes
