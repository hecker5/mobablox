--!nocheck
-- Main menu (Phase 5, step D): a flat screen, exactly the reference
-- (assets/ui/references/menu/1_main_menu.png). The art is the background
-- (assets/ui/menu/bg_left.png + bg_right.png, the reference with the card's sample
-- name and numbers removed); the buttons, player card values and panels sit on top
-- of it, placed in the art's own pixels (2688 x 1520).
--
--   العب -> تدريب -> hero select -> the player spawns in the training map
--   M in training -> back to this menu (the server removes the hero)
--
-- Coins, gems, level and XP are placeholders until the shop and progression (step E).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heroes = require(Shared.Heroes)
local Remotes = require(Shared.Remotes)
local TrainingLighting = require(Shared.Maps.TrainingLighting)
local UIKit = require(script.Parent.UIKit)

local create = UIKit.create
local label = UIKit.label

local MainMenu = {}

local player = Players.LocalPlayer

local ART_W, ART_H = 2688, 1520
local IMAGES = {
	left = "rbxassetid://92002093293708",
	right = "rbxassetid://77656698654210",
	hover = "rbxassetid://84434265683394", -- glow outline for the slanted buttons
}
local ROLE_COLORS = {
	Tank = Color3.fromRGB(110, 170, 255),
	Damage = Color3.fromRGB(255, 110, 90),
	Support = Color3.fromRGB(120, 230, 140),
}
local DARK = Color3.fromRGB(24, 20, 22)
local CREAM = Color3.fromRGB(246, 234, 214)
local HUD_GUIS = { "KafuHUD", "KafuFeed" } -- hidden while the menu is up
local CAM_CFRAME = CFrame.lookAt(Vector3.new(0, 40, -40), Vector3.new(0, 60, 40)) -- parked; the art covers the screen

local gui, art, canvas, fade, toast, trainingHint
local buttons, social, playPanel, galleryPanel, profilePanel, settingsPanel
local galleryRefs = {}
local isOpen = false
local selecting = false -- training chosen, hero select is up
local hooks = {}

-- Position/size from a box in art pixels
local function box(x0, y0, x1, y1)
	return UDim2.fromOffset(x0, y0), UDim2.fromOffset(x1 - x0, y1 - y0)
end

local function tween(obj, time, props)
	local tw = TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function showToast(text)
	toast.Text = text
	toast.TextTransparency = 0
	toast.Visible = true
	local token = tostring({})
	toast:SetAttribute("Token", token)
	task.delay(1.6, function()
		if toast:GetAttribute("Token") == token then
			tween(toast, 0.4, { TextTransparency = 1 })
		end
	end)
end

---------------------------------------------------------------------------
-- Buttons drawn in the art: an invisible hit area + a glow on hover
---------------------------------------------------------------------------

local function artButton(parent, name, x0, y0, x1, y1, onClick)
	local pos, size = box(x0, y0, x1, y1)
	local b = create("TextButton", {
		Name = name,
		Position = pos,
		Size = size,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Parent = parent,
	})
	local glow = create("ImageLabel", {
		Name = "Hover",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 16, 1, 12),
		BackgroundTransparency = 1,
		Image = IMAGES.hover,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		Parent = b,
	})
	b.MouseEnter:Connect(function()
		tween(glow, 0.12, { ImageTransparency = 0.05 })
	end)
	b.MouseLeave:Connect(function()
		tween(glow, 0.2, { ImageTransparency = 1 })
	end)
	b.Activated:Connect(onClick)
	return b
end

---------------------------------------------------------------------------
-- Panels (cover the button column; drawn in the art's colours)
---------------------------------------------------------------------------

local function panel(name, x0, y0, x1, y1)
	local pos, size = box(x0, y0, x1, y1)
	local p = create("Frame", {
		Name = name,
		Position = pos,
		Size = size,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0, -- opaque: the art's own buttons are underneath
		Visible = false,
		Parent = canvas,
	}, { UIKit.corner(16), UIKit.stroke(UIKit.GOLD, 2.5, 0.25) })
	create("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(60, 48, 44), Color3.fromRGB(26, 22, 24)),
		Rotation = 90,
		Parent = p,
	})
	return p
end

local function panelTitle(p, text)
	label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -36, 0, 24),
		Size = UDim2.new(1, -72, 0, 56),
		Text = text,
		Font = UIKit.FONT_BLACK,
		TextColor3 = UIKit.GOLD,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = p,
	})
