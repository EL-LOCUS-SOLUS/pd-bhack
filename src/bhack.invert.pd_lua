local bhack = require("bhack")
local OBJECT_NAME = "bhack.invert"
local b_invert = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_invert:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected an inversion axis as a pitch")
		self.axis = args[1] and bhack.to_midi(args[1])
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_invert:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_inverted(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_invert:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_inverted, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_invert:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms)
		self.axis = bhack.to_midi(value)
	end)
end

-- ─────────────────────────────────────
function b_invert:output_inverted(value, tag)
	local result = bhack.shift_pitches(self, value, self.invert_midi, { axis = self.axis })
	self.input, self.input_type = value, tag
	if type(result) == "number" then
		self:outlet(1, "float", { result })
	elseif type(result) == "string" then
		self:outlet(1, "symbol", { result })
	else
		local out_dddd = bhack.dddd:new_from_table(self, result)
		if tag then
			out_dddd:set_type(tag)
		end
		out_dddd:output(1)
	end
end

-- ─────────────────────────────────────
function b_invert:invert_midi(midi, state)
	state.axis = state.axis or midi
	return state.axis + (state.axis - midi)
end
