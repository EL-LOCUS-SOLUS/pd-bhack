local bhack = require("bhack")
local OBJECT_NAME = "bhack.interp"
local b_interp = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_interp:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected an interpolation amount")
		self.amount = self:interpolation_amount(args[1] or 0.5)
		self.inlets = 3
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_interp:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:output_interpolated(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_interp:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_interpolated, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_interp:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value, tag = bhack.read_input(self, selector, atoms)
		self.target, self.target_type = value, tag
	end)
end

-- ─────────────────────────────────────
function b_interp:in_3(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms)
		self.amount = self:interpolation_amount(value)
	end)
end

-- ─────────────────────────────────────
function b_interp:interpolate_pitch(value, target, amount)
	local midi = bhack.to_midi(value)
	assert(target ~= nil, "the input structures must match")
	local shifted = midi * (1 - amount) + bhack.to_midi(target) * amount
	return bhack.shifted_pitch(value, midi, shifted)
end

-- ─────────────────────────────────────
function b_interp:interpolate_values(value, target, amount, seen)
	if type(value) ~= "table" then
		assert(type(target) ~= "table", "the input structures must match")
		return self:interpolate_pitch(value, target, amount)
	end
	assert(target == nil or type(target) == "table", "the input structures must match")
	if seen[value] then
		assert(target == nil or seen[value] == target, "the input structures must match")
		return value
	end
	seen[value] = target or true

	if value.is_rest then
		assert(target == nil or target.is_rest, "the input structures must match")
		return value
	end
	local written = bhack.written_pitch(value)
	if written or value.midi ~= nil then
		local target_pitch = target and (bhack.written_pitch(target) or target.midi)
		assert(not target or target_pitch ~= nil, "the input structures must match")
		local changed = written and self:interpolate_pitch(written, target_pitch, amount)
		bhack.set_written_pitch(value, written, changed)
		if value.midi ~= nil then
			value.midi = self:interpolate_pitch(value.midi, target and (target.midi or target_pitch), amount)
		end
		return value
	end

	local field = (value.chords and "chords") or (value.notes and "notes")
	if field then
		assert(not target or target[field], "the input structures must match")
		value[field] = self:interpolate_values(value[field], target and target[field], amount, seen)
		return value
	end

	if target and not bhack.list_length(value) then
		assert(not bhack.list_length(target), "the input structures must match")
		for key in pairs(target) do
			assert(value[key] ~= nil, "the input structures must match")
		end
		for key, item in pairs(value) do
			local other = target[key]
			assert(other ~= nil, "the input structures must match")
			if type(item) == "number" or item ~= other then
				value[key] = self:interpolate_values(item, other, amount, seen)
			end
		end
		return value
	end

	bhack.expect_list(value, "pitches or a note, chord, voice, or nested list")
	if target then
		assert(bhack.list_length(target) == #value, "the input structures must match")
	end
	for i, item in ipairs(value) do
		value[i] = self:interpolate_values(item, target and target[i], amount, seen)
	end
	return value
end

-- ─────────────────────────────────────
function b_interp:interpolation_amount(value)
	local amount = bhack.finite_number(value, "an interpolation amount from 0 to 1")
	assert(amount >= 0 and amount <= 1, "expected an interpolation amount from 0 to 1")
	return amount
end

-- ─────────────────────────────────────
function b_interp:output_interpolated(value, tag)
	if self.target == nil then
		self.input, self.input_type = value, tag
		return
	end

	local result = self:interpolate_values(bhack.dddd:_deep_copy_table(value), self.target, self.amount, {})
	self.input, self.input_type = value, tag
	if self.amount == 1 then
		result = bhack.dddd:_deep_copy_table(self.target)
		tag = self.target_type
	end
	if type(result) == "number" then
		self:outlet(1, "float", { result })
	elseif type(result) == "string" then
		self:outlet(1, "symbol", { result })
	else
		local out_dddd = bhack.dddd:new_from_table(self, result)
		if tag then
			out_dddd:set_type(tag)
		end
		out_dddd:output(1)
	end
end
