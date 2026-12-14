local b_chords = pd.Class:new():register("bhack.chord-seq")
local bhack = require("bhack")
local chord_data = require("score/functions/chords")
local pd_layout = require("score/compatibility/pd_layout")
local pd_theme = require("score/compatibility/pd_theme")

pd_layout.install(b_chords, true)

-- local m2n = require("bhack").utils.m2n
local n2m = require("bhack").utils.n2m

--╭─────────────────────────────────────╮
--│           Object Creator            │
--╰─────────────────────────────────────╯
function b_chords:initialize(_, args)
	self.inlets = 2
	self.outlets = 3

	-- Material
	self.CHORDS = assert(chord_data.sequence({ "C4" })).chords
	self.pending_chords = nil
	self.pending_onsets = nil
	self.rhythm_tree_spec = { { { 4, 4 }, { 1, 1, 1, 1 } } } -- default input
	self.current_clef_key = "g"

	-- Geometry
	pd_layout.initialize(self, bhack.score, args, 200, 80)

	-- Playback
	self.playclock = pd.Clock:new():register(self, "playing_clock")
	self.clear_after_play = pd.Clock:new():register(self, "clear_playbar")
	self.explicit_onsets = nil
	self.playback_onsets = nil
	self.playbar_position = 0
	self.is_playing = false
	self.bpm = 120
	self.entry = nil
	self.previous_entry = nil
	self.last_valid_position = nil

	-- Initialize Score
	self.Score:set_material({
		clef = self.current_clef_key,
		render_tree = false,
		paginate_chords = true,
		tree = self.rhythm_tree_spec,
		chords = self.CHORDS,
		bpm = self.bpm,
		draw = true,
	})
	self.svg = self.Score:getsvg()

	return true
end

-- ─────────────────────────────────────
local function release_entry(self, entry)
	local chord = entry and entry.chord
	if chord and chord.notes then
		for i = 1, #chord.notes do
			local pitchname = chord.notes[i].raw
			local midi = n2m(pitchname)
			self:outlet(1, "list", { midi, 0 })
		end
	end
end

-- ─────────────────────────────────────
function b_chords:midiout()
	local entry, previous = self.entry, self.previous_entry
	local previous_chord = previous and previous.chord
	if previous_chord and not (previous_chord.is_tied or previous_chord.is_rest) then
		release_entry(self, previous)
	end
	if
		self.entry == entry
		and entry
		and entry.chord
		and not entry.is_rest
		and not (previous_chord and previous_chord.is_tied)
	then
		for _, note in ipairs(entry.chord.notes) do
			self:outlet(1, "list", { n2m(note.raw), 60 })
			if self.entry ~= entry then
				return
			end
		end
	end
end

-- ─────────────────────────────────────
local function reset_playback(self)
	local entry = self.entry or self.previous_entry
	self.previous_entry = nil
	self.entry = nil
	self.last_valid_position = nil
	self.playback_onsets = nil
	self.is_playing = false
	self.playbar_position = 0
	return entry
end

-- ─────────────────────────────────────
function b_chords:clear_playbar()
	release_entry(self, reset_playback(self))
	self:outlet(2, "bang", { "bang" })
	self:repaint(2)
end

-- ─────────────────────────────────────
local function finish_playback(self)
	if self.entry then
		self.clear_after_play:delay(self.entry.duration or 0)
	else
		self:clear_playbar()
	end
end

-- ─────────────────────────────────────
function b_chords:playing_clock()
	if not self.is_playing then
		return
	end

	local position = self.playbar_position + 1
	self.playbar_position = position
	local entry, next_delay
	local onsets = self.playback_onsets
	if onsets then
		local onset = onsets[position]
		local chord = self.Score:get_ctx().chords[onset.index]
		entry = { index = onset.index, chord = chord, is_rest = chord.is_rest, duration = chord.duration }
		local next_onset = onsets[position + 1]
		next_delay = next_onset and next_onset.time - onset.time
	elseif position > (self.last_onset or 0) then
		finish_playback(self)
		return
	else
		entry = self.onsets[position]
		next_delay = 1
	end

	if entry ~= nil then
		local svg, position, page_changed = self.Score:getsvg(entry.index)
		self.svg = svg
		self.last_valid_position = position

		self.previous_entry = self.entry
		self.entry = entry
		self:midiout()
		if self.entry ~= entry then
			return
		end
		if page_changed then
			self:repaint()
		else
			self:repaint(2)
		end
	end

	if next_delay then
		self.playclock:delay(next_delay)
	else
		finish_playback(self)
	end
