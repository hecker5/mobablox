-- Hero select screen (Phase 4b, Part 4), matching assets/ui/references/v2/select_B.png.
-- Three role rows on the right (دفاع، هجوم، دعم) with portrait cards, small Arabic names,
-- hexagon level badges, and thin XP lines; large selected hero showcase on the left.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heroes = require(Shared.Heroes)
local KafuAssets = require(Shared.KafuAssets)
local Remotes = require(Shared.Remotes)
local UIAssets = require(Shared.UIAssets)
local UIKit = require(script.Parent.UIKit)

local create = UIKit.create
local label = UIKit.label

local HeroSelectUI = {}

-- Called when the screen is closed without a hero (the main menu takes over)
HeroSelectUI.onCancel = nil

local player = Players.LocalPlayer
local PickHero = Remotes.get("PickHero")

local VIRTUAL_W, VIRTUAL_H = 1920, 1080
local PANEL_FILL = Color3.fromRGB(22, 18, 22)
local CARD_FILL = Color3.fromRGB(20, 16, 20)
local XP_COLOR = Color3.fromRGB(44, 212, 198)
local XP_COLOR_HI = Color3.fromRGB(115, 245, 230)
local XP_TRACK = Color3.fromRGB(42, 40, 46)
local IDLE_BORDER = Color3.fromRGB(142, 118, 86)
local SADU_TEAL = Color3.fromRGB(58, 178, 168)
local TAKEN_RED = Color3.fromRGB(255, 110, 96)
local CREAM_SOFT = Color3.fromRGB(226, 216, 204)

local ROLE_INFO = {
	Tank = {
		title = "دفاع",
		glyph = "🛡",
		color = Color3.fromRGB(235, 195, 110),
		description = "يتحملون الضرر ويحمون الفريق ويسيطرون على ساحة المعركة.",
	},
	Damage = {
		title = "هجوم",
		glyph = "⚔",
		color = Color3.fromRGB(255, 126, 98),
		description = "يلحقون ضرراً عالياً بالأعداء ويستغلون الفرص لتحقيق التفوق.",
	},
	Support = {
		title = "دعم",
		glyph = "✚",
		color = Color3.fromRGB(110, 224, 165),
		description = "يعززون الفريق بالشفاء والحماية والقدرات التكتيكية لحسم المعركة.",
	},
}

local gui
local canvas
local cards = {}
local selectedHeroId: string? = nil
local open = false
local lastClickHero: string? = nil
local lastClickTime = 0

local accountRefs = {}
local showcaseRefs = {}
local stageRefs = {}

local renderConn: RBXScriptConnection? = nil
local stageYaw = 0.26
local draggingStage = false
local lastDragX = 0
local stageCenter = Vector3.zero
local stageDist = 8
local stageHeight = 5

local function tween(obj: Instance, duration: number, props)
	local tw = TweenService:Create(obj, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function formatNumber(n: number): string
	local str = tostring(math.floor(n))
	local formatted = str:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

local function getHeroProgress(heroId: string): (number, number, number)
	local level = player:GetAttribute("HeroLevel_" .. heroId)
	local xp = player:GetAttribute("HeroXP_" .. heroId)
	local xpMax = player:GetAttribute("HeroXPMax_" .. heroId)
	local lvl = if type(level) == "number" and level >= 1 then level else 1
	local cur = if type(xp) == "number" and xp >= 0 then xp else 0
	local max = if type(xpMax) == "number" and xpMax > 0 then xpMax else 1000
	return lvl, cur, max
end

local function getAccountProgress(): (number, number, number)
	local level = player:GetAttribute("AccountLevel")
	local xp = player:GetAttribute("AccountXP")
	local xpMax = player:GetAttribute("AccountXPMax")
	local lvl = if type(level) == "number" and level >= 1 then level else 1
	local cur = if type(xp) == "number" and xp >= 0 then xp else 0
	local max = if type(xpMax) == "number" and xpMax > 0 then xpMax else 1000
	return lvl, cur, max
end

local function takenByTeammate(heroId: string): boolean
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Team == player.Team and other:GetAttribute("Hero") == heroId then
			return true
		end
	end
	return false
end

local function makeHexBadge(parent: Instance, sizePx: number, pos: UDim2, anchor: Vector2, textSize: number, zBase: number)
	local root = create("Frame", {
		Name = "HexLevel",
		AnchorPoint = anchor,
		Position = pos,
		Size = UDim2.fromOffset(sizePx, sizePx),
		BackgroundTransparency = 1,
		ZIndex = zBase,
		Parent = parent,
	})
	local backing = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.74, 0.74),
		BackgroundColor3 = Color3.fromRGB(18, 15, 20),
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		ZIndex = zBase,
		Parent = root,
	}, { UIKit.corner(math.floor(sizePx * 0.5)) })
	local hexImg = create("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = zBase + 1,
		Parent = root,
	})
	if not UIAssets.apply(hexImg, UIAssets.Frames.UltHex) then
		UIKit.stroke(UIKit.GOLD, 1.5, 0.1).Parent = backing
	end
	local num = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.7),
		Text = "1",
		Font = UIKit.FONT_BLACK,
		TextScaled = false,
		TextSize = textSize,
		TextColor3 = UIKit.WHITE,
		TextStrokeTransparency = 0.5,
		ZIndex = zBase + 2,
		Parent = root,
	})
	return { root = root, label = num }
