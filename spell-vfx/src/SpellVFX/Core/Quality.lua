--[[
	High   full articulation, secondary wakes, local accents, sparse debris, small lights.
	Medium drops peripheral debris, subdivisions and secondary lights.
	Low    same timing, defining silhouette, target reaction; short trails, no lights.
]]
local Env = require(script.Parent.Env)

local Quality = {}

Quality.LEVELS = { High = true, Medium = true, Low = true }

Quality.particleScale = { High = 1, Medium = 0.6, Low = 0.3 }

function Quality.detect()
	local ok, level = pcall(function()
		local settings = UserSettings():GetService("UserGameSettings")
		return settings.SavedQualityLevel
	end)
	if not ok or level == nil then
		return "Medium"
	end
	local name = level.Name -- "Automatic", "QualityLevel1".."QualityLevel10"
	local n = tonumber(string.match(name, "%d+"))
	if n == nil then
		return "Medium"
	elseif n <= 3 then
		return "Low"
	elseif n <= 7 then
		return "Medium"
	end
	return "High"
end

function Quality.normalize(q)
	if Quality.LEVELS[q] then
		return q
	end
	if q == nil or q == "Auto" then
		local ok, detected = pcall(Quality.detect)
		return ok and detected or "Medium"
	end
	Env.warn("[SpellVFX] Unknown quality '" .. tostring(q) .. "', using Medium")
	return "Medium"
end

return Quality
