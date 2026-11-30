local bhack = require("bhack")
local OBJECT_NAME = "bhack.equal"
local b_equal = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_equal:initialize(_, args)
	if args and #args > 0 then
		self:error("[bhack.equal] no creation arguments")
		return false
	end
	self.inlets = 2
	self.outlets = 1
	return true
end

-- ─────────────────────────────────────
function b_equal:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_equal(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_equal:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_equal, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_equal:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value, tag = bhack.read_input(self, selector, atoms)
		self.operand, self.operand_type = value, tag
	end)
end

-- ─────────────────────────────────────
function b_equal:equal_values(a, b, seen)
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	local matches = seen[a]
	if not matches then
		matches = {}
		seen[a] = matches
	elseif matches[b] then
		return true
	end
	matches[b] = true
	for key, value in pairs(a) do
		if not self:equal_values(value, b[key], seen) then
			return false
		end
	end
	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- ─────────────────────────────────────
function b_equal:output_equal(value, tag)
	self.input, self.input_type = value, tag
	if self.operand == nil then
		return
	end
	local same_type = bhack.data_type(value, tag) == bhack.data_type(self.operand, self.operand_type)
	local equal = same_type and self:equal_values(value, self.operand, {})
	self:outlet(1, "float", { equal and 1 or 0 })
end
