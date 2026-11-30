local bhack = require("bhack")
local OBJECT_NAME = "bhack.quantize"
local b_quantize = pd.Class:new():register(OBJECT_NAME)

-- ─────────────────────────────────────
function b_quantize:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 4, "expected bpm, grid denominator, meter numerator and denominator")
		self.bpm = bhack.finite_number(args[1] or 120, "a positive tempo")
		assert(self.bpm > 0, "expected a positive tempo")
		self.meter = bhack.time_signature(args[3] or 4, args[4] or 4)
		self.grid = self:grid_denominator(args[2] or math.max(16, self.meter[2]), self.meter[2])
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_quantize:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value = bhack.read_input(self, selector, atoms, true)
		if value ~= nil then
			self:output_tree(value)
		end
	end)
end

-- ─────────────────────────────────────
function b_quantize:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.output_tree, self, self.input)
	end
end

-- ─────────────────────────────────────
function b_quantize:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms, true)
		local onsets = type(value) == "number" and { value } or bhack.expect_list(value, "onset values in milliseconds")
		self.onsets = #onsets > 0 and onsets or nil
	end)
end

-- ─────────────────────────────────────
function b_quantize:in_1_onsets(atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local onsets = bhack.read_input(self, "list", atoms, true)
		self:output_tree({ onsets = onsets })
	end)
end

-- ─────────────────────────────────────
function b_quantize:grid_denominator(value, denominator)
	local grid = bhack.integer(value, "a grid denominator")
	assert(
		grid >= denominator and grid <= 1024 and grid % denominator == 0,
		"expected a multiple of the meter denominator up to 1024"
	)
	return grid
end

-- ─────────────────────────────────────
function b_quantize:quantize(durations, onsets, end_ms)
	local bpm, grid, meter = self.bpm, self.grid, self.meter
	if durations then
		bhack.expect_list(durations, "duration values in milliseconds")
	end
	if onsets then
		bhack.expect_list(onsets, "onset values in milliseconds")
		assert(not durations or #durations == #onsets, "onset and duration counts must match")
	end
	assert(durations or onsets, "expected durations or onsets in milliseconds")
	local ticks_per_measure = math.tointeger(meter[1] * (grid / meter[2]))
	assert(ticks_per_measure, "measure exceeds the supported tick range")
	local ms_per_tick = (60000 / bpm) * (4 / grid)
	assert(ms_per_tick > 0 and ms_per_tick < math.huge, "tempo is outside the timing range")
	local tree = { type = "tree", bpm = bpm }
	local cursor = { tick = 0, ticks_per_measure = ticks_per_measure }

	local elapsed, previous_onset = 0, nil
	for i = 1, #(durations or onsets) do
		local start = onsets and bhack.finite_number(onsets[i], "finite onsets in milliseconds") or elapsed
		assert(
			start >= 0 and (not previous_onset or start > previous_onset),
			"onsets must be nonnegative and increasing"
		)
		local duration
		if durations then
			duration = bhack.finite_number(durations[i], "finite durations in milliseconds")
		elseif onsets[i + 1] then
			duration = bhack.finite_number(onsets[i + 1]) - start
		elseif end_ms ~= nil then
			duration = bhack.finite_number(end_ms) - start
			assert(duration > 0, "end_ms must follow the final onset")
		else
			duration = previous_onset and start - previous_onset or ms_per_tick
		end
		assert(duration ~= 0 and (durations or duration > 0), "each event needs a nonzero duration")
		elapsed = start + math.abs(duration)
		-- Snap absolute boundaries to avoid accumulating rounding errors.
		local onset, finish = self:snap(start, ms_per_tick), self:snap(elapsed, ms_per_tick)
		assert(finish > onset, "an event is shorter than the grid resolution")
		assert(onset >= cursor.tick, "events overlap on the quantized grid")
		self:append_span(tree, cursor, onset, true)
		self:append_span(tree, cursor, finish, duration < 0)
		previous_onset = start
	end
	local remaining = -cursor.tick % ticks_per_measure
	if remaining > 0 then
		cursor.weights[#cursor.weights + 1] = -remaining
	end
	return tree
end

-- ─────────────────────────────────────
function b_quantize:output_tree(value)
	local durations, onsets, end_ms = type(value) == "number" and { value } or value, self.onsets
	if type(value) == "table" and (value.durations or value.onsets) then
		durations, onsets, end_ms = value.durations, value.onsets, value.end_ms
	end
	local result = self:quantize(durations, onsets, end_ms)
	self.input = value
	local out_dddd = bhack.dddd:new_from_table(self, result)
	out_dddd:set_type("tree")
	out_dddd:output(1)
end

-- ─────────────────────────────────────
function b_quantize:snap(time, ms_per_tick)
	local tick = math.tointeger(math.floor(time / ms_per_tick + 0.5))
	assert(tick and tick >= 0, "time exceeds the supported tick range")
	return tick
end

-- ─────────────────────────────────────
function b_quantize:append_span(tree, cursor, finish, rest)
	local weights = cursor.weights
	local ticks_per_measure = cursor.ticks_per_measure
	while cursor.tick < finish do
		local offset = cursor.tick % ticks_per_measure
		if offset == 0 then
			weights = {}
			tree[#tree + 1] = { self.meter, weights }
		end
		local count = math.min(finish - cursor.tick, ticks_per_measure - offset)
		cursor.tick = cursor.tick + count
		if rest then
			weights[#weights + 1] = -count
		elseif cursor.tick < finish then
			weights[#weights + 1] = tostring(count) .. "_"
		else
			weights[#weights + 1] = count
		end
	end
	cursor.weights = weights
end