end

local function makeSaduStrip(parent: Instance, width: number, pos: UDim2, anchor: Vector2?, diamondCount: number?)
	local count = diamondCount or 9
	local strip = create("Frame", {
		Name = "SaduStrip",
		AnchorPoint = anchor or Vector2.new(0, 0),
		Position = pos,
		Size = UDim2.fromOffset(width, 10),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = UIKit.GOLD,
		BackgroundTransparency = 0.48,
		BorderSizePixel = 0,
		Parent = strip,
	})
	for i = 1, count do
		local frac = (i - 0.5) / count
		local color = if i % 2 == 1 then UIKit.GOLD else SADU_TEAL
		create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(frac, 0.5),
			Size = UDim2.fromOffset(6, 6),
			Rotation = 45,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = strip,
		})
	end
	return strip
end

---------------------------------------------------------------------------
-- 3D hero showcase stage
---------------------------------------------------------------------------

local function updateStageCamera(t: number)
	if not stageRefs.camera then
		return
	end
	local sway = if draggingStage then 0 else math.sin(t * 1.1) * 0.05
	local angle = stageYaw + sway
	local camOffset = Vector3.new(math.sin(angle) * stageDist, stageHeight * 0.04, -math.cos(angle) * stageDist)
	stageRefs.camera.CFrame = CFrame.lookAt(stageCenter + camOffset, stageCenter)
end

local function stopStageLoop()
	draggingStage = false
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
end

local function startStageLoop()
	if renderConn or not stageRefs.viewport.Visible then
		return
	end
	local t0 = os.clock()
	renderConn = RunService.RenderStepped:Connect(function()
		updateStageCamera(os.clock() - t0)
	end)
end

local function clearWorldModel()
	for _, child in stageRefs.world:GetChildren() do
		child:Destroy()
	end
end

local function attachPreviewWeapon(bodyClone: Model, weaponSource: Instance)
	local weaponClone = weaponSource:Clone()
	local defaultForm = weaponClone:GetAttribute("DefaultForm")

	local rightHand = bodyClone:FindFirstChild("RightHand")
	local rightGrip = if rightHand then rightHand:FindFirstChild("RightGripAttachment") else nil
	local targetCF = if rightGrip and rightGrip:IsA("Attachment")
		then rightGrip.WorldCFrame
		elseif rightHand and rightHand:IsA("BasePart") then rightHand.CFrame
		else bodyClone:GetPivot()

	local gripAtt = weaponClone:FindFirstChild("Grip", true)
	local parts = {}
	if weaponClone:IsA("BasePart") then
		table.insert(parts, weaponClone)
	end
	for _, d in weaponClone:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local gripCF = if gripAtt and gripAtt:IsA("Attachment")
		then gripAtt.WorldCFrame
		elseif parts[1] then parts[1].CFrame
		else CFrame.new()

	for _, part in parts do
		local form = part:GetAttribute("Form")
		if defaultForm ~= nil and form ~= nil and form ~= defaultForm then
			part:Destroy()
		else
			local offset = gripCF:ToObjectSpace(part.CFrame)
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CFrame = targetCF * offset
		end
	end
	weaponClone.Parent = stageRefs.world
end

