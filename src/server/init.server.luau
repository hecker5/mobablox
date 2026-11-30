-- KAFU server entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Create remotes before anything else so clients can find them
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local AbilityService = require(script.AbilityService)
local HeroService = require(script.HeroService)
local MapBuilder = require(script.MapBuilder)
local MatchService = require(script.MatchService)
local StatusService = require(script.StatusService)
local TestService = require(script.TestService)

local mapInfo = MapBuilder.build()

StatusService.start()
AbilityService.start()
HeroService.start()
MatchService.start(mapInfo)
TestService.start()

print("[KAFU] كفو! السيرفر جاهز")
