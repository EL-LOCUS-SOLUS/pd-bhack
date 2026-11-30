local bhack = require("bhack")
local rhythm = require("score/functions/rhythm")
local OBJECT_NAME = "bhack.rhythmtree"
local b_rhythmtree = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_rhythmtree:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 2, "expected a meter numerator and denominator")
		self.meter = bhack.time_signature(args[1] or 4, args[2] or 4)
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_rhythmtree:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms, false)
		self:output_tree(self:build_tree(value, self.meter, tag))
	end)
end

-- ─────────────────────────────────────
function b_rhythmtree:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		self:set_meter(bhack.expect_list(value, "a meter numerator and denominator"))
	end)
end

-- ─────────────────────────────────────
function b_rhythmtree:in_1_bang()
	if self.tree then
		self:output_tree(self.tree)
	else
		local weights = {}
		for i = 1, self.meter[1] do
			weights[i] = 1
		end
		self:output_tree(self:build_tree(weights, self.meter))
	end
end

-- ─────────────────────────────────────
function b_rhythmtree:in_1_meter(atoms)
	bhack.attempt(self, OBJECT_NAME, self.set_meter, self, atoms)
end

-- ─────────────────────────────────────
function b_rhythmtree:in_1_append(atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local added = self:build_tree(bhack.read_input(self, "list", atoms, false), self.meter)
		local value = self.tree and bhack.dddd:_deep_copy_table(self.tree) or { type = "tree" }
		for _, measure in ipairs(added) do
			value[#value + 1] = measure
		end
		self:output_tree(value)
	end)
end

-- ─────────────────────────────────────
function b_rhythmtree:in_1_remove(atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(self.tree and #atoms == 1, "expected a measure index")
		local index = bhack.resolve_index(bhack.list_index(atoms[1]), #self.tree)
		assert(index >= 1 and index <= #self.tree, "measure index out of range")
		local value = bhack.dddd:_deep_copy_table(self.tree)
		table.remove(value, index)
		self:output_tree(value)
	end)
end

-- ─────────────────────────────────────
function b_rhythmtree:in_1_clear()
	self:output_tree({ type = "tree" })
end

-- ─────────────────────────────────────
function b_rhythmtree:build_tree(value, meter, tag)
	if type(value) == "number" or type(value) == "string" then
		value = { value }
	end
	assert(type(value) == "table", "expected rhythm weights or a tree")
	meter = meter or default_meter
	local tree
	if
		tag == "tree"
		or value.type == "tree"
		or bhack.explicit_measure(value[1])
		or bhack.implicit_measure(value[1])
	then
		tree = bhack.dddd:_deep_copy_table(value)
	elseif
		bhack.explicit_measure(value) or (bhack.implicit_measure(value) and not rhythm.is_tuplet_entry(value[1]))
	then
		tree = { bhack.dddd:_deep_copy_table(value) }
	else
		tree = { { meter, bhack.dddd:_deep_copy_table(value) } }
	end
	return bhack.normalize_measures(tree, meter)
end

-- ─────────────────────────────────────
function b_rhythmtree:set_meter(atoms)
	assert(#atoms == 2, "expected a meter numerator and denominator")
	self.meter = bhack.time_signature(atoms[1], atoms[2])
end

-- ─────────────────────────────────────
function b_rhythmtree:output_tree(value)
	self.tree = value
	local out_dddd = bhack.dddd:new_from_table(self, value)
	out_dddd:set_type("tree")
	out_dddd:output(1)
end
