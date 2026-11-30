local bhack = require("bhack")
local rhythm = require("score/functions/rhythm")
local hairpin_types = require("score/score-objects/constants").HAIRPIN_TYPES
local OBJECT_NAME = "bhack.retrograde"
local b_retrograde = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_retrograde:initialize(_, args)
	if args and #args > 0 then
		self:error("[bhack.retrograde] no creation arguments")
		return false
	end
	self.inlets = 1
	self.outlets = 1
	return true
end

-- ─────────────────────────────────────
function b_retrograde:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_retrograde(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_retrograde:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_retrograde, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_retrograde:reverse_weights(weights, position)
	local reversed = {}
	for i, entry in ipairs(weights) do
		local index = #weights + 1 - i
		if rhythm.is_tuplet_entry(entry) then
			entry[2] = self:reverse_weights(entry[2], position)
			reversed[index] = entry
		else
			local value = rhythm.rhythm_value(entry)
			local tied = value > 0 and position.tied
			if value > 0 and not tied then
				position.attacks = position.attacks + 1
			end
			reversed[index] = tied and tostring(value) .. "_" or value
			position.tied = type(entry) == "string"
			position.count = position.count + 1
		end
	end
	return reversed
end

-- ─────────────────────────────────────
function b_retrograde:reverse_ranges(value, count)
	if value.slurs then
		local slurs = {}
		for _, slur in ipairs(value.slurs) do
			local first, last = tonumber(slur.start_index or slur[1]), tonumber(slur.end_index or slur[2])
			assert(first and last and first < last, "expected slur start and end positions")
			if last <= count then
				slur.start_index, slur.end_index = count + 1 - last, count + 1 - first
				slurs[#slurs + 1] = slur
			end
		end
		value.slurs = slurs
	end
	if value.hairpins then
		local hairpins = {}
		for _, hairpin in ipairs(value.hairpins) do
			local first, last = tonumber(hairpin.start_index or hairpin[2]), tonumber(hairpin.end_index or hairpin[3])
			local kind = hairpin_types[hairpin.kind or hairpin[1]]
			assert(kind and first and last and first < last, "expected a hairpin type and start and end positions")
			-- Hairpins can extend to the boundary after the last event.
			if first < count + 1 then
				hairpin.start_index, hairpin.end_index = math.max(1, count + 2 - last), count + 2 - first
				hairpin.kind = kind == "crescendo" and "diminuendo" or "crescendo"
				hairpins[#hairpins + 1] = hairpin
			end
		end
		value.hairpins = hairpins
	end
end

-- ─────────────────────────────────────
function b_retrograde:reverse_tree(value)
	assert(type(value) == "table", "expected a rhythm tree")
	local tree = bhack.normalize_measures(bhack.dddd:_deep_copy_table(value), { 4, 4 })
	local position = { attacks = 0, count = 0 }
	for _, measure in ipairs(tree) do
		measure[2] = self:reverse_weights(measure[2], position)
		if measure.figures then
			measure.figures = bhack.reverse_list(measure.figures)
		end
	end
	for i = 1, #tree // 2 do
		local opposite = #tree + 1 - i
		tree[i], tree[opposite] = tree[opposite], tree[i]
	end
	self:reverse_ranges(tree, position.count)
	return tree, position.attacks, position.count
end

-- ─────────────────────────────────────
function b_retrograde:reverse_ties(chord)
	if type(chord) ~= "table" then
		return
	end
	if chord.tie_start ~= nil or chord.tie_stop ~= nil then
		chord.tie_start, chord.tie_stop = chord.tie_stop, chord.tie_start
	end
	for _, note in ipairs(chord.notes or chord) do
		if type(note) == "table" and (note.tie_start ~= nil or note.tie_stop ~= nil) then
			note.tie_start, note.tie_stop = note.tie_stop, note.tie_start
		end
	end
end

-- ─────────────────────────────────────
function b_retrograde:reverse_chords(chords, length)
	local reversed = {}
	for i = length, 1, -1 do
		local chord = bhack.dddd:_deep_copy_table(chords[math.min(i, #chords)] or { "C4" })
		self:reverse_ties(chord)
		reversed[#reversed + 1] = chord
	end
	return reversed
end

-- ─────────────────────────────────────
function b_retrograde:retrograde(value, tag)
	local kind = bhack.data_type(value, tag)
	if kind == "tree" then
		local reversed = self:reverse_tree(value)
		return reversed, "tree"
	end
	if kind == "voice" then
		assert(value.tree, "expected a voice with a rhythm tree")
		local tree, attacks, count = self:reverse_tree(value.tree)
		local reversed = bhack.dddd:_deep_copy_table(value)
		reversed.tree = tree
		reversed.chords = self:reverse_chords(value.chords or {}, attacks)
		self:reverse_ranges(reversed, count)
		return reversed, kind
	end
	if kind == "chord-seq" then
		local reversed = bhack.dddd:_deep_copy_table(value)
		local chords = bhack.expect_list(value.chords, "a chord sequence")
		reversed.chords = self:reverse_chords(chords, #chords)
		return reversed, kind
	end
	if kind == "note" or kind == "chord" or kind == "rest" then
		return bhack.dddd:_deep_copy_table(value), kind
	end
	local reversed = bhack.dddd:_deep_copy_table(bhack.reverse_list(bhack.expect_list(value)))
	for _, event in ipairs(reversed) do
		self:reverse_ties(event)
	end
	return reversed, "list"
end

-- ─────────────────────────────────────
function b_retrograde:output_retrograde(value, tag)
	local result, result_type = self:retrograde(value, tag)
	self.input, self.input_type = value, tag
	local out_dddd = bhack.dddd:new_from_table(self, result)
	if result_type then
		out_dddd:set_type(result_type)
	end
	out_dddd:output(1)
end
