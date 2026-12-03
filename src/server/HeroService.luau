-- Teams, hero picking, spawning and respawning.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local HeroCosmetics = require(Shared.HeroCosmetics)
local Heroes = require(Shared.Heroes)
local KafuAssets = require(Shared.KafuAssets)
local Remotes = require(Shared.Remotes)
local WeaponModels = require(Shared.WeaponModels)

local AbilityService = require(script.Parent.AbilityService)
local CombatService = require(script.Parent.CombatService)
local PlayerState = require(script.Parent.PlayerState)
local StatusService = require(script.Parent.StatusService)

local HeroService = {}

local PickHero = Remotes.get("PickHero")
local Notify = Remotes.get("Notify")

local spawnCheck = nil -- set by MatchService: (player) -> boolean (inside own spawn room)
local pickAllowed = function()
	return true
end

function HeroService.setSpawnCheck(callback)
	spawnCheck = callback
end

function HeroService.setPickAllowed(callback)
	pickAllowed = callback
end

---------------------------------------------------------------------------
-- Teams
---------------------------------------------------------------------------

local teamObjects = {}
local soloTeam = nil -- training: every player on this team (no enemy team)

-- Training is solo: put everyone on one team so there is no enemy team.
function HeroService.setSoloTeam(teamName: string?)
	soloTeam = teamName
end

local function createTeams()
	for _, info in Config.Teams do
		local team = Teams:FindFirstChild(info.name)
		if not team then
			team = Instance.new("Team")
			team.Name = info.name
			team.TeamColor = info.brickColor
			team.AutoAssignable = false
			team.Parent = Teams
		end
		teamObjects[info.name] = team
	end
end

local function assignTeam(player: Player)
	if soloTeam and teamObjects[soloTeam] then
		player.Team = teamObjects[soloTeam]
		return
	end
	local best, bestCount = nil, math.huge
	for _, info in Config.Teams do
		local team = teamObjects[info.name]
		local count = #team:GetPlayers()
		if count < bestCount then
			best, bestCount = team, count
		end
	end
	player.Team = best
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------

local function teammateHasHero(player: Player, heroId: string): boolean
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Team == player.Team then
			local state = PlayerState.get(other)
			if state and state.heroId == heroId then
				return true
			end
		end
	end
	return false
end

local function attachOffhand(character: Model, hero)
	if KafuAssets.hasBody(hero.id) then
		return -- the 3D model brings its own shield / left fist
	end
	for _, piece in WeaponModels.buildOffhand(hero.weapon, hero.color) do
		local limb = character:FindFirstChild(piece.limb) or character:FindFirstChild("Left Arm")
		if limb then
			piece.part.CFrame = limb.CFrame * piece.offset
			local weld = Instance.new("Weld")
			weld.Part0 = limb
			weld.Part1 = piece.part
			weld.C0 = piece.offset
			weld.Parent = piece.part
			piece.part.Parent = character
		end
	end
end

local function findLimb(character: Model, name: string): BasePart?
	return character:FindFirstChild(name) or character:FindFirstChild(HeroCosmetics.LimbFallback[name] or "")
end

local function isAvatarClothing(child: Instance): boolean
	if child:GetAttribute(HeroCosmetics.ModelAttribute) then
		return false -- part of the hero's 3D model
	end
	return child:IsA("Accessory") or child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic")
end

local function applyBodyColors(character: Model, hero)
	local colors = HeroCosmetics.BodyColors[hero.id]
	if colors then
		local bodyColors = character:FindFirstChildOfClass("BodyColors")
		if not bodyColors then
			bodyColors = Instance.new("BodyColors")
			bodyColors.Parent = character
		end
		bodyColors.TorsoColor3 = colors.torso
		bodyColors.LeftArmColor3 = colors.arms
		bodyColors.RightArmColor3 = colors.arms
		bodyColors.LeftLegColor3 = colors.legs
		bodyColors.RightLegColor3 = colors.legs
	end
end

