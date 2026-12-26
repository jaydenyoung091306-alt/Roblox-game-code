--[[
	Building blocks shared by all 35 spells. These are methods on the effect context (ctx), so a
	spell reads like a storyboard:

		local coal = ctx:part("Block", pal.body, { material = Enum.Material.Neon })
		ctx.main:span(P.FORM, P.HOLD, function(e)
			ctx:place(coal, ctx:fcf(CFrame.new(0, 0, -0.4 * e)), Vector3.one * 0.4)
			ctx:show(coal, e)
		end)

	Everything created here is owned by the cast and removed by its cleanup.
	Only built-in engine textures (rbxasset://) are used; no uploaded asset IDs.
]]
local Pool = require(script.Parent.Pool)
local Placement = require(script.Parent.Placement)
local Quality = require(script.Parent.Quality)
local Ease = require(script.Parent.Ease)

local Kit = {}

local TEX = {
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}
Kit.TEX = TEX

local V0 = Vector3.new(0, 0, 0)
local UP = Vector3.new(0, 1, 0)

------------------------------------------------------------------------------------------
-- Spaces
------------------------------------------------------------------------------------------

-- World point in target space (origin = ground under creature, +Z faces the caster).
function Kit:tp(x, y, z)
	return self.T:PointToWorldSpace(Vector3.new(x, y, z))
end

function Kit:tcf(cf)
	return self.T * cf
end

-- World point in focus space (origin = wand tip, -Z points at the creature).
function Kit:fp(x, y, z)
	return self.F:PointToWorldSpace(Vector3.new(x, y, z))
end

function Kit:fcf(cf)
	return self.F * cf
end

-- World point in caster space (origin = HumanoidRootPart).
function Kit:cp(x, y, z)
	return self.C:PointToWorldSpace(Vector3.new(x, y, z))
end

-- The creature's visual center in target space.
function Kit:centerLocal()
	return Vector3.new(0, self.cy, 0)
end

function Kit:q(high, medium, low)
	if self.quality == "High" then
		return high
	elseif self.quality == "Medium" then
		return medium == nil and high or medium
	end
	if low ~= nil then
		return low
	end
	return medium == nil and high or medium
end

Kit.look = Placement.safeLook

------------------------------------------------------------------------------------------
-- Parts
------------------------------------------------------------------------------------------

local MATERIAL = {
	neon = Enum.Material.Neon,
	glass = Enum.Material.Glass,
	ice = Enum.Material.Ice,
	smooth = Enum.Material.SmoothPlastic,
	wood = Enum.Material.Wood,
	slate = Enum.Material.Slate,
	basalt = Enum.Material.Basalt,
	lava = Enum.Material.CrackedLava,
	brick = Enum.Material.Brick,
	grass = Enum.Material.LeafyGrass,
	foil = Enum.Material.Foil,
	field = Enum.Material.ForceField,
	metal = Enum.Material.Metal,
}
Kit.MATERIAL = MATERIAL

--[[
	shape: "Block" | "Ball" | "Cylinder" | "Wedge" | "CornerWedge"
	opts.material: Enum.Material or a key of MATERIAL (default "smooth")
	opts.transparency: resting transparency when fully shown (default 0)
	Parts start hidden; reveal them with ctx:show(part, 0..1).
]]
function Kit:part(shape, color, opts)
	opts = opts or {}
	local p = Pool.acquire(shape or "Block")
	local mat = opts.material or "smooth"
	if type(mat) == "string" then
		mat = MATERIAL[mat]
	end
	p.Material = mat
	p.Color = color
	p.Reflectance = opts.reflectance or 0
	p.Size = opts.size or Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(0, -10000, 0)
	p.Transparency = 1
	p.Name = opts.name or "VFX"
	p.Parent = self.folder
	self._base[p] = opts.transparency or 0
	self._partColor[p] = color
	table.insert(self._parts, p)
	return p
end

-- Several identical parts at once.
function Kit:parts(n, shape, color, opts)
	local list = table.create(n)
	for i = 1, n do
		list[i] = self:part(shape, color, opts)
	end
	return list
end

-- Visibility 0 (hidden) .. 1 (fully shown at its resting transparency).
function Kit:show(p, vis)
	local base = self._base[p] or 0
	if vis <= 0.001 then
		p.Transparency = 1
	else
		if vis > 1 then
			vis = 1
		end
		p.Transparency = 1 - vis * (1 - base)
	end
	self._vis[p] = vis
end

function Kit:visOf(p)
	return self._vis[p] or 0
end

function Kit:showAll(list, vis)
	for _, p in ipairs(list) do
		self:show(p, vis)
	end
end

function Kit:tint(p, color)
	p.Color = color
end

function Kit:place(p, cf, size)
	if size then
		p.Size = Vector3.new(math.max(size.X, 0.02), math.max(size.Y, 0.02), math.max(size.Z, 0.02))
	end
	p.CFrame = cf
end

-- Stretches a block between two points (linework, branches, strings, lightning).
function Kit:seg(p, a, b, thick, depth)
	local d = b - a
	local len = d.Magnitude
	thick = math.max(thick or 0.1, 0.02)
	depth = math.max(depth or thick, 0.02)
	if len < 1e-3 then
		p.Size = Vector3.new(thick, depth, 0.02)
		p.CFrame = CFrame.new(a)
		return
	end
	p.Size = Vector3.new(thick, depth, len)
	p.CFrame = Placement.safeLook((a + b) / 2, d)
end

------------------------------------------------------------------------------------------
-- Poly: linework drawn in order
------------------------------------------------------------------------------------------

local Poly = {}
Poly.__index = Poly

--[[
	A polyline of (n - 1) segments. draw(points, coverage, vis, thickFn) draws the first
	`coverage` fraction of its length, so shapes are visibly "written" into the air.
	thickFn(u) can taper the line along its length (u = 0 start .. 1 end).
]]
function Kit:poly(n, color, thick, opts)
	opts = opts or {}
	local self2 = setmetatable({
		ctx = self,
		n = n,
		thick = thick or 0.12,
		depth = opts.depth,
		segs = self:parts(math.max(n - 1, 1), "Block", color, {
			material = opts.material or "neon",
			transparency = opts.transparency,
		}),
	}, Poly)
	return self2
end

function Poly:draw(points, coverage, vis, thickFn)
	local ctx = self.ctx
	local count = #points
	coverage = Ease.clamp01(coverage or 1)
	vis = vis or 1
	local total = 0
	local cum = { 0 }
	for i = 1, count - 1 do
		total += (points[i + 1] - points[i]).Magnitude
		cum[i + 1] = total
	end
	local target = total * coverage
	for i, seg in ipairs(self.segs) do
		local a, b = points[i], points[i + 1]
		if a == nil or b == nil or coverage <= 0 or cum[i] >= target or vis <= 0 then
			ctx:show(seg, 0)
		else
			local segLen = cum[i + 1] - cum[i]
			local bb = b
			if cum[i + 1] > target and segLen > 0 then
				bb = a + (b - a) * ((target - cum[i]) / segLen)
			end
			local u = total > 0 and (cum[i] + cum[i + 1]) / (2 * total) or 0
			local t = thickFn and thickFn(u) or self.thick
			ctx:seg(seg, a, bb, t, self.depth and self.depth * (t / self.thick) or t)
			ctx:show(seg, vis)
		end
	end
end

-- Samples fn(u) -> Vector3 at n points and draws it.
function Poly:drawFn(fn, coverage, vis, thickFn)
	local pts = table.create(self.n)
	for i = 1, self.n do
		pts[i] = fn((i - 1) / math.max(self.n - 1, 1))
	end
	self:draw(pts, coverage, vis, thickFn)
	return pts
end

function Poly:hide()
	for _, seg in ipairs(self.segs) do
		self.ctx:show(seg, 0)
	end
end

function Poly:tint(color)
	for _, seg in ipairs(self.segs) do
		seg.Color = color
	end
end

-- Points on a circle in the XZ plane of `cf` from angle a0 to a1 (radians).
function Kit.ringPoints(cf, radius, a0, a1, n)
	local pts = table.create(n)
	for i = 1, n do
		local a = a0 + (a1 - a0) * (i - 1) / math.max(n - 1, 1)
		pts[i] = cf:PointToWorldSpace(Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius))
	end
	return pts
