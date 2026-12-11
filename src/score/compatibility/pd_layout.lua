local constants = require("score/score-objects/constants")
local render_preview = require("score/draw/chord_preview")
local pd_theme = require("score/compatibility/pd_theme")
local clef_keys = { "g", "f", "c", "percussion", "gf", "gg", "ff", "ggf", "gff", "ggff" }
local clef_names = { g = "Treble", f = "Bass", c = "Alto", percussion = "Percussion" }
local PREVIEW_HEIGHT = 52

-- ─────────────────────────────────────
local function number_in_range(value, minimum)
	local number = tonumber(value)
	if number and number >= minimum and number < math.huge then
		return number
	end
end

-- ─────────────────────────────────────
local function dimension(value)
	local number = number_in_range(value, 1)
	return number and math.floor(number)
end

local function object_size(object)
	if object.get_size then
		local width, height = object:get_size()
		return dimension(width) or object.width, dimension(height) or object.height
	end
	return object.width, object.height
end

-- ─────────────────────────────────────
local function set_clef(object, raw)
	local key = tostring(raw or ""):lower()
	if not constants.CLEF_CONFIGS[key] then
		object:error("Invalid clef: " .. tostring(raw))
		return
	end
	object.current_clef_key = key
	return key
end

-- ─────────────────────────────────────
local function add_clef_property(p, current_key)
	local options, selected = {}, 1
	for index, key in ipairs(clef_keys) do
		options[index] = clef_names[key] or key
		if key == current_key then
			selected = index
		end
	end
	p:add_combo("Clef", "notation_clef", selected, options)
end

-- ─────────────────────────────────────
local function select_clef(object, index)
	local key = clef_keys[index]
	if key then
		object:in_1_clef({ key })
	end
end

-- ─────────────────────────────────────
local function initialize_preview(object, args, width)
	args = args or {}
	local height, index = PREVIEW_HEIGHT, 1
	if args[index] == "-size" then
		width, height = dimension(args[2]), dimension(args[3])
		if not (width and height) then
			object:error("Expected a positive width and height after -size")
			return
		end
		index = 4
	end
	object.current_clef_key = "g"
	if args[index] == "-clef" then
		if not set_clef(object, args[index + 1]) then
			return
		end
		index = index + 2
	end
	object.width, object.height = width, height
	object:set_size(width, height)
	return { table.unpack(args, index) }
end

local function save_preview_args(object, resized)
	if object.get_args and object.set_args then
		local previous = object:get_args()
		local index = previous[1] == "-size" and 4 or 1
		local first_pitch = previous[index] == "-clef" and index + 2 or index
		local args = { "-clef", object.current_clef_key, table.unpack(previous, first_pitch) }
		if resized or index == 4 then
			args = { "-size", object.width, object.height, table.unpack(args) }
		end
		object:set_args(args)
	end
end

local function paint_preview(object, g, chord)
	local width, height = object_size(object)
	if width ~= object.width or height ~= object.height then
		object.width, object.height = width, height
		object.svg = nil
		save_preview_args(object, true)
	end
	local staff_size = constants.DEFAULT_STAFF_SIZE * (height / PREVIEW_HEIGHT)
	object.svg = object.svg or render_preview(chord, width, height, object.current_clef_key, staff_size)
	pd_theme.paint_score(g, object.svg)
end

-- ─────────────────────────────────────
local function install_preview(class)
	function class:in_1_clef(args)
		local key = set_clef(self, args and args[1])
		if not key then
			return
		end
		self.svg = nil
		save_preview_args(self)
		self:repaint()
	end

	if pd._set_propertiesfn then
		function class:properties(p)
			p:new_frame("Notation", 1)
			add_clef_property(p, self.current_clef_key)
		end

		class.notation_clef = select_clef
	end
end

-- ─────────────────────────────────────
local function positive_number(value)
	local number = number_in_range(value, 0)
	return number and number > 0 and number or nil
end

-- ─────────────────────────────────────
local function new_score_like(object, score_api)
	local score = score_api.Score:new(object.width, object.height)
	local previous = object.Score
	if previous then
		score.staff_size, score.staff_gap = previous.staff_size, previous.staff_gap
		if previous.render_measure_count then
			score:set_render_measure_count(previous.render_measure_count)
		end
		for key, value in pairs(previous.default_clef_layout or {}) do
			score.default_clef_layout[key] = value
		end
	end
	return score
