local bhack = require("bhack")
local OBJECT_NAME = "bhack.shuffle"
local b_shuffle = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_shuffle:initialize(_, args)
	if args and #args > 0 then
		self:error("[bhack.shuffle] no creation arguments")
		return false
	end
	self.inlets = 1
	self.outlets = 1
	return true
end

-- ─────────────────────────────────────
function b_shuffle:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_shuffled(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_shuffle:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_shuffled, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_shuffle:output_shuffled(value)
	local result = {}
	bhack.append_list(result, bhack.expect_list(value))
	for i = #result, 2, -1 do
		local j = math.random(i)
		result[i], result[j] = result[j], result[i]
	end
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
