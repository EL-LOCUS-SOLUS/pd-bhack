package.path = package.path .. ";./src/?.lua;./src/?/init.lua"

local dddd = require("dddd")
local Voice = require("score/score-objects/voice").Voice

local function same_value(actual, expected, seen)
	if actual == expected then
		return true
	end
	if type(actual) ~= "table" or type(expected) ~= "table" then
		return false
	end
	seen = seen or {}
	local compared = seen[actual]
	if not compared then
		compared = {}
		seen[actual] = compared
	elseif compared[expected] then
		return true
	end
	compared[expected] = true
	for key, value in pairs(actual) do
		if not same_value(value, expected[key], seen) then
			return false
		end
	end
	for key in pairs(expected) do
		if actual[key] == nil then
			return false
		end
	end
	return true
end

local classes = {}
_G.pd = {
	Class = {
		new = function()
			return {
				register = function(self, name)
					classes[name] = self
					return self
				end,
			}
		end,
	},
	_outlet = function(object, ...)
		object:outlet(...)
	end,
}

local function message(object, inlet, selector, atoms)
	local method = object[("in_%d_%s"):format(inlet, selector)]
	if not method then
		local receiver = object[("in_%d"):format(inlet)]
		if receiver then
			receiver(object, selector, atoms or {})
		else
			object:in_n(inlet, selector, atoms or {})
		end
	elseif selector == "symbol" or selector == "float" then
		method(object, atoms[1])
	elseif selector == "bang" then
		method(object)
	else
		method(object, atoms or {})
	end
end

local function object(name, ...)
	local full_name = "bhack." .. name
	if not classes[full_name] then
		assert(loadfile("src/" .. full_name .. ".pd_lua"))()
	end
	local instance = setmetatable({
		error = function(self, err)
			self.last_error = err
		end,
		outlet = function(self, outlet, selector, atoms)
			assert(outlet == 1)
			self.selector, self.output, self.tag = selector, atoms[1], nil
			if selector == "dddd" then
				local original = _G.dddd_outlets[atoms[1]]
				self.tag = original:get_type()
				self.output = original:get_table()
			end
		end,
	}, { __index = classes[full_name] })
	instance._object = instance
	assert(instance:initialize(full_name, { ... }), instance.last_error)
	return instance
end

local function send(object, inlet, value, tag, selector)
	local source = {
		outlet = function(_, _, _, atoms)
			if selector then
				message(object, inlet, selector, { "dddd", atoms[1] })
			else
				message(object, inlet, "dddd", atoms)
			end
		end,
	}
	source._object = source
	local payload = dddd:new_from_table(source, value)
	payload:set_type(tag)
	payload:output(1)
end

local function expect(object, value, selector)
	assert(not object.last_error, object.last_error)
	assert(object.selector == (selector or "dddd"))
	assert(same_value(object.output, value))
end

local join = object("join", 3)
message(join, 3, "list", { 4 })
message(join, 1, "list", { 1, "(2", "3)" })
assert(join.output == nil)
send(join, 2, { { "a" } })
message(join, 1, "bang")
expect(join, { 1, { 2, 3 }, { "a" }, 4 })

local slice = object("slice", 2, -1)
send(slice, 1, { 1, { 2, 3 }, 4 })
expect(slice, { { 2, 3 }, 4 })
message(slice, 2, "list", { 1, 1 })
message(slice, 1, "bang")
expect(slice, { 1 })

local insert = object("insert", 2)
send(insert, 2, { 2, { 3 } })
send(insert, 1, { 1, 4 })
expect(insert, { 1, 2, { 3 }, 4 })
message(insert, 3, "float", { 3 })
message(insert, 1, "bang")
expect(insert, { 1, 4, 2, { 3 } })

local remove = object("remove", 2, -1, 2)
send(remove, 1, { { "a" }, "b", "c", "d" })
expect(remove, { { "a" }, "c" })

