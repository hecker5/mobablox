--!nocheck
-- The training map's stations, wired from the Blender markers (TrainingMap.build().markers):
--
--   static_dummy   stands on a pad at a set distance; shows the damage of the current burst + DPS
--   aim_target     fixed bullseyes in the range lanes (hit numbers, never die)
--   popup          the timed aim challenge: 20 pop-up targets, score / accuracy / reaction time
--                  on the aim_score board, started from the board (F)
--   moving_dummy   follows its path at its own speed (the ring loops, the others go back and forth)
--   rail_dummy     rides a cart along the rail
--   shooter_dummy  fires bolts at the player while the lever (F) is on
--   ally_dummy     healing majlis: allies with missing health, some bleed; after a full heal they
--                  drop back so the healer can go again
--
-- Damage numbers come from CombatService (HitMarker). Everything is server-side; the map is solo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local CombatService = require(script.Parent.CombatService)
local TrainingMap = require(script.Parent.TrainingMap)
local Projectiles = require(script.Parent.Projectiles)

local TrainingService = {}

local ENEMY = "Dummy"
local ALLY = Config.Teams[1].name
local DUMMY_HEALTH = 3000
-- Marker values from the Blender layout (shooter damage, ally bleed) are on the old 1/10 health scale
local MARKER_HP = 10
local RESPAWN = 4
local REGEN_DELAY = 3
local S = TrainingMap.SCALE -- the map is built bigger than the Blender layout
local SHOOTER_RANGE = 60 * S -- the duel yard only (the rest of the map is safe)
local SHOOTER_SPEED = 95

local COLORS = {
	cream = Color3.fromRGB(246, 234, 214),
	gold = Color3.fromRGB(240, 200, 140),
	goldHot = Color3.fromRGB(255, 214, 102),
	muted = Color3.fromRGB(190, 176, 160),
	ink = Color3.fromRGB(22, 18, 18),
	straw = Color3.fromRGB(196, 160, 98),
	sacking = Color3.fromRGB(150, 112, 76),
	red = Color3.fromRGB(190, 52, 44),
	ally = Color3.fromRGB(60, 170, 160),
}