end

-- ─────────────────────────────────────
local function build_candidate_score(self, chords)
	local score = pd_layout.new_score_like(self, bhack.score)
	score:set_material({
		clef = self.current_clef_key,
		render_tree = false,
		paginate_chords = true,
		tree = self.rhythm_tree_spec,
		chords = chords,
		bpm = self.bpm,
		draw = true,
	})
	return score, score:getsvg()
end

-- ─────────────────────────────────────
local function update_sequence(self, chords, onsets)
	if onsets and #chords ~= #onsets then
		-- Keep the latest inputs until both inlets agree on the sequence length.
		self.pending_chords = chords
		self.pending_onsets = onsets
		return
	end
	self.pending_chords = nil
	self.pending_onsets = nil
	if chords == self.CHORDS then
		self.explicit_onsets = onsets
		return
	end

	local ok, candidate_score, candidate_svg = pcall(build_candidate_score, self, chords)
	if not ok then
		self:error("[bhack.chord-seq] ignored invalid input; keeping the current score: " .. tostring(candidate_score))
		return
	end

	self.CHORDS = chords
	self.explicit_onsets = onsets
	self.Score = candidate_score
	self.svg = candidate_svg
	self.last_valid_position = nil
	if self.playback_onsets and #self.playback_onsets ~= #self.CHORDS then
		-- The current run still uses the onset list it started with.
		self:in_1_stop()
	elseif self.is_playing and not self.playback_onsets then
		self.onsets, self.last_onset = self.Score:get_onsets()
	end
	self:repaint()
	self:in_1_bang()
end

-- ─────────────────────────────────────
local function apply_chords_payload(self, value)
	local sequence, err = chord_data.sequence(value)
	if not sequence then
		self:error("[bhack.chord-seq] ignored " .. err .. "; keeping the current score")
		return
	end
	update_sequence(self, sequence.chords, self.pending_onsets or self.explicit_onsets)
end

--╭─────────────────────────────────────╮
--│           Object Methods            │
--╰─────────────────────────────────────╯
local function update_score_view(self)
	local svg, position = self.Score:getsvg()
	self.svg = svg
	if self.last_valid_position then
		self.last_valid_position = position
	end
end

function b_chords:refresh_score_view()
	update_score_view(self)
	self:repaint()
end

-- ─────────────────────────────────────
function b_chords:in_1_bpm(args)
	local bpm = tonumber(args and args[1])
	if bpm and bpm > 0 and bpm < math.huge then
		self.bpm = bpm
		self.Score:set_bpm(bpm)
		if self.is_playing and not self.playback_onsets then
			self.onsets, self.last_onset = self.Score:get_onsets()
		end
	end
end

-- ─────────────────────────────────────
function b_chords:in_1_float(f)
	if f == 1 then
		self:in_1_play()
	else
		self:in_1_stop()
	end
end

