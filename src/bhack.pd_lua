local b = pd.Class:new():register("bhack")
local bhack = require("bhack")

-- ─────────────────────────────────────
function b:initialize(_, args)
	pd.post("[bhack] version 0.1.1")
	self.inlets = 1
	return true
end

-- ─────────────────────────────────────
function b:in_1_version(_, args)
	pd.post("[bhack] version 0.1.1")
end
