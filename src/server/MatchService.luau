-- Round flow for the "الديرة" control-point mode:
--   Setup (pick heroes, doors closed) -> Playing (point unlocks, capture to 100%) -> Ended ("KAFU!") -> Setup ...
-- Also runs spawn-room protection, health packs and training dummies.
-- Training mode (mapInfo.mode == "Training"): solo practice, no rounds, no timer, no capture.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Combat)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local CombatService = require(script.Parent.CombatService)
local HeroService = require(script.Parent.HeroService)
local PlayerState = require(script.Parent.PlayerState)

local MatchService = {}

local MatchEnd = Remotes.get("MatchEnd")

local now = CombatService.now
local TEAM_A, TEAM_B = Config.Teams[1].name, Config.Teams[2].name

local map
local matchObject
local phase = "Setup"
local phaseEndsAt = 0
local pointUnlocksAt = 0
local matchEndsAt = 0
local capture = Combat.newCaptureState(TEAM_A, TEAM_B)

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function pointInBox(position: Vector3, cframe: CFrame, size: Vector3): boolean
	local localPos = cframe:PointToObjectSpace(position)
	return math.abs(localPos.X) <= size.X / 2 and math.abs(localPos.Y) <= size.Y / 2 and math.abs(localPos.Z) <= size.Z / 2
end

local function inSpawnOf(teamName: string, position: Vector3): boolean
	local spawn = map.spawns[teamName]
	return spawn ~= nil and pointInBox(position, spawn.region, spawn.regionSize)
end

local function setDoors(closed: boolean)
	for _, door in map.doors do
		door.CanCollide = closed
		door.Transparency = if closed then 0 else 0.85
	end
end

local function publish()
	matchObject:SetAttribute("Phase", phase)
	matchObject:SetAttribute("PhaseEndsAt", phaseEndsAt)
	matchObject:SetAttribute("PointUnlocksAt", pointUnlocksAt)
	matchObject:SetAttribute("MatchEndsAt", matchEndsAt)
	matchObject:SetAttribute("Owner", capture.owner or "")
	matchObject:SetAttribute("CapturingTeam", capture.capturingTeam or "")
	matchObject:SetAttribute("Progress", math.floor(capture.progress))
	matchObject:SetAttribute("Contested", capture.contested)
	matchObject:SetAttribute("Score" .. TEAM_A, math.floor(capture.scores[TEAM_A]))
	matchObject:SetAttribute("Score" .. TEAM_B, math.floor(capture.scores[TEAM_B]))
end

local function updatePointVisual()
	local color = Color3.new(1, 1, 1)
	local owner = Config.getTeam(capture.owner)
	if owner then
		color = owner.color
	end
	if capture.contested then
		color = Color3.fromRGB(255, 80, 80)
	end
	map.pointRing.Color = color
	map.pointFlag.Color = color
	local light = map.pointRing:FindFirstChild("PointLight")
	if light then
		light.Color = color
	end
end

---------------------------------------------------------------------------
-- Phases
---------------------------------------------------------------------------

local function beginSetup()
	phase = "Setup"
	phaseEndsAt = now() + Config.SetupTime
	pointUnlocksAt = phaseEndsAt + Config.PointUnlockTime
	matchEndsAt = 0
	capture = Combat.newCaptureState(TEAM_A, TEAM_B)
	for _, state in PlayerState.all() do
		PlayerState.resetStats(state)
		state.ult = 0
		state.player:SetAttribute("Ult", 0)
	end
	setDoors(true)
	updatePointVisual()
	publish()
	HeroService.respawnAll()
end

local function beginPlaying()
	phase = "Playing"
	phaseEndsAt = 0
	pointUnlocksAt = now() + Config.PointUnlockTime
	matchEndsAt = now() + Config.MaxMatchTime
	setDoors(false)
	publish()
end

local function endMatch(winner: string?)
	phase = "Ended"
	phaseEndsAt = now() + Config.EndScreenTime
	publish()

	-- "الكفو": the best player of the round
	local mvp, bestScore = nil, -math.huge
	for _, state in PlayerState.all() do
		if state.player.Parent and state.hero then
			local score = Combat.mvpScore(state.stats)
			if score > bestScore then
				mvp, bestScore = state, score
			end
		end
	end

	local winnerInfo = Config.getTeam(winner)
	MatchEnd:FireAllClients({
		winner = winner,
		winnerDisplay = if winnerInfo then winnerInfo.display else "تعادل",
		scores = { [TEAM_A] = math.floor(capture.scores[TEAM_A]), [TEAM_B] = math.floor(capture.scores[TEAM_B]) },
		mvp = if mvp
			then {
				name = mvp.player.DisplayName,
				hero = mvp.hero.arabic,
				team = CombatService.teamOfPlayer(mvp.player),
				kills = mvp.stats.kills,
				deaths = mvp.stats.deaths,
				damage = math.floor(mvp.stats.damage),
				heal = math.floor(mvp.stats.heal),
			}
			else nil,
		duration = Config.EndScreenTime,
	})
