--[[
	Recycles cosmetic parts between casts. Every part handed out is anchored, non-colliding,
	non-queryable and non-touching, so effects can never block movement, raycasts or hitboxes.
	The pool is capped so it cannot grow without bound over hundreds of catches.
]]
local Pool = {
	free = {},
	created = 0,
	inUse = 0,
	cap = 600, -- parts kept for reuse; extra returned parts are destroyed
}

local CLASS = {
	Block = { class = "Part", shape = "Block" },
	Ball = { class = "Part", shape = "Ball" },
	Cylinder = { class = "Part", shape = "Cylinder" },
	Wedge = { class = "WedgePart" },
	CornerWedge = { class = "CornerWedgePart" },
}

local FAR = CFrame.new(0, -10000, 0)

local function freshPart(kind)
	local spec = CLASS[kind]
	assert(spec, "Unknown part kind: " .. tostring(kind))
	local p = Instance.new(spec.class)
	if spec.shape then
		p.Shape = Enum.PartType[spec.shape]
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Locked = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("SpellVFXKind", kind)
	Pool.created += 1
	return p
end

function Pool.acquire(kind)
	local list = Pool.free[kind]
	local p
	if list and #list > 0 then
		p = table.remove(list)
	else
		p = freshPart(kind)
	end
	Pool.inUse += 1
	return p
end

function Pool.release(p)
	if p == nil then
		return
	end
	Pool.inUse -= 1
	local kind = p:GetAttribute("SpellVFXKind")
	-- Trails, lights and attachments that a spell added are per-cast: remove them.
	for _, child in ipairs(p:GetChildren()) do
		child:Destroy()
	end
	local list = Pool.free[kind]
	if list == nil then
		list = {}
		Pool.free[kind] = list
	end
	local total = 0
	for _, l in pairs(Pool.free) do
		total += #l
	end
	if kind == nil or total >= Pool.cap then
		p:Destroy()
		return
	end
	p.Transparency = 1
	p.CFrame = FAR
	p.Parent = nil
	table.insert(list, p)
end

function Pool.stats()
	local free = 0
	for _, l in pairs(Pool.free) do
		free += #l
	end
	return { created = Pool.created, inUse = Pool.inUse, free = free }
end

function Pool.clear()
	for _, l in pairs(Pool.free) do
		for _, p in ipairs(l) do
			p:Destroy()
		end
	end
	Pool.free = {}
end

return Pool
