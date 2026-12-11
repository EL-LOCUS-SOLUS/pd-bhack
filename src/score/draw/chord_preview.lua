local notation = require("score/score")
local geometry = require("score/functions/geometry")

local function fit_staff_size(score)
	local ctx = score.ctx
	local top = ctx.staves[1].top
	local bottom = ctx.staves[#ctx.staves].bottom
	local center = (top + bottom) * 0.5
	local half_staff_height = (center - top) / score.staff_size
	local note_distance = 0
	local chord = ctx.chords[1]
	for _, note in ipairs(chord and chord.notes or {}) do
		local position = geometry.diatonic_value(ctx.steps_lookup, note.letter, note.octave)
		local staff, steps = geometry.select_staff(ctx, position)
		local y = geometry.staff_y_for_steps(ctx, steps, staff)
		note_distance = math.max(note_distance, math.abs(y - center) / score.staff_size)
	end
	-- Leave room for clefs beyond the staves and for ledger lines around distant notes.
	local half_height = score.h * 0.5
	local padding = math.min(2, half_height * 0.5)
	local size = (half_height - padding) / math.max(half_staff_height + 4, note_distance + 2)
	if size < score.staff_size then
		score.staff_size = size
		score:layout(true)
	end
end

local function render_preview(chord, width, height, clef, staff_size)
	local score = notation.Score:new(width, height)
	score.staff_size = staff_size or score.staff_size
	score.staff_gap = 4
	if chord then
		local notes = {}
		for i, note in ipairs(chord.notes) do
			notes[i] = {
				pitch = note.pitch,
				notehead = note.notehead,
				accidental_glyph = note.accidental_glyph,
				notehead_parentheses = note.notehead_parentheses,
			}
		end
		local noteheads = type(chord.noteheads) == "table" and chord.noteheads or nil
		score:set_material({
			clef = clef,
			render_tree = false,
			paginate_chords = true,
			chords = { { notes = notes, noteheads = noteheads, tremolo = chord.tremolo } },
			draw = true,
		})
	else
		score.clef_name_or_key = clef
		score:set_ctx({ chords = {} })
		score:layout(true)
	end
	fit_staff_size(score)
	local svg = score:getsvg()
	return svg
end

return render_preview
