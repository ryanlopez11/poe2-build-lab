-- Every number PoB computes for a build under its lab profile, as {name = value}. The same file runs in the lab's
-- LuaJIT (bin/lab tests/engine/parity.lua --build= --profile= --out=) and in the browser engine (run.py), so any
-- difference is the engine's fault.
local json = require("dkjson")
local lab = require("lab")
local function numbers()
	local out = {}
	local function flat(t, pre, depth)
		for k, v in pairs(t) do
			local n = pre .. tostring(k)
			if type(v) == "number" then out[n] = string.format("%.9g", v)
			elseif type(v) == "boolean" or type(v) == "string" then out[n] = tostring(v)
			elseif type(v) == "table" and depth < 3 and k ~= "ReqStrItem" then flat(v, n .. ".", depth + 1) end
		end
	end
	build.buildFlag = true
	runCallback("OnFrame") -- the engine skips PoB's window redraw, which also fills a few display-only numbers
	flat(build.calcsTab.mainOutput, "", 0)
	for i, g in ipairs(build.skillsTab.socketGroupList) do
		local ok, o = pcall(function() return build.calcsTab:GetMiscCalculator()({ mainSocketGroup = i }, false, nil, true) end)
		if ok then out["dps." .. i .. "." .. tostring(g.gemList[1] and g.gemList[1].nameSpec)] = string.format("%.9g", lab.dpsOf(o)) end
	end
	return out
end
if ENGINE then return numbers() end
local a = lab.args(arg)
lab.load(a.build)
local p = lab.loadProfile(a.profile)
lab.applyMechanics(p) lab.applyStandardConfig(p) lab.applyRage(p)
local r = lab.evaluator(p)()
local f = assert(io.open(a.out, "w"))
f:write(json.encode({ numbers = numbers(), skills = r.skills, ehp = r.defense.ehp, uptime = r.uptime }))
f:close()
