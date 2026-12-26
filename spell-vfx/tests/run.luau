--[[
	Runs the full headless matrix:

	  every spell x empowerment {0, max} x outcome {success, failure}      (core cases)
	  + cancel during each phase, early resolve, holdForRelease, seek,
	    target removal, caster removal, rapid recast, 30/60/144 fps and hitches,
	    tiny / huge pets, near / far casts, uneven ground, open air, all quality levels,
	    concurrent nearby casts, and a 50-catch soak loop checking for leaks and camera drift.

	Usage:  lune run spell-vfx/tests/run.luau [spellFilter]
]]
local process = require("@lune/process")
local H = require("./harness")

local Vector3 = require("@lune/roblox").Vector3
local CFrame_new = require("@lune/roblox").CFrame.new

local SRC = "spell-vfx/src/SpellVFX"
local SpellVFX = H.load(SRC)
H.install()

local filter = process.args[1]
local failures = {}
local cases = 0

local function fail(name, msg)
	table.insert(failures, name .. ": " .. msg)
end

local function runCast(name, opts, plan)
	cases += 1
	plan = plan or {}
	local fps = plan.fps or 60
	local dt = 1 / fps
	local warnStart = #H.warnings
	local casterPos = plan.casterPos or Vector3.new(0, 3, 12)
	local petPos = plan.petPos or Vector3.new(0, 0, 0)
	local petSize = plan.petSize or Vector3.new(3, 3, 3)
	local caster = plan.caster or H.makeCaster(casterPos)
	local pet = plan.pet or H.makePet(petPos, petSize)
	local markers = {}
	local finished = {}
	local contactCount = 0
	local residual = nil
	opts.caster = caster
	opts.target = pet
	opts.onMarker = function(m)
		table.insert(markers, m)
	end
	opts.onFinished = function(reason)
		table.insert(finished, reason)
	end
	opts.onContact = function()
		contactCount += 1
	end
	opts.onResidual = function(p)
		residual = p
	end
	local poolBefore = H.Pool.inUse
	local cast = SpellVFX.cast(opts)
	if cast == nil then
		fail(name, "cast() returned nil")
		return
	end
	local frames = 0
	local sawNearFocus, sawNearTarget = false, false
	local peakParts = 0
	local maxFrames = plan.maxFrames or fps * 12
	while not cast.done and frames < maxFrames do
		frames += 1
		local stepDt = dt
		if plan.hitchEvery and frames % plan.hitchEvery == 0 then
			stepDt = 0.2
		end
		H.step(stepDt)
		if plan.onFrame then
			plan.onFrame(cast, frames, pet, caster)
		end
		if not cast.done then
			local center = pet.Parent and pet:GetBoundingBox().Position or cast.ctx.center
			local info, problems = H.inspect(cast, center, casterPos)
			for _, p in ipairs(problems) do
				fail(name, p .. string.format(" (progress %.2f, state %s)", cast.ctx.progress, cast.state))
				break
			end
			if #problems > 0 then
				break
			end
			if info.visible > peakParts then
				peakParts = info.visible
			end
			if cast.ctx.progress < 0.3 and info.nearFocus > 0 then
				sawNearFocus = true
			end
			if cast.ctx.progress >= 0.86 and info.nearTarget > 0 then
				sawNearTarget = true
			end
		end
	end
	if not cast.done then
		fail(name, "cast never finished (state " .. tostring(cast.state) .. ")")
		cast:destroy()
	end
	for i = 1, 3 do
		H.step(dt) -- let finished callbacks settle
	end
	if #finished ~= 1 then
		fail(name, "onFinished called " .. #finished .. " times")
	elseif plan.expectReason and finished[1] ~= plan.expectReason then
		fail(name, "finished with '" .. tostring(finished[1]) .. "', expected '" .. plan.expectReason .. "'")
	end
	if plan.expectFull then
		local expected = { "Anticipate", "Form", "Release", "Travel", "Touch", "Contact" }
		if #markers ~= #expected then
			fail(name, "markers fired " .. #markers .. " times: " .. table.concat(markers, ","))
		else
			for i, m in ipairs(expected) do
				if markers[i] ~= m then
					fail(name, "marker order " .. table.concat(markers, ","))
					break
				end
			end
		end
		if contactCount ~= 1 then
			fail(name, "contact peak fired " .. contactCount .. " times")
		end
		if not sawNearFocus then
			fail(name, "nothing visible at the focus during anticipation/formation")
		end
		if not sawNearTarget then
			fail(name, "nothing visible at the target after contact")
		end
	end
	if plan.expectResidual and residual == nil then
		fail(name, "success did not hand a residual element to the reveal")
	end
	if H.Pool.inUse ~= poolBefore then
		fail(name, string.format("pooled parts leaked: %d in use (was %d)", H.Pool.inUse, poolBefore))
	end
	if math.abs(H.camera.FieldOfView - 70) > 1e-3 then
		fail(name, string.format("camera FOV not restored: %.3f", H.camera.FieldOfView))
		H.camera.FieldOfView = 70
	end
	for i = warnStart + 1, #H.warnings do
		fail(name, "warning: " .. H.warnings[i])
	end
	if not plan.caster then
		caster:Destroy()
	end
	if not plan.pet and pet.Parent then
		pet:Destroy()
	end
	return cast, peakParts
end

local function driver(outcome, empowerBeats, opts)
	opts = opts or {}
	return function(cast, frame)
		local p = cast.ctx.progress
		if empowerBeats and empowerBeats > 0 then
			for b = 1, empowerBeats do
				if p >= 0.05 + b * 0.07 and cast.ctx.beats < b then
					cast:empower(b)
				end
			end
		end
		if outcome and cast.state == "pending" and (opts.delay or 0) <= frame then
			cast:resolve(outcome)
		end
		if opts.cancelAt and p >= opts.cancelAt then
			cast:cancel("test_cancel")
		end
	end
end

local spells = SpellVFX.list()
print(string.format("Loaded %d spell animations", #spells))
local schools = {}
for _, s in ipairs(spells) do
	schools[s.school] = (schools[s.school] or 0) + 1
end
for school, n in pairs(schools) do
	print(string.format("  %-7s %d", school, n))
end

local perSpell = {}
for _, s in ipairs(spells) do
	if filter == nil or string.find(string.lower(s.name), string.lower(filter), 1, true) then
		local name = s.name
		local peak = 0
		-- Core matrix: base and full empowerment, success and failure.
		for _, beats in ipairs({ 0, 3 }) do
			for _, outcome in ipairs({ "success", "failure" }) do
				local _, pk = runCast(string.format("%s [%s, empower %d]", name, outcome, beats), {
					spell = name,
					quality = "High",
					seed = 42,
				}, {
					onFrame = driver(outcome, beats),
					expectReason = outcome,
					expectFull = true,
					expectResidual = outcome == "success",
				})
				peak = math.max(peak, pk or 0)
			end
		end
		-- Cancellation during each phase.
		for _, at in ipairs({ 0.05, 0.2, 0.38, 0.6, 0.83, 0.95 }) do
			runCast(string.format("%s [cancel at %.2f]", name, at), { spell = name, quality = "Medium" }, {
				onFrame = driver(nil, 2, { cancelAt = at }),
				expectReason = "test_cancel",
			})
		end
		-- Frame rates and hitches; Low and Medium quality; reduced motion.
		for _, cfg in ipairs({
			{ fps = 30, quality = "Low" },
			{ fps = 144, quality = "Medium" },
			{ fps = 60, quality = "High", hitchEvery = 7 },
		}) do
			runCast(string.format("%s [%d fps %s%s]", name, cfg.fps, cfg.quality, cfg.hitchEvery and " hitches" or ""), {
				spell = name,
				quality = cfg.quality,
				reducedMotion = cfg.fps == 30,
			}, {
				fps = cfg.fps,
				hitchEvery = cfg.hitchEvery,
				onFrame = driver("success", 2),
				expectReason = "success",
				expectFull = true,
			})
		end
		-- Server result arrives before contact.
		runCast(name .. " [early resolve]", { spell = name }, {
			onFrame = function(cast)
				if cast.ctx.progress > 0.2 then
					cast:resolve("failure")
				end
			end,
			expectReason = "failure",
			expectFull = true,
		})
		-- Wait for input at the end of formation, then release.
		runCast(name .. " [hold for release]", { spell = name, holdForRelease = true }, {
			onFrame = function(cast, frame)
				if frame == 150 then
					if math.abs(cast.ctx.progress - 0.35) > 1e-6 then
						fail(name .. " [hold for release]", string.format("did not hold at 0.35 (%.3f)", cast.ctx.progress))
					end
					cast:release()
				end
				if cast.state == "pending" then
					cast:resolve("success")
				end
			end,
			expectReason = "success",
			expectFull = true,
		})
		-- Late event: jump forward without replaying bursts.
		runCast(name .. " [seek]", { spell = name }, {
			onFrame = function(cast, frame)
				if frame == 3 then
					local before = H.emitted
					cast:seek(0.7)
					if H.emitted ~= before then
						fail(name .. " [seek]", "seek replayed a particle burst")
					end
				end
				if cast.state == "pending" then
					cast:resolve("success")
				end
			end,
			expectReason = "success",
		})
		-- Target removed mid-flight; caster leaves mid-cast.
		runCast(name .. " [target removed]", { spell = name }, {
			onFrame = function(cast, _, pet)
				if cast.ctx.progress > 0.5 and pet.Parent then
					pet.Parent = nil
				end
			end,
			expectReason = "target_removed",
		})
		runCast(name .. " [caster left]", { spell = name }, {
			onFrame = function(cast, _, _, caster)
				if cast.ctx.progress > 0.25 and caster.Parent then
					caster.Parent = nil
				end
			end,
			expectReason = "caster_removed",
		})
		-- Tiny / huge pets, near / far, uneven ground, open air, moving target.
		for _, cfg in ipairs({
			{ tag = "tiny near", size = Vector3.new(0.6, 0.6, 0.6), caster = Vector3.new(0, 3, 4) },
			{ tag = "huge far", size = Vector3.new(14, 18, 16), caster = Vector3.new(10, 3, 60) },
			{ tag = "uneven", size = Vector3.new(3, 4, 3), ground = function(x, z)
				return math.sin(x * 0.3) * 1.5 + math.cos(z * 0.2)
			end },
			{ tag = "open air", size = Vector3.new(3, 3, 3), pet = Vector3.new(0, 12, 0), ground = function()
				return nil
			end },
			{ tag = "moving", size = Vector3.new(3, 3, 3), moving = true },
			{ tag = "coincident", size = Vector3.new(3, 3, 3), caster = Vector3.new(0, 1.5, 0) },
		}) do
			H.groundFn = cfg.ground or function()
				return 0
			end
			runCast(string.format("%s [%s]", name, cfg.tag), { spell = name, quality = "High" }, {
				petSize = cfg.size,
				casterPos = cfg.caster,
				petPos = cfg.pet,
				onFrame = function(cast, frame, pet)
					if cfg.moving and pet.Parent then
						local body = pet.PrimaryPart
						body.CFrame = body.CFrame * CFrame_new(0.05, 0, 0)
					end
					if cast.state == "pending" then
						cast:resolve(frame % 2 == 0 and "success" or "failure")
					end
				end,
			})
			H.groundFn = function()
				return 0
			end
		end
		perSpell[name] = peak
	end
end

-- Rapid recast: the same caster casts again before the first finishes.
do
	cases += 1
	local caster = H.makeCaster(Vector3.new(0, 3, 12))
	local pet = H.makePet(Vector3.new(0, 0, 0), Vector3.new(3, 3, 3))
	local reasons = {}
	local function opts(spell)
		return {
			spell = spell,
			caster = caster,
			target = pet,
			onFinished = function(r)
				table.insert(reasons, r)
			end,
		}
	end
	local first = SpellVFX.cast(opts(spells[1].name))
	for _ = 1, 20 do
		H.step(1 / 60)
	end
	local second = SpellVFX.cast(opts(spells[#spells].name))
	for _ = 1, 600 do
		H.step(1 / 60)
		if second.state == "pending" then
			second:resolve("success")
		end
		if second.done then
			break
		end
	end
	for _ = 1, 5 do
		H.step(1 / 60)
	end
	if not first.done or reasons[1] ~= "recast" then
		fail("rapid recast", "first cast was not cancelled by the recast: " .. tostring(reasons[1]))
	end
	if not second.done then
		fail("rapid recast", "second cast did not finish")
	end
	caster:Destroy()
	pet:Destroy()
end

-- Concurrent nearby casts from different casters, one spectator.
do
	cases += 1
	local casts = {}
	for i = 1, 4 do
		local caster = H.makeCaster(Vector3.new(i * 3, 3, 12))
		local pet = H.makePet(Vector3.new(i * 3, 0, 0), Vector3.new(2, 2, 2))
		table.insert(casts, SpellVFX.cast({
			spell = spells[(i * 7) % #spells + 1].name,
			caster = caster,
			target = pet,
			spectator = i == 4,
		}))
	end
	for _ = 1, 900 do
		H.step(1 / 60)
		local all = true
		for _, c in ipairs(casts) do
			if c.state == "pending" then
				c:resolve("success")
			end
			all = all and c.done
		end
		if all then
			break
		end
	end
	for i, c in ipairs(casts) do
		if not c.done then
			fail("concurrent casts", "cast " .. i .. " did not finish")
		end
	end
	if math.abs(H.camera.FieldOfView - 70) > 1e-3 then
		fail("concurrent casts", "camera FOV drifted to " .. H.camera.FieldOfView)
	end
end

-- Soak: 50 catches in a row; nothing may accumulate.
do
	cases += 1
	local caster = H.makeCaster(Vector3.new(0, 3, 12))
	local pet = H.makePet(Vector3.new(0, 0, 0), Vector3.new(3, 3, 3))
	local created0 = nil
	for i = 1, 50 do
		local c = SpellVFX.cast({ spell = spells[(i - 1) % #spells + 1].name, caster = caster, target = pet, seed = i })
		for _ = 1, 900 do
			H.step(1 / 60)
			if c.state == "pending" then
				c:resolve(i % 3 == 0 and "failure" or "success")
			end
			if c.done then
				break
			end
		end
		if i == 10 then
			created0 = H.Pool.created
		end
	end
	for _ = 1, 10 do
		H.step(1 / 60)
	end
	local stats = SpellVFX.stats()
	if stats.activeCasts ~= 0 then
		fail("soak", stats.activeCasts .. " casts still active")
	end
	if stats.partsInUse ~= 0 then
		fail("soak", stats.partsInUse .. " parts still in use")
	end
	if H.connectionCount() ~= 0 then
		fail("soak", H.connectionCount() .. " frame connections left")
	end
	if H.effectRootChildren() ~= 0 then
		fail("soak", H.effectRootChildren() .. " orphaned effect folders")
	end
	if math.abs(H.camera.FieldOfView - 70) > 1e-3 then
		fail("soak", "camera drift: FOV " .. H.camera.FieldOfView)
	end
	print(string.format("Soak: 50 catches, pool created %d parts total (%d after the first 10), %d pooled",
		H.Pool.created, created0 or -1, stats.partsPooled))
end

print("")
print("Peak visible parts per spell (High quality, max empowerment):")
local names = {}
for n in pairs(perSpell) do
	table.insert(names, n)
end
table.sort(names)
for _, n in ipairs(names) do
	print(string.format("  %-20s %d", n, perSpell[n]))
end

print("")
print(string.format("%d cases run, %d particles emitted", cases, H.emitted))
if #failures > 0 then
	print(#failures .. " FAILURES:")
	local seen = 0
	for _, f in ipairs(failures) do
		seen += 1
		if seen > 80 then
			print("  ...")
			break
		end
		print("  " .. f)
	end
	H.exit(1)
end
print("ALL PASSED")
