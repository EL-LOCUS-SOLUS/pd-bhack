local bhack = require("bhack")
local OBJECT_NAME = "bhack.reverse"
local b_reverse = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_reverse:initialize(_, args)
	if args and #args > 0 then
		self:error("[bhack.reverse] no creation arguments")
		return false
	end
	self.inlets = 1
	self.outlets = 1
	return true
end

-- ─────────────────────────────────────
function b_reverse:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_reversed(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_reverse:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_reversed, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_reverse:output_reversed(value)
	local result = bhack.reverse_list(bhack.expect_list(value))
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
