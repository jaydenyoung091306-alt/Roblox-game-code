--[[
	School swatches from the brief. Each school has a dark midtone, a readable body colour,
	a glow colour and a small luminous edge. Silhouette and timing carry the identity, so the
	effects still read in grayscale; hue is a bonus.
]]
local function hex(s)
	s = s:gsub("#", "")
	local r = tonumber(s:sub(1, 2), 16)
	local g = tonumber(s:sub(3, 4), 16)
	local b = tonumber(s:sub(5, 6), 16)
	return Color3.fromRGB(r, g, b)
end

local Palette = {
	Fire = {
		dark = hex("#541B24"),
		body = hex("#F04B20"),
		glow = hex("#FFAC32"),
		edge = hex("#FFF1AE"),
	},
	Nature = {
		dark = hex("#163F32"),
		body = hex("#65AB49"),
		glow = hex("#FFE681"),
		edge = hex("#FF91BC"),
	},
	Ice = {
		dark = hex("#173860"),
		body = hex("#459EC9"),
		glow = hex("#ACEEFF"),
		edge = hex("#F4FFFF"),
	},
	Death = {
		dark = hex("#160F29"),
		body = hex("#583985"),
		glow = hex("#BA91FF"),
		edge = hex("#93E6CA"),
	},
	Star = {
		dark = hex("#111B4B"),
		body = hex("#6760D9"),
		glow = hex("#BDD7FF"),
		edge = hex("#FFE195"),
	},
}

-- A few extra accents that specific spells need (still inside each school's family).
Palette.extra = {
	gold = hex("#FFD45A"),
	char = hex("#2A1A16"),
	clay = hex("#9E4A32"),
	bark = hex("#5B3A24"),
	leafDark = hex("#2F6B3A"),
	petal = hex("#FF91BC"),
	petalDeep = hex("#E0578F"),
	moth = hex("#FFF4C9"),
	silver = hex("#D9E4F2"),
	water = hex("#1E2A3D"),
	lantern = hex("#FFD98A"),
	ink = hex("#120B1F"),
}

Palette.hex = hex

return Palette