end

local function showSection(which)
	buttons.Visible = which == nil
	social.Visible = which ~= "heroes"
	playPanel.Visible = which == "play"
	galleryPanel.Visible = which == "heroes"
	profilePanel.Visible = which == "profile"
	settingsPanel.Visible = which == "settings"
end

local function backButton(p)
	local b = create("TextButton", {
		Name = "Back",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 30, 1, -28),
		Size = UDim2.fromOffset(190, 66),
		BackgroundColor3 = Color3.fromRGB(16, 14, 16),
		BackgroundTransparency = 0.1,
		AutoButtonColor = true,
		Text = "رجوع",
		Font = UIKit.FONT,
		TextSize = 32,
		TextColor3 = CREAM,
		Parent = p,
	}, { UIKit.corner(10), UIKit.stroke(UIKit.GOLD, 1.5, 0.5) })
	b.Activated:Connect(function()
		showSection(nil)
	end)
	return b
end

local function modeCard(parent, name, y, title, subtitle, enabled, onClick)
	local b = create("TextButton", {
		Name = name,
		Position = UDim2.new(0, 30, 0, y),
		Size = UDim2.new(1, -60, 0, 200),
		BackgroundColor3 = if enabled then Color3.fromRGB(58, 44, 34) else Color3.fromRGB(20, 18, 20),
		BackgroundTransparency = if enabled then 0 else 0.3,
		AutoButtonColor = enabled,
		Text = "",
		Parent = parent,
	}, { UIKit.corner(12) })
	UIKit.stroke(if enabled then UIKit.GOLD_HOT else UIKit.EDGE, if enabled then 3 else 1.5, if enabled then 0 else 0.3).Parent = b
	label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -30, 0, 28),
		Size = UDim2.new(1, -60, 0, 70),
		Text = title,
		Font = UIKit.FONT_BLACK,
		TextColor3 = if enabled then UIKit.GOLD_HOT else UIKit.MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = b,
	})
	label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -30, 0, 116),
		Size = UDim2.new(1, -60, 0, 40),
		Text = subtitle,
		Font = Enum.Font.Gotham,
		TextColor3 = if enabled then CREAM else UIKit.MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = b,
	})
	if not enabled then
		local tag = create("Frame", {
			Position = UDim2.fromOffset(26, 30),
			Size = UDim2.fromOffset(130, 46),
			BackgroundColor3 = UIKit.GOLD,
			Parent = b,
		}, { UIKit.corner(8) })
		label({
			Size = UDim2.fromScale(1, 0.75),
			Position = UDim2.fromScale(0, 0.125),
			Text = "قريباً",
			TextColor3 = DARK,
			TextStrokeTransparency = 1,
			Parent = tag,
		})
	end
	b.Activated:Connect(function()
		if enabled then
			onClick()
		else
			showToast("المباريات قريباً — جرّب التدريب")
		end
	end)
end

local function buildPlayPanel()
	playPanel = panel("Play", 1990, 500, 2640, 1215)
	panelTitle(playPanel, "اختر الطور")
	modeCard(playPanel, "Training", 110, "تدريب", "لحالك: دمى، تصويب، حركة وهيل", true, function()
		MainMenu.startTraining()
	end)
	modeCard(playPanel, "Match", 330, "مباراة", "5 ضد 5 على نقطة السيطرة", false)
	backButton(playPanel)
end

local function buildProfile()
	profilePanel = panel("Profile", 1990, 500, 2640, 1215)
	panelTitle(profilePanel, "الملف")
	for i, pair in { { "الاسم", player.DisplayName }, { "المستوى", "1" }, { "المباريات", "—" }, { "البطل المفضل", "—" } } do
		local y = 120 + (i - 1) * 90
		label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -36, 0, y),
			Size = UDim2.fromOffset(260, 48),
			Text = pair[1],
			TextColor3 = UIKit.MUTED,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = profilePanel,
		})
		label({
			Position = UDim2.fromOffset(36, y),
			Size = UDim2.fromOffset(300, 48),
			Text = pair[2],
			TextColor3 = CREAM,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = profilePanel,
		})
	end
	backButton(profilePanel)
end

