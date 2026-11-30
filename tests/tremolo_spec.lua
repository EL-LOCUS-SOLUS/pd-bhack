package.path = package.path .. ";./src/?.lua;./src/?/init.lua;./tests/?.lua"

local score = require("score")
local chord_data = require("score/functions/chords")
local glyph = require("score/draw/utils").getGlyph
local musicxml = require("score/import-export").musicxml

local function document(notes)
	return '<score-partwise><part id="P1"><measure number="1">' .. notes .. "</measure></part></score-partwise>"
end

local function new_view(material)
	local view = score.Score:new(550, 330)
	material.draw = true
	view:set_material(material)
	return view
end

local function render(view)
	local ink = {}
	view.ctx.record_ink = function(left, top, right, bottom, name)
		if name then
			ink[name] = ink[name] or {}
			local boxes = ink[name]
			boxes[#boxes + 1] = { left = left, top = top, right = right, bottom = bottom }
		end
	end
	local svg = view:getsvg()
	return svg, ink
end

local function near(a, b)
	assert(math.abs(a - b) < 0.001, ("%g ~= %g"):format(a, b))
end

local function assert_in_chord_bounds(ctx, index, mark)
	local bounds = ctx.chords_rest_positions[index]
	assert(bounds.left <= mark.left and bounds.right >= mark.right)
	assert(bounds.min_y <= mark.top and bounds.max_y >= mark.bottom)
	return bounds
end

local flags_source = document([[
  <note><pitch><step>C</step><octave>4</octave></pitch><type>quarter</type><stem>up</stem>
    <notations><ornaments><tremolo type="single">3</tremolo></ornaments></notations>
  </note>
  <note><chord/><pitch><step>E</step><octave>4</octave></pitch><type>quarter</type>
    <notations><ornaments><tremolo type="single">3</tremolo></ornaments></notations>
  </note>
  <note><pitch><step>D</step><octave>5</octave></pitch><type>eighth</type><stem>down</stem>
    <notations><ornaments><tremolo type="single">5</tremolo></ornaments></notations>
  </note>
  <note><pitch><step>F</step><octave>4</octave></pitch><type>eighth</type><stem>up</stem>
    <notations><ornaments><tremolo type="single">2</tremolo></ornaments></notations>
  </note>
]])
local flagged = new_view(musicxml.parse_voice(flags_source))
local svg, ink = render(flagged)
local _, marks = svg:gsub('class="tremolo"', "")
assert(marks == 3, "draw one tremolo per chord even when marked on multiple chord tones")
for i, name in ipairs({ "tremolo3", "tremolo5", "tremolo2" }) do
	assert(#ink[name] == 1 and svg:find(glyph(name).d, 1, true))
	local box = ink[name][1]
	local bounds = assert_in_chord_bounds(flagged.ctx, i, box)
	local chord = flagged.ctx.chords[i]
	near((box.left + box.right) * 0.5, chord.notes[1].stem_anchor_x)
	if chord.stem_direction == "up" then
		assert(box.bottom < bounds.notehead_min_y)
	else
		assert(box.top > bounds.notehead_max_y)
	end
end
local down_stem = flagged.ctx.chords[2].notes[1].stem_metrics
local extension = ('<line x1="%.3f" y1="%.3f" x2="%.3f" y2="%.3f"'):format(
	down_stem.anchor_x,
	ink.stem[2].bottom,
	down_stem.anchor_x,
	down_stem.bottom_y
)
assert(down_stem.bottom_y > ink.stem[2].bottom and svg:find(extension, 1, true), "extend the drawn stem")
assert(ink.flag8thDown[1].top > ink.tremolo5[1].bottom, "keep the down flag clear of the tremolo")
assert(ink.flag8thUp[1].bottom < ink.tremolo2[1].top, "keep the up flag clear of the tremolo")

local stemless_material = musicxml.parse_voice(document([[
  <attributes><time><beats>5</beats><beat-type>4</beat-type></time></attributes>
  <note><pitch><step>B</step><octave>2</octave></pitch><type>whole</type>
    <notations><ornaments><tremolo type="single">4</tremolo></ornaments></notations>
  </note>
  <note><pitch><step>B</step><octave>3</octave></pitch><type>quarter</type><stem>none</stem>
    <notations><ornaments><tremolo type="single">1</tremolo></ornaments></notations>
  </note>
]]))
stemless_material.clef = "gf"
local stemless = new_view(stemless_material)
local tremolo4_height = score.Bravura_Metadata.glyphBBoxes.tremolo4
for _, size in ipairs({ 4, 9 }) do
	stemless.staff_size = size
	stemless:layout(true)
	local stemless_svg, stemless_ink = render(stemless)
	assert(not stemless_ink.stem and stemless_svg:find(glyph("tremolo4").d, 1, true))
	local low, high = stemless_ink.tremolo4[1], stemless_ink.tremolo1[1]
	local low_bounds = assert_in_chord_bounds(stemless.ctx, 1, low)
	local high_bounds = assert_in_chord_bounds(stemless.ctx, 2, high)
	assert(low.bottom < low_bounds.notehead_min_y and high.top > high_bounds.notehead_max_y)
	near((low.left + low.right) * 0.5, low_bounds.notehead_center_x)
	near((high.left + high.right) * 0.5, high_bounds.notehead_center_x)
	near(low.bottom - low.top, (tremolo4_height.bBoxNE[2] - tremolo4_height.bBoxSW[2]) * size)
end

for _, direction in ipairs({ "up", "down" }) do
	local beamed = new_view(musicxml.parse_voice(document(([[
  <note><pitch><step>C</step><octave>4</octave></pitch><type>32nd</type><stem>%s</stem><beam>begin</beam>
    <notations><ornaments><tremolo type="single">5</tremolo></ornaments></notations>
  </note>
  <note><pitch><step>D</step><octave>4</octave></pitch><type>eighth</type><stem>%s</stem><beam>continue</beam>
    <notations><ornaments><tremolo type="single">4</tremolo></ornaments></notations>
  </note>
  <note><pitch><step>E</step><octave>4</octave></pitch><type>32nd</type><stem>%s</stem><beam>end</beam></note>
]]):format(direction, direction, direction))))
	for _, size in ipairs({ 4, 9 }) do
		beamed.staff_size = size
		beamed:layout(true)
		local beamed_svg, beamed_ink = render(beamed)
		assert(beamed_svg:find(glyph(score.TUPLET_BEAM_GLYPH).d, 1, true))
		for _, name in ipairs({ "tremolo5", "tremolo4" }) do
			local box = beamed_ink[name][1]
			local checked = 0
			for _, beam in ipairs(beamed_ink[score.TUPLET_BEAM_GLYPH]) do
				if beam.left < box.right and beam.right > box.left then
					if direction == "up" then
						assert(beam.bottom < box.top, "keep all beam levels clear of the up-stem tremolo")
					else
						assert(beam.top > box.bottom, "keep all beam levels clear of the down-stem tremolo")
					end
					checked = checked + 1
				end
			end
			assert(checked > 0)
		end
	end
end

local repeated = new_view({
	clef = "g",
	render_tree = true,
	tree = { { { 4, 4 }, { "1_", 1, 1, 1 } } },
	chords = { { notes = { "C4", "E4", "G4" }, tremolo = 7 }, { notes = { "F4" }, tremolo = 2 } },
})
local repeated_svg, repeated_ink = render(repeated)
assert(#repeated_ink.tremolo1 == 14 and repeated_svg:find(glyph("tremolo1").d, 1, true))
for i, chord in ipairs(repeated.ctx.chords) do
	assert(chord.tremolo == (i <= 2 and 7 or 2), "keep tremolo when instantiating a tied or repeated chord")
	assert(chord.duration_whole == 1 / 4 and chord.figure == 4)
end
assert(repeated.ctx.last_chord.tremolo == 2)
for i = 1, 7 do
	local box = repeated_ink.tremolo1[i]
	assert_in_chord_bounds(repeated.ctx, 1, box)
	near((box.left + box.right) * 0.5, repeated.ctx.chords[1].notes[1].stem_anchor_x)
	if i > 1 then
		near(box.bottom, repeated_ink.tremolo1[i - 1].top)
	end
end

local preview = require("score/draw/chord_preview")
local preview_chord = assert(chord_data.chord({ notes = { "C4", "E4", "G4" }, tremolo = 3 }))
assert(preview(preview_chord, 88, 52, "g"):find(glyph("tremolo3").d, 1, true))

local dddd = require("dddd")
local dddd_file = require("dddd_file")
local importer_class
pd.Class = {
	new = function()
		return {
			register = function(self)
				importer_class = self
				return self
			end,
		}
	end,
}
pd._outlet = function(object, ...)
	object:outlet(...)
end
assert(loadfile("src/bhack.musicxml.pd_lua"))()
local received = {}
local importer = setmetatable({
	outlet = function(self, _, selector, atoms)
		local id = selector == "dddd" and atoms[1] or atoms[2]
		received[selector] = dddd:new_from_id(self, id):get_table()
	end,
	error = function(_, message)
		error(message)
	end,
}, { __index = importer_class })
importer._object = importer
assert(importer:initialize())

local path = os.tmpname()
local file = assert(io.open(path, "w"))
assert(file:write(flags_source))
assert(file:close())
importer:in_1_read({ path })
importer:in_1_getdata()
assert(received.dddd.chords[1].tremolo == 3 and received["chord-seq"].chords[1].tremolo == 3)
assert(dddd_file.save(path, received["chord-seq"]))
local saved = assert(dddd_file.load(path))
assert(os.remove(path))
assert(saved.chords[2].tremolo == 5 and math.type(saved.chords[2].tremolo) == "integer")

print("tremolo_spec.lua: all tests passed")
