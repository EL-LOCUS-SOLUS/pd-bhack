local bhack = require("bhack")
local OBJECT_NAME = "bhack.slice"
local b_slice = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_slice:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 2, "expected a first and last index")
		self.first = bhack.list_index(args[1] or 1)
		self.last = bhack.list_index(args[2] or -1)
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_slice:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_slice(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_slice:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_slice, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_slice:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		local indices = type(value) == "table" and bhack.expect_list(value) or { value }
		assert(#indices == 1 or #indices == 2, "expected a first and optional last index")
		local first = bhack.list_index(indices[1])
		local last = indices[2] and bhack.list_index(indices[2]) or self.last
		self.first, self.last = first, last
	end)
end

-- ─────────────────────────────────────
function b_slice:output_slice(value)
	local list = bhack.expect_list(value)
	local first = math.max(1, bhack.resolve_index(self.first, #list))
	local last = math.min(#list, bhack.resolve_index(self.last, #list))
	local result = {}
	for i = first, last do
		result[#result + 1] = list[i]
	end
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