-- Settings: the training map's lighting (applied on this client only)
local function buildSettings()
	settingsPanel = panel("Settings", 1990, 500, 2640, 1215)
	panelTitle(settingsPanel, "الإعدادات")
	label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -36, 0, 120),
		Size = UDim2.new(1, -72, 0, 46),
		Text = "إضاءة ساحة التدريب",
		TextColor3 = CREAM,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = settingsPanel,
	})
	local options = {
		{ id = "Maghrib", title = "مغرب", sub = "شمس واطية ودفا الغروب" },
		{ id = "Isha", title = "عشاء", sub = "ليل ونجوم والمشاعل تنوّر" },
	}
	local cards = {}
	local function refresh()
		for id, card in cards do
			local on = TrainingLighting.current == id
			card.stroke.Color = if on then UIKit.GOLD_HOT else UIKit.EDGE
			card.stroke.Thickness = if on then 3 else 1.5
			card.button.BackgroundColor3 = if on then Color3.fromRGB(58, 44, 34) else Color3.fromRGB(20, 18, 20)
			card.check.Visible = on
		end
	end
	for i, option in options do
		local button = create("TextButton", {
			Name = option.id,
			Position = UDim2.new(0, 30, 0, 190 + (i - 1) * 170),
			Size = UDim2.new(1, -60, 0, 150),
			BackgroundColor3 = Color3.fromRGB(20, 18, 20),
			AutoButtonColor = true,
			Text = "",
			Parent = settingsPanel,
		}, { UIKit.corner(12) })
		local stroke = UIKit.stroke(UIKit.EDGE, 1.5)
		stroke.Parent = button
		label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -30, 0, 22),
			Size = UDim2.new(1, -140, 0, 58),
			Text = option.title,
			Font = UIKit.FONT_BLACK,
			TextColor3 = UIKit.GOLD_HOT,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = button,
		})
		label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -30, 0, 92),
			Size = UDim2.new(1, -140, 0, 34),
			Text = option.sub,
			Font = Enum.Font.Gotham,
			TextColor3 = CREAM,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = button,
		})
		local check = label({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 30, 0.5, 0),
			Size = UDim2.fromOffset(60, 60),
			Text = "✓",
			TextColor3 = UIKit.GOLD_HOT,
			Parent = button,
		})
		cards[option.id] = { button = button, stroke = stroke, check = check }
		button.Activated:Connect(function()
			TrainingLighting.apply(option.id)
			refresh()
			showToast("الإضاءة: " .. option.title)
		end)
	end
	refresh()
	backButton(settingsPanel)
end

local function setGalleryHero(heroId)
	local hero = Heroes.get(heroId)
	if not hero then
		return
	end
	for id, ref in galleryRefs.tiles do
		ref.stroke.Color = if id == heroId then UIKit.GOLD_HOT else ref.roleColor
		ref.stroke.Thickness = if id == heroId then 4 else 2
		ref.stroke.Transparency = if id == heroId then 0 else 0.4
	end
	UIKit.setPortrait(galleryRefs.portrait, hero.id)
	galleryRefs.name.Text = hero.arabic
	galleryRefs.role.Text = (Heroes.RoleNames[hero.role] or hero.role) .. "  ·  " .. hero.health .. " صحة"
	galleryRefs.role.TextColor3 = ROLE_COLORS[hero.role] or CREAM
	galleryRefs.desc.Text = hero.description or ""
	for i, slot in Heroes.Slots do
		local row = galleryRefs.abilities[i]
		local def = hero.abilities[slot]
		row.frame.Visible = def ~= nil
		if def then
			UIKit.setIcon(row.icon, hero.id, slot)
			row.name.Text = def.arabic or def.name
			row.key.Text = Heroes.SlotKeys[slot] or ""
		end
	end
end

