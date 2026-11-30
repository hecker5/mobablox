-- In-game HUD: crosshair, health, abilities, ult, ammo, control point status,
-- timers, hit markers, damage numbers and announcements.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)

local ClientState = require(script.Parent.ClientState)
local ScopeUI = require(script.Parent.ScopeUI)

local HUD = {}

local player = Players.LocalPlayer
local matchObject = ReplicatedStorage:WaitForChild("KafuMatch")

local FONT = Enum.Font.GothamBold
local WHITE = Color3.new(1, 1, 1)
local PANEL = Color3.fromRGB(20, 16, 14)
local SAND = Color3.fromRGB(240, 200, 140)

local function create(className: string, props, children)
	local instance = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

local function label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.6
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	return create("TextLabel", props)
end

local function corner(radius: number)
	return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local gui
local refs = {}

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------

local function buildCrosshair()
	local holder = create("Frame", {
		Name = "Crosshair",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(40, 40),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Parent = holder,
	}, { corner(2) })
	for _, info in { { 0.5, 0.1, 2, 8 }, { 0.5, 0.9, 2, 8 }, { 0.1, 0.5, 8, 2 }, { 0.9, 0.5, 8, 2 } } do
		create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(info[1], info[2]),
			Size = UDim2.fromOffset(info[3], info[4]),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			Parent = holder,
		})
	end
	-- Hit marker (an X)
	local hit = create("Frame", {
		Name = "HitMarker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(34, 34),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	for _, rotation in { 45, -45 } do
		create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(30, 3),
			Rotation = rotation,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			Parent = hit,
		})
	end
	refs.crosshair = holder
	refs.hitMarker = hit
end

local function buildTopBar()
	local bar = create("Frame", {
		Name = "TopBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(460, 70),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local function scoreBox(team, xScale, anchor)
		local box = create("Frame", {
			AnchorPoint = Vector2.new(anchor, 0),
			Position = UDim2.fromScale(xScale, 0),
			Size = UDim2.fromOffset(150, 44),
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.25,
			Parent = bar,
		}, { corner(8) })
		local fill = create("Frame", {
			Name = "Fill",
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = team.color,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Parent = box,
		}, { corner(8) })
		local text = label({
			Size = UDim2.fromScale(1, 1),
			Text = team.display .. "  0%",
			ZIndex = 2,
			Parent = box,
		})
		return fill, text
	end
	refs.scoreFill = {}
	refs.scoreText = {}
	refs.scoreFill[Config.Teams[1].name], refs.scoreText[Config.Teams[1].name] = scoreBox(Config.Teams[1], 0, 0)
	refs.scoreFill[Config.Teams[2].name], refs.scoreText[Config.Teams[2].name] = scoreBox(Config.Teams[2], 1, 1)

	local point = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(140, 44),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		Parent = bar,
	}, { corner(22) })
	refs.pointProgress = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Parent = point,
	}, { corner(22) })
	refs.pointText = label({ Size = UDim2.fromScale(1, 1), Text = "الديرة", ZIndex = 2, Parent = point })
	refs.pointStroke = create("UIStroke", { Thickness = 3, Color = WHITE, Parent = point })

	refs.timer = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 48),
		Size = UDim2.fromOffset(300, 22),
		Text = "",
		TextColor3 = SAND,
		Parent = bar,
	})
end

local function buildHealth()
	local panel = create("Frame", {
		Name = "Health",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -24),
		Size = UDim2.fromOffset(330, 92),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	refs.heroName = label({
		Size = UDim2.new(1, 0, 0, 30),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = SAND,
		Parent = panel,
	})
	local barBack = create("Frame", {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.2,
		Parent = panel,
	}, { corner(6) })
	refs.healthFill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(235, 235, 235),
		BorderSizePixel = 0,
		Parent = barBack,
	}, { corner(6) })
	refs.overshieldFill = create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(255, 210, 70),
		BorderSizePixel = 0,
		Parent = barBack,
	}, { corner(6) })
	refs.healthText = label({
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextColor3 = Color3.fromRGB(20, 20, 20),
		TextStrokeTransparency = 1,
		ZIndex = 2,
		Parent = barBack,
	})
	-- Barrier health (tanks)
	local shieldBack = create("Frame", {
		Position = UDim2.fromOffset(0, 68),
		Size = UDim2.new(0.7, 0, 0, 16),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.2,
		Visible = false,
		Parent = panel,
	}, { corner(5) })
	refs.shieldBack = shieldBack
	refs.shieldFill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(120, 200, 255),
		BorderSizePixel = 0,
		Parent = shieldBack,
	}, { corner(5) })
	refs.shieldText = label({ Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 2, Parent = shieldBack })
