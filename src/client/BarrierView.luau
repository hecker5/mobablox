-- Makes your own team's shields see-through on your screen so they never block
-- your view. Enemy shields stay solid so you can see what blocks your shots.
-- Also fades the shield pieces your own hero carries (Tuwaiq's round shield,
-- Sarim's sword-shield) on your screen only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BarrierView = {}

local player = Players.LocalPlayer

local OWN_SHIELD_PARTS = {
	RoundShield = true,
	ShieldRim = true,
	ShieldBoss = true,
}

local function myTeam(): string?
	return player.Team and player.Team.Name
end

local function updateBarriers(root: Instance)
	local team = myTeam()
	for _, folder in root:GetChildren() do
		local friendly = folder.Name == team
		for _, barrier in folder:GetChildren() do
			if barrier:IsA("BasePart") then
				-- Rock walls stay solid for everyone (they are real walls)
				local isWall = barrier:GetAttribute("Static") and barrier.Material == Enum.Material.Slate
				barrier.LocalTransparencyModifier = if friendly and not isWall then 0.85 else 0
				local edge = barrier:FindFirstChildOfClass("SelectionBox")
				if edge then
					edge.LineThickness = if friendly then 0.03 else 0.08
				end
			end
		end
	end
end

local function updateOwnShields()
	local character = player.Character
	if not character then
		return
	end
	for _, item in character:GetChildren() do
		if item:IsA("BasePart") and OWN_SHIELD_PARTS[item.Name] then
			item.LocalTransparencyModifier = 0.6
		elseif item:IsA("Tool") then
			for _, piece in item:GetChildren() do
				if piece:IsA("BasePart") and piece:GetAttribute("Form") == "Shield" then
					piece.LocalTransparencyModifier = 0.65
				end
			end
		end
	end
end

function BarrierView.start()
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		local root = Workspace:FindFirstChild("KafuBarriers")
		if root then
			updateBarriers(root)
		end
		updateOwnShields()
	end)
end

return BarrierView