local function buildGallery()
	galleryPanel = panel("Heroes", 1480, 240, 2650, 1440)
	panelTitle(galleryPanel, "الأبطال")

	local grid = create("Frame", {
		Name = "Grid",
		Position = UDim2.fromOffset(30, 100),
		Size = UDim2.new(1, -60, 0, 340),
		BackgroundTransparency = 1,
		Parent = galleryPanel,
	})
	create("UIGridLayout", {
		CellSize = UDim2.fromOffset(142, 160),
		CellPadding = UDim2.fromOffset(14, 14),
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	galleryRefs.tiles = {}
	local order = 0
	for roleIndex, role in Heroes.Roles do
		for _, hero in Heroes.list() do
			if hero.role == role then
				order += 1
				local roleColor = ROLE_COLORS[role] or CREAM
				local tile = create("TextButton", {
					Name = hero.id,
					LayoutOrder = roleIndex * 100 + order,
					BackgroundColor3 = Color3.fromRGB(16, 14, 16),
					AutoButtonColor = true,
					Text = "",
					Parent = grid,
				}, { UIKit.corner(10) })
				local stroke = UIKit.stroke(roleColor, 2, 0.4)
				stroke.Parent = tile
				local portrait = UIKit.portrait(tile, UDim2.new(1, -10, 0, 112), UDim2.fromOffset(5, 5), nil, 8)
				UIKit.setPortrait(portrait, hero.id)
				create("Frame", {
					Position = UDim2.fromOffset(5, 118),
					Size = UDim2.new(1, -10, 0, 4),
					BackgroundColor3 = roleColor,
					BorderSizePixel = 0,
					Parent = tile,
				})
				label({
					Position = UDim2.fromOffset(5, 124),
					Size = UDim2.new(1, -10, 0, 32),
					Text = hero.arabic,
					TextColor3 = CREAM,
					Parent = tile,
				})
				tile.Activated:Connect(function()
					setGalleryHero(hero.id)
				end)
				galleryRefs.tiles[hero.id] = { stroke = stroke, roleColor = roleColor }
			end
		end
	end

	-- selected hero: portrait, name, role, description, abilities
	galleryRefs.portrait = UIKit.portrait(galleryPanel, UDim2.fromOffset(200, 200), UDim2.new(1, -30, 0, 470), Vector2.new(1, 0), 12)
	UIKit.stroke(UIKit.GOLD, 2.5).Parent = galleryRefs.portrait
	galleryRefs.name = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -250, 0, 476),
		Size = UDim2.new(1, -290, 0, 76),
		Text = "",
		Font = UIKit.FONT_BLACK,
		TextColor3 = UIKit.GOLD_HOT,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = galleryPanel,
	})
	galleryRefs.role = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -250, 0, 560),
		Size = UDim2.new(1, -290, 0, 38),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = galleryPanel,
	})
	galleryRefs.desc = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -250, 0, 606),
		Size = UDim2.new(1, -290, 0, 70),
		Text = "",
		Font = Enum.Font.Gotham,
		TextScaled = false,
		TextSize = 28,
		TextWrapped = true,
		TextColor3 = CREAM,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = galleryPanel,
	})
	galleryRefs.abilities = {}
	for i = 1, #Heroes.Slots do
		local row = create("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -30, 0, 690 + (i - 1) * 78),
			Size = UDim2.new(1, -60, 0, 70),
			BackgroundColor3 = Color3.fromRGB(16, 14, 16),
			BackgroundTransparency = 0.3,
			Parent = galleryPanel,
		}, { UIKit.corner(10) })
		local holder = create("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(64, 64),
			BackgroundColor3 = DARK,
			Parent = row,
		}, { UIKit.corner(10), UIKit.stroke(UIKit.GOLD, 1.5, 0.5) })
		local icon = UIKit.icon(holder, UDim2.fromScale(0.9, 0.9))
		local name = label({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -92, 0.5, 0),
			Size = UDim2.new(1, -240, 0, 38),
			Text = "",
			TextColor3 = CREAM,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = row,
		})
		local key = label({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 20, 0.5, 0),
			Size = UDim2.fromOffset(110, 32),
			Text = "",
			TextColor3 = UIKit.MUTED,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
		galleryRefs.abilities[i] = { frame = row, icon = icon, name = name, key = key }
	end
	backButton(galleryPanel)
end

---------------------------------------------------------------------------
-- Player card values (the card itself is in the art)
---------------------------------------------------------------------------

local function buildCardValues()
	local function text(name, x0, y0, x1, y1, value, color, align, font)
		local pos, size = box(x0, y0, x1, y1)
		return label({
			Name = name,
			Position = pos,
			Size = size,
			Text = value,
			Font = font or UIKit.FONT,
			TextColor3 = color or CREAM,
			TextStrokeTransparency = 0.85,
			TextXAlignment = align or Enum.TextXAlignment.Left,
			Parent = canvas,
		})
	end
	text("PlayerName", 2140, 86, 2392, 126, player.DisplayName, CREAM, Enum.TextXAlignment.Right)
	text("Level", 2420, 94, 2460, 124, "1", UIKit.GOLD_HOT, Enum.TextXAlignment.Center, UIKit.FONT_BLACK)
	text("Coins", 1868, 122, 1995, 158, "0")
	text("Gems", 1682, 122, 1765, 158, "0")
	-- XP bar
	local pos, size = box(2046, 154, 2276, 170)
	local track = create("Frame", {
		Name = "XPBar",
		Position = pos,
		Size = size,
		BackgroundColor3 = Color3.fromRGB(34, 32, 36),
		BorderSizePixel = 0,
		Parent = canvas,
	}, { UIKit.corner(8) })
	create("Frame", {
		Size = UDim2.fromScale(0.03, 1),
		BackgroundColor3 = Color3.fromRGB(44, 196, 186),
		BorderSizePixel = 0,
		Parent = track,
	}, { UIKit.corner(8) })
	text("XP", 2286, 148, 2462, 176, "0 / 1,000", UIKit.MUTED, Enum.TextXAlignment.Right)
	-- the player's own avatar in the portrait frame
	local apos, asize = box(2505, 68, 2632, 192)
	local avatar = create("ImageLabel", {
		Name = "Avatar",
		Position = apos,
		Size = asize,
		BackgroundColor3 = Color3.fromRGB(70, 56, 50),
		Image = "",
		Parent = canvas,
	}, { UIKit.corner(8) })
	task.spawn(function()
		local ok, image = pcall(Players.GetUserThumbnailAsync, Players, player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size420x420)
		if ok then
			avatar.Image = image
		end
	end)
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------

local function build()
	gui = create("ScreenGui", {
		Name = "KafuMenu",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	create("Frame", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(20, 14, 16),
		BorderSizePixel = 0,
		Parent = gui,
	})

	-- On screens wider than the art, its left edge is drawn out to the screen edge
	-- (a smear of the first pixels, darkened) so there is no empty band
	local bleed = create("ImageLabel", {
		Name = "Bleed",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = IMAGES.left,
		ImageRectOffset = Vector2.new(0, 0),
		ImageRectSize = Vector2.new(4, 1024),
		ScaleType = Enum.ScaleType.Stretch,
		Parent = gui,
	})
	create("Frame", {
		Name = "Shade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(14, 10, 12),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Parent = bleed,
	})

	-- The art fills the screen without stretching; it is anchored to the right and never
	-- cropped into the UI band (y 40..1440 of the art), so the menu is always whole.
	-- Everything else is placed in the art's pixels on a canvas scaled to it.
	art = create("Frame", {
		Name = "Art",
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	for i, key in { "left", "right" } do
		create("ImageLabel", {
			Name = key,
			Position = UDim2.fromScale((i - 1) * 0.5, 0),
			Size = UDim2.fromScale(0.5, 1),
			BackgroundTransparency = 1,
			Image = IMAGES[key],
			ScaleType = Enum.ScaleType.Stretch,
			Parent = art,
		})
	end
	canvas = create("Frame", {
		Name = "Canvas",
		Size = UDim2.fromOffset(ART_W, ART_H),
		BackgroundTransparency = 1,
		Parent = art,
	})
	local scale = create("UIScale", { Parent = canvas })
	-- soft edge where the art meets the bleed
	create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.06, 0),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = art.left,
	})
	local BAND_TOP, BAND_BOTTOM = 40, 1440
	local function fit()
		local vp = workspace.CurrentCamera.ViewportSize
		local s = math.min(math.max(vp.X / ART_W, vp.Y / ART_H), vp.Y / (BAND_BOTTOM - BAND_TOP))
		art.Size = UDim2.fromOffset(ART_W * s, ART_H * s)
		-- keep the UI band centred when the art is taller than the screen
		art.Position = UDim2.new(1, 0, 0.5, (ART_H / 2 - (BAND_TOP + BAND_BOTTOM) / 2) * s)
		scale.Scale = s
		bleed.Visible = ART_W * s < vp.X - 1
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	buildCardValues()

	-- the six buttons in the art
	buttons = create("Frame", {
		Name = "Buttons",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = canvas,
	})
	artButton(buttons, "Play", 2003, 510, 2622, 630, function()
		showSection("play")
	end)
	artButton(buttons, "Heroes", 2025, 652, 2622, 751, function()
		showSection("heroes")
		setGalleryHero(Heroes.list()[1].id)
	end)
	artButton(buttons, "Shop", 2025, 766, 2622, 866, function()
		showToast("المتجر قريباً")
	end)
	artButton(buttons, "Missions", 2025, 879, 2622, 979, function()
		showToast("المهام قريباً")
	end)
	artButton(buttons, "Profile", 2025, 993, 2622, 1092, function()
		showSection("profile")
	end)
	artButton(buttons, "Settings", 2025, 1106, 2622, 1205, function()
		showSection("settings")
	end)
	social = create("Frame", {
		Name = "Social",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = canvas,
	})
	artButton(social, "Friends", 1683, 1312, 2116, 1414, function()
		showToast("الأصدقاء قريباً")
	end)
	artButton(social, "Messages", 2161, 1312, 2596, 1414, function()
		showToast("الرسائل قريباً")
	end)

	buildPlayPanel()
	buildGallery()
	buildProfile()
	buildSettings()

	toast = label({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -40),
		Size = UDim2.fromOffset(600, 40),
		Text = "",
		TextColor3 = UIKit.GOLD_HOT,
		TextStrokeTransparency = 0.3,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})
	fade = create("Frame", {
		Name = "Fade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 50,
		Parent = gui,
	})

	-- In training: a small hint for the way back
	trainingHint = create("ScreenGui", {
		Name = "KafuMenuHint",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		Enabled = false,
		Parent = player.PlayerGui,
	})
	UIKit.keyChip("M", trainingHint, UDim2.fromOffset(28, 22), Vector2.new(0.5, 0.5))
	label({
		Position = UDim2.fromOffset(44, 12),
		Size = UDim2.fromOffset(160, 20),
		Text = "القائمة الرئيسية",
		TextScaled = false,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = trainingHint,
	})