local function showHeroModel(heroId: string)
	clearWorldModel()
	stageYaw = 0.26

	if KafuAssets.hasBody(heroId) then
		local bodySource = KafuAssets.get(heroId, "Body")
		local bodyClone = bodySource:Clone()
		for _, d in bodyClone:GetDescendants() do
			if d:IsA("Humanoid") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		bodyClone.Parent = stageRefs.world

		-- Compute framing from body only so wide weapons don't push the camera back
		local bodyCF, bodySize = bodyClone:GetBoundingBox()
		stageHeight = bodySize.Y
		stageCenter = bodyCF.Position + Vector3.new(0, bodySize.Y * 0.03, 0)
		-- 1.32: the body fills ~3/4 of the stage, head clear of the top, feet on the shadow
		stageDist = (bodySize.Y / 2) / math.tan(math.rad(16)) * 1.32

		local weaponSource = KafuAssets.get(heroId, "Weapon")
		if weaponSource then
			attachPreviewWeapon(bodyClone, weaponSource)
		end

		stageRefs.viewport.Visible = true
		stageRefs.shadow.Visible = true
		stageRefs.fallback.Visible = false
		updateStageCamera(0)
		if open then
			startStageLoop()
		end
	else
		stopStageLoop()
		stageRefs.viewport.Visible = false
		stageRefs.shadow.Visible = false
		stageRefs.fallback.Visible = true
		UIKit.setPortrait(stageRefs.fallback, heroId)
	end
end

---------------------------------------------------------------------------
-- Refresh & selection
---------------------------------------------------------------------------

local function updateAccountCard()
	local lvl, xp, xpMax = getAccountProgress()
	accountRefs.level.label.Text = tostring(lvl)
	accountRefs.xpText.Text = formatNumber(xp) .. " / " .. formatNumber(xpMax)
	accountRefs.xpFill.Size = UDim2.fromScale(math.clamp(xp / xpMax, 0, 1), 1)
end

local function updateShowcase(heroId: string)
	local hero = Heroes.get(heroId)
	if not hero then
		return
	end
	local roleInfo = ROLE_INFO[hero.role] or ROLE_INFO.Damage
	local lvl, xp, xpMax = getHeroProgress(hero.id)
	local frac = math.clamp(xp / xpMax, 0, 1)

	showcaseRefs.name.Text = hero.arabic
	showcaseRefs.roleText.Text = roleInfo.glyph .. "  " .. roleInfo.title
	showcaseRefs.roleStroke.Color = roleInfo.color
	showcaseRefs.levelBadge.label.Text = tostring(lvl)
	showcaseRefs.xpFill.Size = UDim2.fromScale(frac, 1)
	showcaseRefs.xpText.Text = formatNumber(xp) .. " / " .. formatNumber(xpMax)
	showcaseRefs.desc.Text = hero.description or ""
	showcaseRefs.healthText.Text = tostring(hero.health) .. " صحة"

	local taken = takenByTeammate(hero.id)
	showcaseRefs.pickButton.AutoButtonColor = false
	showcaseRefs.pickButton.Text = if taken then "مأخوذ" else "اختر"
	showcaseRefs.pickButton.TextColor3 = if taken then Color3.fromRGB(255, 214, 200) else Color3.fromRGB(48, 26, 8)
	showcaseRefs.pickGlow.Visible = not taken
	showcaseRefs.pickGradient.Color = if taken
		then ColorSequence.new(Color3.fromRGB(92, 42, 42), Color3.fromRGB(58, 28, 30))
		else ColorSequence.new(Color3.fromRGB(246, 196, 88), Color3.fromRGB(172, 114, 32))
	showcaseRefs.pickStroke.Color = if taken then TAKEN_RED else UIKit.GOLD_HOT
end

local function updateCardStates()
	local current = player:GetAttribute("Hero")
	for heroId, card in cards do
		local taken = takenByTeammate(heroId)
		local isSelected = heroId == selectedHeroId
		local isCurrent = heroId == current

		local lvl, xp, xpMax = getHeroProgress(heroId)
		card.levelBadge.label.Text = tostring(lvl)
		card.xpFill.Size = UDim2.fromScale(math.clamp(xp / xpMax, 0, 1), 1)

		card.takenOverlay.Visible = taken
		card.currentTag.Visible = isCurrent
		card.glow.Visible = isSelected
		card.portrait.ImageTransparency = if taken then 0.45 else 0

		if isSelected then
			card.stroke.Color = UIKit.GOLD_HOT
			card.stroke.Thickness = 3.5
			card.stroke.Transparency = 0
			tween(card.scale, 0.14, { Scale = 1.03 })
		elseif card.hovered then
			card.stroke.Color = UIKit.GOLD
			card.stroke.Thickness = 2.5
			card.stroke.Transparency = 0.05
			tween(card.scale, 0.14, { Scale = 1.015 })
		else
			card.stroke.Color = if isCurrent then SADU_TEAL else IDLE_BORDER
			card.stroke.Thickness = if isCurrent then 2.5 else 1.5
			card.stroke.Transparency = if isCurrent then 0.1 else 0.25
			tween(card.scale, 0.14, { Scale = 1 })
		end
	end
