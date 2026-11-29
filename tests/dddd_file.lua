local M = {}

local MAGIC = "DDDD\1"

-- ─────────────────────────────────────
function M.path(object, filename)
    if type(filename) ~= "string" or filename == "" then
        return nil, "expected a filename"
    end

    if filename:match("^[/\\]") or filename:match("^%a:[/\\]") then
        return filename
    end

    local dir = object._canvaspath
    if type(dir) == "string" and dir ~= "" then
        return dir .. "/" .. filename
    end

    return filename
end

-- ─────────────────────────────────────
local function encode(value, out, seen, depth)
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
        assert(not seen[value], "cyclic table")
        seen[value] = true

        local count = 0
        for _ in next, value do
            count = count + 1
        end

        out[#out + 1] = "t" .. string.pack(">I4", count)

        for key, item in next, value do
            local key_type = type(key)
            assert(key_type == "string" or key_type == "number" or key_type == "boolean",
                "unsupported table key: " .. key_type)

            encode(key, out, seen, depth + 1)
            encode(item, out, seen, depth + 1)
        end

        seen[value] = nil

    else
        error("unsupported value type: " .. kind)
    end
end

-- ─────────────────────────────────────
local function decode(data, pos, depth)
    assert(depth <= 128, "table nesting too deep")

    local tag = data:sub(pos, pos)
    pos = pos + 1

    if tag == "i" then
        return string.unpack(">i8", data, pos)

    elseif tag == "n" then
        return string.unpack(">d", data, pos)

    elseif tag == "s" then
        return string.unpack(">s4", data, pos)

    elseif tag == "1" then
        return true, pos

    elseif tag == "0" then
        return false, pos

    elseif tag == "t" then
        local count
        count, pos = string.unpack(">I4", data, pos)

        assert(count <= math.floor((#data - pos + 1) / 2), "invalid table length")

        local result = {}

        for _ = 1, count do
            local key, value
            key, pos = decode(data, pos, depth + 1)
            assert(type(key) ~= "table" and key == key, "invalid table key")
            value, pos = decode(data, pos, depth + 1)
            assert(result[key] == nil, "duplicate table key")
            result[key] = value
        end

        return result, pos
    end

    error("invalid or truncated DDDD file")
end

-- ─────────────────────────────────────
function M.save(filename, data)
    local chunks = { MAGIC }
    local ok, err = pcall(encode, data, chunks, {}, 0)
    if not ok then
        return nil, err
    end

    local file, open_error = io.open(filename, "wb")
    if not file then
        return nil, open_error
    end

    local written, write_error = file:write(table.concat(chunks))
    local closed, close_error = file:close()

    if not written then
        return nil, write_error
    end
    if not closed then
        return nil, close_error
    end

    return true
end

-- ─────────────────────────────────────
function M.load(filename)
    local file, err = io.open(filename, "rb")
    if not file then
        return nil, err
    end

    local data, read_error = file:read("*a")
    file:close()

    if not data then
        return nil, read_error
    end

    if data:sub(1, #MAGIC) ~= MAGIC then
        return nil, "invalid DDDD file or unsupported version"
    end

    local ok, result, pos = pcall(decode, data, #MAGIC + 1, 0)

    if not ok then
        return nil, result
    end

    if pos ~= #data + 1 then
        return nil, "unexpected data at end of DDDD file"
    end

    return result
end

return M