end

---------------------------------------------------------------------------
-- Flow
---------------------------------------------------------------------------

local function setHudVisible(on)
	local playerGui = player:FindFirstChild("PlayerGui")
	for _, name in HUD_GUIS do
		local g = playerGui and playerGui:FindFirstChild(name)
		if g then
			g.Enabled = on
		end
	end
	trainingHint.Enabled = on
end

local function hasHero()
	local hero = player:GetAttribute("Hero")
	return hero ~= nil and hero ~= ""
end

function MainMenu.isOpen()
	return isOpen
end

-- Opens the menu (at join, or back from training)
function MainMenu.open()
	isOpen = true
	selecting = false
	showSection(nil)
	setHudVisible(false)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CAM_CFRAME
	gui.Enabled = true
	fade.BackgroundTransparency = 0
	tween(fade, 0.5, { BackgroundTransparency = 1 })
end

-- العب -> تدريب: pick a hero; once picked, the player spawns in the training map
function MainMenu.startTraining()
	selecting = true
	gui.Enabled = false
	if hooks.openHeroSelect then
		hooks.openHeroSelect()
	end
end

-- Hero select closed without a pick: back to the menu
function MainMenu.cancelSelect()
	if selecting then
		selecting = false
		gui.Enabled = true
		showSection(nil)
	end
