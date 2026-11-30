local bhack = require("bhack")
local OBJECT_NAME = "bhack.repeat"
local b_repeat = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_repeat:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected a repeat count")
		self:repeat_count(args[1] or 2)
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_repeat:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_repeated(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_repeat:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_repeated, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_repeat:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		self:repeat_count(value)
	end)
end

-- ─────────────────────────────────────
function b_repeat:repeat_count(value)
	local count = bhack.integer(value, "a nonnegative repeat count")
	assert(count >= 0, "expected a nonnegative repeat count")
	self.count = count
end

-- ─────────────────────────────────────
function b_repeat:output_repeated(value)
	local list = bhack.list_length(value) and value or { value }
	local result = {}
	if #list > 0 then
		for _ = 1, self.count do
			bhack.append_list(result, bhack.dddd:_deep_copy_table(list))
		end
	end
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
