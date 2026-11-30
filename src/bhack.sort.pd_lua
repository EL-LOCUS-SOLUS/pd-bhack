local bhack = require("bhack")
local OBJECT_NAME = "bhack.sort"
local b_sort = pd.Class:new():register(OBJECT_NAME)

local sort_rank = { number = 1, string = 2, boolean = 3 }

-- ─────────────────────────────────────
function b_sort:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		self:sort_options(args)
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_sort:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_sorted(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_sort:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_sorted, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_sort:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		self:sort_options(type(value) == "table" and bhack.expect_list(value) or { value })
	end)
end

-- ─────────────────────────────────────
function b_sort:sort_options(args)
	assert(#args <= 2, "expected a field and asc or desc")
	local field, direction = args[1], args[2]
	if not direction and (field == "asc" or field == "desc") then
		direction, field = field, self.field
	end
	assert(not direction or direction == "asc" or direction == "desc", "sort order must be asc or desc")
	assert(field == nil or type(field) == "string" or type(field) == "number", "expected a field name or index")
	self.field, self.descending = field, direction == "desc"
end

-- ─────────────────────────────────────
function b_sort:output_sorted(value)
	local list = bhack.expect_list(value)
	local entries = {}
	for i, item in ipairs(list) do
		local key = item
		if self.field ~= nil then
			assert(type(item) == "table", "expected a record at element " .. i)
			key = item[self.field]
		end
		local key_type = type(key)
		local rank = sort_rank[key_type]
		assert(rank and key == key, "expected a sortable value at element " .. i)
		if key_type == "boolean" then
			key = key and 1 or 0
		end
		entries[i] = { index = i, key = key, rank = rank }
	end
	table.sort(entries, function(a, b)
		if a.rank == b.rank and a.key == b.key then
			return a.index < b.index
		end
		if self.descending then
			a, b = b, a
		end
		if a.rank == b.rank then
			return a.key < b.key
		end
		return a.rank < b.rank
	end)
	local result = {}
	for i, entry in ipairs(entries) do
		result[i] = list[entry.index]
	end
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end
