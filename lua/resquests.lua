-- resquests.lua: how much resistance each quest reward gives under a profile (one reward off at a time).
-- Usage: bin/lab lua/resquests.lua --build=FILE --profile=P.json
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local calc = build.calcsTab:GetMiscCalculator()
local function res(ov)
	local o = calc(ov, false, nil, false)
	return o.FireResistTotal, o.ColdResistTotal, o.LightningResistTotal, o.ChaosResistTotal
end
local f0, c0, l0, h0 = res({})
lab.say("all quests as profile: %d/%d/%d/%d", f0, c0, l0, h0)
for _, n in pairs(build.spec.allocNodes) do
	if lab.isQuest(n) then
		local f, c, l, h = res({ removeNodes = { [n] = true } })
		if f ~= f0 or c ~= c0 or l ~= l0 or h ~= h0 then
			lab.say("%-32s %-40s f%+d c%+d l%+d ch%+d", n.dn, table.concat(n.sd, " / "), f0 - f, c0 - c, l0 - l, h0 - h)
		end
	end
end
