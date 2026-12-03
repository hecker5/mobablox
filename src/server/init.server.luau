-- KAFU server entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Create remotes before anything else so clients can find them
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local AbilityService = require(script.AbilityService)
local HeroService = require(script.HeroService)
local MatchService = require(script.MatchService)
local StatusService = require(script.StatusService)
local TestService = require(script.TestService)
local TrainingMap = require(script.TrainingMap)
local TrainingService = require(script.TrainingService)

-- The game opens on the Najdi training map at dusk. The Diriyah match map
-- (script.MapBuilder) is kept for matches but not loaded here.
for _, child in workspace:GetChildren() do
	if child.Name == "Baseplate" or child:IsA("SpawnLocation") then
		child:Destroy() -- template pieces (a neutral SpawnLocation would let anyone spawn there)
	end
end
local built = TrainingMap.build(workspace)
TrainingMap.applyLighting()
local mapInfo = TrainingMap.matchInfo(built)
-- Training is private and solo: one team, no enemy team, no timer
HeroService.setSoloTeam(require(ReplicatedStorage.Shared.Config).Teams[1].name)

StatusService.start()
AbilityService.start()
HeroService.start()
MatchService.start(mapInfo)
TrainingService.start(built)
TestService.start()

print("[KAFU] كفو! السيرفر جاهز")