local folder -- map folder (TrainingMap.build().folder)
local markers

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "Parent" then
			p[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

-- under: hang the label below the feet (rigs), so the health bar and the floating
-- damage numbers above the head stay clear
local function billboard(adornee, offset, lines, under)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(190, 22 * #lines)
	gui.StudsOffsetWorldSpace = offset
	gui.MaxDistance = if under then 60 else 90
	gui.LightInfluence = 0
	gui.AlwaysOnTop = under == true
	if under then
		gui.SizeOffset = Vector2.new(0, -0.5) -- top edge at the anchor
	end
	gui.Parent = adornee
	local labels = {}
	for i, line in lines do
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(0, (i - 1) * 22)
		l.Size = UDim2.new(1, 0, 0, 22)
		l.Font = if i == 1 then Enum.Font.GothamBold else Enum.Font.Gotham
		l.TextSize = if i == 1 then 17 else 15
		l.TextColor3 = if i == 1 then COLORS.gold else COLORS.cream
		l.TextStrokeTransparency = 0.35
		l.Text = line
		l.Parent = gui
		labels[i] = l
	end
	return gui, labels
end

-- A training dummy rig (R15 from a HumanoidDescription), straw-and-sacking colours for
-- enemies, teal for allies.
local function makeRig(name, team)
	local isAlly = team ~= ENEMY
	local d = Instance.new("HumanoidDescription")
	local body = if isAlly then COLORS.ally else COLORS.sacking
	d.TorsoColor = body
	d.LeftArmColor = body
	d.RightArmColor = body
	d.HeadColor = COLORS.straw
	d.LeftLegColor = if isAlly then Color3.fromRGB(40, 70, 70) else Color3.fromRGB(96, 72, 50)
	d.RightLegColor = d.LeftLegColor
	local ok, rig = pcall(Players.CreateHumanoidModelFromDescription, Players, d, Enum.HumanoidRigType.R15)
	if not ok or not rig then
		warn("[KAFU] could not create a training dummy:", rig)
		return nil
	end
	rig.Name = name
	rig:SetAttribute("KafuTeam", team)
	rig:SetAttribute("BaseSpeed", 0)
	rig:SetAttribute("BaseJump", 0)
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	humanoid.MaxHealth = DUMMY_HEALTH
	humanoid.Health = DUMMY_HEALTH
	humanoid.WalkSpeed = 0
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0
	humanoid.DisplayName = name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- KAFU draws its own plates
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	local animate = rig:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	return rig, humanoid
end

local function standCFrame(rig, position, look)
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart")
	local height = humanoid.HipHeight + root.Size.Y / 2
	local p = position + Vector3.new(0, height, 0)
	if look and (look - position).Magnitude > 0.01 then
		return CFrame.lookAt(p, Vector3.new(look.X, p.Y, look.Z))
	end
	return CFrame.new(p)
end

-- Enemies heal back to full a few seconds after the last hit, and come back after dying.
local function enemyLife(rig, humanoid, respawn)
	local lastHit = 0
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < last then
			lastHit = os.clock()
		end
		last = health
	end)
	task.spawn(function()
		while rig.Parent and humanoid.Health > 0 do
			if os.clock() - lastHit > REGEN_DELAY and humanoid.Health < humanoid.MaxHealth then
				humanoid.Health = humanoid.MaxHealth
			end
			task.wait(0.25)
		end
	end)
	humanoid.Died:Connect(function()
		task.delay(RESPAWN, function()
			rig:Destroy()
			respawn()
		end)
	end)
end

local function anchorRig(rig)
	local root = rig:FindFirstChild("HumanoidRootPart")
	root.Anchored = true
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false -- a moving dummy must not shove the player around
		end
	end
end

---------------------------------------------------------------------------
-- Static dummies (firing range): damage of the current burst + DPS
---------------------------------------------------------------------------

local function spawnStatic(m)
	local rig, humanoid = makeRig("دمية · " .. (m.distance or 0) .. " م", ENEMY)
	if not rig then
		return
	end
	local home = m.position
	local look = (m.cframe * CFrame.new(0, 0, -10)).Position
	rig:PivotTo(standCFrame(rig, home, look))
	rig.Parent = CombatService.dummiesFolder
	local root = rig:FindFirstChild("HumanoidRootPart")
	pcall(root.SetNetworkOwner, root, nil)

	local _, labels = billboard(rig:FindFirstChild("Head"), Vector3.new(0, -4.1, 0), { "اضرب الدمية" }, true)
	local burst, burstStart, last, lastHit = 0, 0, humanoid.Health, 0
	local awaySince = nil
	humanoid.HealthChanged:Connect(function(health)
		if health < last then
			local now = os.clock()
			if now - lastHit > REGEN_DELAY then
				burst, burstStart = 0, now
			end
			burst += last - health
			lastHit = now
		end
		last = health
	end)
	task.spawn(function()
		while rig.Parent do
			if burst > 0 then
				local span = math.max(lastHit - burstStart, 0.5)
				labels[1].Text = string.format("الضرر %d  ·  %d بالثانية", math.floor(burst + 0.5), math.floor(burst / span + 0.5))
			end
			-- knocked off the pad: stay where the push left it for 2 seconds
			-- (pushes without damage too), then walk back home
			local away = (root.Position - home).Magnitude > 4
			awaySince = if away then (awaySince or os.clock()) else nil
			if away and os.clock() - awaySince > 2 and os.clock() - lastHit > 2 and humanoid.Health > 0 then
				rig:PivotTo(standCFrame(rig, home, look))
				awaySince = nil
			end
			task.wait(0.25)
		end
	end)
	enemyLife(rig, humanoid, function()
		spawnStatic(m)
	end)
end

---------------------------------------------------------------------------
-- Moving dummies + the rail cart
---------------------------------------------------------------------------

-- Moves an anchored rig along `points` at `speed` studs/s, looping or back and forth.
local function follow(rig, points, speed, loop, extra)
	local legs = {}
	local total = 0
	local count = if loop then #points else #points - 1
	for i = 1, count do
		local a, b = points[i], points[(i % #points) + 1]
		local length = (b - a).Magnitude
		table.insert(legs, { a = a, b = b, length = length, start = total })
		total += length
	end
	if total <= 0 then
		return
	end
	local t = 0
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		if not rig.Parent then
			connection:Disconnect()
			return
		end
		local humanoid = rig:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		t += dt * speed
		local s
		local forward = true
		if loop then
			s = t % total
		else
			local period = t % (2 * total)
			forward = period < total
			s = if forward then period else 2 * total - period
		end
		for _, leg in legs do
			if s <= leg.start + leg.length then
				local alpha = (s - leg.start) / leg.length
				local pos = leg.a:Lerp(leg.b, alpha)
				local dir = if forward then leg.b - leg.a else leg.a - leg.b
				local cf = standCFrame(rig, pos, pos + dir)
				rig:PivotTo(cf)
				if extra then
					extra(pos, dir)
				end
				break
			end
		end
	end)
end

local function spawnMover(m, isRail)
	local speed = m.speed or 8
	local name = if isRail then "دمية العربة" else "دمية متحركة"
	local rig, humanoid = makeRig(name, ENEMY)
	if not rig then
		return
	end
	anchorRig(rig)
	local cartHeight = 0
	local cart
	if isRail then
		-- a small wooden cart the dummy rides on (looks only: no collision, no hits)
		cart = Instance.new("Model")
		cart.Name = "RailCart"
		local base = part({ Name = "Bed", Size = Vector3.new(2.6, 0.3, 2.0), Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(122, 84, 52), CanCollide = false, CanQuery = false, Parent = cart })
		for _, sx in { -1, 1 } do
			for _, sz in { -0.75, 0.75 } do
				part({
					Name = "Wheel",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.25, 0.9, 0.9),
					Material = Enum.Material.Metal,
					Color = Color3.fromRGB(58, 52, 50),
					CanCollide = false,
					CanQuery = false,
					CFrame = CFrame.new(sx * 0.9, -0.35, sz),
					Parent = cart,
				})
			end
		end
		cart.PrimaryPart = base
		cart.Parent = folder
		cartHeight = 0.65
	end
	local points = {}
	for _, p in m.path do
		table.insert(points, p + Vector3.new(0, cartHeight, 0))
	end
	rig:PivotTo(standCFrame(rig, points[1], points[2] or points[1]))
	rig.Parent = CombatService.dummiesFolder
	billboard(rig:FindFirstChild("Head"), Vector3.new(0, -4.1, 0), { "السرعة " .. speed }, true)
	local offsets
	if cart then
		offsets = {}
		for _, p in cart:GetChildren() do
			offsets[p] = cart.PrimaryPart.CFrame:ToObjectSpace(p.CFrame)
		end
	end
	follow(rig, points, speed, m.loop == true, if cart then function(pos, dir)
		local cf = CFrame.lookAt(pos - Vector3.new(0, cartHeight - 0.55, 0), pos - Vector3.new(0, cartHeight - 0.55, 0) + Vector3.new(dir.X, 0, dir.Z))
			* CFrame.Angles(0, math.pi / 2, 0)
		for p, offset in offsets do
			p.CFrame = cf * offset
		end
	end else nil)
	enemyLife(rig, humanoid, function()
		if cart then
			cart:Destroy()
		end
		spawnMover(m, isRail)
	end)
end

---------------------------------------------------------------------------
-- Allies (healing majlis)
---------------------------------------------------------------------------

local function spawnAlly(m)
	local start = m.start_health or 0.4
	local bleed = (m.bleed or 0) * MARKER_HP
	local rig, humanoid = makeRig(if bleed > 0 then "حليف ينزف" else "حليف مصاب", ALLY)
	if not rig then
		return
	end
	rig:PivotTo(standCFrame(rig, m.position, m.position + Vector3.new(-1, 0, 1)))
	rig.Parent = CombatService.dummiesFolder
	anchorRig(rig)
	humanoid.Health = humanoid.MaxHealth * start
	local fullSince
	task.spawn(function()
		while rig.Parent do
			if humanoid.Health > 0 then
				local floor = humanoid.MaxHealth * 0.1
				if bleed > 0 and humanoid.Health > floor and humanoid.Health < humanoid.MaxHealth then
					humanoid.Health = math.max(floor, humanoid.Health - bleed * 0.25)
				end
				-- fully healed: hold it a moment, then hurt again so the healer can go again
				if humanoid.Health >= humanoid.MaxHealth - 0.5 then
					fullSince = fullSince or os.clock()
					if os.clock() - fullSince > 2.5 then
						humanoid.Health = humanoid.MaxHealth * start
						fullSince = nil
					end
				else
					fullSince = nil
				end
			end
			task.wait(0.25)
		end
	end)
end

---------------------------------------------------------------------------
-- Targets (fixed bullseyes + the pop-up drill). A target is a model with a Humanoid so
-- every weapon can hit it; the centre is named "Head" (a centre hit counts as a headshot).
---------------------------------------------------------------------------

local function makeTarget(name, cframe, radius)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("KafuTeam", ENEMY)
	model:SetAttribute("NoPlate", true)
	local back = part({
		Name = "HumanoidRootPart",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, radius * 2, radius * 2),
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(226, 206, 160),
		CFrame = cframe * CFrame.Angles(0, math.pi / 2, 0),
		Parent = model,
	})
	part({
		Name = "Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.22, radius * 1.3, radius * 1.3),
		Material = Enum.Material.SmoothPlastic,
		Color = COLORS.red,
		CFrame = cframe * CFrame.new(0, 0, -0.02) * CFrame.Angles(0, math.pi / 2, 0),
		Parent = model,
	})
	part({
		Name = "Head",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.24, radius * 0.6, radius * 0.6),
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 196, 80),
		CFrame = cframe * CFrame.new(0, 0, -0.04) * CFrame.Angles(0, math.pi / 2, 0),
		Parent = model,
	})
	for _, p in model:GetChildren() do
		p.CanCollide = false
	end
	model.PrimaryPart = back
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.MaxHealth = 1e7
	humanoid.Health = 1e7
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model
	return model, humanoid