end

local function buildAbilities()
	local panel = create("Frame", {
		Name = "Abilities",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(470, 110),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = panel,
	})
	refs.slots = {}
	for index, slot in { "Secondary", "Mobility", "Ability" } do
		local box = create("Frame", {
			Name = slot,
			LayoutOrder = index,
			Size = UDim2.fromOffset(86, 86),
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.2,
			Parent = panel,
		}, { corner(10) })
		local stroke = create("UIStroke", { Thickness = 2, Color = SAND, Transparency = 0.4, Parent = box })
		local key = label({
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.new(1, -12, 0, 18),
			Text = Heroes.SlotKeys[slot],
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = SAND,
			Parent = box,
		})
		local name = label({
			Position = UDim2.new(0, 4, 1, -30),
			Size = UDim2.new(1, -8, 0, 26),
			Text = "",
			Parent = box,
		})
		local overlay = create("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45,
			Visible = false,
			ZIndex = 2,
			Parent = box,
		}, { corner(10) })
		local cooldown = label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(60, 34),
			Text = "",
			ZIndex = 3,
			Parent = box,
		})
		local chargeText = label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 4),
			Size = UDim2.fromOffset(30, 18),
			Text = "",
			TextColor3 = Color3.fromRGB(120, 230, 255),
			ZIndex = 3,
			Parent = box,
		})
		refs.slots[slot] = { box = box, stroke = stroke, key = key, name = name, overlay = overlay, cooldown = cooldown, charges = chargeText }
	end

	local ult = create("Frame", {
		Name = "Ultimate",
		LayoutOrder = 10,
		Size = UDim2.fromOffset(110, 110),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		Parent = panel,
	}, { corner(55) })
	refs.ultStroke = create("UIStroke", { Thickness = 4, Color = SAND, Parent = ult })
	refs.ultFill = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = SAND,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Parent = ult,
	}, { corner(55) })
	refs.ultText = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(80, 40),
		Text = "0%",
		ZIndex = 2,
		Parent = ult,
	})
	refs.ultName = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromOffset(90, 22),
		Text = "Q",
		TextColor3 = SAND,
		ZIndex = 2,
		Parent = ult,
	})

	refs.ammo = label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -142),
		Size = UDim2.fromOffset(200, 40),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = gui,
	})
	refs.primaryName = label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -184),
		Size = UDim2.fromOffset(260, 22),
		Text = "",
		TextColor3 = SAND,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = gui,
	})
end

local function buildOverlays()
	refs.respawn = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(460, 110),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.25,
		Visible = false,
		Parent = gui,
	}, { corner(14) })
	refs.respawnText = label({
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 0, 50),
		Text = "",
		Parent = refs.respawn,
	})
	label({
		Position = UDim2.new(0, 10, 1, -44),
		Size = UDim2.new(1, -20, 0, 30),
		Text = "اضغط H عشان تغيّر بطلك",
		TextColor3 = SAND,
		Parent = refs.respawn,
	})

	refs.banner = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 96),
		Size = UDim2.fromOffset(700, 40),
		Text = "",
		TextColor3 = SAND,
		Parent = gui,
	})

	refs.announce = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.25),
		Size = UDim2.fromOffset(800, 56),
		Text = "",
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = gui,
	})

	refs.hint = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(520, 20),
		Text = "K: شرح القدرات",
		TextColor3 = Color3.fromRGB(200, 190, 175),
		TextStrokeTransparency = 0.7,
		Parent = gui,
	})

	-- Gold glow around the screen when the ultimate is ready
	refs.ultGlow = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	refs.ultGlowStroke = create("UIStroke", {
		Thickness = 10,
		Color = Color3.fromRGB(255, 210, 90),
		Transparency = 1,
		Parent = refs.ultGlow,
	})

	refs.kafu = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(520, 80),
		Text = "",
		Font = Enum.Font.GothamBlack,
		TextColor3 = Color3.fromRGB(255, 215, 110),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = gui,
	})
	refs.kafuSub = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(420, 28),
		Text = "",
		TextColor3 = WHITE,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = gui,
	})

	refs.notify = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(700, 32),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 120, 100),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = gui,
	})