end

local function selectHero(heroId: string, refreshModel: boolean?)
	local hero = Heroes.get(heroId)
	if not hero then
		return
	end
	local changed = selectedHeroId ~= heroId
	selectedHeroId = heroId
	updateShowcase(heroId)
	updateCardStates()
	if changed or refreshModel then
		showHeroModel(heroId)
	end
end

local function confirmSelection()
	if not selectedHeroId or takenByTeammate(selectedHeroId) then
		return
	end
	PickHero:FireServer(selectedHeroId)
	HeroSelectUI.close(true)
end

local function refresh()
	updateAccountCard()
	local current = player:GetAttribute("Hero")
	local target = selectedHeroId
	if not target or not Heroes.get(target) then
		target = if type(current) == "string" and Heroes.get(current) then current else Heroes.list()[1].id
	end
	selectHero(target, true)
end

---------------------------------------------------------------------------
-- UI construction
---------------------------------------------------------------------------

local function buildHeader()
	-- Top-left player card
	local playerCard = create("Frame", {
		Name = "PlayerCard",
		Position = UDim2.fromOffset(32, 20),
		Size = UDim2.fromOffset(368, 76),
		BackgroundColor3 = PANEL_FILL,
		BackgroundTransparency = 0.14,
		Parent = canvas,
	}, { UIKit.corner(10), UIKit.stroke(UIKit.GOLD, 1.5, 0.35) })

	local avatar = create("ImageLabel", {
		Name = "Avatar",
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = Color3.fromRGB(48, 38, 36),
		Image = "",
		Parent = playerCard,
	}, { UIKit.corner(8), UIKit.stroke(UIKit.GOLD, 1.5, 0.2) })

	task.spawn(function()
		local ok, img = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			player.UserId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size180x180
		)
		if ok and img then
			avatar.Image = img
		end
	end)

	label({
		Name = "PlayerName",
		Position = UDim2.fromOffset(80, 10),
		Size = UDim2.fromOffset(224, 28),
		Text = player.DisplayName,
		TextScaled = false,
		TextSize = 20,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = UIKit.INK,
		Parent = playerCard,
	})

	accountRefs.level = makeHexBadge(playerCard, 44, UDim2.fromOffset(314, 10), Vector2.new(0, 0), 18, 4)

	local xpTrack = create("Frame", {
		Position = UDim2.fromOffset(80, 48),
		Size = UDim2.fromOffset(138, 8),
		BackgroundColor3 = XP_TRACK,
		BorderSizePixel = 0,
		Parent = playerCard,
	}, { UIKit.corner(4) })
	accountRefs.xpFill = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = XP_COLOR,
		BorderSizePixel = 0,
		Parent = xpTrack,
	}, { UIKit.corner(4) })
	accountRefs.xpText = label({
		Position = UDim2.fromOffset(222, 42),
		Size = UDim2.fromOffset(86, 20),
		Text = "0 / 1,000",
		TextScaled = false,
		TextSize = 14,
		TextColor3 = UIKit.MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = playerCard,
	})

	-- Top-center title banner
	local banner = create("Frame", {
		Name = "TitleBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(VIRTUAL_W / 2, 18),
		Size = UDim2.fromOffset(780, 78),
		BackgroundColor3 = PANEL_FILL,
		BackgroundTransparency = 0.1,
		Parent = canvas,
	}, { UIKit.corner(12), UIKit.stroke(UIKit.GOLD, 2, 0.15) })
	create("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(48, 38, 36), Color3.fromRGB(20, 16, 20)),
		Rotation = 90,
		Parent = banner,
	})
	makeSaduStrip(banner, 120, UDim2.new(0, 22, 0.5, 0), Vector2.new(0, 0.5), 5)
	makeSaduStrip(banner, 120, UDim2.new(1, -22, 0.5, 0), Vector2.new(1, 0.5), 5)
	label({
		Size = UDim2.fromScale(1, 1),
		Text = "اختيار البطل",
		Font = UIKit.FONT_BLACK,
		TextScaled = false,
		TextSize = 48,
		TextColor3 = UIKit.INK,
		Parent = banner,
	})

	-- Top-right back button
	local backBtn = create("TextButton", {
		Name = "BackButton",
		Position = UDim2.fromOffset(1720, 24),
		Size = UDim2.fromOffset(168, 54),
		BackgroundColor3 = PANEL_FILL,
		BackgroundTransparency = 0.1,
		AutoButtonColor = false,
		Text = "عودة  >",
		Font = UIKit.FONT,
		TextSize = 24,
		TextColor3 = UIKit.INK,
		Parent = canvas,
	}, { UIKit.corner(10) })
	local backStroke = UIKit.stroke(UIKit.GOLD, 1.5, 0.25)
	backStroke.Parent = backBtn
	backBtn.MouseEnter:Connect(function()
		tween(backStroke, 0.14, { Color = UIKit.GOLD_HOT, Transparency = 0 })
		tween(backBtn, 0.14, { BackgroundColor3 = Color3.fromRGB(46, 36, 32) })
	end)
	backBtn.MouseLeave:Connect(function()
		tween(backStroke, 0.16, { Color = UIKit.GOLD, Transparency = 0.25 })
		tween(backBtn, 0.16, { BackgroundColor3 = PANEL_FILL })
	end)
	backBtn.Activated:Connect(function()
		HeroSelectUI.close()
	end)