end

-- ─────────────────────────────────────
local function initialize(object, score, args, default_width, default_height)
	args = args or {}
	local index = 1
	local function read_number()
		local value = tonumber(args[index])
		if value then
			index = index + 1
		end
		return value
	end
	object.width = dimension(read_number()) or default_width
	object.height = dimension(read_number()) or default_height
	object.Score = score.Score:new(object.width, object.height)
	object.Score.staff_size = positive_number(read_number()) or score.DEFAULT_STAFF_SIZE
	object.Score.staff_gap = number_in_range(read_number(), 0) or score.DEFAULT_STAFF_GAP

	local clef = args[index]
	object.clef_override = nil
	if score.CLEF_CONFIGS[clef] then
		object.current_clef_key = clef
		object.clef_override = clef
		index = index + 1
	end
	object:set_size(object.width, object.height)
	return index
end

-- ─────────────────────────────────────
local function layout_score(object)
	local score = object.Score
	score:layout(true)
	if object.set_args then
		local args = { object.width, object.height, score.staff_size, score.staff_gap }
		if object.clef_override then
			args[#args + 1] = object.clef_override
		end
		if object.playchords_option then
			args[#args + 1] = "-playchords"
		end
		object:set_args(args)
	end
end

local function sync_score_size(object)
	local width, height = object_size(object)
	if width == object.width and height == object.height then
		return false
	end

	-- Scale by height, with the width limiting the staff in narrow boxes.
	local scale = math.min(width, height) / math.min(object.width, object.height)
	local score = object.Score
	score.staff_size = score.staff_size * scale
	object.width, object.height = width, height
	score.w, score.h = width, height
	layout_score(object)
	return true
end

local function redraw(object)
	layout_score(object)
	object:refresh_score_view()
end

-- ─────────────────────────────────────
local function install(class, with_clef)
	function class:in_1_size(args)
		local width = dimension(args and args[1]) or self.width
		local height = dimension(args and args[2]) or self.height
		if width ~= self.width or height ~= self.height then
			self.width, self.height = width, height
			self.Score.w, self.Score.h = width, height
			self:set_size(width, height)
			redraw(self)
		end
	end

	function class:in_1_staffsize(args)
		local size = positive_number(args and args[1])
		if size then
			self.Score.staff_size = size
			redraw(self)
		end
	end

	function class:in_1_staffgap(args)
		local gap = number_in_range(args and args[1], 0)
		if gap then
			self.Score.staff_gap = gap
			redraw(self)
		end
	end

	function class:in_1_clef(args)
		local key = set_clef(self, args and args[1])
		if not key then
			return
		end
		self.clef_override = key
		self.Score.clef_name_or_key = key
		redraw(self)
	end

	if pd._set_propertiesfn then
		function class:properties(p)
			p:new_frame("Notation", with_clef and 6 or 5)
			p:add_int("Object width (px)", "notation_width", self.width, 1)
			p:add_int("Object height (px)", "notation_height", self.height, 1)
			p:add_float("Staff size (px)", "notation_staff_size", self.Score.staff_size, 0)
			p:add_float("Staff gap (spaces)", "notation_staff_gap", self.Score.staff_gap, 0)
			p:add_float("BPM", "notation_bpm", self.Score:get_bpm(), 1)

			if with_clef then
				add_clef_property(p, self.current_clef_key)
			end
		end

		if with_clef then
			class.notation_clef = select_clef
		end

		function class:notation_bpm(bpm)
			self:in_1_bpm({ bpm })
		end

		function class:notation_width(width)
			self:in_1_size({ width, self.height })
		end

		function class:notation_height(height)
			self:in_1_size({ self.width, height })
		end

		function class:notation_staff_size(size)
			self:in_1_staffsize({ size })
		end

		function class:notation_staff_gap(gap)
			self:in_1_staffgap({ gap })
		end
	end
end

return {
	initialize = initialize,
	install = install,
	new_score_like = new_score_like,
	sync_score_size = sync_score_size,
	initialize_preview = initialize_preview,
	install_preview = install_preview,
	paint_preview = paint_preview,
}
