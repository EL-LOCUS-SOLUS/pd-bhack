local bhack = require("bhack")
local OBJECT_NAME = "bhack.remove"
local b_remove = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_remove:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		self.indices = self:indices(#args > 0 and args or { 1 })
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_remove:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_remaining(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_remove:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_remaining, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_remove:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		self.indices = self:indices(type(value) == "table" and bhack.expect_list(value) or { value })
	end)
end

-- ─────────────────────────────────────
function b_remove:indices(values)
	local result = {}
	for i, value in ipairs(values) do
		result[i] = bhack.list_index(value)
	end
	return result
end

-- ─────────────────────────────────────
function b_remove:output_remaining(value)
	local list = bhack.expect_list(value)
	local omit = {}
	for _, index in ipairs(self.indices) do
		local position = bhack.resolve_index(index, #list)
		assert(position >= 1 and position <= #list, "removal index out of range")
		omit[position] = true
	end
	local result = {}
	for i, item in ipairs(list) do
		if not omit[i] then
			result[#result + 1] = item
		end
	end
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