local sort = object("sort", "rank", "desc")
local entries = { { rank = 1, name = "a" }, { rank = 2, name = "b" }, { rank = 2, name = "c" } }
send(sort, 1, entries)
expect(sort, { entries[2], entries[3], entries[1] })
local sort_numbers = object("sort")
message(sort_numbers, 1, "list", { 4, 1, 2 })
expect(sort_numbers, { 1, 2, 4 })

local reverse = object("reverse")
send(reverse, 1, { { 1, 2 }, 3 })
expect(reverse, { 3, { 1, 2 } })

local rotate = object("rotate", -4)
send(rotate, 1, { "a", "b", "c" })
expect(rotate, { "c", "a", "b" })
send(rotate, 1, {})
expect(rotate, {})

local repeat_list = object("repeat", 2)
send(repeat_list, 1, { { 1, 2 }, 3 })
expect(repeat_list, { { 1, 2 }, 3, { 1, 2 }, 3 })
assert(repeat_list.output[1] ~= repeat_list.output[3])

local zip = object("zip")
send(zip, 2, { { 1 }, { 2 } })
send(zip, 1, { "a", "b", "c" })
expect(zip, { { "a", { 1 } }, { "b", { 2 } } })
local zip_source = {
	outlet = function(_, _, _, atoms)
		message(zip, 2, "dddd", atoms)
	end,
}
zip_source._object = zip_source
dddd:new(zip_source, { "(1", "2", "3)" }):output(1)
message(zip, 1, "list", { "(a", "b", "c)" })
expect(zip, { { "a", 1 }, { "b", 2 }, { "c", 3 } })
send(zip, 2, { { 1, 2 } })
send(zip, 1, { { "a", "b" } })
expect(zip, { { { "a", "b" }, { 1, 2 } } })

local shuffle = object("shuffle")
send(shuffle, 1, { 1, 2, 3, 4, 5 })
assert(not shuffle.last_error)
table.sort(shuffle.output)
expect(shuffle, { 1, 2, 3, 4, 5 })

local chord = { notes = { { raw = "C4", midi = 60 } } }
chord.notes[1].chord = chord
local copy = object("copy")
send(copy, 1, chord, "chord")
expect(copy, chord)
assert(copy.tag == "chord" and copy.output ~= chord and copy.output.notes[1].chord == copy.output)
assert(copy.output.notes[1] ~= chord.notes[1])

local kind = object("type")
send(kind, 1, { notes = { "C4" } }, "voice")
expect(kind, "voice", "symbol")
send(kind, 1, chord)
expect(kind, "chord", "symbol")

local equal = object("equal")
send(equal, 2, copy.output, "chord")
send(equal, 1, chord)
expect(equal, 1, "float")
send(equal, 1, { notes = { { raw = "D4" } } })
expect(equal, 0, "float")

local filename = os.tmpname()
local save, load = object("save", filename), object("load", filename)
send(save, 1, chord, "chord")
expect(save, nil, "bang")
message(load, 1, "bang")
expect(load, chord)
assert(load.tag == "chord" and load.output.notes[1].chord == load.output)

local legacy = assert(io.open(filename, "wb"))
assert(legacy:write("DDDD\1" .. "s" .. string.pack(">s4", "old data")))
assert(legacy:close())
message(load, 1, "bang")
expect(load, "old data")
os.remove(filename)

local transpose = object("transpose", 12)
local material = {
	tree = { { { 4, 4 }, { 1, -1, 2 } } },
	chords = { { notes = { { pitch = "C4", midi = 60, articulation = "tenuto" } } }, { "E4" } },
}
send(transpose, 1, material, "voice")
assert(transpose.tag == "voice" and not transpose.last_error)
assert(same_value(transpose.output.tree, material.tree))
local moved = transpose.output.chords[1].notes[1]
assert(moved.pitch == "C5" and moved.midi == 72 and moved.articulation == "tenuto")
assert(transpose.output.chords[2][1] == "E5" and material.chords[2][1] == "E4")

