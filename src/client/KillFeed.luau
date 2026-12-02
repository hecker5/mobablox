-- Kill notices (top right, with hero portraits and the ability icon) and the end-of-round screen: "KAFU!" for the winners,
-- plus the "الكفو" title for the best player of the round.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)

local UIKit = require(script.Parent.UIKit)

local KillFeed = {}

local player = Players.LocalPlayer

local FONT = Enum.Font.GothamBold
local SAND = Color3.fromRGB(240, 200, 140)
local PANEL = Color3.fromRGB(20, 16, 14)
local MAX_ENTRIES = 6

local gui
local feed
local endScreen
local entryCount = 0

local function teamColor(name: string?): Color3
	local info = Config.getTeam(name)
	return if info then info.color else Color3.fromRGB(200, 200, 200)
end

local function colorToHex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
end

local function escape(value: string): string
	return (value:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- One kill notice, read right to left like the rest of the UI:
-- [killer name][killer portrait] « ability icon « [victim portrait][victim name]
local function addEntry(data)
	local myName = player.DisplayName
	local involved = data.killer == myName or data.victim == myName

	local entry = Instance.new("CanvasGroup")
	entryCount += 1
	entry.Name = "Entry"
	entry.LayoutOrder = -entryCount -- newest on top
	entry.AutomaticSize = Enum.AutomaticSize.X
	entry.Size = UDim2.fromOffset(0, 40)
	entry.BackgroundColor3 = UIKit.SLATE
	entry.BackgroundTransparency = 0.18
	entry.GroupTransparency = 1
	UIKit.corner(8).Parent = entry
	if involved then
		UIKit.stroke(UIKit.GOLD_HOT, 2, 0.1).Parent = entry
	end
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = entry
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = entry

	local function name(text: string, team: string?, order: number)
		UIKit.label({
			LayoutOrder = order,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			Text = text,
			TextScaled = false,
			TextSize = 17,
			TextColor3 = UIKit.teamColor(team),
			TextStrokeTransparency = 0.6,
			Parent = entry,
		})
	end
	local function portrait(heroId: string?, order: number, dead: boolean)
		if not heroId or heroId == "" then
			return
		end
		local holder = UIKit.portrait(entry, UDim2.fromOffset(32, 32), nil, nil, 6)
		holder.LayoutOrder = order
		UIKit.setPortrait(holder, heroId)
		if dead then
			holder.Image.ImageColor3 = Color3.fromRGB(150, 140, 140)
		end
	end

	name(data.victim or "", data.victimTeam, 1)
	portrait(data.victimHeroId, 2, true)
	local middle = Instance.new("Frame")
	middle.LayoutOrder = 3
	middle.BackgroundTransparency = 1
	middle.Size = UDim2.fromOffset(if data.abilitySlot and data.abilitySlot ~= "" then 64 else 22, 32)
	middle.Parent = entry
	UIKit.label({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(16, 22),
		Text = "«",
		TextColor3 = UIKit.ENEMY,
		Parent = middle,
	})
	if data.abilitySlot and data.abilitySlot ~= "" then
		local icon = UIKit.icon(middle, UDim2.fromOffset(32, 32), UDim2.new(1, -24, 0.5, 0))
		UIKit.setIcon(icon, data.killerHeroId, data.abilitySlot)
	end
	portrait(data.killerHeroId, 4, false)
	name(data.killer or "", data.killerTeam, 5)
	if (data.multi or 1) >= 2 then
		local chip = UIKit.label({
			LayoutOrder = 6,
			Size = UDim2.fromOffset(34, 22),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromRGB(60, 44, 18),
			Text = "×" .. data.multi,
			TextScaled = false,
			TextSize = 15,
			TextColor3 = UIKit.GOLD_HOT,
			TextStrokeTransparency = 1,
			Parent = entry,
		})
		UIKit.corner(5).Parent = chip
	end

	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = entry
	entry.Parent = feed
	TweenService:Create(entry, TweenInfo.new(0.18), { GroupTransparency = 0 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	local entries = {}
	for _, child in feed:GetChildren() do
		if child.Name == "Entry" then
			table.insert(entries, child)
		end
	end
	if #entries > MAX_ENTRIES then
		table.sort(entries, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		entries[1]:Destroy()
	end

	task.delay(if involved then 8 else 6, function()
		if entry.Parent then
			TweenService:Create(entry, TweenInfo.new(0.6), { GroupTransparency = 1 }):Play()
			task.wait(0.65)
			entry:Destroy()
		end
	end)
end

local function showEnd(data)
	for _, child in endScreen:GetChildren() do
		child:Destroy()
	end
	local myTeam = player.Team and player.Team.Name
	local won = data.winner ~= nil and data.winner == myTeam
	local winnerColor = teamColor(data.winner)

	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.32)
	title.Size = UDim2.fromScale(0.7, 0.22)
	title.BackgroundTransparency = 1
	title.Font = FONT
	title.TextScaled = true
	title.TextColor3 = if won then SAND else Color3.fromRGB(230, 120, 100)
	title.TextStrokeTransparency = 0.3
	title.Text = if data.winner == nil then "تعادل!" elseif won then "KAFU!" else "خسرتوا... المرة الجاية لكم"
	title.Parent = endScreen

	local subtitle = Instance.new("TextLabel")
	subtitle.AnchorPoint = Vector2.new(0.5, 0.5)
	subtitle.Position = UDim2.fromScale(0.5, 0.46)
	subtitle.Size = UDim2.fromScale(0.6, 0.06)
	subtitle.BackgroundTransparency = 1
	subtitle.Font = FONT
	subtitle.TextScaled = true
	subtitle.TextColor3 = winnerColor
	subtitle.Text = if data.winner then "فاز فريق " .. data.winnerDisplay else ""
	subtitle.Parent = endScreen

	if data.mvp then
		local mvp = data.mvp
		local card = Instance.new("TextLabel")
		card.AnchorPoint = Vector2.new(0.5, 0)
		card.Position = UDim2.fromScale(0.5, 0.56)
		card.Size = UDim2.fromScale(0.5, 0.14)
		card.BackgroundColor3 = PANEL
		card.BackgroundTransparency = 0.2
		card.Font = FONT
		card.TextScaled = true
		card.RichText = true
		card.TextColor3 = Color3.new(1, 1, 1)
		card.Text = string.format(
			'<font color="%s">الكفو: %s (%s)</font>\nقتل %d  ·  موت %d  ·  ضرر %d  ·  شفاء %d',
			colorToHex(SAND),
			escape(mvp.name),
			mvp.hero,
			mvp.kills,
			mvp.deaths,
			mvp.damage,
			mvp.heal
		)
		local cornerRadius = Instance.new("UICorner")
		cornerRadius.CornerRadius = UDim.new(0, 12)
		cornerRadius.Parent = card
		local stroke = Instance.new("UIStroke")
		stroke.Color = teamColor(mvp.team)
		stroke.Thickness = 3
		stroke.Parent = card
		card.Parent = endScreen
	end

	endScreen.Visible = true
	if won then
		Sounds.play("Victory")
	end
	title.Size = UDim2.fromScale(0.2, 0.06)
	TweenService:Create(title, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Size = UDim2.fromScale(0.7, 0.22) }):Play()
	task.delay(data.duration or 10, function()
		endScreen.Visible = false
	end)
end

function KillFeed.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "KafuFeed"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	feed = Instance.new("Frame")
	feed.Name = "Feed"
	feed.AnchorPoint = Vector2.new(1, 0)
	feed.Position = UDim2.new(1, -20, 0, 64)
	feed.Size = UDim2.fromOffset(560, 300)
	feed.BackgroundTransparency = 1
	feed.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = feed

	endScreen = Instance.new("Frame")
	endScreen.Name = "EndScreen"
	endScreen.Size = UDim2.fromScale(1, 1)
	endScreen.BackgroundColor3 = Color3.new(0, 0, 0)
	endScreen.BackgroundTransparency = 0.45
	endScreen.Visible = false
	endScreen.Parent = gui

	Remotes.get("KillFeed").OnClientEvent:Connect(addEntry)
	Remotes.get("MatchEnd").OnClientEvent:Connect(showEnd)
end

return KillFeed