-- Replaces the avatar's clothes and accessories with the hero's outfit:
-- the hero's 3D model when there is one, otherwise the outfit built from parts.
local function dressHero(character: Model, hero, player: Player)
	for _, child in character:GetChildren() do
		if isAvatarClothing(child) then
			child:Destroy()
		end
	end

	local usesModel = HeroCosmetics.applyModelBody(character, hero.id)
	if KafuAssets.hasBody(hero.id) and not usesModel then
		warn("[KAFU] 3D model for", hero.id, "could not be applied; using the built-from-parts outfit")
	end

	-- Avatar items can finish loading after spawn: remove those too
	character.ChildAdded:Connect(function(child)
		if isAvatarClothing(child) then
			task.defer(function()
				child:Destroy()
			end)
		elseif child:IsA("BodyColors") then
			task.defer(function()
				if usesModel then
					child:Destroy()
				else
					applyBodyColors(character, hero)
				end
			end)
		end
	end)
	if not usesModel then
		applyBodyColors(character, hero)
		player.CharacterAppearanceLoaded:Once(function(loaded)
			if loaded == character then
				applyBodyColors(character, hero)
			end
		end)
	end

	local function attach(spec, color)
		local limb = findLimb(character, spec.limb)
		if not limb then
			return
		end
		local part, offset = HeroCosmetics.makePiece(spec, limb, color)
		part.CFrame = limb.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = limb
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = character
	end

	if not usesModel then
		for _, spec in HeroCosmetics.Pieces[hero.id] or {} do
			attach(spec)
		end
	end
	local teamInfo = Config.getTeam(player.Team and player.Team.Name)
	if teamInfo then
		attach(HeroCosmetics.Armband, teamInfo.color)
	end
end

local function equipWeapon(character: Model, humanoid: Humanoid, hero, player: Player)
	local tool = WeaponModels.build(hero.weapon, hero.color, hero.id)
	tool.Parent = player:FindFirstChildOfClass("Backpack") or character
	humanoid:EquipTool(tool)
	-- Weapons can never be put away
	tool.Unequipped:Connect(function()
		task.defer(function()
			if tool.Parent and humanoid.Health > 0 and humanoid.Parent then
				humanoid:EquipTool(tool)
			end
		end)
	end)
end

local function applyHero(player: Player, character: Model)
	local state = PlayerState.get(player)
	if not state or not state.hero then
		return
	end
	local hero = state.hero
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	character:WaitForChild("HumanoidRootPart", 10)

	state.lifeId += 1

	humanoid.MaxHealth = hero.health
	humanoid.Health = hero.health
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayName = player.DisplayName .. "  •  " .. hero.arabic
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.UseJumpPower = false

	character:SetAttribute("Hero", hero.id)
	character:SetAttribute("BaseSpeed", hero.speed)
	character:SetAttribute("BaseJump", Config.BaseJump)
	StatusService.clear(character)
	StatusService.recompute(character)

	local ok, err = pcall(dressHero, character, hero, player)
	if not ok then
		warn("[KAFU] outfit error:", err)
	end
	equipWeapon(character, humanoid, hero, player)
	attachOffhand(character, hero)
	-- Dressing the model can reset the walk speed to Roblox's 16: apply the hero's again
	StatusService.recompute(character)
	task.delay(0.5, function()
		if character.Parent then
			StatusService.recompute(character)
		end
	end)

	player:SetAttribute("RespawnAt", 0)
	AbilityService.onSpawn(state)

	-- Revived by Reem: appear next to her instead of in the spawn room
	if state.spawnAt then
		local position = state.spawnAt
		state.spawnAt = nil
		task.defer(function()
			if character.Parent then
				character:PivotTo(CFrame.new(position + Vector3.new(0, 3, 0)))
				CombatService.effect("Revive", { model = character, position = position, radius = 4, color = Color3.fromRGB(140, 255, 170), single = true })
			end
		end)
	end

	local life = state.lifeId
	humanoid.Died:Connect(function()
		if state.lifeId == life then
			HeroService.onDeath(player, life)
		end
	end)
end

function HeroService.spawn(player: Player)
	local state = PlayerState.get(player)
	if not state or not state.hero or not player.Parent then
		return
	end
	state.lifeId += 1 -- cancel pending respawns
	if KafuAssets.hasBody(state.hero.id) then
		-- Heroes with a 3D model start from a plain R15 body, so no avatar items load in later
		local ok, err = pcall(function()
			player:LoadCharacterWithHumanoidDescription(Instance.new("HumanoidDescription"))
		end)
		if ok then
			return
		end
		warn("[KAFU] plain body spawn failed, using the avatar:", err)
	end
	player:LoadCharacter()
