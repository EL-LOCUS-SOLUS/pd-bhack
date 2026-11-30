local bhack = require("bhack")
local OBJECT_NAME = "bhack.type"
local b_type = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_type:initialize(_, args)
	if args and #args > 0 then
		self:error("[bhack.type] no creation arguments")
		return false
	end
	self.inlets = 1
	self.outlets = 1
	return true
end

-- ─────────────────────────────────────
function b_type:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_type(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_type:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_type, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_type:output_type(value, tag)
	self.input, self.input_type = value, tag
	self:outlet(1, "symbol", { bhack.data_type(value, tag) })
end
