-- Loads the addon outside the game on top of stub.lua (a minimal WoW API) and runs a scenario:
--   luajit tools/sim/run.lua . tools/sim/cast.lua
-- It prints what the addon did (bindings, attributes, chat lines, logs), so two versions of the
-- addon can be compared by diffing their output on the same scenario.
local dir = arg[1]
dofile((arg[0]:gsub("run.lua$", "stub.lua")))
local ns = {}
for line in io.lines(dir .. "/FishNChill.toc") do
  if line:match("%.lua$") then local f = assert(loadfile(dir .. "/" .. line)); f("FishNChill", ns) end
end
_G.NS = ns
if arg[2] then dofile(arg[2]) end
for _, l in ipairs(LOG) do print(l) end
