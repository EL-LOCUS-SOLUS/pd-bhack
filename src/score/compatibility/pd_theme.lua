local M = {}

local default_background = { 255, 255, 255 }
local default_foreground = { 0, 0, 0 }
local score_ink = { ["#000"] = true, ["#000000"] = true, ["#444"] = true }

local function foreground()
	return pd.fg_color and pd.fg_color() or default_foreground
end

function M.fill_background(g)
	local color = pd.bg_color and pd.bg_color() or default_background
	g:set_color(table.unpack(color))
	g:fill_all()
end

function M.set_foreground(g)
	g:set_color(table.unpack(foreground()))
end

function M.paint_score(g, svg)
	M.fill_background(g)
	local color = ("#%02x%02x%02x"):format(table.unpack(foreground(), 1, 3))
	-- Recolor the displayed SVG so the same score can follow different patch themes.
	local themed_svg = svg:gsub(' (%a+)="(#%x+)"', function(attribute, paint)
		if (attribute == "fill" or attribute == "stroke") and score_ink[paint] then
			return (' %s="%s"'):format(attribute, color)
		end
	end)
	g:draw_svg(themed_svg, 0, 0)
end

return M