end

local function buildLeftShowcase()
	local infoCol = create("Frame", {
		Name = "HeroInfo",
		Position = UDim2.fromOffset(32, 145),
		Size = UDim2.fromOffset(296, 760),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = canvas,
	})

	showcaseRefs.name = label({
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(296, 118),
		Text = "",
		Font = UIKit.FONT_BLACK,
		TextColor3 = UIKit.GOLD_HOT,
		TextStrokeTransparency = 0.45,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = infoCol,
	})

	local rolePill = create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 130),
		Size = UDim2.fromOffset(206, 44),
		BackgroundColor3 = PANEL_FILL,
		BackgroundTransparency = 0.15,
		Parent = infoCol,
	}, { UIKit.corner(10) })
	showcaseRefs.roleStroke = UIKit.stroke(UIKit.GOLD, 1.5, 0.15)
	showcaseRefs.roleStroke.Parent = rolePill
	showcaseRefs.roleText = label({
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextScaled = false,
		TextSize = 22,
		TextColor3 = UIKit.INK,
		Parent = rolePill,
	})

	showcaseRefs.levelBadge = makeHexBadge(infoCol, 64, UDim2.fromOffset(0, 198), Vector2.new(0, 0), 24, 5)
	label({
		Position = UDim2.fromOffset(74, 212),
		Size = UDim2.fromOffset(222, 34),
		Text = "مستوى البطل",
		TextScaled = false,
		TextSize = 22,
		TextColor3 = UIKit.INK,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = infoCol,
	})

	local heroXpTrack = create("Frame", {
		Position = UDim2.fromOffset(0, 276),
		Size = UDim2.fromOffset(296, 12),
		BackgroundColor3 = XP_TRACK,
		BorderSizePixel = 0,
		Parent = infoCol,
	}, { UIKit.corner(6), UIKit.stroke(UIKit.EDGE, 1, 0.35) })
	showcaseRefs.xpFill = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = heroXpTrack,
	}, {
		UIKit.corner(6),
		create("UIGradient", { Color = ColorSequence.new(XP_COLOR, XP_COLOR_HI) }),
	})
	showcaseRefs.xpText = label({
		Position = UDim2.fromOffset(0, 294),
		Size = UDim2.fromOffset(296, 24),
		Text = "0 / 1,000",
		TextScaled = false,
		TextSize = 17,
		TextColor3 = UIKit.INK,
		Parent = infoCol,
	})

	makeSaduStrip(infoCol, 296, UDim2.fromOffset(0, 336), Vector2.new(0, 0), 9)

	showcaseRefs.desc = label({
		Position = UDim2.fromOffset(0, 362),
		Size = UDim2.fromOffset(296, 160),
		Text = "",
		Font = Enum.Font.GothamMedium,
		TextScaled = false,
		TextSize = 21,
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(232, 224, 212),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = infoCol,
	})

	local healthPill = create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 532),
		Size = UDim2.fromOffset(156, 34),
		BackgroundColor3 = PANEL_FILL,
		BackgroundTransparency = 0.2,
		Parent = infoCol,
	}, { UIKit.corner(8), UIKit.stroke(UIKit.GOLD, 1, 0.45) })
	showcaseRefs.healthText = label({
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextScaled = false,
		TextSize = 17,
		TextColor3 = UIKit.GOLD,
		Parent = healthPill,
	})

	local pickHolder = create("Frame", {
		Name = "PickHolder",
		Position = UDim2.fromOffset(0, 594),
		Size = UDim2.fromOffset(296, 80),
		BackgroundTransparency = 1,
		Parent = infoCol,
	})
	local pickScale = create("UIScale", { Parent = pickHolder })
	showcaseRefs.pickGlow = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 14, 1, 14),
		BackgroundColor3 = UIKit.GOLD_HOT,
		BackgroundTransparency = 0.78,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = pickHolder,
	}, { UIKit.corner(16) })

	local pickBtn = create("TextButton", {
		Name = "ConfirmPick",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Text = "اختر",
		Font = UIKit.FONT_BLACK,
		TextSize = 52,
		-- dark ink on the gold plate (select_B): white with a stroke washed out on gold
		TextColor3 = Color3.fromRGB(48, 26, 8),
		TextStrokeTransparency = 1,
		ZIndex = 2,
		Parent = pickHolder,
	}, { UIKit.corner(12) })
	showcaseRefs.pickGradient = create("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(246, 196, 88), Color3.fromRGB(172, 114, 32)),
		Rotation = 90,
		Parent = pickBtn,
	})
	showcaseRefs.pickStroke = UIKit.stroke(UIKit.GOLD_HOT, 2.5)
	showcaseRefs.pickStroke.Parent = pickBtn
	showcaseRefs.pickButton = pickBtn

	pickBtn.MouseEnter:Connect(function()
		if selectedHeroId and not takenByTeammate(selectedHeroId) then
			tween(pickScale, 0.14, { Scale = 1.03 })
			tween(showcaseRefs.pickGlow, 0.14, { BackgroundTransparency = 0.6 })
		end
	end)
	pickBtn.MouseLeave:Connect(function()
		tween(pickScale, 0.16, { Scale = 1 })
		tween(showcaseRefs.pickGlow, 0.16, { BackgroundTransparency = 0.78 })
	end)
	pickBtn.Activated:Connect(confirmSelection)

	-- Hero 3D preview stage
	local stage = create("Frame", {
		Name = "HeroStage",
		Position = UDim2.fromOffset(312, 108),
		Size = UDim2.fromOffset(448, 945),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = canvas,
	})
	stageRefs.shadow = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(224, 872),
		Size = UDim2.fromOffset(290, 44),
		BackgroundColor3 = Color3.fromRGB(12, 8, 10),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = stage,
	}, { UIKit.corner(22) })

	local viewport = create("ViewportFrame", {
		Name = "HeroViewport",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(168, 148, 134),
		LightColor = Color3.fromRGB(255, 224, 186),
		LightDirection = Vector3.new(-0.5, -0.65, 0.55),
		ZIndex = 3,
		Parent = stage,
	})
	local camera = create("Camera", {
		FieldOfView = 32,
		Parent = viewport,
	})
	viewport.CurrentCamera = camera
	local world = create("WorldModel", { Parent = viewport })

	stageRefs.viewport = viewport
	stageRefs.camera = camera
	stageRefs.world = world

	local fallback = UIKit.portrait(stage, UDim2.fromOffset(360, 460), UDim2.fromScale(0.5, 0.48), Vector2.new(0.5, 0.5), 14)
	fallback.Visible = false
	fallback.ZIndex = 3
	local fallbackImg = fallback:FindFirstChild("Image")
	if fallbackImg and fallbackImg:IsA("ImageLabel") then
		fallbackImg.ScaleType = Enum.ScaleType.Crop
	end
	UIKit.stroke(UIKit.GOLD, 2.5, 0.15).Parent = fallback
	stageRefs.fallback = fallback

	-- Drag left/right on the 3D showcase to rotate the model
	viewport.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingStage = true
			lastDragX = input.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if draggingStage and input.UserInputType == Enum.UserInputType.MouseMovement then
			local dx = input.Position.X - lastDragX
			lastDragX = input.Position.X
			stageYaw -= dx * 0.01
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingStage = false
		end
	end)