end

local function enterTraining()
	selecting = false
	isOpen = false
	-- black while the character loads, then fade into the map
	local cover = create("ScreenGui", {
		Name = "KafuFadeIn",
		IgnoreGuiInset = true,
		DisplayOrder = 50,
		ResetOnSpawn = false,
		Parent = player.PlayerGui,
	})
	local black = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Parent = cover,
	})
	gui.Enabled = false
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	local character = player.Character or player.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart", 5)
	task.wait(0.2)
	setHudVisible(true)
	tween(black, 0.5, { BackgroundTransparency = 1 }).Completed:Connect(function()
		cover:Destroy()
	end)
end

local function backToMenu()
	if isOpen or selecting or not hasHero() then
		return
	end
	Remotes.get("ReturnToMenu"):FireServer()
	if hooks.closeHeroSelect then
		hooks.closeHeroSelect()
	end
	MainMenu.open()
end

-- options: openHeroSelect(), closeHeroSelect()
function MainMenu.start(options)
	hooks = options or {}
	build()
	-- PC menu: no player list
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false) then
				break
			end
			task.wait(1)
		end
	end)

	player:GetAttributeChangedSignal("Hero"):Connect(function()
		if selecting and hasHero() then
			task.spawn(enterTraining)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M then
			backToMenu()
		end
	end)

	MainMenu.open()
end

return MainMenu
