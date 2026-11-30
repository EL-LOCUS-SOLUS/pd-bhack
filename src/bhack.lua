local M = {}

local dddd = require("dddd")
local score = require("score/score")
local utils = require("score/functions/utils")
local pitch = require("score/functions/pitch")
local rhythm = require("score/functions/rhythm")

_G.bhack_outlets = _G.bhack_outlets or {}
_G.bhack_global_var = _G.bhack_global_var or {}

-- sub packages
M.dddd = dddd
M.score = score
M.utils = utils

--╭─────────────────────────────────────╮
--│         dddd output method          │
--╰─────────────────────────────────────╯
-- This add in case use wants to use it without connections
-- ─────────────────────────────────────
function M.add_global_var(id, value)
	_G.bhack_global_var[id] = value
end

-- ─────────────────────────────────────
function M.get_global_var(id)
	return _G.bhack_global_var[id]
end

-- ─────────────────────────────────────
function M.random_outid()
	return tostring({}):match("0x[%x]+")
end

local tagged = { note = true, chord = true, ["chord-seq"] = true, voice = true, tree = true }

-- ─────────────────────────────────────
local function unwrap_list(value, atoms)
	if
		type(atoms) == "table"
		and #atoms > 0
		and type(value) == "table"
		and type(value[1]) == "table"
		and next(value) == 1
		and next(value, 1) == nil
	then
		return value[1]
	end
	return value
end

-- ─────────────────────────────────────
function M.read_input(object, selector, atoms, unwrap)
	local id
	if selector == "dddd" then
		id = assert(atoms[1], "expected a live dddd message")
	elseif tagged[selector] and #atoms == 2 and atoms[1] == "dddd" then
		id = atoms[2]
	end
	if id then
		local message = assert(dddd:new_from_id(object, id), "expected a live dddd message")
		local original = _G.dddd_outlets[id]
		local has_metadata = type(original) == "table" and type(original.get_type) == "function"
		-- Older dddd versions omit the type when receiving a copy.
		local tag = has_metadata and original:get_type()
		tag = tag or message:get_type() or (tagged[selector] and selector or nil)
		local value = message:get_table()
		if unwrap then
			value = unwrap_list(value, has_metadata and original.atoms)
		end
		return value, tag
	end
	if selector == "float" or selector == "symbol" then
		return atoms[1]
	end
	if selector ~= "list" then
		if #atoms == 0 then
			return selector
		end
		atoms = { selector, table.unpack(atoms) }
	end
	local value = assert(dddd:new(object, atoms):get_table(), "invalid list")
	return unwrap and unwrap_list(value, atoms) or value
end

-- ─────────────────────────────────────
function M.attempt(object, name, action, ...)
	local ok, result = pcall(action, ...)
	if not ok then
		object:error("[" .. name .. "] " .. tostring(result):gsub("^.-:%d+: ", ""))
		return false
	end
	return result
end

-- ─────────────────────────────────────
function M.list_length(value)
	if type(value) ~= "table" then
		return nil
	end
	local length, count = #value, 0
	for key in pairs(value) do
		if math.type(key) ~= "integer" or key < 1 or key > length then
			return nil
		end
		count = count + 1
	end
	if length == count then
		return length
	end
end

-- ─────────────────────────────────────
function M.expect_list(value, description)
	assert(M.list_length(value), "expected " .. (description or "a list"))
	return value
end

-- ─────────────────────────────────────
function M.data_type(value, tag)
	if tag then
		return tag
	end
	if type(value) ~= "table" then
		return type(value)
	end
	if type(value.type) == "string" then
		return value.type
	end
	if value.is_rest then
		return "rest"
	end
	if type(value.tree) == "table" or type(value.measures) == "table" then
		return "voice"
	end
	if type(value.chords) == "table" then
		return "chord-seq"
	end
	if type(value.notes) == "table" then
		return "chord"
	end
	local note_name = M.written_pitch(value)
	if
		type(value.midi) == "number" or (type(note_name) == "string" and note_name:match("^[A-Ga-g][#b%^v+%-]*%d+$"))
	then
		return "note"
	end
	return M.list_length(value) and "list" or "dictionary"
end

-- ─────────────────────────────────────
function M.finite_number(value, description)
	assert(type(value) == "number" and math.abs(value) < math.huge, "expected " .. (description or "a finite number"))
	return value
end

-- ─────────────────────────────────────
function M.integer(value, description)
	local integer = type(value) == "number" and math.tointeger(value)
	assert(integer, "expected " .. (description or "an integer"))
	return integer
end

-- ─────────────────────────────────────
function M.list_index(value)
	local index = M.integer(value, "a nonzero integer index")
	assert(index ~= 0, "indices start at 1 or count back from -1")
	return index
end

-- ─────────────────────────────────────
function M.resolve_index(index, length)
	if index < 0 then
		return length + index + 1
	end
	return index
end

