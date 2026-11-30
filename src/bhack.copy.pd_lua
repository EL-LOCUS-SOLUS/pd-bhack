local bhack = require("bhack")
local OBJECT_NAME = "bhack.copy"
local b_copy = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_copy:initialize(_, args)
	if args and #args > 0 then
		self:error("[bhack.copy] no creation arguments")
		return false
	end
	self.inlets = 1
	self.outlets = 1
	return true
end

-- ─────────────────────────────────────
function b_copy:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_copy(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_copy:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_copy, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_copy:output_copy(value, tag)
	local result = bhack.dddd:_deep_copy_table(value)
	self.input, self.input_type = value, tag
	local out_dddd = bhack.dddd:new_from_table(self, result)
	if tag then
		out_dddd:set_type(tag)
	end
	out_dddd:output(1)
end