end

local function setTargetShown(model, shown)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.Transparency = if shown then 0 else 1
			p.CanQuery = shown
		end
	end
end

-- Calls onHit() each time the target is hit; the target never dies.
local function onTargetHit(humanoid, onHit)
	humanoid.HealthChanged:Connect(function(health)
		if health < humanoid.MaxHealth then
			humanoid.Health = humanoid.MaxHealth
			onHit()
		end
	end)
end

local function spawnFixedTargets()
	for _, m in markers.aim_target or {} do
		-- the straw bullseye faces south (Roblox -Z); the hit disc sits just in front of it
		local cf = CFrame.new(m.position + Vector3.new(0, 0, -0.45 * S))
		local model, humanoid = makeTarget("هدف", cf, 1.75 * S)
		model.Parent = CombatService.dummiesFolder
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p.Name ~= "Head" then
				p.Transparency = 1 -- the map's straw target is the look; this is the hit area
			end
		end
		model.Head.Transparency = 1
		onTargetHit(humanoid, function() end)
	end
end

---------------------------------------------------------------------------
-- Boards (SurfaceGui on the notice boards)
---------------------------------------------------------------------------

local function boardSurface(m, name)
	-- board piece: panel 8 x 4.5 centred 5.75 up, facing the marker's -Z
	local root = CFrame.new(m.position) * CFrame.Angles(0, math.rad(m.facing or 0), 0)
	local face = part({
		Name = name,
		Size = Vector3.new(7.4 * S, 4.0 * S, 0.05),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CFrame = root * CFrame.new(0, 5.75 * S, -0.2 * S),
		Parent = folder,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60 / S -- same layout on the bigger board
	gui.LightInfluence = 0.15
	gui.Brightness = 1.4
	gui.Parent = face
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = COLORS.ink
	frame.BackgroundTransparency = 0.22
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLORS.gold
	stroke.Thickness = 4
	stroke.Transparency = 0.2
	stroke.Parent = frame
	return face, frame
end

local function boardText(frame, title, lines)
	local function text(y, h, value, size, color, font)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.new(0, 24, 0, y)
		l.Size = UDim2.new(1, -48, 0, h)
		l.Font = font or Enum.Font.GothamMedium
		l.TextSize = size
		l.TextColor3 = color
		l.TextXAlignment = Enum.TextXAlignment.Right
		l.TextWrapped = true
		l.Text = value
		l.Parent = frame
		return l
	end
	local refs = { title = text(16, 50, title, 40, COLORS.goldHot, Enum.Font.GothamBlack) }
	local y = 78
	for i, line in lines do
		refs[i] = text(y, 34, line, 25, COLORS.cream)
		y += 36
	end
	return refs
end

local BOARD_TEXT = {
	guide = {
		"ساحة التدريب",
		{
			"ميدان الرماية: دمى على 10 و20 و30 و50 متر",
			"تحدي التصويب: 20 هدف يطلعون فجأة",
			"الوسط: دمى متحركة بسرعات مختلفة",
			"ساحة المبارزة: رافعة تشغّل دمى ترمي عليك",
			"المجلس: حلفاء ناقص دمهم للهيلر",
			"H البطل  ·  K القدرات  ·  M القائمة",
		},
	},
	range_info = {
		"ميدان الرماية",
		{
			"الدمى على 10 و20 و30 و50 متر",
			"فوق الدمية: ضرر الدفعة وضررك بالثانية",
			"الأهداف: ضربة الوسط = رأس",
			"الدمى ترجع كاملة بعد 3 ثواني",
		},
	},
	duel_info = {
		"ساحة المبارزة",
		{
			"اسحب الرافعة (F) تشغّل الرماة",
			"تدرّب على الدرع والتفادي والتغطية",
			"الدمى المتحركة: 8 و12 و18",
		},
	},
	parkour_info = {
		"مسار الباركور",
		{
			"اطلع للراية فوق",
			"جرّب قدرات الحركة (Shift)",
		},
	},
}

---------------------------------------------------------------------------
-- Shooters + lever
---------------------------------------------------------------------------

local shootersOn = false
local leverRefs = {}

local function nearestPlayer(from)
	local best, bestDistance
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = CombatService.getRoot(character)
		if root and CombatService.isAlive(character) then
			local distance = (root.Position - from).Magnitude
			if distance < SHOOTER_RANGE and (not bestDistance or distance < bestDistance) then
				best, bestDistance = character, distance
			end
		end
	end
	return best
end

local function spawnShooter(m)
	local rig, humanoid = makeRig("دمية رامية", ENEMY)
	if not rig then
		return
	end
	anchorRig(rig)
	local look = (m.cframe * CFrame.new(0, 0, -10)).Position
	rig:PivotTo(standCFrame(rig, m.position, look))
	rig.Parent = CombatService.dummiesFolder
	local head = rig:FindFirstChild("Head")
	local _, labels = billboard(head, Vector3.new(0, -4.1, 0), { "متوقفة" }, true)
	-- a lantern-red eye that lights up while the shooters are on
	local eye = Instance.new("PointLight")
	eye.Color = Color3.fromRGB(255, 90, 60)
	eye.Range = 8
	eye.Brightness = 2
	eye.Enabled = false
	eye.Parent = head
	local damage, interval = (m.damage or 8) * MARKER_HP, m.interval or 1.2
	task.spawn(function()
		local nextShot = os.clock() + math.random() * interval
		while rig.Parent do
			local on = shootersOn and humanoid.Health > 0
			labels[1].Text = if on then "ترمي عليك" else "متوقفة"
			labels[1].TextColor3 = if on then Color3.fromRGB(255, 120, 100) else COLORS.gold
			eye.Enabled = on
			if on and os.clock() >= nextShot then
				nextShot = os.clock() + interval
				local target = nearestPlayer(head.Position)
				local targetRoot = target and CombatService.getRoot(target)
				if targetRoot and CombatService.hasLineOfSight(head.Position, target, ENEMY, { rig, workspace:FindFirstChild("KafuBarriers") }) then
					local aim = targetRoot.Position + Vector3.new(0, 0.6, 0)
					-- face the target, then fire with a little spread
					local root = rig:FindFirstChild("HumanoidRootPart")
					root.CFrame = CFrame.lookAt(root.Position, Vector3.new(aim.X, root.Position.Y, aim.Z))
					local origin = head.Position + (aim - head.Position).Unit * 1.5
					local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.04
					Projectiles.fire({
						team = ENEMY,
						origin = origin,
						direction = ((aim - origin).Unit + spread).Unit,
						speed = SHOOTER_SPEED,
						range = SHOOTER_RANGE,
						hitRadius = 0.6,
						visual = "Bolt",
						color = Color3.fromRGB(255, 110, 70),
						damage = damage, -- what a shield in the way absorbs
						ignore = { rig },
						onHitUnit = function(model)
							CombatService.damage(nil, model, damage, { team = ENEMY, ability = "دمية رامية" })
						end,
					})
				end
			end
			task.wait(0.1)
		end
	end)
	enemyLife(rig, humanoid, function()
		spawnShooter(m)
	end)
end

local function setupLever(m)
	-- the map's lever model (pedestal + wooden handle + red ball)
	local leverModel
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") and d.Name == "lever" and (d:GetPivot().Position - m.position).Magnitude < 3 * S then
			leverModel = d
			break
		end
	end
	local handle = {}
	local pivot = CFrame.new(m.position + Vector3.new(0, 3.4 * S, 0)) * CFrame.Angles(0, math.rad(m.facing or 0), 0)
	if leverModel then
		for _, p in leverModel:GetDescendants() do
			if p:IsA("BasePart") and (p.Name == "WoodDark" or p.Name == "RedPaint") then
				handle[p] = pivot:ToObjectSpace(p.CFrame)
			end
		end
	end
	local lamp = part({
		Name = "LeverLamp",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.7, 0.7, 0.7) * S,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(120, 40, 36),
		CanCollide = false,
		CanQuery = false,
		CFrame = CFrame.new(m.position + Vector3.new(0, 3.75 * S, 0)),
		Parent = folder,
	})
	local glow = Instance.new("PointLight")
	glow.Range = 10
	glow.Brightness = 1.5
	glow.Color = Color3.fromRGB(255, 80, 60)
	glow.Enabled = false
	glow.Parent = lamp
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "رافعة الرماة"
	prompt.ActionText = "شغّل"
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- E is an ability key
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = lamp
	local angle = 0
	local function apply()
		prompt.ActionText = if shootersOn then "أوقف" else "شغّل"
		lamp.Color = if shootersOn then Color3.fromRGB(255, 96, 64) else Color3.fromRGB(120, 40, 36)
		glow.Enabled = shootersOn
		local target = if shootersOn then 1.0 else 0
		local from = angle
		angle = target
		-- swing the handle over its pivot
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 0.25 do
				local a = from + (target - from) * ((os.clock() - t0) / 0.25)
				for p, offset in handle do
					p.CFrame = pivot * CFrame.Angles(a, 0, 0) * offset
				end
				task.wait()
			end
			for p, offset in handle do
				p.CFrame = pivot * CFrame.Angles(target, 0, 0) * offset
			end
		end)
	end
	prompt.Triggered:Connect(function()
		shootersOn = not shootersOn
		apply()
	end)
	leverRefs.apply = apply