end

-- Points on a circle in the XY plane of `cf` (a vertical ring facing cf's Z axis).
function Kit.discPoints(cf, radius, a0, a1, n)
	local pts = table.create(n)
	for i = 1, n do
		local a = a0 + (a1 - a0) * (i - 1) / math.max(n - 1, 1)
		pts[i] = cf:PointToWorldSpace(Vector3.new(math.cos(a) * radius, math.sin(a) * radius, 0))
	end
	return pts
end

function Kit.bezier(p0, p1, p2, p3, t)
	local u = 1 - t
	return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
end

function Kit.bezierTangent(p0, p1, p2, p3, t)
	local u = 1 - t
	return (p1 - p0) * (3 * u * u) + (p2 - p1) * (6 * u * t) + (p3 - p2) * (3 * t * t)
end

-- Smooth Catmull-Rom curve through `pts` (at least 2), u = 0..1 along the whole curve.
function Kit.spline(pts, u)
	local n = #pts
	if n == 1 then
		return pts[1]
	end
	local f = math.clamp(u, 0, 1) * (n - 1)
	local i = math.min(math.floor(f) + 1, n - 1)
	local t = f - (i - 1)
	local p0 = pts[math.max(i - 1, 1)]
	local p1 = pts[i]
	local p2 = pts[i + 1]
	local p3 = pts[math.min(i + 2, n)]
	local t2, t3 = t * t, t * t * t
	return (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
end

function Kit.quad(p0, p1, p2, t)
	local u = 1 - t
	return p0 * (u * u) + p1 * (2 * u * t) + p2 * (t * t)
end

------------------------------------------------------------------------------------------
-- Travel path from the focus to the target
------------------------------------------------------------------------------------------

--[[
	Position along a readable arc from the launch point to `opts.to` (default: the creature's
	visual center). opts.lift raises the arc (fraction of distance), opts.side bends it
	sideways (studs, + = caster's right), opts.from overrides the start.
	Long casts stretch the middle and keep the contact beat; short casts stay compact.
	Returns position, unit tangent.
]]
function Kit:path(u, opts)
	opts = opts or {}
	local p0 = opts.from or self.launch or self.F.Position
	local p3 = opts.to or self.center
	local d = p3 - p0
	local dist = d.Magnitude
	local fwd = dist > 1e-3 and d / dist or self.F.LookVector
	local side = fwd:Cross(UP)
	if side.Magnitude < 1e-3 then
		side = Vector3.new(1, 0, 0)
	else
		side = side.Unit
	end
	local lift = (opts.lift or 0.15) * math.min(dist, 40)
	local s = opts.side or 0
	local p1 = p0 + d * 0.3 + UP * lift + side * s
	local p2 = p0 + d * 0.72 + UP * lift * 0.7 + side * s * 0.8
	-- Long range: move quickly through the middle so the contact beat stays put.
	local k = math.clamp((dist - 18) / 40, 0, 1)
	local uu = Ease.lerp(u, Ease.inOutSine(u), k)
	local pos = Kit.bezier(p0, p1, p2, p3, uu)
	local tan = Kit.bezierTangent(p0, p1, p2, p3, uu)
	if tan.Magnitude < 1e-4 then
		tan = fwd
	end
	return pos, tan.Unit
end

------------------------------------------------------------------------------------------
-- Beams (controlled curves) and trails (real movement)
------------------------------------------------------------------------------------------

local function colorSeq(c)
	if typeof(c) == "ColorSequence" then
		return c
	end
	return ColorSequence.new(c)
end

local BeamObj = {}
BeamObj.__index = BeamObj

--[[
	A Beam between two attachments on the cast's anchor (which sits at the world origin, so an
	attachment's CFrame is its world CFrame). Width tapers from w0 to w1.
	opts.faceCamera (default true), opts.light (LightEmission), opts.transparency (resting),
	opts.segments, opts.texture, opts.textureSpeed, opts.textureLength.
]]
function Kit:beam(color, w0, w1, opts)
	opts = opts or {}
	local a0 = Instance.new("Attachment")
	local a1 = Instance.new("Attachment")
	a0.Parent = self.anchor
	a1.Parent = self.anchor
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = colorSeq(color)
	b.Width0 = w0
	b.Width1 = w1 or w0
	b.FaceCamera = opts.faceCamera ~= false
	b.LightEmission = opts.light or 0.5
	b.LightInfluence = 0
	b.Segments = opts.segments or self:q(18, 12, 8)
	b.Transparency = NumberSequence.new(1)
	if opts.texture then
		b.Texture = opts.texture
		b.TextureSpeed = opts.textureSpeed or 0
		b.TextureLength = opts.textureLength or 1
		b.TextureMode = Enum.TextureMode.Stretch
	end
	b.Parent = self.anchor
	local obj = setmetatable({
		ctx = self,
		beam = b,
		a0 = a0,
		a1 = a1,
		base = opts.transparency or 0,
		w0 = w0,
		w1 = w1 or w0,
		tail = opts.tail, -- optional fade toward Attachment1 (0..1)
	}, BeamObj)
	table.insert(self._beams, obj)
	return obj
end

function BeamObj:line(a, b)
	self.a0.CFrame = CFrame.new(a)
	self.a1.CFrame = CFrame.new(b)
	self.beam.CurveSize0 = 0
	self.beam.CurveSize1 = 0
end

-- Cubic bezier through p0..p3 (control points p1, p2).
function BeamObj:curve(p0, p1, p2, p3)
	local c0 = p1 - p0
	local c1 = p2 - p3
	local chord = p3 - p0
	if chord.Magnitude < 1e-3 then
		self:line(p0, p3)
		return
	end
	local b = (p0 - p3).Unit
	local r1 = c0.Magnitude > 1e-4 and c0.Unit or -b
	local r2 = c1.Magnitude > 1e-4 and c1.Unit or b
	local u1 = r1:Cross(b)
	if u1.Magnitude < 1e-4 then
		u1 = r1:Cross(UP)
		if u1.Magnitude < 1e-4 then
			u1 = r1:Cross(Vector3.new(1, 0, 0))
		end
	end
	u1 = u1.Unit
	local u2 = r2:Cross(b)
	if u2.Magnitude < 1e-4 then
		u2 = u1
	else
		u2 = u2.Unit
	end
	local bz = u1:Cross(r1).Unit
	self.a0.CFrame = CFrame.fromMatrix(p0, r1, u1, bz)
	local bz2 = u2:Cross(r2)
	bz2 = bz2.Magnitude > 1e-4 and bz2.Unit or bz
	self.a1.CFrame = CFrame.fromMatrix(p3, r2, u2, bz2)
	self.beam.CurveSize0 = c0.Magnitude
	self.beam.CurveSize1 = -c1.Magnitude
end

function BeamObj:show(vis, w0, w1)
	vis = Ease.clamp01(vis)
	if vis <= 0.001 then
		self.beam.Transparency = NumberSequence.new(1)
	else
		local t = 1 - vis * (1 - self.base)
		if self.tail then
			local tt = 1 - vis * (1 - math.max(self.base, self.tail))
			self.beam.Transparency = NumberSequence.new(t, tt)
		else
			self.beam.Transparency = NumberSequence.new(t)
		end
	end
	if w0 then
		self.beam.Width0 = math.max(w0, 0)
		self.beam.Width1 = math.max(w1 or w0, 0)
	end
	self.vis = vis
end

function BeamObj:widths(w0, w1)
	self.beam.Width0 = math.max(w0, 0)
	self.beam.Width1 = math.max(w1 or w0, 0)
end

--[[
	A tapered Trail on a moving part. Trails only render real movement, which is exactly what
	the brief asks for. width tapers to 0 at the tail; lifetime is short on Low quality.
]]
function Kit:trail(p, color, width, lifetime, opts)
	opts = opts or {}
	local a0 = Instance.new("Attachment")
	local a1 = Instance.new("Attachment")
	a0.CFrame = CFrame.new(0, width / 2, 0)
	a1.CFrame = CFrame.new(0, -width / 2, 0)
	a0.Parent = p
	a1.Parent = p
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Color = colorSeq(color)
	t.Lifetime = lifetime * self:q(1, 0.8, 0.55)
	t.FaceCamera = opts.faceCamera ~= false
	t.LightEmission = opts.light or 0.6
	t.LightInfluence = 0
	t.MinLength = 0.05
	t.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	t.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, opts.transparency or 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	t.Enabled = opts.enabled ~= false
	t.Parent = p
	table.insert(self._trails, t)
	return t
end

------------------------------------------------------------------------------------------
-- Particle bursts (material breakup only; never long-lived emitters)
------------------------------------------------------------------------------------------

local PRESETS = {
	-- Heavy sparks: they fall. Fire debris "with weight".
	sparks = {
		tex = TEX.sparkle, life = { 0.35, 0.7 }, speed = { 8, 16 }, size = { 0.35, 0 },
		accel = Vector3.new(0, -26, 0), drag = 2, spread = 70, light = 1,
	},
	embers = {
		tex = TEX.fire, life = { 0.6, 1.1 }, speed = { 2, 6 }, size = { 0.3, 0 },
		accel = Vector3.new(0, 5, 0), drag = 1.5, spread = 60, light = 1,
	},
	ash = {
		tex = TEX.smoke, life = { 1.0, 1.6 }, speed = { 1, 3 }, size = { 0.5, 1.1 },
		accel = Vector3.new(0, 2.5, 0), drag = 1, spread = 80, light = 0, alpha = 0.55,
	},
	pollen = {
		tex = TEX.sparkle, life = { 0.9, 1.5 }, speed = { 1, 3 }, size = { 0.18, 0.05 },
		accel = Vector3.new(0, 0.6, 0), drag = 1.2, spread = 180, light = 0.8,
	},
	powder = {
		tex = TEX.smoke, life = { 0.8, 1.3 }, speed = { 3, 6 }, size = { 0.6, 1.6 },
		accel = Vector3.new(0, -0.5, 0), drag = 3, spread = 85, light = 0.2, alpha = 0.45,
	},
	shards = {
		tex = TEX.sparkle, life = { 0.3, 0.55 }, speed = { 10, 18 }, size = { 0.3, 0 },
		accel = Vector3.new(0, -18, 0), drag = 2, spread = 60, light = 1,
	},
	wisps = {
		tex = TEX.smoke, life = { 0.8, 1.3 }, speed = { 1, 3 }, size = { 0.4, 0.9 },
		accel = Vector3.new(0, 1.5, 0), drag = 1.5, spread = 60, light = 0.7, alpha = 0.35,
	},
	drain = {
		tex = TEX.smoke, life = { 0.8, 1.3 }, speed = { 0.5, 2 }, size = { 0.5, 0.2 },
		accel = Vector3.new(0, -6, 0), drag = 1, spread = 50, light = 0.6, alpha = 0.4,
	},
	pins = {
		tex = TEX.sparkle, life = { 0.5, 1.0 }, speed = { 1, 4 }, size = { 0.22, 0 },
		accel = Vector3.new(0, 0, 0), drag = 2, spread = 180, light = 1,
	},
	rise = {
		tex = TEX.sparkle, life = { 0.8, 1.4 }, speed = { 2, 5 }, size = { 0.2, 0 },
		accel = Vector3.new(0, 4, 0), drag = 1.5, spread = 40, light = 1,
	},
	dust = {
		tex = TEX.smoke, life = { 0.5, 0.9 }, speed = { 3, 7 }, size = { 0.5, 1.4 },
		accel = Vector3.new(0, 0.5, 0), drag = 4, spread = 85, light = 0, alpha = 0.5,
	},
	petals = {
		tex = TEX.sparkle, life = { 0.9, 1.4 }, speed = { 3, 7 }, size = { 0.35, 0.15 },
		accel = Vector3.new(0, -2, 0), drag = 2, spread = 120, light = 0.4, rot = true,
	},
}
Kit.PRESETS = PRESETS

--[[
	One-shot emission at a world position. opts:
	  color (Color3 or ColorSequence), dir (Vector3, emission direction), count scale by quality,
	  essential = true keeps at least 60% of the particles on Low (defining breakup),
	  speed / life / size overrides { a, b }, accel, spread.
	Skipped entirely while seeking (a late event must not replay a burst).
]]
function Kit:burst(kind, pos, count, opts)
	if self.seeking or self.disposed then
		return
	end
	opts = opts or {}
	local preset = PRESETS[kind] or PRESETS.sparks
	local scale = Quality.particleScale[self.quality] or 0.6
	if self.spectator then
		scale *= 0.5
	end
	if opts.essential then
		scale = math.max(scale, 0.6)
	end
	local n = math.floor(count * scale + 0.5)
	if n <= 0 then
		return
	end
	local att = Instance.new("Attachment")
	local dir = opts.dir or UP
	att.CFrame = Placement.safeLook(pos, dir) * CFrame.Angles(-math.pi / 2, 0, 0)
	att.Parent = self.anchor
	local e = Instance.new("ParticleEmitter")
	e.Texture = preset.tex
	e.Rate = 0
	e.Enabled = false
	local life = opts.life or preset.life
	local speed = opts.speed or preset.speed
	local size = opts.size or preset.size
	e.Lifetime = NumberRange.new(life[1], life[2])
	e.Speed = NumberRange.new(speed[1], speed[2])
	e.Size = NumberSequence.new(size[1], size[2])
	e.Acceleration = opts.accel or preset.accel
	e.Drag = preset.drag
	e.EmissionDirection = Enum.NormalId.Top
	local spread = opts.spread or preset.spread
	e.SpreadAngle = Vector2.new(spread, spread)
	e.LightEmission = preset.light
	e.LightInfluence = 0
	e.Color = colorSeq(opts.color or self.pal.glow)
	local a = preset.alpha or 0
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, a),
		NumberSequenceKeypoint.new(0.7, a + (1 - a) * 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	if preset.rot then
		e.RotSpeed = NumberRange.new(-180, 180)
		e.Rotation = NumberRange.new(0, 360)
	end
	e.Parent = att
	e:Emit(n)
	self.stats.particles += n
	self:timer(life[2] + 0.1, function()
		att:Destroy()
	end)
end

function Kit:light(p, color, range, brightness)
	if self.quality ~= "High" or self.spectator then
		return nil
	end
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 8
	l.Brightness = brightness or 1.5
	l.Shadows = false
	l.Parent = p
	return l
end

------------------------------------------------------------------------------------------
-- Motes: the anticipation "pull" toward the focus
------------------------------------------------------------------------------------------

--[[
	n small shapes start around the focus and are drawn into it between t0 and t1 (main
	track), staggered so they arrive one after another. opts.shape / size / color / material,
	opts.radius, opts.spin (tumble), opts.swirl (orbit while gathering).
	Returns the parts so a spell can reuse them (e.g. as the coal they become).
]]
function Kit:motes(n, opts)
	opts = opts or {}
	n = math.max(1, math.floor(n * self:q(1, 0.75, 0.5) + 0.5))
	local t0 = opts.t0 or 0
	local t1 = opts.t1 or 0.15
	local radius = opts.radius or 2.6
	local size = opts.size or Vector3.new(0.18, 0.18, 0.18)
	local list = {}
	for i = 1, n do
		local p = self:part(opts.shape or "Block", opts.color or self.pal.glow, {
			material = opts.material or "neon",
			transparency = opts.transparency,
		})
		local dir = Vector3.new(self.rng:NextNumber(-1, 1), self.rng:NextNumber(-0.4, 1), self.rng:NextNumber(-1, 0.6))
		if dir.Magnitude < 1e-3 then
			dir = Vector3.new(0, 1, 0)
		end
		local start = dir.Unit * radius * self.rng:NextNumber(0.6, 1)
		local delay = (i - 1) / n * 0.45
		local spin = self.rng:NextNumber(-6, 6)
		list[i] = p
		self.main:span(t0, t1, function(_, a)
			local k = Ease.sub(a, delay, 1)
			local e = Ease.inCubic(k)
			local off = start * (1 - e)
			if opts.swirl then
				off = CFrame.fromAxisAngle(Vector3.new(0, 0, 1), e * opts.swirl):VectorToWorldSpace(off)
			end
			local rot = CFrame.Angles(spin * a, spin * 0.7 * a, 0)
			self:place(p, self.F * CFrame.new(off) * rot, size * (1 - 0.6 * e))
			self:show(p, Ease.sub(k, 0, 0.25) * (1 - Ease.sub(k, 0.9, 1)))
		end)
	end
	return list
end

------------------------------------------------------------------------------------------
-- Timers and lifecycle hooks (all cast-scoped; nothing outlives the cast)
------------------------------------------------------------------------------------------

function Kit:timer(delay, fn)
	table.insert(self._timers, { at = self.time + delay, fn = fn })
end

function Kit:onSuccess(fn)
	self._hooks.success = fn
end

function Kit:onFailure(fn)
	self._hooks.failure = fn
end

function Kit:onPending(fn)
	self._hooks.pending = fn
end

function Kit:onCancel(fn)
	self._hooks.cancel = fn
end

function Kit:onEmpower(fn)
	self._hooks.empower = fn
end

-- The leading shape's position, used for empowerment pulses after the shape has left the hand.
function Kit:setLead(pos)
	self.lead = pos
end

-- Hand one element to the reveal (opts.onResidual). The part stays alive for a short while.
function Kit:residual(p)
	self._residual = p
	if self.opts.onResidual then
		task.spawn(self.opts.onResidual, p, self.cast)
	end
end

return Kit
