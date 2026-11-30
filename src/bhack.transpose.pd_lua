local bhack = require("bhack")
local OBJECT_NAME = "bhack.transpose"
local b_transpose = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_transpose:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected a semitone interval")
		self.interval = bhack.finite_number(args[1] or 0)
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_transpose:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_transposed(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_transpose:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_transposed, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_transpose:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms)
		self.interval = bhack.finite_number(value, "a semitone interval")
	end)
end

-- ─────────────────────────────────────
function b_transpose:output_transposed(value, tag)
	local result = bhack.shift_pitches(self, value, self.transpose_midi)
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
function b_transpose:transpose_midi(midi)
	return midi + self.interval
end
