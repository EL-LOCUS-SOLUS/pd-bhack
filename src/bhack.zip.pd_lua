local bhack = require("bhack")
local OBJECT_NAME = "bhack.zip"
local b_zip = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_zip:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected an inlet count")
		local count = bhack.integer(args[1] or 2, "an integer inlet count")
		assert(count >= 2, "expected at least two inlets")
		self.lists = {}
		self.inlets = count
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_zip:in_1_bang()
	for inlet = 1, self.inlets do
		if not self.lists[inlet] then
			return
		end
	end
	local length = #self.lists[1]
	for inlet = 2, self.inlets do
		length = math.min(length, #self.lists[inlet])
	end
	local result = {}
	for i = 1, length do
		local group = {}
		for inlet = 1, self.inlets do
			group[inlet] = self.lists[inlet][i]
		end
		result[i] = group
	end
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("list")
	out_dddd:output(1)
end

-- ─────────────────────────────────────
function b_zip:in_n(inlet, selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		self.lists[inlet] = bhack.expect_list(bhack.read_input(self, selector, atoms, true))
		if inlet == 1 then
			self:in_1_bang()
		end
	end)
end