end

---------------------------------------------------------------------------
-- Health packs
---------------------------------------------------------------------------

local function setupHealthPacks()
	local folder = Instance.new("Folder")
	folder.Name = "HealthPacks"
	folder.Parent = map.folder
	for _, info in map.healthPacks do
		local size = if info.big then 2.6 else 1.8
		local heal = if info.big then Config.BigPackHeal else Config.SmallPackHeal
		local cooldown = if info.big then Config.BigPackRespawn else Config.SmallPackRespawn

		local base = Instance.new("Part")
		base.Name = "PackBase"
		base.Anchored = true
		base.Shape = Enum.PartType.Cylinder
		base.Size = Vector3.new(0.4, size * 1.8, size * 1.8)
		base.CFrame = CFrame.new(info.position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		base.Material = Enum.Material.Sandstone
		base.Color = Color3.fromRGB(160, 116, 78)
		base.Parent = folder

		local pack = Instance.new("Part")
		pack.Name = if info.big then "BigHealthPack" else "HealthPack"
		pack.Anchored = true
		pack.CanCollide = false
		pack.CanQuery = false
		pack.Size = Vector3.new(size, size, size)
		pack.CFrame = CFrame.new(info.position + Vector3.new(0, 2, 0)) * CFrame.Angles(0, math.rad(45), 0)
		pack.Material = Enum.Material.Neon
		pack.Color = Color3.fromRGB(120, 255, 140)
		pack:SetAttribute("Spin", true)
		local light = Instance.new("PointLight")
		light.Color = pack.Color
		light.Range = 8
		light.Parent = pack
		pack.Parent = folder

		local ready = true
		pack.Touched:Connect(function(hit)
			if not ready then
				return
			end
			local model = CombatService.modelFromPart(hit)
			if not model or not Players:GetPlayerFromCharacter(model) or not CombatService.isAlive(model) then
				return
			end
			local humanoid = CombatService.getHumanoid(model)
			if humanoid.Health >= humanoid.MaxHealth then
				return
			end
			ready = false
			CombatService.heal(nil, model, heal)
			pack.Transparency = 0.85
			light.Enabled = false
			task.delay(cooldown, function()
				ready = true
				pack.Transparency = 0
				light.Enabled = true
			end)
		end)
	end
end

---------------------------------------------------------------------------
-- Training dummies
---------------------------------------------------------------------------

-- spec = { position: Vector3, team: string ("Dummy" = enemy of everyone, or a team name = ally),
--          patrol: Vector3? (walks back and forth by this offset) }
local function spawnDummy(spec)
	local isAlly = spec.team ~= "Dummy"
	local teamInfo = Config.getTeam(spec.team)
	local description = Instance.new("HumanoidDescription")
	local bodyColor = if teamInfo then teamInfo.color else Color3.fromRGB(150, 70, 60)
	description.TorsoColor = bodyColor
	description.LeftArmColor = bodyColor
	description.RightArmColor = bodyColor
	description.HeadColor = Color3.fromRGB(210, 180, 150)
	description.LeftLegColor = Color3.fromRGB(70, 60, 55)
	description.RightLegColor = Color3.fromRGB(70, 60, 55)

	local ok, dummy = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not dummy then
		warn("[KAFU] could not create training dummy:", dummy)
		return
	end
	local label = if isAlly then "حليف تدريب" else "دمية تدريب"
	dummy.Name = label
	dummy:SetAttribute("KafuTeam", spec.team)
	dummy:SetAttribute("BaseSpeed", if spec.patrol then Config.DummyPatrolSpeed else 0)
	dummy:SetAttribute("BaseJump", 0)

	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	humanoid.MaxHealth = Config.DummyHealth
	humanoid.Health = if isAlly then Config.DummyHealth * Config.AllyDummyStartHealth else Config.DummyHealth
	humanoid.WalkSpeed = if spec.patrol then Config.DummyPatrolSpeed else 0
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0
	humanoid.DisplayName = label
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.BreakJointsOnDeath = false

	local facing = if teamInfo and teamInfo.name == TEAM_B then -90 else 90
	dummy:PivotTo(CFrame.new(spec.position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.rad(facing), 0))
	dummy.Parent = CombatService.dummiesFolder
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end

	if isAlly then
		-- Allies slowly bleed so healers always have someone to heal
		task.spawn(function()
			while dummy.Parent and humanoid.Health > 0 do
				local floor = humanoid.MaxHealth * Config.AllyDummyMinHealth
				if humanoid.Health > floor then
					humanoid.Health = math.max(floor, humanoid.Health - Config.AllyDummyBleed * 0.5)
				end
				task.wait(0.5)
			end
		end)
	else
		-- Enemies regenerate to full a few seconds after taking damage
		local lastHealth = humanoid.Health
		local lastHit = 0
		humanoid.HealthChanged:Connect(function(health)
			if health < lastHealth then
				lastHit = os.clock()
			end
			lastHealth = health
		end)
		task.spawn(function()
			while dummy.Parent and humanoid.Health > 0 do
				if os.clock() - lastHit > 3 and humanoid.Health < humanoid.MaxHealth then
					humanoid.Health = humanoid.MaxHealth
				end
				task.wait(0.5)
			end
		end)
	end

	-- Patrol back and forth so aiming is not too easy
	if spec.patrol then
		task.spawn(function()
			local a = spec.position + spec.patrol
			local b = spec.position - spec.patrol
			local target = a
			while dummy.Parent and humanoid.Health > 0 do
				humanoid:MoveTo(target)
				local arrived = false
				local connection = humanoid.MoveToFinished:Connect(function()
					arrived = true
				end)
				local started = os.clock()
				while not arrived and os.clock() - started < 4 and dummy.Parent do
					task.wait(0.1)
				end
				connection:Disconnect()
				task.wait(0.4)
				target = if target == a then b else a
			end
		end)
	end

	humanoid.Died:Connect(function()
		task.delay(Config.DummyRespawn, function()
			dummy:Destroy()
			spawnDummy(spec)
		end)
	end)
end

---------------------------------------------------------------------------
-- Main loop
---------------------------------------------------------------------------

local function countOnPoint()
	local counts = { [TEAM_A] = 0, [TEAM_B] = 0 }
	local center = map.point
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = CombatService.getRoot(character)
		local team = CombatService.teamOfPlayer(player)
		if root and team and counts[team] and CombatService.isAlive(character) then
			local offset = root.Position - center
			local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if flat <= Config.PointRadius and offset.Y >= -2 and offset.Y <= Config.PointHeight then
				counts[team] += 1
			end
		end
	end
	return counts
end

local function update(dt: number)
	local t = now()

	-- Spawn rooms: heal allies, punish enemies. Also the kill floor under the map.
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = CombatService.getRoot(character)
		local team = CombatService.teamOfPlayer(player)
		if root and team and CombatService.isAlive(character) then
			if root.Position.Y < -40 then
				CombatService.environmentDamage(character, 10000)
			else
				for _, teamInfo in Config.Teams do
					if inSpawnOf(teamInfo.name, root.Position) then
						if teamInfo.name == team then
							CombatService.heal(nil, character, Config.SpawnHealPerSecond * dt)
						else
							CombatService.environmentDamage(character, Config.SpawnEnemyDamagePerSecond * dt)
						end
					end
				end
			end
		end
	end

	if phase == "Training" then
		return -- no rounds, timer or capture in training
	elseif phase == "Setup" then
		if t >= phaseEndsAt then
			beginPlaying()
		end
	elseif phase == "Playing" then
		if t >= pointUnlocksAt then
			local before = capture.owner
			Combat.stepCapture(capture, countOnPoint(), dt, {
				teams = { TEAM_A, TEAM_B },
				captureTime = Config.CaptureTime,
				scoreRate = Config.ScoreRate,
			})
			if capture.owner ~= before then
				local info = Config.getTeam(capture.owner)
				CombatService.effect("Announce", {
					text = if info then "فريق " .. info.display .. " احتل الديرة!" else "",
					color = if info then info.color else nil,
				})
			end
			updatePointVisual()
			local winner = Combat.winner(capture)
			if winner then
				endMatch(winner)
				return
			end
		end
		if t >= matchEndsAt then
			local a, b = capture.scores[TEAM_A], capture.scores[TEAM_B]
			endMatch(if a > b then TEAM_A elseif b > a then TEAM_B else nil)
			return
		end
		publish()
	elseif phase == "Ended" then
		if t >= phaseEndsAt then
			beginSetup()
		end
	end
end

function MatchService.start(mapInfo)
	map = mapInfo

	matchObject = Instance.new("Configuration")
	matchObject.Name = "KafuMatch"
	matchObject.Parent = ReplicatedStorage

	HeroService.setSpawnCheck(function(player)
		local root = CombatService.getRoot(player.Character)
		local team = CombatService.teamOfPlayer(player)
		return root ~= nil and team ~= nil and inSpawnOf(team, root.Position)
	end)
	HeroService.setPickAllowed(function()
		return phase ~= "Ended"
	end)
	if map.mode == "Training" then
		HeroService.setSpawnCheck(function()
			return true -- change hero anywhere in training
		end)
	end

	setupHealthPacks()
	if Config.TrainingDummies then
		for _, spec in map.dummySpots do
			task.spawn(spawnDummy, spec) -- creating a rig can yield
		end
	end

	if map.mode == "Training" then
		phase = "Training"
		publish()
	else
		beginSetup()
	end

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		local step = accumulator
		accumulator = 0
		local ok, err = pcall(update, step)
		if not ok then
			warn("[KAFU] match update error:", err)
		end
	end)
end

return MatchService
