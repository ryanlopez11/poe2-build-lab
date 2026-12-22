-- prelude.lua: makes plain Lua 5.2 look like the LuaJIT + SimpleGraphic that Path of Building expects, then boots it
-- without a window. Runs with PoB's src folder as the working directory.
local t0 = os.clock()
package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;../lab/?.lua;" .. package.path
unpack = table.unpack
loadstring = load
math.pow = math.pow or function(a, b) return a ^ b end
arg = arg or {}
-- LuaJIT's bit library works on signed 32-bit numbers
local function signed(v) return v >= 0x80000000 and v - 0x100000000 or v end
bit = { tobit = function(v) return signed(v % 0x100000000) end }
for _, k in ipairs({ "lshift", "rshift", "band", "bor", "bxor", "bnot" }) do
	local f = bit32[k]
	bit[k] = function(...) return signed(f(...)) end
end
bit.rol = function(v, n) return signed(bit32.lrotate(v, n)) end
bit.ror = function(v, n) return signed(bit32.rrotate(v, n)) end
bit.arshift = function(v, n) return signed(bit32.arshift(v, n)) end
bit.tohex = function(v) return string.format("%08x", v % 0x100000000) end
package.loaded.bit = bit
jit = { opt = { start = function() end, stop = function() end }, on = function() end, off = function() end, version = "none", arch = "x64", os = "Linux" }
package.loaded.jit = jit

local inflate, deflate = Inflate, Deflate
local realPrint = print
print = function(...) if ENGINE_VERBOSE then realPrint(...) end end
dofile("HeadlessWrapper.lua")
Inflate, Deflate = inflate, deflate
if launch.promptMsg then error("Path of Building did not start: " .. tostring(launch.promptMsg)) end
BOOT_SECONDS = os.clock() - t0
collectgarbage("setpause", 120) -- PoB asks for 400; phones need the memory more than the few ms
collectgarbage("setstepmul", 400)
dofile("../lab/api.lua")
