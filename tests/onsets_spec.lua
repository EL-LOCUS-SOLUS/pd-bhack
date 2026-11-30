package.path = package.path .. ";./src/?.lua;./src/?/init.lua"

local Score = require("score/score").Score
local score = Score:new(400, 200)
score:set_material({
	clef = "g",
	tree = { { { 4, 4 }, { 1, -1, 1, 1 } } },
	chords = { { notes = { "C4", "E4" } }, { notes = { "D4" } }, { notes = { "F4" } } },
	bpm = 60,
	render_tree = true,
	draw = true,
})

local ctx = score:get_ctx()
assert(ctx.chords[2].is_rest)
for _, entry in ipairs(ctx.chords) do
	assert(entry.duration == 1000 and entry.duration_whole == 1 / 4, "quarter entries at 60 BPM last 1000 ms")
	for _, note in ipairs(entry.notes or {}) do
		assert(note.duration == entry.duration, "notes share their chord's duration in milliseconds")
	end
end

score:getsvg()
local onsets = score:get_onsets()
local bounds = ctx.chords_rest_positions
assert(#bounds == 4, "expected four rendered slots")

local expected_attacks = { 0, 1000, 2000, 3000 }
for i, attack in ipairs(expected_attacks) do
	local entry = onsets[attack]
	assert(entry ~= nil, string.format("missing onset entry for %d ms", attack))
	assert(entry == bounds[i], "onset entry should reference the same bounds object")
	assert(entry.duration == 1000 and entry.chord.duration == 1000, "onset durations are in milliseconds")
end

print("onsets_spec.lua: all tests passed")
