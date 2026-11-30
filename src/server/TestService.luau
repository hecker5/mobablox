-- Test mode helpers (press U for a full ultimate). Only active when
-- Config.TestMode is on, and by default only inside Roblox Studio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local PlayerState = require(script.Parent.PlayerState)

local TestService = {}

function TestService.enabled(): boolean
	if not Config.TestMode then
		return false
	end
	return RunService:IsStudio() or not Config.TestModeOnlyInStudio
end

function TestService.start()
	local enabled = TestService.enabled()
	local matchObject = ReplicatedStorage:WaitForChild("KafuMatch")
	matchObject:SetAttribute("TestMode", enabled)
	if not enabled then
		return
	end

	Remotes.get("TestCommand").OnServerEvent:Connect(function(player, command)
		local state = PlayerState.get(player)
		if not state or not state.hero then
			return
		end
		if command == "ult" then
			state.ult = 100
			player:SetAttribute("Ult", 100)
		end
	end)
end

return TestService
