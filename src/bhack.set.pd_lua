local b_set = pd.Class:new():register("bhack.set")
local bhack = require("bhack")

-- ─────────────────────────────────────
function b_set:initialize(_, args)
	if not args or #args == 0 then
		self:error("[bhack.set] expected field names or indices")
		return false
	end

	for _, field in ipairs(args) do
		local field_type = type(field)

		if (field_type ~= "string" and field_type ~= "number") or field ~= field then
			self:error("[bhack.set] invalid field name or index")
			return false
		end
	end

	self.fields = args
	self.values = {}

	self.inlets = #args + 1
	self.outlets = 1

	return true
end

-- ─────────────────────────────────────
function b_set:in_1_dddd(atoms)
	for i, field in ipairs(self.fields) do
		if self.values[i] == nil then
			self:error("[bhack.set] missing value for " .. tostring(field))
			return
		end
	end

	local dddd = bhack.dddd:new_from_id(self, atoms[1])

	if not dddd then
		self:error("[bhack.set] invalid dddd")
		return
	end

	local data = dddd:get_table()

	if type(data) ~= "table" then
		self:error("[bhack.set] expected a dddd table")
		return
	end

	for i, field in ipairs(self.fields) do
		data[field] = self.values[i]
	end

	bhack.dddd:new_from_table(self, data):output(1)
end

-- ─────────────────────────────────────
function b_set:in_n(inlet, selector, atoms)
	if inlet == 1 then
		self:error("[bhack.set] expected dddd")
		return
	end

	local index = inlet - 1

	if selector == "float" or selector == "symbol" then
		self.values[index] = atoms[1]
	elseif selector == "dddd" then
		local dddd = bhack.dddd:new_from_id(self, atoms[1])

		if dddd then
			self.values[index] = dddd:get_table()
		end
	elseif selector == "list" then
		self.values[index] = bhack.dddd:new(self, atoms):get_table()
	elseif #atoms == 0 then
		self.values[index] = selector
	else
		self.values[index] = bhack.dddd:new(self, { selector, table.unpack(atoms) }):get_table()
	end
end
