--[[
	Works out where a cast happens:

	* Target bounds from a Model (GetBoundingBox), BasePart, Attachment, CFrame or Vector3.
	* Ground under the target from a downward raycast that ignores characters and effects.
	  Over open air or a flying pet the ground falls back to just under the bounds.
	* A target frame T whose origin is the ground under the creature, Y up, and -Z (LookVector)
	  pointing away from the caster. So in T space:
	      +Z  the front: the side facing the caster (and usually the camera)
	      -Z  behind the creature
	      +X  the caster's right
	* A focus frame F at the wand tip / hand, looking at the creature's visual center.

	Sizes are clamped so tiny and huge pets both get a readable, bounded effect.
]]
local Env = require(script.Parent.Env)

local Placement = {}

local MIN_R, MAX_R = 1.4, 14
local MIN_H, MAX_H = 1.2, 26

local function safeLook(pos, dir, fallback)
	if dir.Magnitude < 1e-4 then
		dir = fallback or Vector3.new(0, 0, -1)
	end
	dir = dir.Unit
	local up = Vector3.new(0, 1, 0)
	local right = dir:Cross(up)
	if right.Magnitude < 1e-3 then
		up = Vector3.new(1, 0, 0)
		right = dir:Cross(up)
	end
	right = right.Unit
	local realUp = right:Cross(dir).Unit
	return CFrame.fromMatrix(pos, right, realUp, -dir)
end
Placement.safeLook = safeLook

function Placement.bounds(target)
	if typeof(target) == "Instance" then
		if target:IsA("Model") then
			local cf, size = target:GetBoundingBox()
			return cf, size
		elseif target:IsA("BasePart") then
			return target.CFrame, target.Size
		elseif target:IsA("Attachment") then
			return target.WorldCFrame, Vector3.new(3, 3, 3)
		end
	elseif typeof(target) == "CFrame" then
		return target, Vector3.new(3, 3, 3)
	elseif typeof(target) == "Vector3" then
		return CFrame.new(target), Vector3.new(3, 3, 3)
	end
	return nil, nil
end

function Placement.isAlive(inst)
	if typeof(inst) ~= "Instance" then
		return true -- static positions never disappear
	end
	return inst.Parent ~= nil
end

-- Root CFrame of a caster character (or part).
function Placement.casterRoot(caster)
	if typeof(caster) == "CFrame" then
		return caster
	end
	if typeof(caster) ~= "Instance" then
		return nil
	end
	if caster:IsA("BasePart") then
		return caster.CFrame
	end
	if caster:IsA("Model") then
		local root = caster:FindFirstChild("HumanoidRootPart") or caster.PrimaryPart
		if root and root:IsA("BasePart") then
			return root.CFrame
		end
		local cf = caster:GetBoundingBox()
		return cf
	end
	return nil
end

-- The wand tip, hand or explicit focus. Falls back to a point in front of the right hand.
function Placement.focusPosition(focus, caster, rootCf)
	if typeof(focus) == "Instance" then
		if focus:IsA("Attachment") then
			return focus.WorldCFrame.Position
		elseif focus:IsA("BasePart") then
			return focus.CFrame.Position
		end
	elseif typeof(focus) == "Vector3" then
		return focus
	elseif typeof(focus) == "CFrame" then
		return focus.Position
	end
	if typeof(caster) == "Instance" and caster:IsA("Model") then
		local tool = caster:FindFirstChildOfClass("Tool")
		if tool then
			local tip = tool:FindFirstChild("Tip", true)
			if tip and tip:IsA("Attachment") then
				return tip.WorldCFrame.Position
			end
			local handle = tool:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				return (handle.CFrame * CFrame.new(0, 0, -handle.Size.Z / 2)).Position
			end
		end
		local hand = caster:FindFirstChild("RightHand") or caster:FindFirstChild("Right Arm")
		if hand and hand:IsA("BasePart") then
			return (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, -0.3)).Position
		end
	end
	if rootCf then
		return (rootCf * CFrame.new(1.2, 0.6, -1.4)).Position
	end
	return Vector3.new(0, 3, 0)
end

-- Finds the ground height under a point. Returns groundY, hitSomething.
function Placement.groundBelow(pos, depth, exclude)
	local params = Env.newRaycastParams()
	pcall(function()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = exclude
		params.IgnoreWater = false
	end)
	local result = Env.raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -(depth + 1), 0), params)
	if result then
		return result.Position.Y, true
	end
	return nil, false
end

--[[
	Builds the frame data for one cast. `state` caches the last ground hit so the raycast only
	reruns when the target has actually moved.
]]
function Placement.sample(state, opts)
	local cf, size = Placement.bounds(opts.target)
	if cf == nil then
		return nil
	end
	local center = cf.Position
	local rootCf = Placement.casterRoot(opts.caster)
	local focusPos = Placement.focusPosition(opts.focus, opts.caster, rootCf)
	if rootCf == nil then
		rootCf = CFrame.new(focusPos)
	end

	local r = math.clamp(math.max(size.X, size.Z) * 0.5 * 1.15 + 0.6, MIN_R, MAX_R)
	local h = math.clamp(size.Y, MIN_H, MAX_H)
	local bottom = center.Y - size.Y / 2

	local groundY = state.groundY
	local moved = state.lastCenter == nil or (state.lastCenter - center).Magnitude > 0.5
	if moved then
		local exclude = { state.folder }
		if typeof(opts.caster) == "Instance" then
			table.insert(exclude, opts.caster)
		end
		if typeof(opts.target) == "Instance" then
			table.insert(exclude, opts.target)
		end
		for _, extra in ipairs(opts.ignore or {}) do
			table.insert(exclude, extra)
		end
		local y, hit = Placement.groundBelow(center, size.Y / 2 + 8, exclude)
		if hit and y <= bottom + 0.5 and y >= bottom - 6 then
			groundY = y
		else
			groundY = bottom -- flying pet, open air or water fallback: sit just under the body
		end
		state.groundY = groundY
		state.lastCenter = center
	end

	local ground = Vector3.new(center.X, groundY, center.Z)
	local flat = Vector3.new(center.X - rootCf.Position.X, 0, center.Z - rootCf.Position.Z)
	if flat.Magnitude < 0.05 then
		local lv = rootCf.LookVector
		flat = Vector3.new(lv.X, 0, lv.Z)
	end
	local T = safeLook(ground, flat, Vector3.new(0, 0, -1))

	local cy = math.clamp(center.Y - groundY, 0.6, MAX_H) -- visual center height above ground
	local F = safeLook(focusPos, center - focusPos, rootCf.LookVector)

	return {
		T = T,
		F = F,
		C = rootCf,
		center = center,
		ground = ground,
		size = size,
		r = r,
		h = h,
		cy = cy,
		dist = (center - focusPos).Magnitude,
	}
end

return Placement