end

local function buildHeroCard(parent: Instance, hero, order: number)
	local wrapper = create("Frame", {
		Name = hero.id,
		LayoutOrder = order,
		Size = UDim2.fromOffset(201, 280),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = parent,
	})
	local scale = create("UIScale", { Parent = wrapper })

	local glow = create("Frame", {
		Name = "SelectGlow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 14, 1, 14),
		BackgroundColor3 = UIKit.GOLD_HOT,
		BackgroundTransparency = 0.65,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
		Parent = wrapper,
	}, { UIKit.corner(16) })

	local button = create("TextButton", {
		Name = "CardButton",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = CARD_FILL,
		AutoButtonColor = false,
		Text = "",
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = wrapper,
	}, { UIKit.corner(12) })
	local stroke = UIKit.stroke(IDLE_BORDER, 1.5, 0.25)
	stroke.Parent = button

	local portrait = create("ImageLabel", {
		Name = "Portrait",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 2,
		Parent = button,
	}, { UIKit.corner(12) })
	if not UIAssets.apply(portrait, UIAssets.portrait(hero.id)) then
		label({
			AnchorPoint = Vector2.new(0.5, 0.45),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromScale(0.6, 0.45),
			Text = utf8.char(utf8.codepoint(hero.arabic, 1)),
			Font = UIKit.FONT_BLACK,
			TextColor3 = hero.color or UIKit.GOLD,
			ZIndex = 2,
			Parent = button,
		})
	end

	-- Dark gradient scrim behind name and XP bar
	local scrim = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.45),
		BackgroundColor3 = Color3.fromRGB(14, 11, 14),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = button,
	})
	create("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 0.35),
			NumberSequenceKeypoint.new(1, 0.06),
		}),
		Parent = scrim,
	})

	local levelBadge = makeHexBadge(button, 36, UDim2.new(1, -8, 0, 8), Vector2.new(1, 0), 15, 5)

	local currentTag = create("Frame", {
		Name = "CurrentTag",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(58, 22),
		BackgroundColor3 = PANEL_FILL,
		BackgroundTransparency = 0.12,
		Visible = false,
		ZIndex = 6,
		Parent = button,
	}, { UIKit.corner(6), UIKit.stroke(SADU_TEAL, 1.5, 0.1) })
	label({
		Size = UDim2.fromScale(1, 1),
		Text = "الحالي",
		TextScaled = false,
		TextSize = 12,
		TextColor3 = XP_COLOR_HI,
		ZIndex = 7,
		Parent = currentTag,
	})

	label({
		Name = "HeroName",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.new(1, -16, 0, 34),
		Text = hero.arabic,
		Font = UIKit.FONT_BLACK,
		TextScaled = false,
		TextSize = 27,
		TextColor3 = UIKit.INK,
		TextStrokeTransparency = 0.45,
		ZIndex = 6,
		Parent = button,
	})

	local xpTrack = create("Frame", {
		Name = "XPTrack",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(1, -28, 0, 5),
		BackgroundColor3 = XP_TRACK,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = button,
	}, { UIKit.corner(3) })
	local xpFill = create("Frame", {
		Name = "XPFill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = XP_COLOR,
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = xpTrack,
	}, { UIKit.corner(3) })

	local takenOverlay = create("Frame", {
		Name = "TakenOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(12, 8, 10),
		BackgroundTransparency = 0.3,
		Visible = false,
		ZIndex = 8,
		Parent = button,
	})
	label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(140, 38),
		Text = "مأخوذ",
		Font = UIKit.FONT_BLACK,
		TextScaled = false,
		TextSize = 34,
		TextColor3 = TAKEN_RED,
		TextStrokeColor3 = Color3.fromRGB(20, 8, 8),
		TextStrokeTransparency = 0.2,
		ZIndex = 9,
		Parent = takenOverlay,
	})

	local cardData = {
		wrapper = wrapper,
		scale = scale,
		glow = glow,
		button = button,
		stroke = stroke,
		portrait = portrait,
		levelBadge = levelBadge,
		currentTag = currentTag,
		xpFill = xpFill,
		takenOverlay = takenOverlay,
		hovered = false,
	}
	cards[hero.id] = cardData

	button.MouseEnter:Connect(function()
		cardData.hovered = true
		updateCardStates()
	end)
	button.MouseLeave:Connect(function()
		cardData.hovered = false
		updateCardStates()
	end)
	button.Activated:Connect(function()
		local now = os.clock()
		local isDouble = lastClickHero == hero.id and (now - lastClickTime) <= 0.35
		lastClickHero = hero.id
		lastClickTime = now
		selectHero(hero.id, false)
		if isDouble then
			confirmSelection()
		end
	end)
