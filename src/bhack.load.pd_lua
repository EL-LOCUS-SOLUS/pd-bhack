local bhack = require("bhack")
local OBJECT_NAME = "bhack.load"
local b_load = pd.Class:new():register(OBJECT_NAME)

local MAGIC = "DDDD\2"
local LEGACY_MAGIC = "DDDD\1"

-- ─────────────────────────────────────
function b_load:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected a filename")
		if args[1] then
			self.path = assert(bhack.file_path(self, args[1]))
		end
		self.inlets = 1
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_load:in_1_bang()
	bhack.attempt(self, OBJECT_NAME, self.read_data, self, self.path)
end

-- ─────────────────────────────────────
function b_load:in_1_symbol(filename)
	bhack.attempt(self, OBJECT_NAME, function()
		self:read_data(assert(bhack.file_path(self, filename)))
	end)
end

-- ─────────────────────────────────────
function b_load:in_1_read(atoms)
	if #atoms ~= 1 then
		self:error("[bhack.load] expected a filename")
		return
	end
	self:in_1_symbol(atoms[1])
end

-- ─────────────────────────────────────
function b_load:in_1_file(atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		self.path = assert(bhack.file_path(self, atoms[1]))
	end)
end

-- ─────────────────────────────────────
function b_load:decode(bytes, pos, seen, depth)
	assert(depth <= 128, "table nesting too deep")
	local tag = bytes:sub(pos, pos)
	pos = pos + 1
	if tag == "i" then
		return string.unpack(">i8", bytes, pos)
	elseif tag == "n" then
		return string.unpack(">d", bytes, pos)
	elseif tag == "s" then
		return string.unpack(">s4", bytes, pos)
	elseif tag == "1" then
		return true, pos
	elseif tag == "0" then
		return false, pos
	elseif tag == "r" and seen then
		local reference, after = string.unpack(">I4", bytes, pos)
		assert(seen[reference], "invalid table reference")
		return seen[reference], after
	elseif tag == "t" then
		local count
		count, pos = string.unpack(">I4", bytes, pos)
		assert(count <= math.floor((#bytes - pos + 1) / 2), "invalid table length")
		local result = {}
		if seen then
			seen[#seen + 1] = result
		end
		for _ = 1, count do
			local key, value
			key, pos = self:decode(bytes, pos, seen, depth + 1)
			assert(type(key) ~= "table" and key == key, "invalid table key")
			assert(result[key] == nil, "duplicate table key")
			value, pos = self:decode(bytes, pos, seen, depth + 1)
			result[key] = value
		end
		return result, pos
	end
	error("invalid or truncated DDDD file")
end

-- ─────────────────────────────────────
function b_load:unpack_file(bytes)
	local magic = bytes:sub(1, #MAGIC)
	local pos = #MAGIC + 1
	local tag, seen
	if magic == MAGIC then
		seen = {}
		tag, pos = self:decode(bytes, pos, seen, 0)
		assert(tag == false or type(tag) == "string", "invalid dddd type")
	else
		assert(magic == LEGACY_MAGIC, "invalid DDDD file or unsupported version")
	end
	local result
	result, pos = self:decode(bytes, pos, seen, 0)
	assert(pos == #bytes + 1, "unexpected data at end of DDDD file")
	return result, tag or nil
end

-- ─────────────────────────────────────
function b_load:read_file(filename)
	local file, err = io.open(filename, "rb")
	if not file then
		return nil, err
	end
	local bytes, read_error = file:read("*a")
	file:close()
	if not bytes then
		return nil, read_error
	end
	return bytes
end

-- ─────────────────────────────────────
function b_load:read_data(path)
	assert(path, "set a filename before loading")
	local bytes = assert(self:read_file(path))
	local value, tag = self:unpack_file(bytes)
	self.path = path
	local out_dddd = bhack.dddd:new_from_table(self, value)
	if tag then
		out_dddd:set_type(tag)
	end
	out_dddd:output(1)
end
