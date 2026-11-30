local bhack = require("bhack")
local OBJECT_NAME = "bhack.mtof"
local b_mtof = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_mtof:initialize(_, args)
	if args and #args > 0 then
		self:error("[bhack.mtof] no creation arguments")
		return false
	end
	self.inlets = 1
	self.outlets = 1
	return true
end

-- ─────────────────────────────────────
function b_mtof:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_frequencies(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_mtof:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_frequencies, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_mtof:frequencies(value)
	if type(value) == "table" then
		local result = {}
		for i, midi in ipairs(bhack.expect_list(value, "a MIDI pitch or a nested list of MIDI pitches")) do
			result[i] = self:frequencies(midi)
		end
		return result
	end
	local midi = bhack.finite_number(value, "a finite MIDI pitch")
	local hz = 440 * 2 ^ ((midi - 69) / 12)
	assert(hz > 0 and hz < math.huge, "MIDI pitch is outside the frequency range")
	return hz
end

-- ─────────────────────────────────────
function b_mtof:output_frequencies(value)
	local result = self:frequencies(value)
	self.input = value
	if type(result) == "number" then
		self:outlet(1, "float", { result })
	elseif type(result) == "string" then
		self:outlet(1, "symbol", { result })
	else
		local out_dddd = bhack.dddd:new_from_table(self, result)
		out_dddd:output(1)
	end
end