end

---------------------------------------------------------------------------
-- Pop-up aim challenge
---------------------------------------------------------------------------

local ROUND_TARGETS = 20
local TARGET_UP = 1.6 -- seconds a target stays up
local TARGET_GAP = 0.35

local function setupAimDrill()
	local boardMarker
	for _, m in markers.board or {} do
		if m.id == "aim_score" then
			boardMarker = m
		end
	end
	local posts = markers.popup or {}
	if not boardMarker or #posts == 0 then
		return
	end
	local face, frame = boardSurface(boardMarker, "AimBoard")
	local refs = boardText(frame, "تحدي التصويب", {
		ROUND_TARGETS .. " هدف يطلعون واحد واحد",
		"اضغط F عند اللوحة وابدأ",
		"",
		"",
	})

	local targets = {}
	for i, m in posts do
		local cf = CFrame.new(m.position) -- faces the firing line (south, Roblox -Z)
		local model, humanoid = makeTarget("هدف " .. i, cf, 0.85)
		setTargetShown(model, false)
		model.Parent = CombatService.dummiesFolder
		targets[i] = { model = model, humanoid = humanoid, cframe = cf, hit = nil }
		onTargetHit(humanoid, function()
			local t = targets[i]
			if t.hit then
				t.hit()
			end
		end)
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "تحدي التصويب"
	prompt.ActionText = "ابدأ"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = face

	local best = {} -- [userId] = best hits
	local running = false

	prompt.Triggered:Connect(function(player)
		if running then
			return
		end
		running = true
		prompt.Enabled = false
		for n = 3, 1, -1 do
			refs.title.Text = "استعد… " .. n
			refs[1].Text, refs[2].Text, refs[3].Text, refs[4].Text = "", "", "", ""
			task.wait(0.8)
		end
		refs.title.Text = "تحدي التصويب"
		local hits, reaction = 0, 0
		local lastIndex
		for n = 1, ROUND_TARGETS do
			local index
			repeat
				index = math.random(1, #targets)
			until index ~= lastIndex or #targets == 1
			lastIndex = index
			local t = targets[index]
			local shownAt = os.clock()
			local wasHit = false
			t.hit = function()
				if not wasHit then
					wasHit = true
					hits += 1
					reaction += os.clock() - shownAt
				end
			end
			-- pop up from just below its spot
			local up = t.cframe * CFrame.Angles(0, math.pi / 2, 0)
			t.model:PivotTo(CFrame.new(0, -0.9, 0) * up)
			setTargetShown(t.model, true)
			task.spawn(function()
				local t0 = os.clock()
				while os.clock() - t0 < 0.1 do
					t.model:PivotTo(CFrame.new(0, -0.9 * (1 - (os.clock() - t0) / 0.1), 0) * up)
					task.wait()
				end
				t.model:PivotTo(up)
			end)
			refs[1].Text = string.format("الهدف %d من %d", n, ROUND_TARGETS)
			refs[2].Text = string.format("الإصابات %d", hits)
			while os.clock() - shownAt < TARGET_UP and not wasHit do
				task.wait()
			end
			t.hit = nil
			setTargetShown(t.model, false)
			refs[2].Text = string.format("الإصابات %d", hits)
			task.wait(TARGET_GAP)
		end
		local accuracy = math.floor(hits / ROUND_TARGETS * 100 + 0.5)
		local avg = if hits > 0 then reaction / hits else 0
		local id = player and player.UserId or 0
		local isBest = hits > (best[id] or -1)
		if isBest then
			best[id] = hits
		end
		refs.title.Text = if accuracy >= 90 then "كفو!" elseif accuracy >= 60 then "زين" else "حاول مرة ثانية"
		refs[1].Text = string.format("الإصابات %d من %d  ·  الدقة %d%%", hits, ROUND_TARGETS, accuracy)
		refs[2].Text = if hits > 0 then string.format("متوسط سرعة الرد %.2f ث", avg) else "ما أصبت ولا هدف"
		refs[3].Text = string.format("أفضل نتيجة لك: %d", best[id])
		refs[4].Text = "اضغط F للمحاولة مرة ثانية"
		running = false
		prompt.Enabled = true
	end)
end

---------------------------------------------------------------------------
-- Out of bounds: under the floor or past the boundary walls -> back to the spawn
---------------------------------------------------------------------------

local function watchBounds(limits)
	local spawnMarker = markers.spawn and markers.spawn[1]
	if not limits or not spawnMarker then
		return
	end
	local home = spawnMarker.cframe + Vector3.new(0, 3.5, 0)
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root then
					local p = root.Position
					if p.Y < limits.minY or math.abs(p.X) > limits.halfX or math.abs(p.Z) > limits.halfZ then
						root.AssemblyLinearVelocity = Vector3.zero
						character:PivotTo(home)
					end
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function TrainingService.start(built)
	folder = built.folder
	markers = built.markers

	for _, m in markers.board or {} do
		local text = BOARD_TEXT[m.id]
		if text then
			local _, frame = boardSurface(m, "Board_" .. m.id)
			boardText(frame, text[1], text[2])
		end
	end

	for _, m in markers.static_dummy or {} do
		task.spawn(spawnStatic, m)
	end
	for _, m in markers.moving_dummy or {} do
		task.spawn(spawnMover, m, false)
	end
	for _, m in markers.rail_dummy or {} do
		task.spawn(spawnMover, m, true)
	end
	for _, m in markers.shooter_dummy or {} do
		task.spawn(spawnShooter, m)
	end
	for _, m in markers.ally_dummy or {} do
		task.spawn(spawnAlly, m)
	end
	for _, m in markers.lever or {} do
		setupLever(m)
	end
	spawnFixedTargets()
	setupAimDrill()
	watchBounds(built.limits)
end

return TrainingService