local invert = object("invert")
send(invert, 1, { "C4", "E4", { 67, "F4" } })
expect(invert, { "C4", "G#3", { 53, "G3" } })

local interp = object("interp", 0.25)
send(interp, 2, { 4, { "E4", 8 } })
send(interp, 1, { 0, { "C4", 4 } })
expect(interp, { 1, { "C#4", 5 } })
send(interp, 2, { x = 4, y = { 8, 12 } })
send(interp, 1, { x = 0, y = { 0, 0 } })
expect(interp, { x = 1, y = { 2, 3 } })
send(interp, 2, { 3 })
message(interp, 1, "bang")
assert(interp.last_error:find("structures must match", 1, true))

local mtof = object("mtof")
message(mtof, 1, "float", { 69 })
expect(mtof, 440, "float")
send(mtof, 1, { 69, { 81, 57 } })
expect(mtof, { 440, { 880, 220 } })

local quantize = object("quantize")
send(quantize, 2, { 250, 1750 })
send(quantize, 1, { 500, 500 })
expect(quantize, { type = "tree", bpm = 120, { { 4, 4 }, { -2, 4, -8, "2_" } }, { { 4, 4 }, { 2, -14 } } })
assert(quantize.tag == "tree")
local quantized_voice = Voice:new({ tree = quantize.output, bpm = 120 })
assert(quantized_voice.chords[1].is_rest and quantized_voice.chords[1].duration == 250)
assert(quantized_voice.chords[4].is_tied and quantized_voice.chords[4].duration == 250)
message(quantize, 1, "onsets", { 0, 500, 1000, 1500 })
expect(quantize, { type = "tree", bpm = 120, { { 4, 4 }, { 4, 4, 4, 4 } } })
local triplets = object("quantize", 120, 12, 4, 4)
send(triplets, 1, { 167, 166, 167, 1500 })
expect(triplets, { type = "tree", bpm = 120, { { 4, 4 }, { 1, 1, 1, 9 } } })
local triplet_voice = Voice:new({ tree = triplets.output, bpm = 120 })
assert(math.abs(triplet_voice.chords[1].duration - 500 / 3) < 1e-9)

local tree = object("rhythmtree", 3, 4)
message(tree, 1, "list", { 1, -1, 1 })
expect(tree, { type = "tree", { { 3, 4 }, { 1, -1, 1 } } })
local first_tree = tree.output
message(tree, 1, "meter", { 2, 4 })
message(tree, 1, "append", { "(2", "(1", "1", "1))" })
expect(tree, { type = "tree", { { 3, 4 }, { 1, -1, 1 } }, { { 2, 4 }, { { 2, { 1, 1, 1 } } } } })
assert(#first_tree == 1, "editing the tree must preserve the previous output")
message(tree, 1, "remove", { -1 })
expect(tree, first_tree)
local weights = { 1, { 2, { 1, 1 } } }
send(tree, 1, { { weights } }, "tree", "tree")
expect(tree, { type = "tree", { { 2, 4 }, weights } })

local retrograde = object("retrograde")
send(retrograde, 1, {
	tree = { { { 2, 4 }, { 1, "1_" } }, { { 1, -1 } } },
	chords = { { "C4" }, { "E4" } },
	slurs = { { 1, 3 } },
	bpm = 120,
}, "voice")
assert(not retrograde.last_error and retrograde.tag == "voice")
local reversed = retrograde.output
assert(same_value(reversed.tree[1], { { 2, 4 }, { -1, "1_" } }))
assert(same_value(reversed.tree[2], { { 2, 4 }, { 1, 1 } }))
assert(reversed.slurs[1].start_index == 2 and reversed.slurs[1].end_index == 4)
local reversed_voice = Voice:new(reversed)
local events = reversed_voice.chords
assert(events[1].is_rest and events[2].is_tied)
assert(events[2].notes[1].raw == "E4" and events[3].notes[1].raw == "E4" and events[4].notes[1].raw == "C4")

print("data_and_composition_spec.lua: all tests passed")