end

local function buildRosterGrid()
	local roster = create("Frame", {
		Name = "Roster",
		Position = UDim2.fromOffset(772, 116),
		Size = UDim2.fromOffset(1116, 928),
		BackgroundTransparency = 1,
		Parent = canvas,
	})

	for rowIndex, role in Heroes.Roles do
		local rowY = (rowIndex - 1) * 314
		if rowIndex > 1 then
			create("Frame", {
				Position = UDim2.fromOffset(0, rowY - 12),
				Size = UDim2.fromOffset(1116, 1),
				BackgroundColor3 = UIKit.GOLD,
				BackgroundTransparency = 0.55,
				BorderSizePixel = 0,
				Parent = roster,
			})
		end

		local row = create("Frame", {
			Name = role .. "Row",
			Position = UDim2.fromOffset(0, rowY),
			Size = UDim2.fromOffset(1116, 290),
			BackgroundTransparency = 1,
			Parent = roster,
		})

		local cardsHolder = create("Frame", {
			Name = "Cards",
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.fromOffset(852, 282),
			BackgroundTransparency = 1,
			Parent = row,
		})
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 16),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = cardsHolder,
		})

		local order = 1
		for _, hero in Heroes.list() do
			if hero.role == role then
				buildHeroCard(cardsHolder, hero, order)
				order += 1
			end
		end

		-- Role header & description column on the right
		local roleInfo = ROLE_INFO[role] or ROLE_INFO.Damage
		local roleCol = create("Frame", {
			Name = "RoleInfo",
			Position = UDim2.fromOffset(872, 8),
			Size = UDim2.fromOffset(244, 274),
			BackgroundTransparency = 1,
			Parent = row,
		})

		local roleHeader = create("Frame", {
			Size = UDim2.fromOffset(244, 60),
			BackgroundColor3 = PANEL_FILL,
			BackgroundTransparency = 0.12,
			Parent = roleCol,
		}, { UIKit.corner(10), UIKit.stroke(roleInfo.color, 1.5, 0.25) })
		label({
			Size = UDim2.fromScale(1, 1),
			Text = roleInfo.glyph .. "  " .. roleInfo.title,
			Font = UIKit.FONT_BLACK,
			TextScaled = false,
			TextSize = 34,
			TextColor3 = UIKit.INK,
			Parent = roleHeader,
		})

		label({
			Position = UDim2.fromOffset(0, 76),
			Size = UDim2.fromOffset(244, 152),
			Text = roleInfo.description,
			Font = Enum.Font.GothamMedium,
			TextScaled = false,
			TextSize = 21,
			TextWrapped = true,
			TextColor3 = CREAM_SOFT,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = roleCol,
		})

		makeSaduStrip(roleCol, 244, UDim2.fromOffset(0, 244), Vector2.new(0, 0), 7)
	end
