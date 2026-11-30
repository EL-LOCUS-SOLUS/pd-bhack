package.path = package.path .. ";./src/?.lua;./src/?/init.lua"

local chord_seq_class
_G.pd = {
	Class = {
		new = function()
			return {
				register = function(self)
					chord_seq_class = self
					return self
				end,
			}
		end,
	},
}

local created_scores = 0
local emitted
local onset_payload
package.loaded.bhack = {
	utils = {
		n2m = function(pitch)
			if type(pitch) ~= "string" or not pitch:match("^[A-Ga-g]") then
				error("invalid pitch")
			end
			return 60
		end,
	},
	score = {
		Score = {
			new = function(_, width, height)
				created_scores = created_scores + 1
				return {
					w = width,
					h = height,
					default_clef_layout = {},
					set_material = function(self, material)
						self.material = material
					end,
					getsvg = function()
						return "<svg/>"
					end,
				}
			end,
		},
	},
	dddd = {
		new_from_id = function(_, _, id)
			assert(id == "<onsets>")
			return {
				get_table = function()
					return onset_payload
				end,
			}
		end,
		new = function(_, _, atoms)
			return {
				depth = 1,
				get_table = function()
					return atoms
				end,
			}
		end,
		new_from_table = function(_, _, payload)
			return {
				set_type = function() end,
				output = function(_, outlet)
					assert(outlet == 3)
					emitted = payload
				end,
			}
		end,
	},
}

assert(loadfile("src/bhack.chord-seq.pd_lua"))()

local original_score = {
	staff_size = 4,
	staff_gap = 5,
	default_clef_layout = { padding_spaces = 2 },
}
local original_chords = { { "C4" } }
local repaint_count = 0
local last_error
local instance = setmetatable({
	width = 200,
	height = 80,
	current_clef_key = "g",
	rhythm_tree_spec = { { { 4, 4 }, { 1 } } },
	bpm = 120,
	Score = original_score,
	CHORDS = original_chords,
	repaint = function()
		repaint_count = repaint_count + 1
	end,
	error = function(_, message)
		last_error = message
	end,
}, { __index = chord_seq_class })

instance:in_1_list({})
assert(instance.Score == original_score, "an empty update must preserve the displayed score")
assert(instance.CHORDS == original_chords, "an empty update must preserve the chord material")
assert(repaint_count == 0, "an invalid update must not repaint a broken score")
assert(last_error and last_error:find("keeping the current score", 1, true), "the ignored update must be explained")

last_error = nil
instance:in_1_list({ "invalid" })
assert(instance.Score == original_score, "an invalid pitch must preserve the displayed score")
assert(instance.CHORDS == original_chords, "an invalid pitch must preserve the chord material")
assert(created_scores == 0, "invalid input must be rejected before building a replacement score")
assert(last_error and last_error:find("keeping the current score", 1, true), "invalid pitches must be ignored safely")
assert(not emitted, "invalid chord material must not be sent downstream")

instance:in_1_list({ "D4" })
assert(instance.Score ~= original_score, "a valid update must replace the score")
assert(instance.svg == "<svg/>", "the replacement score must render before it is committed")
assert(created_scores == 1, "a valid update must build one replacement score")
assert(repaint_count == 1, "a valid update must repaint the object")
assert(emitted.type == "chord-seq" and emitted.chords[1].notes[1].pitch == "D4")
assert(emitted.chords[1].notes[1].tie_start == false and emitted.chords[1].notes[1].tie_stop == false)

local function send_onsets(times)
	onset_payload = times
	instance:in_2_dddd({ "<onsets>" })
end

last_error = nil
send_onsets({ 9.73 })
assert(not last_error, "a flat dddd onset list must be accepted")

send_onsets({ -1 })
assert(last_error:find("nonnegative", 1, true), "negative milliseconds must be rejected")

local score_before = instance.Score
last_error = nil
instance:in_1_list({ "E4", "F4" })
assert(not last_error and instance.Score == score_before, "a new chord count must wait for matching onsets")
assert(created_scores == 1 and repaint_count == 1, "an incomplete pair must leave the current score displayed")
instance:in_1_play()
assert(last_error:find("expected 2, received 1", 1, true), "play must report an unresolved count mismatch")

last_error = nil
send_onsets({ 3.25, 8.5 })
assert(not last_error and #emitted.chords == 2, "matching onsets must activate the waiting chords")
assert(created_scores == 2 and repaint_count == 2, "a completed pair must replace the score once")

score_before = instance.Score
send_onsets({ 7, 9, 12 })
instance:in_1_list({ "G4" })
assert(not last_error and instance.Score == score_before, "either inlet can wait for the other to match")
instance:in_1_play()
assert(last_error:find("expected 1, received 3", 1, true), "play must report the latest counts from both inlets")

last_error = nil
instance:in_1_list({ "G4", "A4", "B4" })
assert(not last_error and #emitted.chords == 3, "matching chords must activate the waiting onsets")

instance:in_1_list({ "C5" })
assert(#emitted.chords == 3, "the last matched score must remain available while the next pair is incomplete")
instance:in_2_clear()
assert(#emitted.chords == 1, "clear must load the waiting chords with tempo-based timing")
instance:in_1_list({ "D4", "E4" })
assert(#emitted.chords == 2, "tempo-based timing must accept new sequence lengths immediately")

print("chord_seq_payload_spec.lua: all tests passed")
