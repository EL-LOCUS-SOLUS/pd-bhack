local bhack = require("bhack")
local OBJECT_NAME = "bhack.rotate"
local b_rotate = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_rotate:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected a step count")
		self.steps = bhack.integer(args[1] or 1)
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_rotate:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_rotated(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_rotate:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_rotated, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_rotate:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		self.steps = bhack.integer(value)
	end)
end

-- ─────────────────────────────────────
function b_rotate:output_rotated(value)
	local list = bhack.expect_list(value)
	local result = {}
	if #list > 0 then
		local steps = self.steps % #list
		for i = 1, #list do
			result[i] = list[(i - 1 + steps) % #list + 1]
		end
	end
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
