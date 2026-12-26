--[[
	SpellVFX: catch-spell presentation for Spellbound Casters.

	This pack is visuals only. It holds no spell data, prices, unlocks or inventory, so it can
	never add a spell to your game. Each animation is keyed by spell name; your existing spells
	pick up their animation through that name (or through an alias you register).

	Quick use (client):

		local SpellVFX = require(ReplicatedStorage.SpellVFX)
		local cast = SpellVFX.cast({
			spell = "Glacier Cage",       -- name, or an alias you registered
			caster = player.Character,
			target = petModel,            -- Model, BasePart, Attachment, CFrame or Vector3
			focus = wandTipAttachment,    -- optional; falls back to the tool tip or right hand
		})
		cast:empower(1)                  -- each accepted Q/W/E beat (total beats so far)
		cast:resolve("success")          -- from your server's authoritative result
		-- or cast:resolve("failure"), or cast:cancel()

	See README.md for every option.
]]
local Cast = require(script.Core.Cast)
local Pool = require(script.Core.Pool)
local Settings = require(script.Core.Settings)
local Env = require(script.Core.Env)
local Palette = require(script.Core.Palette)

local SpellVFX = {}

local SCHOOL_ORDER = { "Fire", "Nature", "Ice", "Death", "Star" }

local spells = {} -- normalized name -> spell module
local ordered = {} -- list for menus, in school order
local aliases = {} -- normalized alias -> normalized canonical name
local active = {} -- cast -> true
local byCaster = {} -- caster -> cast
local loaded = false

local function norm(name)
	return string.lower((string.gsub(tostring(name), "[^%w]", "")))
end
SpellVFX.normalize = norm

local function loadSpells()
	if loaded then
		return
	end
	loaded = true
	local folder = script:FindFirstChild("Spells")
	if folder == nil then
		return
	end
	for _, school in ipairs(SCHOOL_ORDER) do
		local schoolFolder = folder:FindFirstChild(school)
		if schoolFolder then
			local mods = schoolFolder:GetChildren()
			table.sort(mods, function(a, b)
				return a.Name < b.Name
			end)
			local list = {}
			for _, mod in ipairs(mods) do
				if mod:IsA("ModuleScript") then
					local ok, spell = pcall(require, mod)
					if ok and type(spell) == "table" and spell.name and spell.build then
						spell.school = spell.school or school
						assert(Palette[spell.school], "Unknown school for " .. spell.name)
						local key = norm(spell.name)
						if spells[key] then
							Env.warn("[SpellVFX] Duplicate spell name, keeping the first: " .. spell.name)
						else
							spells[key] = spell
							table.insert(list, spell)
						end
						for _, a in ipairs(spell.aliases or {}) do
							aliases[norm(a)] = key
						end
					else
						Env.warn("[SpellVFX] Could not load " .. mod:GetFullName() .. ": " .. tostring(spell))
					end
				end
			end
			table.sort(list, function(a, b)
				return (a.order or 99) < (b.order or 99)
			end)
			for _, s in ipairs(list) do
				table.insert(ordered, s)
			end
		end
	end
end

--[[
	Map one of your game's spell IDs or names onto an animation, e.g.
	SpellVFX.alias("spell_ice_03", "Glacier Cage"). This never creates a spell; it only tells
	the pack which animation an existing spell should use.
]]
function SpellVFX.alias(aliasName, spellName)
	loadSpells()
	local key = norm(spellName)
	if spells[key] == nil then
		Env.warn("[SpellVFX] alias(): no animation named " .. tostring(spellName))
		return false
	end
	aliases[norm(aliasName)] = key
	return true
end

function SpellVFX.get(nameOrAlias)
	loadSpells()
	local key = norm(nameOrAlias)
	return spells[key] or spells[aliases[key] or ""]
end

function SpellVFX.has(nameOrAlias)
	return SpellVFX.get(nameOrAlias) ~= nil
end

-- All animations in school order: { { name, school, order }, ... }
function SpellVFX.list()
	loadSpells()
	local out = {}
	for _, s in ipairs(ordered) do
		table.insert(out, { name = s.name, school = s.school, order = s.order })
	end
	return out
end

--[[
	Starts a presentation. Returns a Cast, or nil if the spell has no animation (your game keeps
	working; it just shows nothing new). Options:

	  spell            name or alias (required)
	  caster           character Model (required for the hand/tool focus; may be a CFrame)
	  target           Model | BasePart | Attachment | CFrame | Vector3 (required)
	  focus            Attachment | BasePart | Vector3 (wand tip); default: tool Tip, then right hand
	  quality          "High" | "Medium" | "Low" | "Auto" (default Auto from graphics settings)
	  spectator        true for other players' casts: simplified, never touches the camera
	  camera           false to disable the small FOV accent
	  reducedMotion    true: no camera accents
	  reducedFlashes   true: dimmer contact peaks
	  duration         seconds from cast to contact (default per spell, lightly scaled by distance)
	  holdForRelease   true: idle at the end of formation until cast:release()
	  maxBeats         how many empowerment beats your game awards (default 3)
	  seed             cosmetic seed (same seed = same cosmetic randomness)
	  speed            playback multiplier for this cast only
	  linger           seconds the finished closure holds before fading (default 0.35)
	  pendingTimeout   seconds to wait after contact for resolve() before unwinding (default 10)
	  exclusive        default true: a new cast by the same caster cancels the old one
	  ignore           extra instances the ground raycast should ignore
	  onMarker(name, cast)       "Anticipate","Form","Release","Travel","Touch","Contact"
	  onContact(cast)            the single contact peak
	  onResolved(outcome, cast)
	  onResidual(part, cast)     success only: the element to carry into your reveal
	  onFinished(reason, cast)   always called once, whatever ended the cast
]]
function SpellVFX.cast(opts)
	assert(type(opts) == "table", "SpellVFX.cast expects an options table")
	local spell = SpellVFX.get(opts.spell)
	if spell == nil then
		Env.warn("[SpellVFX] No animation for spell '" .. tostring(opts.spell) .. "'. Register one with SpellVFX.alias().")
		return nil
	end
	if opts.target == nil then
		Env.warn("[SpellVFX] cast() needs a target")
		return nil
	end
	if opts.exclusive ~= false and opts.caster ~= nil then
		local previous = byCaster[opts.caster]
		if previous and not previous.done then
			previous:cancel("recast")
		end
	end
	local cast = Cast.new(spell, opts)
	if cast.done then
		return nil
	end
	active[cast] = true
	if opts.caster ~= nil then
		byCaster[opts.caster] = cast
	end
	cast.onDisposed = function(c)
		active[c] = nil
		if opts.caster ~= nil and byCaster[opts.caster] == c then
			byCaster[opts.caster] = nil
		end
	end
	return cast
end

function SpellVFX.cancelAll(reason)
	local list = {}
	for c in pairs(active) do
		table.insert(list, c)
	end
	for _, c in ipairs(list) do
		c:cancel(reason or "cancel_all")
	end
end

function SpellVFX.setTimeScale(scale)
	Settings.timeScale = math.max(0, scale)
end

function SpellVFX.setPaused(paused)
	Settings.paused = paused == true
end

function SpellVFX.stats()
	local n = 0
	for _ in pairs(active) do
		n += 1
	end
	local pool = Pool.stats()
	return { activeCasts = n, partsInUse = pool.inUse, partsCreated = pool.created, partsPooled = pool.free }
end

SpellVFX.Env = Env
SpellVFX.Settings = Settings
SpellVFX.Palette = Palette

return SpellVFX
