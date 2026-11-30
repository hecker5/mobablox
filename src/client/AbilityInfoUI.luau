-- Press K: shows what every ability of your current hero does.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heroes = require(Shared.Heroes)

local ClientState = require(script.Parent.ClientState)

local AbilityInfoUI = {}

local player = Players.LocalPlayer
local matchObject = ReplicatedStorage:WaitForChild("KafuMatch")

local FONT = Enum.Font.GothamBold
local SAND = Color3.fromRGB(240, 200, 140)
local PANEL = Color3.fromRGB(20, 16, 14)
local WHITE = Color3.new(1, 1, 1)

local KEY_LABELS = {
	Primary = "زر الماوس الأيسر",
	Secondary = "زر الماوس الأيمن",
	Mobility = "Shift",
	Ability = "E",
	Ultimate = "Q",
}

local gui
local list
local header
local open = false

local function label(props)
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Font = props.Font or FONT
	text.TextColor3 = props.TextColor3 or WHITE
	text.TextWrapped = true
	text.TextScaled = false
	text.TextSize = props.TextSize or 18
	text.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Right
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.None
	text.Size = props.Size
	text.Position = props.Position or UDim2.new()
	text.Text = props.Text
	text.LayoutOrder = props.LayoutOrder or 0
	text.RichText = props.RichText or false
	text.Parent = props.Parent
	return text
end

local function cooldownText(def): string
	if def.charges then
		return string.format("%d شحنات · كل %s ث", def.charges, tostring(def.cooldown))
	elseif def.cooldown and def.cooldown >= 1 then
		return string.format("كول داون %s ث", tostring(def.cooldown))
	end
	return ""
end

local function addRow(slot: string, def, order: number)
	local row = Instance.new("Frame")
	row.Name = slot
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundColor3 = PANEL
	row.BackgroundTransparency = 0.25
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = row
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = row

	local title = string.format(
		'<font color="#F0C88C">[%s]</font>  %s',
		KEY_LABELS[slot] or slot,
		def.arabic or def.name
	)
	local cooldown = cooldownText(def)
	if cooldown ~= "" then
		title ..= '  <font color="#9A948A" size="15">· ' .. cooldown .. "</font>"
	end
	label({
		Parent = row,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 22),
		Text = title,
		RichText = true,
		TextSize = 20,
	})
	label({
		Parent = row,
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = def.description or "",
		Font = Enum.Font.Gotham,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(225, 220, 210),
	})
	row.Parent = list
end

local function rebuild()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local hero = ClientState.hero()
	if not hero then
		header.Text = "اختر بطل أول"
		return
	end
	header.Text = string.format('%s  ·  %s\n<font size="16" color="#DCD6CA">%s</font>', hero.arabic, Heroes.RoleNames[hero.role] or "", hero.description)
	local order = 1
	for _, slot in Heroes.Slots do
		local def = ClientState.ability(slot)
		if def then
			addRow(slot, def, order)
			order += 1
		end
	end
	-- Weapon modes (Sarim)
	if hero.modeAbilities then
		for mode, abilities in hero.modeAbilities do
			for slot, def in abilities do
				if ClientState.mode() ~= mode then
					addRow(slot, def, order)
					order += 1
				end
			end
		end
	end
	local extras = {}
	if hero.abilities.Primary and hero.abilities.Primary.ammo then
		table.insert(extras, "R: تعبئة الذخيرة")
	end
	table.insert(extras, "H: تغيير البطل")
	if matchObject:GetAttribute("TestMode") then
		table.insert(extras, "U: ألتميت فوري (وضع التجربة)")
	end
	local row = Instance.new("Frame")
	row.LayoutOrder = 100
	row.Size = UDim2.new(1, 0, 0, 30)
	row.BackgroundTransparency = 1
	label({
		Parent = row,
		Size = UDim2.fromScale(1, 1),
		Text = table.concat(extras, "   ·   "),
		TextColor3 = SAND,
		TextSize = 16,
	})
	row.Parent = list
end

function AbilityInfoUI.toggle()
	open = not open
	if open then
		rebuild()
	end
	gui.Enabled = open
end

function AbilityInfoUI.isOpen(): boolean
	return open
end

function AbilityInfoUI.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "KafuAbilityInfo"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 8
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -24, 0.5, 0)
	panel.Size = UDim2.new(0, 460, 0.78, 0)
	panel.BackgroundColor3 = Color3.fromRGB(12, 9, 8)
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = SAND
	stroke.Transparency = 0.4
	stroke.Thickness = 2
	stroke.Parent = panel

	header = label({
		Parent = panel,
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -32, 0, 70),
		Text = "",
		RichText = true,
		TextSize = 26,
		TextColor3 = SAND,
	})
	label({
		Parent = panel,
		Position = UDim2.new(0, 16, 1, -30),
		Size = UDim2.new(1, -32, 0, 22),
		Text = "اضغط K عشان تسكّر",
		TextSize = 15,
		TextColor3 = Color3.fromRGB(160, 150, 140),
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(14, 90)
	list.Size = UDim2.new(1, -28, 1, -128)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = list

	-- Refresh when the hero or weapon mode changes while open
	player:GetAttributeChangedSignal("Hero"):Connect(function()
		if open then
			rebuild()
		end
	end)
	player:GetAttributeChangedSignal("Mode"):Connect(function()
		if open then
			rebuild()
		end
	end)
end

return AbilityInfoUI
