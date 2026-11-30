local xml2scofo = pd.Class:new():register("bhack.xml2scofo")
local bhack = require("bhack")

-- ─────────────────────────────────────
function xml2scofo:initialize(name, args)
	self.inlets = 1
	self.outlets = 1
	self.notehead_map = {}
	self.chord_notehead_map = {}
	self.file = args and args[1] or nil
	return true
end

-- ─────────────────────────────────────
function xml2scofo:normalize_notehead(notehead)
	if
		notehead == "n"
		or notehead == "noteheadBlack"
		or notehead == "noteheadHalf"
		or notehead == "noteheadWhole"
		or notehead == "noteheadDoubleWhole"
	then
		return "n"
	end

	return notehead
		:gsub("^notehead", "")
		:gsub("^noteShape", "")
		:gsub("Old$", "")
		:gsub("DoubleWhole$", "")
		:gsub("Whole$", "")
		:gsub("Half$", "")
		:gsub("Black$", "")
end

-- ─────────────────────────────────────
function xml2scofo:notehead_signature(noteheads)
	local names = {}
	for _, notehead in ipairs(noteheads) do
		names[#names + 1] = self:normalize_notehead(notehead)
	end
	table.sort(names)
	return table.concat(names, " ")
end

-- ─────────────────────────────────────
function xml2scofo:in_1_notehead(atoms)
	local notehead = atoms[1]
	local event_type = atoms[2]
	if not notehead or not event_type then
		self:error("Expected: notehead <name> <type> [technique]")
		return
	end

	if event_type ~= "PTECH" and event_type ~= "UTECH" and event_type ~= "NOTE" then
		self:error("Invalid event type: " .. event_type)
		return
	end

	local name = self:normalize_notehead(notehead)
	local technique = atoms[3] or name

	self.notehead_map[name] = {
		type = event_type,
		technique = technique,
	}
end

-- ─────────────────────────────────────
function xml2scofo:in_1_chordnoteheads(atoms)
	local event_index
	for i, atom in ipairs(atoms) do
		if atom == "PTECH" or atom == "UTECH" then
			event_index = i
			break
		end
	end

	if not event_index or event_index < 3 then
		self:error("Invalid chordnoteheads definition")
		return
	end

	local noteheads = {}
	for i = 1, event_index - 1 do
		noteheads[#noteheads + 1] = self:normalize_notehead(atoms[i])
	end

	local event_type = atoms[event_index]
	local technique = atoms[event_index + 1]
	local pitch_notehead = atoms[event_index + 2] or noteheads[1]

	if not technique then
		self:error("Missing technique name")
		return
	end

	pitch_notehead = self:normalize_notehead(pitch_notehead)
	if event_type == "PTECH" then
		local found = false
		for _, notehead in ipairs(noteheads) do
			if notehead == pitch_notehead then
				found = true
				break
			end
		end

		if not found then
			self:error("Invalid pitch notehead: " .. pitch_notehead)
			return
		end
	end

	local signature = self:notehead_signature(noteheads)
	self.chord_notehead_map[signature] = {
		type = event_type,
		technique = technique,
		pitch_notehead = pitch_notehead,
	}
end

-- ─────────────────────────────────────
function xml2scofo:walk_tree(nodes, duration, leaves)
	local total = 0

	for _, node in ipairs(nodes) do
		local weight = type(node) == "table" and node[1] or node
		total = total + math.abs(weight)
	end

	if total == 0 then
		self:error("Invalid rhythm tree")
		return false
	end

	for _, node in ipairs(nodes) do
		if type(node) == "table" then
			local value = duration * math.abs(node[1]) / total
			if not self:walk_tree(node[2], value, leaves) then
				return false
			end
		else
			local value = duration * math.abs(node) / total
			leaves[#leaves + 1] = {
				duration = value,
				is_rest = node < 0,
			}
		end
	end
	return true
end

-- ─────────────────────────────────────
function xml2scofo:chord_to_event(chord, duration)
	local notes = chord.notes
	local noteheads = {}
	local pitches = {}
	local event = {
		duration = duration,
		tokens = {},
	}

	for i, note in ipairs(notes) do
		local pitch = type(note) == "table" and note.pitch or note
		if not pitch then
			self:error("Missing pitch")
			return nil
		end
		pitches[i] = pitch
		noteheads[i] = self:normalize_notehead(chord.noteheads and chord.noteheads[i] or "n")
	end

	-- Check complex notehead combinations first.
	if #notes > 1 then
		local signature = self:notehead_signature(noteheads)
		local mapping = self.chord_notehead_map[signature]
		if mapping then
			if mapping.type == "UTECH" then
				event.tokens = {
					"UTECH",
					mapping.technique,
				}

				return event
			end

			if mapping.type == "PTECH" then
				local pitch
				for i, notehead in ipairs(noteheads) do
					if notehead == mapping.pitch_notehead then
						pitch = pitches[i]
						break
					end
				end
				if not pitch then
					self:error("Pitch notehead not found: " .. mapping.pitch_notehead)
					return nil
				end
				event.tokens = {
					"PTECH",
					mapping.technique,
					pitch,
				}

				return event
			end
		end
	end

	-- Validate individual noteheads.
	for _, notehead in ipairs(noteheads) do
		if notehead ~= "n" and not self.notehead_map[notehead] then
			self:error("Undefined notehead: " .. notehead)
			return nil
		end
	end

	-- Regular chord.
	if #notes > 1 then
		event.tokens = {
			"CHORD",
			"( " .. table.concat(pitches, " ") .. " )",
		}
		return event
	end

	-- Single note.
	local note = notes[1]
	local pitch = pitches[1]
	local notehead = noteheads[1]
	local mapping = self.notehead_map[notehead]
	event.pitch = pitch

	if type(note) == "table" then
		event.tie_start = note.tie_start
		event.tie_stop = note.tie_stop
	end

	if not mapping or mapping.type == "NOTE" then
		event.tokens = {
			"NOTE",
			pitch,
		}
	elseif mapping.type == "PTECH" then
		event.tokens = {
			"PTECH",
			mapping.technique,
			pitch,
		}
	elseif mapping.type == "UTECH" then
		event.tokens = {
			"UTECH",
			mapping.technique,
		}
	end

	return event
end

-- ─────────────────────────────────────
function xml2scofo:in_1_dddd(atoms)
	local dddd = bhack.dddd:new_from_id(self, atoms[1])

	if not dddd then
		self:error("dddd not found")
		return
	end

	local xmlscore = dddd:get_table()
	local chords = xmlscore.chords

	local measures = {}
	local chord_index = 1
	local previous_event = nil

	for measure_index, measure in ipairs(xmlscore.tree) do
		local duration_whole = measure.duration_whole
		local time_sig = measure[1]
		local duration = duration_whole * time_sig[2]

		local events = {}
		local leaves = {}
		measures[measure_index] = events
		if not self:walk_tree(measure[2], duration, leaves) then
			return
		end

		for _, leaf in ipairs(leaves) do
			local event
			if leaf.is_rest then
				event = {
					duration = leaf.duration,
					tokens = { "REST" },
				}
			else
				local chord = chords[chord_index]
				if not chord then
					self:error("Missing chord: " .. chord_index)
					return
				end
				chord_index = chord_index + 1
				event = self:chord_to_event(chord, leaf.duration)
				if not event then
					return
				end
			end

			-- Merge tied notes, including across measures.
			if
				event.tie_stop
				and previous_event
				and previous_event.tie_start
				and previous_event.pitch == event.pitch
			then
				previous_event.duration = previous_event.duration + event.duration
				previous_event.tie_start = event.tie_start
			else
				events[#events + 1] = event
				previous_event = event
			end
		end
	end

	if chord_index - 1 ~= #chords then
		self:error("Rhythm tree and chords do not match")
		return
	end

	local score = {}
	score[#score + 1] = "BPM " .. xmlscore.bpm

	for measure_index, events in ipairs(measures) do
		score[#score + 1] = ""
		score[#score + 1] = "// Measure " .. measure_index

		for _, event in ipairs(events) do
			local duration = string.format("%.6f", event.duration)
			duration = duration:gsub("0+$", ""):gsub("%.$", "")
			score[#score + 1] = table.concat(event.tokens, " ") .. " " .. duration
		end
	end

	local score_string = table.concat(score, "\n") .. "\n"

	if self.file ~= nil then
		local path = pd._canvaspath(self._object) .. "/" .. self.file
		if not path:match("%.scofo$") then
			path = path .. ".scofo"
		end

		local file, err = io.open(path, "w")
		if not file then
			self:error(err)
			return
		end

		file:write(score_string)
		file:close()
	end
end

-- ─────────────────────────────────────
function xml2scofo:in_1_reload()
	self:dofilex(self._scriptname)
	self:initialize({}, {})
end