end

local function build()
	gui = create("ScreenGui", {
		Name = "KafuHeroSelect",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})

	local backdrop = create("Frame", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(22, 16, 20),
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		Parent = gui,
	})
	create("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(64, 38, 42), Color3.fromRGB(14, 11, 16)),
		Rotation = 135,
		Parent = backdrop,
	})

	-- Warm Najdi sunset glow behind the left hero stage
	local spotlight = create("Frame", {
		Name = "SunsetGlow",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(0.52, 1),
		BackgroundColor3 = Color3.fromRGB(235, 165, 95),
		BackgroundTransparency = 0.84,
		BorderSizePixel = 0,
		Parent = backdrop,
	})
	create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.55, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = spotlight,
	})

	canvas = create("Frame", {
		Name = "Canvas",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(VIRTUAL_W, VIRTUAL_H),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local canvasScale = create("UIScale", { Parent = canvas })
	local function fitCanvas()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		canvasScale.Scale = math.min(vp.X / VIRTUAL_W, vp.Y / VIRTUAL_H)
	end
	fitCanvas()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitCanvas)

	buildHeader()
	buildLeftShowcase()
	buildRosterGrid()
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------

function HeroSelectUI.open()
	open = true
	lastClickHero = nil
	lastClickTime = 0
	refresh()
	gui.Enabled = true
	startStageLoop()
end

function HeroSelectUI.close(picked: boolean?)
	if not open then
		return
	end
	open = false
	gui.Enabled = false
	stopStageLoop()
	clearWorldModel()
	local hero = player:GetAttribute("Hero")
	if not picked and (hero == nil or hero == "") and HeroSelectUI.onCancel then
		HeroSelectUI.onCancel()
	end
end

function HeroSelectUI.isOpen(): boolean
	return open
end

function HeroSelectUI.start()
	build()
	-- Not opened here: the main menu opens it (العب -> تدريب)
	player:GetAttributeChangedSignal("Hero"):Connect(function()
		if open then
			updateCardStates()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not open or processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			HeroSelectUI.close()
		elseif input.KeyCode == Enum.KeyCode.Return then
			confirmSelection()
		end
	end)
	-- Keep "taken" overlays fresh while open
	task.spawn(function()
		while true do
			task.wait(1)
			if open then
				updateCardStates()
				if selectedHeroId then
					updateShowcase(selectedHeroId)
				end
			end
		end
	end)
end

return HeroSelectUI