-- ─────────────────────────────────────
function M.append_list(target, source)
	for _, value in ipairs(source) do
		target[#target + 1] = value
	end
end

-- ─────────────────────────────────────
function M.reverse_list(list)
	local result = {}
	for i = #list, 1, -1 do
		result[#result + 1] = list[i]
	end
	return result
end

-- ─────────────────────────────────────
function M.file_path(object, filename)
	if type(filename) ~= "string" or filename == "" then
		return nil, "expected a filename"
	end
	if filename:match("^[/\\]") or filename:match("^%a:[/\\]") then
		return filename
	end
	local directory = object._canvaspath
	if type(directory) == "string" and directory ~= "" then
		return directory .. "/" .. filename
	end
	return filename
end

-- ─────────────────────────────────────
function M.time_signature(numerator, denominator)
	local beats = M.integer(numerator, "a positive meter numerator")
	local unit = M.integer(denominator, "a power-of-two meter denominator")
	assert(beats > 0, "expected a positive meter numerator")
	assert(unit <= 1024 and utils.is_power_of_two(unit), "expected a power-of-two denominator up to 1024")
	return { beats, unit }
end

-- ─────────────────────────────────────
function M.explicit_measure(value)
	return type(value) == "table"
		and #value == 2
		and type(value[1]) == "table"
		and #value[1] == 2
		and type(value[1][1]) == "number"
		and type(value[1][2]) == "number"
		and type(value[2]) == "table"
end

-- ─────────────────────────────────────
function M.implicit_measure(value)
	return type(value) == "table" and #value == 1 and type(value[1]) == "table"
end

-- ─────────────────────────────────────
local function validate_finite_weights(weights)
	for _, entry in ipairs(M.expect_list(weights, "a list of rhythm weights")) do
		M.finite_number(rhythm.rhythm_value(entry), "a finite rhythm weight")
		if rhythm.is_tuplet_entry(entry) then
			validate_finite_weights(entry[2])
		end
	end
end

-- ─────────────────────────────────────
function M.normalize_measures(tree, meter)
	tree.type = "tree"
	for i = 1, #tree do
		local measure = tree[i]
		if M.explicit_measure(measure) then
			meter = M.time_signature(table.unpack(measure[1]))
		else
			assert(M.implicit_measure(measure), "expected meter and weights in measure " .. i)
			measure[2] = measure[1]
		end
		rhythm.validate_rhythm_tree(measure[2])
		validate_finite_weights(measure[2])
		measure[1] = meter
	end
	return tree
end

local pitch_fields = { "pitch", "raw", "note" }

-- ─────────────────────────────────────
function M.to_midi(value)
	if type(value) == "string" then
		pitch.parse_pitch(value)
		value = utils.n2m(value)
	end
	return M.finite_number(value, "a MIDI pitch or note name such as C4")
end

-- ─────────────────────────────────────
function M.written_pitch(note)
	return note.pitch or note.raw or note.note
end

-- ─────────────────────────────────────
function M.set_written_pitch(note, previous, changed)
	for _, field in ipairs(pitch_fields) do
		if note[field] ~= nil then
			note[field] = changed
		end
	end
	if changed and changed ~= previous then
		note.accidental_glyph = nil
		if note.letter or note.octave then
			note.letter, note.accidental, note.octave = pitch.parse_pitch(changed)
		end
	end
end

-- ─────────────────────────────────────
function M.shifted_pitch(value, midi, shifted)
	M.finite_number(shifted, "a finite resulting pitch")
	if type(value) == "number" then
		return shifted
	end
	if shifted == midi then
		return value
	end
	local name = utils.m2n(shifted, "96edo")
	-- The score parser uses a leading minus as an accidental.
	assert(not name:match("%-%d+$"), "resulting written pitch is below octave 0")
	return name
end

-- ─────────────────────────────────────
local function shift_pitch(value, shift)
	local midi = M.to_midi(value)
	return M.shifted_pitch(value, midi, shift(midi))
end

-- ─────────────────────────────────────
local function shift_pitches(value, shift, seen)
	if type(value) ~= "table" then
		return shift_pitch(value, shift)
	end
	if seen[value] or value.is_rest then
		return value
	end
	seen[value] = true

	local written = M.written_pitch(value)
	if written or value.midi ~= nil then
		local changed = written and shift_pitch(written, shift)
		M.set_written_pitch(value, written, changed)
		if value.midi ~= nil then
			value.midi = shift_pitch(value.midi, shift)
		end
		return value
	end

	local field = (value.chords and "chords") or (value.notes and "notes")
	if field then
		value[field] = shift_pitches(value[field], shift, seen)
		return value
	end

	M.expect_list(value, "pitches or a note, chord, voice, or nested list")
	for i, item in ipairs(value) do
		value[i] = shift_pitches(item, shift, seen)
	end
	return value
end

-- ─────────────────────────────────────
function M.shift_pitches(object, value, shift, state)
	return shift_pitches(dddd:_deep_copy_table(value), function(midi)
		return shift(object, midi, state)
	end, {})
end

-- ─────────────────────────────────────
return M
