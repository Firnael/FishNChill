-- A point of skill gained plays the skill bar's effect once; a redraw, the first draw or the option
-- turned off don't.
local rank = 260
_G.GetProfessions = function() return nil, nil, nil, 1 end
_G.GetProfessionInfo = function() return "Pêche", 136245, rank, 300, 2, 123, 356, 0, -1, 0, "Pêche" end
C_Item.GetItemCount = function() return 0 end
FishNChillDB = { fishingKey = "F" }
Fire("PLAYER_LOGIN")
NS.FishingLogShow()
local plays, row = 0, nil
for i = 1, 60 do
  local name, log = debug.getupvalue(NS.FishingLogRefresh, i)
  if not name then break end
  if name == "window" then
    for j = 1, 60 do
      local n, f = debug.getupvalue(log.IsShown, j)
      if not n then break end
      if n == "f" then row = f.skills[1] end
    end
  end
end
local effect = row.SkillUp
row.SkillUp = function(self, share) plays = plays + 1; log("SHARE", ("%.3f"):format(share)); effect(self, share) end
local function Step(name, r) rank = r; Fire("SKILL_LINES_CHANGED"); log("CASE", name, "plays", plays) end
Step("same skill", 260)
Step("one point", 261)
Step("redrawn", 261)
FishNChillDB.fishingFanfare = false
Step("option off", 262)
FishNChillDB.fishingFanfare = true
Step("back on, same skill", 262)
Step("another point", 263)
-- every frame of it runs
for _, f in ipairs(FRAMES_WITH_UPDATE and FRAMES_WITH_UPDATE() or {}) do for _ = 1, 20 do if f:IsShown() then f.__scripts.OnUpdate(f, 0.1) end end; log("EFFECT", "over", tostring(not f:IsShown())) end
