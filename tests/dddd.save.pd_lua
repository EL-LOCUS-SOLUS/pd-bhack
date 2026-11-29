local d_save = pd.Class:new():register("dddd.save")
local bhack = require("bhack")
local dddd_file = require("dddd_file")

-- ─────────────────────────────────────
function d_save:initialize(_, args)
    self.inlets = 1
    self.outlets = 1
    self.filename = args and args[1]

    return true
end

-- ─────────────────────────────────────
function d_save:in_1_file(atoms)
    self.filename = atoms[1]
end

-- ─────────────────────────────────────
function d_save:in_1_symbol(filename)
    self.filename = filename
end

-- ─────────────────────────────────────
function d_save:in_1_dddd(atoms)
    local filename, err = dddd_file.path(self, self.filename)
    if not filename then
        self:error("[dddd.save] " .. err)
        return
    end

    local dddd = bhack.dddd:new_from_id(self, atoms[1])
    if not dddd then
        self:error("[dddd.save] invalid dddd")
        return
    end

    local data = dddd:get_table()
    if data == nil then
        self:error("[dddd.save] invalid data")
        return
    end

    local ok, save_error = dddd_file.save(filename, data)
    if not ok then
        self:error("[dddd.save] " .. tostring(save_error))
        return
    end

    self:outlet(1, "bang", {})
end
