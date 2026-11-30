-- Hero select screen, grouped by role (Tank / Damage / Support).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heroes = require(Shared.Heroes)
local Remotes = require(Shared.Remotes)

local HeroSelectUI = {}

local player = Players.LocalPlayer
local PickHero = Remotes.get("PickHero")

local FONT = Enum.Font.GothamBold
local WHITE = Color3.new(1, 1, 1)
local SAND = Color3.fromRGB(240, 200, 140)
local PANEL = Color3.fromRGB(26, 20, 17)

local ROLE_COLORS = {
	Tank = Color3.fromRGB(110, 170, 255),
	Damage = Color3.fromRGB(255, 110, 90),
	Support = Color3.fromRGB(120, 230, 140),
}

local gui
local cards = {}
local closeButton
local open = false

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

local function text(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextScaled = true
	return create("TextLabel", props)
end

local function takenByTeammate(heroId: string): boolean
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Team == player.Team and other:GetAttribute("Hero") == heroId then
			return true
		end
	end
	return false
end

local function refresh()
	local current = player:GetAttribute("Hero")
	for heroId, card in cards do
		local taken = takenByTeammate(heroId)
		card.button.AutoButtonColor = not taken
		card.button.BackgroundTransparency = if taken then 0.6 else 0.05
		card.taken.Visible = taken
		card.stroke.Color = if heroId == current then SAND else card.roleColor
		card.stroke.Thickness = if heroId == current then 4 else 2
	end
	local hasHero = current ~= nil and current ~= ""
	closeButton.Visible = hasHero
end

local function buildCard(parent, hero, order)
	local roleColor = ROLE_COLORS[hero.role] or WHITE
	local button = create("TextButton", {
		Name = hero.id,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 120),
		BackgroundColor3 = PANEL,
		Text = "",
		AutoButtonColor = true,
		Parent = parent,
	}, { create("UICorner", { CornerRadius = UDim.new(0, 12) }) })
	local stroke = create("UIStroke", { Thickness = 2, Color = roleColor, Parent = button })

	create("Frame", {
		Size = UDim2.new(0, 10, 1, 0),
		BackgroundColor3 = hero.color,
		BorderSizePixel = 0,
		Parent = button,
	}, { create("UICorner", { CornerRadius = UDim.new(0, 12) }) })

	text({
		Position = UDim2.fromOffset(22, 8),
		Size = UDim2.new(0.5, 0, 0, 40),
		Text = hero.arabic,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = hero.color,
		Parent = button,
	})
	text({
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.new(0.5, -14, 0, 24),
		Text = hero.name .. "  ·  " .. hero.health .. " HP",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = SAND,
		Parent = button,
	})
	text({
		Position = UDim2.fromOffset(22, 52),
		Size = UDim2.new(1, -36, 0, 22),
		Text = hero.description,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(220, 215, 205),
		Font = Enum.Font.Gotham,
		Parent = button,
	})
	local abilityNames = {}
	for _, slot in Heroes.Slots do
		local def = hero.abilities[slot]
		if def then
			table.insert(abilityNames, Heroes.SlotKeys[slot] .. ": " .. (def.arabic or def.name))
		end
	end
	text({
		Position = UDim2.fromOffset(22, 80),
		Size = UDim2.new(1, -36, 0, 30),
		Text = table.concat(abilityNames, "   "),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(170, 165, 155),
		Font = Enum.Font.Gotham,
		Parent = button,
	})
	local taken = text({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(200, 40),
		Text = "مأخوذ",
		TextColor3 = Color3.fromRGB(255, 120, 100),
		Visible = false,
		ZIndex = 3,
		Parent = button,
	})

	button.Activated:Connect(function()
		if takenByTeammate(hero.id) then
			return
		end
		PickHero:FireServer(hero.id)
		HeroSelectUI.close()
	end)

	cards[hero.id] = { button = button, stroke = stroke, taken = taken, roleColor = roleColor }
end

local function build()
	gui = create("ScreenGui", {
		Name = "KafuHeroSelect",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local background = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(12, 9, 8),
		BackgroundTransparency = 0.15,
		Parent = gui,
	})
	text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 24),
		Size = UDim2.fromOffset(600, 70),
		Text = "KAFU",
		TextColor3 = SAND,
		Parent = background,
	})
	text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 92),
		Size = UDim2.fromOffset(600, 32),
		Text = "اختر بطلك يا كفو",
		Parent = background,
	})

	local columns = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 140),
		Size = UDim2.new(0.94, 0, 1, -170),
		BackgroundTransparency = 1,
		Parent = background,
	})
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.015, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = columns,
	})

	for index, role in Heroes.Roles do
		local column = create("ScrollingFrame", {
			Name = role,
			LayoutOrder = index,
			Size = UDim2.new(0.31, 0, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			Parent = columns,
		})
		create("UIListLayout", {
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = column,
		})
		text({
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 40),
			Text = Heroes.RoleNames[role] .. "  ·  " .. role,
			TextColor3 = ROLE_COLORS[role],
			Parent = column,
		})
		local order = 1
		for _, hero in Heroes.list() do
			if hero.role == role then
				buildCard(column, hero, order)
				order += 1
			end
		end
	end

	closeButton = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 24),
		Size = UDim2.fromOffset(54, 54),
		BackgroundColor3 = PANEL,
		Text = "✕",
		TextScaled = true,
		Font = FONT,
		TextColor3 = WHITE,
		Parent = background,
	}, { create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	closeButton.Activated:Connect(HeroSelectUI.close)
end

function HeroSelectUI.open()
	open = true
	refresh()
	gui.Enabled = true
end

function HeroSelectUI.close()
	local hero = player:GetAttribute("Hero")
	-- First pick is mandatory, unless one was just sent
	open = false
	gui.Enabled = false
	if hero == nil or hero == "" then
		task.delay(1.5, function()
			local now = player:GetAttribute("Hero")
			if (now == nil or now == "") and not open then
				HeroSelectUI.open()
			end
		end)
	end
end

function HeroSelectUI.isOpen(): boolean
	return open
end

function HeroSelectUI.start()
	build()
	local hero = player:GetAttribute("Hero")
	if hero == nil or hero == "" then
		HeroSelectUI.open()
	end
	player:GetAttributeChangedSignal("Hero"):Connect(function()
		if open then
			refresh()
		end
	end)
	-- Keep "taken" labels fresh while open
	task.spawn(function()
		while true do
			task.wait(1)
			if open then
				refresh()
			end
		end
	end)
end

return HeroSelectUI
