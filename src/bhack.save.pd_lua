local bhack = require("bhack")
local OBJECT_NAME = "bhack.save"
local b_save = pd.Class:new():register(OBJECT_NAME)

local MAGIC = "DDDD\2"

-- ─────────────────────────────────────
function b_save:initialize(_, args)
	args = args or {}
	return bhack.attempt(self, OBJECT_NAME, function()
		assert(#args <= 1, "expected a filename")
		if args[1] then
			self.path = assert(bhack.file_path(self, args[1]))
		end
		self.inlets = 2
		self.outlets = 1
		return true
	end)
end

-- ─────────────────────────────────────
function b_save:in_1(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		local value, tag = bhack.read_input(self, selector, atoms)
		if value ~= nil then
			self:write_data(value, tag)
		end
	end)
end

-- ─────────────────────────────────────
function b_save:in_1_bang()
	if self.input ~= nil then
		bhack.attempt(self, OBJECT_NAME, self.write_data, self, self.input, self.input_type)
	end
end

-- ─────────────────────────────────────
function b_save:in_1_file(atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		self.path = assert(bhack.file_path(self, atoms[1]))
	end)
end

-- ─────────────────────────────────────
function b_save:in_2(selector, atoms)
	bhack.attempt(self, OBJECT_NAME, function()
		assert(selector ~= "bang", "expected a value in the right inlet")
		local value = bhack.read_input(self, selector, atoms)
		self.path = assert(bhack.file_path(self, value))
	end)
end

-- ─────────────────────────────────────
function b_save:encode(value, out, seen, depth)
	assert(depth <= 128, "table nesting too deep")
	local kind = type(value)
	if kind == "number" then
		if math.type(value) == "integer" then
			out[#out + 1] = "i" .. string.pack(">i8", value)
		else
			out[#out + 1] = "n" .. string.pack(">d", value)
		end
	elseif kind == "string" then
		out[#out + 1] = "s" .. string.pack(">s4", value)
	elseif kind == "boolean" then
		out[#out + 1] = value and "1" or "0"
	elseif kind == "table" then
		local reference = seen[value]
		if reference then
			out[#out + 1] = "r" .. string.pack(">I4", reference)
			return
		end
		seen.count = seen.count + 1
		seen[value] = seen.count
		local count = 0
		for _ in next, value do
			count = count + 1
		end
		out[#out + 1] = "t" .. string.pack(">I4", count)
		for key, item in next, value do
			local key_type = type(key)
			assert(key_type == "string" or key_type == "number" or key_type == "boolean", "unsupported table key")
			self:encode(key, out, seen, depth + 1)
			self:encode(item, out, seen, depth + 1)
		end
	else
		error("unsupported value type " .. kind)
	end
end

-- ─────────────────────────────────────
function b_save:write_file(filename, value, tag)
	local chunks = { MAGIC }
	assert(tag == nil or type(tag) == "string", "invalid dddd type")
	local seen = { count = 0 }
	self:encode(tag or false, chunks, seen, 0)
	self:encode(value, chunks, seen, 0)
	local bytes = table.concat(chunks)
	local temporary = os.tmpname()
	assert(temporary, "could not reserve a temporary filename")
	os.remove(temporary)
	local directory = filename:match("^.*[/\\]") or ""
	temporary = directory .. ".bhack-" .. temporary:match("[^/\\]+$") .. ".tmp"

	local file, open_error = io.open(temporary, "wb")
	if not file then
		return nil, open_error
	end
	local written, write_error = file:write(bytes)
	local closed, close_error = file:close()
	local renamed, rename_error
	if written and closed then
		renamed, rename_error = os.rename(temporary, filename)
	end
	if not renamed then
		os.remove(temporary)
		return nil, write_error or close_error or rename_error
	end
	return true
end

-- ─────────────────────────────────────
function b_save:write_data(value, tag)
	assert(self.path, "set a filename before saving")
	assert(self:write_file(self.path, value, tag))
	self.input, self.input_type = value, tag
	self:outlet(1, "bang", {})
end