end

function HeroService.onDeath(player: Player, lifeId: number)
	local state = PlayerState.get(player)
	if not state or state.lifeId ~= lifeId then
		return
	end
	state.stats.deaths += 1
	state.streak = 0
	AbilityService.cleanup(state)
	player:SetAttribute("RespawnAt", CombatService.now() + Config.RespawnTime)
	task.delay(Config.RespawnTime, function()
		if player.Parent and state.lifeId == lifeId and state.hero then
			HeroService.spawn(player)
		end
	end)
end

-- Brings back every dead teammate next to a position (Reem's ultimate). Returns how many.
function HeroService.revive(team: string?, position: Vector3): number
	local count = 0
	for _, player in Players:GetPlayers() do
		local state = PlayerState.get(player)
		if state and state.hero and CombatService.teamOfPlayer(player) == team and not CombatService.isAlive(player.Character) then
			count += 1
			local angle = count * 1.3
			state.spawnAt = position + Vector3.new(math.cos(angle) * 4, 0, math.sin(angle) * 4)
			HeroService.spawn(player)
		end
	end
	return count
end

function HeroService.respawnAll()
	for _, player in Players:GetPlayers() do
		local state = PlayerState.get(player)
		if state and state.hero then
			HeroService.spawn(player)
		end
	end
end

---------------------------------------------------------------------------
-- Picking
---------------------------------------------------------------------------

local function onPickHero(player: Player, heroId)
	if typeof(heroId) ~= "string" then
		return
	end
	local hero = Heroes.get(heroId)
	local state = PlayerState.get(player)
	if not hero or not state then
		return
	end
	if not pickAllowed() then
		Notify:FireClient(player, "استنى الجولة الجاية عشان تختار بطل")
		return
	end
	if state.heroId == heroId and CombatService.isAlive(player.Character) then
		return
	end
	if teammateHasHero(player, heroId) then
		Notify:FireClient(player, hero.arabic .. " مأخوذ في فريقك، اختر بطل ثاني")
		return
	end
	local alive = CombatService.isAlive(player.Character)
	if alive and state.heroId and spawnCheck and not spawnCheck(player) then
		Notify:FireClient(player, "تقدر تغيّر بطلك بس داخل غرفة الـ Spawn أو وانت ميت")
		return
	end

	local changed = state.heroId ~= heroId
	state.heroId = heroId
	state.hero = hero
	if changed then
		state.ult = 0
	end
	player:SetAttribute("Hero", heroId)
	player:SetAttribute("Ult", math.floor(state.ult))

	if state.player.Character then
		AbilityService.cleanup(state)
	end

	-- Dead players change hero but keep waiting for their respawn timer
	local respawnAt = player:GetAttribute("RespawnAt") or 0
	if not alive and player.Character and respawnAt > CombatService.now() then
		return
	end
	HeroService.spawn(player)
end

-- Back to the main menu: the hero leaves the map (no respawn) until the next pick.
local function onReturnToMenu(player: Player)
	local state = PlayerState.get(player)
	if not state then
		return
	end
	state.lifeId += 1 -- cancel pending respawns
	if player.Character then
		AbilityService.cleanup(state)
		player.Character:Destroy()
		player.Character = nil
	end
	state.heroId = nil
	state.hero = nil
	state.ult = 0
	player:SetAttribute("Hero", "")
	player:SetAttribute("Ult", 0)
	player:SetAttribute("RespawnAt", 0)
end

function HeroService.start()
	Players.CharacterAutoLoads = false
	createTeams()

	local function onPlayerAdded(player: Player)
		PlayerState.create(player)
		assignTeam(player)
		player:SetAttribute("Hero", "")
		player:SetAttribute("Ult", 0)
		player.CharacterAdded:Connect(function(character)
			applyHero(player, character)
		end)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local state = PlayerState.get(player)
		if state then
			AbilityService.cleanup(state)
		end
		PlayerState.remove(player)
	end)

	PickHero.OnServerEvent:Connect(onPickHero)
	Remotes.get("ReturnToMenu").OnServerEvent:Connect(onReturnToMenu)
	AbilityService.setReviveHandler(function(_, team, position)
		return HeroService.revive(team, position)
	end)
end

return HeroService
