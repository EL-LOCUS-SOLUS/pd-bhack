local d_load = pd.Class:new():register("dddd.load")
local bhack = require("bhack")
local dddd_file = require("dddd_file")

-- ─────────────────────────────────────
function d_load:initialize(_, args)
    self.inlets = 1
    self.outlets = 1
    self.filename = args and args[1]

    return true
end

-- ─────────────────────────────────────
function d_load:in_1_file(atoms)
    self.filename = atoms[1]
end

-- ─────────────────────────────────────
function d_load:in_1_bang()
    local filename, err = dddd_file.path(self, self.filename)
    if not filename then
        self:error("[dddd.load] " .. err)
        return
    end

    local data, load_error = dddd_file.load(filename)
    if load_error then
        self:error("[dddd.load] " .. tostring(load_error))
        return
    end

    bhack.dddd:new_from_table(self, data):output(1)
end

-- ─────────────────────────────────────
function d_load:in_1_symbol(filename)
    self.filename = filename
    self:in_1_bang()
end

-- ─────────────────────────────────────
function d_load:in_1_read(atoms)
    self.filename = atoms[1]
    self:in_1_bang()
end
