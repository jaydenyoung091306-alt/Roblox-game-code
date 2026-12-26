--[[
	SpellVFX developer preview (Studio only).

	Press Play in Studio and a small panel appears at the top left. It spawns a dummy target in
	front of your character and plays any spell animation with chosen settings. It runs only in
	Studio and never in a live server.

	Controls: spell picker, empower 0-3, outcome (success / failure / cancel / hold), quality,
	speed, pause, replay, seed, reduced motion, target size, near/far distance, and a 50-cast
	soak that reports pool growth.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local SpellVFX = require(ReplicatedStorage:WaitForChild("SpellVFX"))
local player = Players.LocalPlayer

local state = {
	index = 1,
	empower = 3,
	outcome = "success", -- success | failure | cancel | hold
	quality = "High",
	speed = 1,
	paused = false,
	seed = 1,
	reducedMotion = false,
	size = "Medium", -- Small | Medium | Large
	distance = "Near", -- Near | Far
}
local spells = SpellVFX.list()
local OUTCOMES = { "success", "failure", "cancel", "hold" }
local QUALITIES = { "High", "Medium", "Low" }
local SPEEDS = { 1, 0.5, 0.25, 2 }
local SIZES = { Small = Vector3.new(1.5, 1.5, 1.5), Medium = Vector3.new(3, 3, 3), Large = Vector3.new(8, 7, 8) }

local function cycle(list, value)
	for i, v in ipairs(list) do
		if v == value then
			return list[i % #list + 1]
		end
	end
	return list[1]
end

-- Dummy target: a simple anchored model in front of the character (never a real pet).
local dummy
local function placeDummy()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	if dummy then
		dummy:Destroy()
	end
	dummy = Instance.new("Model")
	dummy.Name = "SpellVFX_PreviewTarget"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.Size = SIZES[state.size]
	body.Color = Color3.fromRGB(226, 155, 90)
	local dist = state.distance == "Near" and 14 or 45
	local pos = root.Position + root.CFrame.LookVector * dist
	body.CFrame = CFrame.lookAt(Vector3.new(pos.X, root.Position.Y - 3 + body.Size.Y / 2, pos.Z), root.Position)
	body.Parent = dummy
	dummy.PrimaryPart = body
	dummy.Parent = workspace
	return dummy
end

local current
local status -- TextLabel, set below
local function setStatus(text)
	if status then
		status.Text = text
	end
end

local function play()
	if current and not current:isDone() then
		current:cancel("replay")
	end
	local target = placeDummy()
	if not target then
		setStatus("No character yet")
		return
	end
	local spell = spells[state.index]
	SpellVFX.setTimeScale(state.speed)
	SpellVFX.setPaused(state.paused)
	current = SpellVFX.cast({
		spell = spell.name,
		caster = player.Character,
		target = target,
		quality = state.quality,
		seed = state.seed,
		reducedMotion = state.reducedMotion,
		reducedFlashes = state.reducedMotion,
		onMarker = function(name)
			setStatus(spell.name .. "  -  " .. name)
		end,
		onFinished = function(reason)
			setStatus(spell.name .. "  -  finished (" .. tostring(reason) .. ")")
		end,
	})
	if not current then
		setStatus("Could not cast " .. spell.name)
		return
	end
	-- Empowerment beats arrive during the cast, as player input would.
	for beat = 1, state.empower do
		task.delay(0.15 * beat, function()
			if current and not current:isDone() then
				current:empower(beat)
			end
		end)
	end
	local outcome = state.outcome
	if outcome == "cancel" then
		task.delay(0.8, function()
			if current then
				current:cancel("preview")
			end
		end)
	elseif outcome ~= "hold" then
		-- Resolve early: the animation stores it and plays it at contact.
		task.delay(0.3, function()
			if current then
				current:resolve(outcome)
			end
		end)
	end
end

local function soak()
	task.spawn(function()
		local before = SpellVFX.stats().partsCreated
		local afterTen
		for i = 1, 50 do
			state.index = (state.index % #spells) + 1
			play()
			while current and not current:isDone() do
				task.wait()
			end
			if i == 10 then
				afterTen = SpellVFX.stats().partsCreated
			end
		end
		local s = SpellVFX.stats()
		setStatus(string.format("Soak: parts created %d -> %d (after 10: %d), active %d", before, s.partsCreated, afterTen or -1, s.activeCasts))
	end)
end

-- UI
local gui = Instance.new("ScreenGui")
gui.Name = "SpellVFXPreview"
gui.ResetOnSpawn = false
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(300, 0)
frame.AutomaticSize = Enum.AutomaticSize.Y
frame.Position = UDim2.fromOffset(12, 60)
frame.BackgroundColor3 = Color3.fromRGB(17, 15, 30)
frame.BackgroundTransparency = 0.15
frame.Parent = gui
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = frame
local pad = Instance.new("UIPadding")
pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8)
pad.Parent = frame

local function button(textFn, onClick)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 26)
	b.BackgroundColor3 = Color3.fromRGB(56, 45, 100)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 14
	b.Text = textFn()
	b.Parent = frame
	b.Activated:Connect(function()
		onClick()
		b.Text = textFn()
	end)
	return b
end

local spellButton = button(function()
	local s = spells[state.index]
	return string.format("Spell: %s (%s)  >", s.name, s.school)
end, function()
	state.index = state.index % #spells + 1
end)
button(function()
	return "Previous spell"
end, function()
	state.index = (state.index - 2) % #spells + 1
	spellButton.Text = string.format("Spell: %s (%s)  >", spells[state.index].name, spells[state.index].school)
end)
button(function()
	return "Empower: " .. state.empower
end, function()
	state.empower = (state.empower + 1) % 4
end)
button(function()
	return "Outcome: " .. state.outcome
end, function()
	state.outcome = cycle(OUTCOMES, state.outcome)
end)
button(function()
	return "Quality: " .. state.quality
end, function()
	state.quality = cycle(QUALITIES, state.quality)
end)
button(function()
	return "Speed: x" .. state.speed
end, function()
	state.speed = cycle(SPEEDS, state.speed)
	SpellVFX.setTimeScale(state.speed)
end)
button(function()
	return state.paused and "Resume" or "Pause"
end, function()
	state.paused = not state.paused
	SpellVFX.setPaused(state.paused)
end)
button(function()
	return "Seed: " .. state.seed
end, function()
	state.seed += 1
end)
button(function()
	return "Reduced motion: " .. (state.reducedMotion and "on" or "off")
end, function()
	state.reducedMotion = not state.reducedMotion
end)
button(function()
	return "Target size: " .. state.size
end, function()
	state.size = cycle({ "Small", "Medium", "Large" }, state.size)
end)
button(function()
	return "Distance: " .. state.distance
end, function()
	state.distance = state.distance == "Near" and "Far" or "Near"
end)
button(function()
	return "PLAY / REPLAY"
end, play)
button(function()
	return "Soak (50 casts)"
end, soak)

status = Instance.new("TextLabel")
status.Size = UDim2.new(1, 0, 0, 40)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(147, 230, 202)
status.TextWrapped = true
status.Font = Enum.Font.Gotham
status.TextSize = 13
status.Text = #spells .. " spell animations loaded"
status.Parent = frame

gui.Parent = player:WaitForChild("PlayerGui")