-- ─────────────────────────────────────
function b_chords:in_1_play()
	if self.pending_chords then
		local message = "[bhack.chord-seq] onset count must match the sequence length (expected %d, received %d)"
		self:error(message:format(#self.pending_chords, #self.pending_onsets))
		return
	end
	if self.is_playing then
		self:in_1_stop()
	end
	self.entry = nil
	self.previous_entry = nil
	self.last_valid_position = nil
	self.playback_onsets = self.explicit_onsets
	local first_delay = 1
	if self.playback_onsets then
		self.playbar_position = 0
		first_delay = self.playback_onsets[1].time
	else
		self.onsets, self.last_onset = self.Score:get_onsets()
		self.playbar_position = -1
	end
	self.is_playing = true
	self.playclock:delay(first_delay)
end

-- ─────────────────────────────────────
function b_chords:in_1_stop()
	self.playclock:unset()
	self.clear_after_play:unset()
	release_entry(self, reset_playback(self))
	self:repaint(2)
end

-- ─────────────────────────────────────
function b_chords:in_1_dddd(atoms)
	local id = atoms[1]
	local dddd = bhack.dddd:new_from_id(self, id)

	if dddd == nil then
		error("dddd not found")
	end

	apply_chords_payload(self, dddd:get_table())
end

-- ─────────────────────────────────────
function b_chords:in_1_list(atoms)
	apply_chords_payload(self, bhack.dddd:new(self, atoms):get_table())
end

-- ─────────────────────────────────────
local function parse_onsets(times)
	local list_error = "expected a list of onset times in milliseconds"
	if type(times) ~= "table" then
		return nil, list_error
	end
	-- A parenthesized list passed through bhack.define arrives as one sublist.
	if type(times[1]) == "table" and next(times) == 1 and next(times, 1) == nil then
		times = times[1]
	end

	local count = #times
	local onsets = {}
	for index, time in pairs(times) do
		if math.type(index) ~= "integer" or index < 1 or index > count then
			return nil, list_error
		end
		if type(time) ~= "number" or not (time >= 0 and time < math.huge) then
			return nil, ("onset %d must be a finite, nonnegative number in milliseconds"):format(index)
		end
		onsets[#onsets + 1] = { index = index, time = time }
	end
	if #onsets ~= count then
		return nil, list_error
	end
	table.sort(onsets, function(a, b)
		if a.time == b.time then
			return a.index < b.index
		end
		return a.time < b.time
	end)
	return onsets
end

-- ─────────────────────────────────────
function b_chords:in_2_dddd(atoms)
	local ok, data = pcall(bhack.dddd.new_from_id, bhack.dddd, self, atoms[1])
	if not ok or not data then
		self:error("[bhack.chord-seq] expected a dddd with onset times")
		return
	end
	local onsets, err = parse_onsets(data:get_table())
	if not onsets then
		self:error("[bhack.chord-seq] " .. err)
		return
	end
	update_sequence(self, self.pending_chords or self.CHORDS, onsets)
end

-- ─────────────────────────────────────
function b_chords:in_2_clear()
	self.explicit_onsets = nil
	update_sequence(self, self.pending_chords or self.CHORDS, nil)
end

-- ─────────────────────────────────────
function b_chords:in_1_bang()
	local data = bhack.dddd:new_from_table(self, { type = "chord-seq", chords = self.CHORDS })
	data:set_type("chord-seq")
	data:output(3)
end

-- ─────────────────────────────────────
function b_chords:in_1_save(atoms)
	local path = atoms[1]
	if type(path) ~= "string" then
		error("Invalid path for saving score")
	end

	-- save the self.svg to file
	if self.svg == nil then
		error("SVG is nil")
	end
	local file, err = io.open(path, "w")
	if not file then
		error("Error opening file for writing: " .. tostring(err))
	end
	file:write(self.svg)
	file:close()
end

-- ─────────────────────────────────────
function b_chords:paint(g)
	if pd_layout.sync_score_size(self) then
		update_score_view(self)
	end
	pd_theme.paint_score(g, self.svg)
end

-- ─────────────────────────────────────
function b_chords:paint_layer_2(g)
	local padding = 4
	pd_theme.set_foreground(g)

	if self.is_playing then
		local triangle_size = 5
		local points = {
			{ x = padding, y = padding },
			{ x = padding, y = padding + triangle_size },
			{ x = padding + triangle_size, y = padding + (triangle_size / 2) },
		}

		local p = Path(points[1].x, points[1].y)
		for i = 2, #points do
			p:line_to(points[i].x, points[i].y)
		end
		p:close()
		g:fill_path(p)
	else
		local rect_width = 1
		local rect_height = 5
		g:fill_rect(padding, padding, rect_width, rect_height)
		g:fill_rect(padding + rect_width + 2, padding, rect_width, rect_height)
	end

	-- Keep the playbar aligned with the current entry and inside the object.
	local pos = self.last_valid_position
	if self.is_playing and pos and self.height > padding * 2 then
		local min_pos = math.min(padding, math.max(0, self.width - padding))
		local max_pos = math.max(0, self.width - padding)
		pos = math.max(min_pos, math.min(pos, max_pos))
		g:fill_rect(math.max(0, pos - 0.5), padding, 1, self.height - (padding * 2))
	end
end

-- ─────────────────────────────────────
function b_chords:in_1_reload()
	self:in_1_stop()
	package.loaded.bhack = nil
	bhack = nil
	for k, _ in pairs(package.loaded) do
		if k:match("^score[/%.]") then
			package.loaded[k] = nil
		end
	end

	self:dofilex(self._scriptname)
	bhack = require("bhack")
	self:initialize(nil, self.get_args and self:get_args())
end