end

---------------------------------------------------------------------------
-- Feedback
---------------------------------------------------------------------------

local function flash(textLabel: TextLabel, text: string, color: Color3?, duration: number)
	textLabel.Text = text
	if color then
		textLabel.TextColor3 = color
	end
	textLabel.TextTransparency = 0
	textLabel.TextStrokeTransparency = 0.5
	local token = (textLabel:GetAttribute("Token") or 0) + 1
	textLabel:SetAttribute("Token", token)
	task.delay(duration, function()
		if textLabel:GetAttribute("Token") == token then
			TweenService:Create(textLabel, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function showHitMarker(data)
	local marker = refs.hitMarker
	local crit = data.kind == "crit"
	local color = if data.killed then Color3.fromRGB(255, 70, 70)
		elseif crit then Color3.fromRGB(255, 200, 40)
		elseif data.kind == "head" then Color3.fromRGB(255, 220, 80)
		else WHITE
	marker.Size = if crit then UDim2.fromOffset(48, 48) else UDim2.fromOffset(34, 34)
	for _, bar in marker:GetChildren() do
		bar.BackgroundColor3 = color
	end
	marker.Visible = true
	local token = (marker:GetAttribute("Token") or 0) + 1
	marker:SetAttribute("Token", token)
	task.delay(0.12, function()
		if marker:GetAttribute("Token") == token then
			marker.Visible = false
		end
	end)

	if data.position then
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Size = Vector3.one * 0.2
		anchor.CFrame = CFrame.new(data.position + Vector3.new((math.random() - 0.5) * 2, 0, (math.random() - 0.5) * 2))
		anchor.Parent = Workspace
		local billboard = create("BillboardGui", {
			Size = if crit then UDim2.fromOffset(130, 50) else UDim2.fromOffset(90, 34),
			AlwaysOnTop = true,
			Adornee = anchor,
			Parent = anchor,
		})
		local text = label({
			Size = UDim2.fromScale(1, 1),
			Text = if crit then tostring(data.amount) .. "!" else tostring(data.amount),
			TextColor3 = color,
			TextStrokeTransparency = 0.2,
			Parent = billboard,
		})
		TweenService:Create(anchor, TweenInfo.new(0.7), { CFrame = anchor.CFrame + Vector3.new(0, 3, 0) }):Play()
		TweenService:Create(text, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.75, function()
			anchor:Destroy()
		end)
	end
end

---------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------

local function teamDisplay(name: string?): string
	local info = Config.getTeam(name)
	return if info then info.display else ""
end

local function updateMatch(t: number)
	local phase = matchObject:GetAttribute("Phase") or "Setup"
	local owner = matchObject:GetAttribute("Owner") or ""
	local capturing = matchObject:GetAttribute("CapturingTeam") or ""
	local progress = matchObject:GetAttribute("Progress") or 0
	local contested = matchObject:GetAttribute("Contested")

	for _, team in Config.Teams do
		local score = matchObject:GetAttribute("Score" .. team.name) or 0
		refs.scoreFill[team.name].Size = UDim2.fromScale(score / 100, 1)
		refs.scoreText[team.name].Text = team.display .. "  " .. score .. "%"
	end

	local ownerInfo = Config.getTeam(owner)
	refs.pointStroke.Color = if contested then Color3.fromRGB(255, 80, 80) elseif ownerInfo then ownerInfo.color else WHITE
	local capturingInfo = Config.getTeam(capturing)
	refs.pointProgress.Size = UDim2.fromScale(progress / 100, 1)
	refs.pointProgress.BackgroundColor3 = if capturingInfo then capturingInfo.color else WHITE

	local unlocksAt = matchObject:GetAttribute("PointUnlocksAt") or 0
	if phase == "Setup" then
		refs.pointText.Text = "🔒 الديرة"
		refs.timer.Text = "الأبواب تنفتح بعد " .. formatTime((matchObject:GetAttribute("PhaseEndsAt") or 0) - t)
		refs.banner.Text = "اختر بطلك واستعد! (H لتغيير البطل)"
	elseif phase == "Playing" then
		if t < unlocksAt then
			refs.pointText.Text = "🔒 " .. formatTime(unlocksAt - t)
			refs.timer.Text = "الديرة تنفتح بعد " .. formatTime(unlocksAt - t)
		else
			refs.pointText.Text = if contested then "⚔ متنازع عليها" elseif ownerInfo then ownerInfo.display else "الديرة"
			refs.timer.Text = "الوقت المتبقي " .. formatTime((matchObject:GetAttribute("MatchEndsAt") or 0) - t)
		end
		refs.banner.Text = ""
	else
		refs.pointText.Text = "الديرة"
		refs.timer.Text = ""
		refs.banner.Text = ""
	end
end

local function updatePlayer(t: number)
	local hero = ClientState.hero()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local alive = humanoid ~= nil and humanoid.Health > 0

	refs.crosshair.Visible = alive and hero ~= nil and not ScopeUI.isScoped()

	if hero then
		local role = Heroes.RoleNames[hero.role] or ""
		refs.heroName.Text = hero.arabic .. "  " .. hero.name .. "  ·  " .. role
	else
		refs.heroName.Text = ""
	end

	if humanoid then
		local max = math.max(1, humanoid.MaxHealth)
		local health = math.max(0, humanoid.Health)
		local overshield = 0
		if character and (character:GetAttribute("OvershieldUntil") or 0) > t then
			overshield = character:GetAttribute("Overshield") or 0
		end
		refs.healthFill.Size = UDim2.fromScale(health / max, 1)
		refs.overshieldFill.Size = UDim2.fromScale(math.clamp(overshield / max, 0, 1), 1)
		refs.healthText.Text = math.ceil(health) .. " / " .. math.floor(max) .. (if overshield > 0 then "  +" .. math.ceil(overshield) else "")
		refs.healthFill.BackgroundColor3 = if health / max < 0.35 then Color3.fromRGB(255, 90, 80) else Color3.fromRGB(235, 235, 235)
	end

	-- Barrier
	local shieldMax = player:GetAttribute("ShieldMax") or -1
	refs.shieldBack.Visible = shieldMax > 0 and hero ~= nil
	if shieldMax > 0 then
		local shield = math.max(0, player:GetAttribute("ShieldHealth") or 0)
		refs.shieldFill.Size = UDim2.fromScale(shield / shieldMax, 1)
		refs.shieldText.Text = "الدرع " .. math.floor(shield)
		refs.shieldFill.BackgroundTransparency = if player:GetAttribute("ShieldUp") then 0 else 0.4
	end

	-- Abilities
	for slot, ui in refs.slots do
		local def = ClientState.ability(slot)
		ui.box.Visible = def ~= nil
		if def then
			ui.name.Text = def.arabic or def.name
			local remaining = ClientState.readyAt(slot) - t
			local charges = ClientState.charges(slot, def)
			ui.charges.Text = if charges then tostring(charges) else ""
			local blocked = if charges then charges <= 0 else remaining > 0.05
			ui.overlay.Visible = blocked
			ui.cooldown.Text = if remaining > 0.05 and (blocked or charges ~= nil) then string.format("%.1f", remaining) else ""
			ui.stroke.Color = if blocked then Color3.fromRGB(110, 100, 90) else SAND
		end
	end

	-- Ultimate
	local ult = player:GetAttribute("Ult") or 0
	if ult >= 100 and (refs.lastUlt or 0) < 100 and hero then
		Sounds.play("UltReady")
		refs.ultGlowStroke.Transparency = 0.1
		TweenService:Create(refs.ultGlowStroke, TweenInfo.new(1.2), { Transparency = 1 }):Play()
	end
	refs.lastUlt = ult
	refs.ultFill.Size = UDim2.fromScale(1, ult / 100)
	local ultDef = ClientState.ability("Ultimate")
	if ult >= 100 then
		refs.ultText.Text = "جاهز!"
		refs.ultStroke.Color = Color3.fromRGB(255, 220, 90)
		refs.ultStroke.Thickness = 4 + math.sin(os.clock() * 6) * 2
	else
		refs.ultText.Text = ult .. "%"
		refs.ultStroke.Color = SAND
		refs.ultStroke.Thickness = 4
	end
	refs.ultName.Text = if ultDef then "Q · " .. (ultDef.arabic or ultDef.name) else "Q"

	-- Primary + ammo
	local primary = ClientState.ability("Primary")
	refs.primaryName.Text = if primary then "LMB · " .. (primary.arabic or primary.name) else ""
	local maxAmmo = player:GetAttribute("MaxAmmo") or -1
	if maxAmmo > 0 then
		local ammo = player:GetAttribute("Ammo") or 0
		refs.ammo.Text = if player:GetAttribute("Reloading") then "يعبّي..." else ammo .. " / " .. maxAmmo
	else
		refs.ammo.Text = ""
	end

	refs.hint.Text = if matchObject:GetAttribute("TestMode") then "K: شرح القدرات   ·   U: ألتميت فوري (تجربة)" else "K: شرح القدرات"

	-- Respawn countdown
	local respawnAt = player:GetAttribute("RespawnAt") or 0
	local dead = hero ~= nil and (not alive) and respawnAt > t
	refs.respawn.Visible = dead
	if dead then
		refs.respawnText.Text = "ترجع بعد " .. math.ceil(respawnAt - t) .. " ثواني"
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function HUD.start()
	gui = create("ScreenGui", {
		Name = "KafuHUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	buildCrosshair()
	buildTopBar()
	buildHealth()
	buildAbilities()
	buildOverlays()

	Remotes.get("HitMarker").OnClientEvent:Connect(showHitMarker)
	Remotes.get("KillConfirm").OnClientEvent:Connect(function(data)
		local titles = { "كفو!", "دبل كفو!", "تريبل كفو!" }
		local multi = data.multi or 1
		local title = titles[multi] or "كفو أسطوري!"
		local sub = "قضيت على " .. tostring(data.victim or "")
		if (data.streak or 0) >= 3 then
			sub ..= "  ·  سلسلة " .. data.streak
		end
		refs.kafu.Size = UDim2.fromOffset(260, 40)
		TweenService:Create(refs.kafu, TweenInfo.new(0.25, Enum.EasingStyle.Back), {
			Size = UDim2.fromOffset(520 + math.min(multi, 4) * 40, 80 + math.min(multi, 4) * 8),
		}):Play()
		flash(refs.kafu, title, if multi >= 4 then Color3.fromRGB(255, 120, 60) else Color3.fromRGB(255, 215, 110), 1.2)
		flash(refs.kafuSub, sub, WHITE, 1.2)
		Sounds.play(if multi >= 2 then "Kafu" else "Kill", nil, 1 + (multi - 1) * 0.08)
	end)
	Remotes.get("Notify").OnClientEvent:Connect(function(text)
		flash(refs.notify, tostring(text), nil, 2.5)
	end)
	Remotes.get("Effect").OnClientEvent:Connect(function(name, data)
		if name ~= "Announce" or not data or not data.text or data.text == "" then
			return
		end
		local text = data.text
		local color = data.color
		if data.hero then
			-- An ultimate was used
			local friendly = data.team == (player.Team and player.Team.Name)
			text = data.hero .. ": " .. data.text .. "!"
			color = if friendly then Color3.fromRGB(120, 220, 255) else Color3.fromRGB(255, 110, 90)
		end
		flash(refs.announce, text, color or SAND, 2)
	end)

	RunService.RenderStepped:Connect(function()
		local t = ClientState.now()
		updatePlayer(t)
		updateMatch(t)
	end)
end

function HUD.teamDisplay(name)
	return teamDisplay(name)
end

return HUD
