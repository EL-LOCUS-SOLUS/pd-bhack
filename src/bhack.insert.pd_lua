local bhack = require("bhack")
local OBJECT_NAME = "bhack.insert"
local b_insert = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_insert:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected an insertion index")
		self.index = bhack.list_index(args[1] or 1)
		self.inlets = 3
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_insert:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_inserted(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_insert:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_inserted, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_insert:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		self.items = bhack.list_length(value) and value or { value }
	end)
end

-- ─────────────────────────────────────
function b_insert:in_3(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		self.index = bhack.list_index(value)
	end)
end

-- ─────────────────────────────────────
function b_insert:output_inserted(value)
	local list = bhack.expect_list(value)
	local index = bhack.resolve_index(self.index, #list)
	assert(index >= 1 and index <= #list + 1, "insertion index out of range")
	if not self.items then
		self.input = value
		return
	end
	local result = {}
	for i = 1, index - 1 do
		result[#result + 1] = list[i]
	end
	bhack.append_list(result, self.items)
	for i = index, #list do
		result[#result + 1] = list[i]
	end
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
