-- In-game HUD: crosshair, health, abilities, ult, ammo, control point status,
-- timers, hit markers, damage numbers and announcements.
-- Look: "Clean Pro" (Phase 4). Images come from UIAssets with drawn fallbacks.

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
local UIAssets = require(Shared.UIAssets)

local ClientState = require(script.Parent.ClientState)
local ScopeUI = require(script.Parent.ScopeUI)
local UIKit = require(script.Parent.UIKit)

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

-- Heroes with two forms (Sarim) show the form's own icon when it has one,
-- e.g. "ShieldMobility" while the shield is up.
local function iconSlot(heroId: string?, slot: string): string
	local mode = ClientState.mode()
	if mode and mode ~= "" then
		local hero = heroId and Heroes.get(heroId)
		local formSlot = mode .. slot
		if hero and hero.defaultMode ~= mode and UIAssets.icon(heroId, formSlot) then
			return formSlot
		end
	end
	return slot
end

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
	-- Siraj: "press RMB" when an ally is under the crosshair and the touch is ready
	refs.touchPrompt = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 26),
		Size = UDim2.fromOffset(120, 24),
		BackgroundColor3 = Color3.fromRGB(20, 16, 12),
		BackgroundTransparency = 0.25,
		Visible = false,
		Parent = gui,
	}, {
		corner(6),
		UIKit.stroke(Color3.fromRGB(255, 205, 110), 1.5, 0.1),
		label({
			Size = UDim2.fromScale(1, 1),
			TextScaled = false,
			TextSize = 16,
			Text = "اضغط RMB",
			TextColor3 = Color3.fromRGB(255, 225, 160),
		}),
	})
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

	refs.topBar = bar
	refs.timer = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 48),
		Size = UDim2.fromOffset(300, 22),
		Text = "",
		TextColor3 = SAND,
		Parent = bar,
	})
end

local HP_PER_SEGMENT = 250
local BAR_WIDTH = 340

-- Bottom left: portrait, hero name, segmented health with overshield, barrier.
local function buildHealth()
	local panel = create("Frame", {
		Name = "Health",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 28, 1, -28),
		Size = UDim2.fromOffset(96 + 14 + BAR_WIDTH, 96),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	refs.portrait = UIKit.portrait(panel, UDim2.fromOffset(96, 96), UDim2.fromOffset(0, 0), nil, 12)
	refs.portraitStroke = UIKit.stroke(UIKit.GOLD, 2, 0.2)
	refs.portraitStroke.Parent = refs.portrait

	local right = create("Frame", {
		Position = UDim2.fromOffset(110, 0),
		Size = UDim2.new(0, BAR_WIDTH, 1, 0),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	refs.heroName = UIKit.label({
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(0.6, 0, 0, 24),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UIKit.INK,
		Font = UIKit.FONT_BLACK,
		Parent = right,
	})
	refs.heroRole = UIKit.label({
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(0.6, 0, 0, 14),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UIKit.MUTED,
		Parent = right,
	})
	-- Big health number on the right, "/ max" smaller
	refs.healthText = UIKit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -54, 0, 10),
		Size = UDim2.fromOffset(110, 34),
		Text = "",
		Font = UIKit.FONT_BLACK,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = right,
	})
	refs.healthMax = UIKit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 22),
		Size = UDim2.fromOffset(52, 18),
		Text = "",
		TextColor3 = UIKit.MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = right,
	})

	local bar = create("Frame", {
		Name = "Bar",
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.fromOffset(BAR_WIDTH, 20),
		BackgroundColor3 = Color3.fromRGB(12, 11, 14),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = right,
	}, { UIKit.corner(4), UIKit.stroke(Color3.new(0, 0, 0), 1, 0.4) })
	-- Recent damage shows as a red chunk that drains after a moment
	refs.healthLag = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UIKit.LOW,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Parent = bar,
	})
	refs.healthFill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UIKit.HEALTH,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = bar,
	}, {
		create("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 196, 190)),
		}),
	})
	refs.overshieldFill = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = UIKit.OVERSHIELD,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = bar,
	})
	refs.ticks = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = bar })
	refs.healthBar = bar

	-- Barrier (tanks): thinner blue bar under the health
	local shieldBack = create("Frame", {
		Position = UDim2.fromOffset(0, 76),
		Size = UDim2.fromOffset(BAR_WIDTH * 0.7, 10),
		BackgroundColor3 = Color3.fromRGB(12, 11, 14),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Visible = false,
		Parent = right,
	}, { UIKit.corner(3) })
	refs.shieldBack = shieldBack
	refs.shieldFill = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UIKit.BARRIER,
		BorderSizePixel = 0,
		Parent = shieldBack,
	}, { UIKit.corner(3) })
	refs.shieldText = UIKit.label({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, 8, 0.5, 0),
		Size = UDim2.fromOffset(100, 14),
		Text = "",
		TextColor3 = UIKit.BARRIER,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = shieldBack,
	})
end

-- Thin dark lines every 25 HP (Overwatch-style segments)
local function rebuildTicks(total: number)
	if refs.tickTotal == total then
		return
	end
	refs.tickTotal = total
	refs.ticks:ClearAllChildren()
	local count = math.floor((total - 1) / HP_PER_SEGMENT)
	if count > 60 then
		return
	end
	for i = 1, count do
		create("Frame", {
			Position = UDim2.new(i * HP_PER_SEGMENT / total, -1, 0, 0),
			Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = Color3.fromRGB(12, 11, 14),
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = refs.ticks,
		})
	end
end

local SLOT_SIZE = 72

-- Bottom right: ability tiles with icons, cooldown wipe and key chips; hex ultimate.
local function buildAbilities()
	local panel = create("Frame", {
		Name = "Abilities",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -28, 1, -28),
		Size = UDim2.fromOffset(3 * (SLOT_SIZE + 14) + 140, 140),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, 14),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = panel,
	})
	refs.slots = {}
	for index, slot in { "Secondary", "Mobility", "Ability" } do
		local cell = create("Frame", {
			Name = slot,
			LayoutOrder = index,
			Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE + 30),
			BackgroundTransparency = 1,
			Parent = panel,
		})
		local box = create("Frame", {
			Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE),
			BackgroundColor3 = UIKit.SLATE,
			BackgroundTransparency = 0.12,
			BorderSizePixel = 0,
			ClipsDescendants = false,
			Parent = cell,
		}, { UIKit.corner(10) })
		local stroke = UIKit.stroke(UIKit.GOLD, 2, 0.35)
		stroke.Parent = box
		local icon = UIKit.icon(box, UDim2.fromScale(0.82, 0.82))
		-- Cooldown: dark cover that shrinks toward the bottom
		local clip = create("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 4,
			Parent = box,
		}, { UIKit.corner(10) })
		local overlay = create("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromScale(1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = clip,
		})
		local cooldown = UIKit.label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.48),
			Size = UDim2.fromOffset(56, 30),
			Text = "",
			Font = UIKit.FONT_BLACK,
			TextColor3 = UIKit.WHITE,
			TextStrokeTransparency = 0.4,
			ZIndex = 5,
			Parent = box,
		})
		-- Charge pips (e.g. Barq's two dashes)
		local pips = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, -10),
			Size = UDim2.fromOffset(SLOT_SIZE, 6),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Parent = box,
		}, {
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 4),
			}),
		})
		UIKit.keyChip(Heroes.SlotKeys[slot], box, UDim2.new(0.5, 0, 1, 0))
		local name = UIKit.label({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, SLOT_SIZE + 14),
			Size = UDim2.fromOffset(SLOT_SIZE + 24, 14),
			Text = "",
			TextColor3 = UIKit.MUTED,
			Parent = cell,
		})
		refs.slots[slot] = {
			cell = cell,
			box = box,
			stroke = stroke,
			icon = icon,
			overlay = overlay,
			cooldown = cooldown,
			pips = pips,
			name = name,
			wasBlocked = false,
		}
	end

	-- Ultimate: hex frame that fills from the bottom, icon lights up when ready
	local ultCell = create("Frame", {
		Name = "Ultimate",
		LayoutOrder = 10,
		Size = UDim2.fromOffset(126, 140),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local hex = create("Frame", {
		Size = UDim2.fromOffset(126, 126),
		BackgroundTransparency = 1,
		Parent = ultCell,
	})
	refs.ultScale = create("UIScale", { Parent = hex })
	local hexBase = create("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ImageColor3 = Color3.fromRGB(120, 112, 104),
		ImageTransparency = 0.45,
		ZIndex = 2,
		Parent = hex,
	})
	local hasHex = UIAssets.apply(hexBase, UIAssets.Frames.UltHex)
	local fillClip = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 3,
		Parent = hex,
	})
	local hexFill = create("ImageLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(126, 126),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = fillClip,
	})
	UIAssets.apply(hexFill, UIAssets.Frames.UltHex)
	if not hasHex then
		-- Drawn fallback: a diamond outline with a rising fill
		for _, image in { hexBase, hexFill } do
			local diamond = create("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.66, 0.66),
				Rotation = 45,
				BackgroundTransparency = 1,
				Parent = image,
			}, { UIKit.corner(10) })
			UIKit.stroke(if image == hexFill then UIKit.GOLD_HOT else UIKit.EDGE, 4).Parent = diamond
		end
	end
	refs.ultIcon = UIKit.icon(hex, UDim2.fromScale(0.5, 0.5))
	refs.ultIcon.ZIndex = 4
	refs.ultText = UIKit.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(70, 30),
		Text = "0%",
		Font = UIKit.FONT_BLACK,
		TextStrokeTransparency = 0.3,
		ZIndex = 5,
		Parent = hex,
	})
	refs.ultReady = UIKit.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(90, 18),
		Text = "جاهز",
		TextColor3 = UIKit.GOLD_HOT,
		TextStrokeTransparency = 0.4,
		Visible = false,
		ZIndex = 5,
		Parent = hex,
	})
	refs.ultKey = UIKit.keyChip("Q", ultCell, UDim2.new(0.5, 0, 0, 122))
	refs.hexBase = hexBase
	refs.hexFill = hexFill
	refs.ultFillClip = fillClip

	-- Primary weapon + ammo, above the ability row
	local primary = create("Frame", {
		Name = "Primary",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -28, 1, -206),
		Size = UDim2.fromOffset(260, 48),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	refs.primaryIcon = UIKit.icon(primary, UDim2.fromOffset(44, 44), UDim2.new(1, 0, 0.5, 0), Vector2.new(1, 0.5))
	refs.ammo = UIKit.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -54, 0.5, 0),
		Size = UDim2.fromOffset(150, 36),
		Text = "",
		Font = UIKit.FONT_BLACK,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = primary,
	})
	refs.primaryName = UIKit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 1, 2),
		Size = UDim2.fromOffset(260, 14),
		Text = "",
		TextColor3 = UIKit.MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = primary,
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

	-- Small elimination notice under the crosshair (replaces the old big popup)
	refs.elim = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 58),
		Size = UDim2.fromOffset(360, 26),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	refs.elimScale = create("UIScale", { Parent = refs.elim })
	refs.elimText = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		TextScaled = false,
		TextSize = 20,
		Text = "",
		TextColor3 = WHITE,
		TextStrokeTransparency = 0.4,
		Parent = refs.elim,
	})
	-- Multi-kill tag to the left of the line (kept out of the Arabic text so it reads right)
	refs.elimMulti = label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -6, 0.5, 0),
		Size = UDim2.fromOffset(40, 24),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(60, 44, 18),
		Text = "",
		TextColor3 = UIKit.GOLD_HOT,
		TextStrokeTransparency = 1,
		Visible = false,
		Parent = refs.elimText,
	})
	corner(5).Parent = refs.elimMulti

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
	local poison = data.kind == "poison"
	local color = if data.killed then Color3.fromRGB(255, 70, 70)
		elseif crit then Color3.fromRGB(255, 200, 40)
		elseif data.kind == "head" then Color3.fromRGB(255, 220, 80)
		elseif poison then Color3.fromRGB(130, 235, 100)
		else WHITE
	-- Poison ticks only show their small numbers, not the crosshair marker
	if not poison then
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
	end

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
			Size = if crit then UDim2.fromOffset(130, 50) elseif poison then UDim2.fromOffset(60, 24) else UDim2.fromOffset(90, 34),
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
	-- Training: no teams, scores or timer
	refs.topBar.Visible = phase ~= "Training"
	if phase == "Training" then
		refs.banner.Text = ""
		return
	end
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

local function updatePips(ui, charges: number?, max: number?)
	local count = if charges and max and max > 1 then max else 0
	local pips = ui.pips:GetChildren()
	local existing = 0
	for _, pip in pips do
		if pip:IsA("Frame") then
			existing += 1
		end
	end
	if existing ~= count then
		for _, pip in pips do
			if pip:IsA("Frame") then
				pip:Destroy()
			end
		end
		for i = 1, count do
			create("Frame", {
				Name = "Pip" .. i,
				LayoutOrder = i,
				Size = UDim2.fromOffset(14, 5),
				BorderSizePixel = 0,
				ZIndex = 6,
				Parent = ui.pips,
			}, { corner(2) })
		end
	end
	for i = 1, count do
		local pip = ui.pips:FindFirstChild("Pip" .. i)
		if pip then
			pip.BackgroundColor3 = if i <= (charges or 0) then UIKit.GOLD_HOT else Color3.fromRGB(60, 56, 54)
		end
	end
end

local function updatePlayer(t: number, dt: number)
	local hero = ClientState.hero()
	local heroId = player:GetAttribute("Hero")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local alive = humanoid ~= nil and humanoid.Health > 0

	refs.crosshair.Visible = alive and hero ~= nil and not ScopeUI.isScoped()
	local touch = hero and hero.abilities.Secondary
	refs.touchPrompt.Visible = alive
		and touch ~= nil
		and touch.type == "Touch"
		and ClientState.touchTarget ~= nil
		and ClientState.isReady("Secondary", touch)

	UIKit.setPortrait(refs.portrait, heroId)
	refs.portraitStroke.Color = UIKit.teamColor(player.Team and player.Team.Name)
	if hero then
		refs.heroName.Text = hero.arabic .. "  " .. string.upper(hero.name)
		refs.heroRole.Text = Heroes.RoleNames[hero.role] or ""
	else
		refs.heroName.Text = ""
		refs.heroRole.Text = ""
	end

	if humanoid then
		local max = math.max(1, humanoid.MaxHealth)
		local health = math.max(0, humanoid.Health)
		local overshield = 0
		if character and (character:GetAttribute("OvershieldUntil") or 0) > t then
			overshield = character:GetAttribute("Overshield") or 0
		end
		-- With overshield the bar holds health + overshield, so nothing gets cut off
		local total = math.max(max, health + overshield)
		local healthScale = health / total
		refs.healthFill.Size = UDim2.fromScale(healthScale, 1)
		refs.overshieldFill.Position = UDim2.fromScale(healthScale, 0)
		refs.overshieldFill.Size = UDim2.fromScale(overshield / total, 1)
		rebuildTicks(math.floor(total + 0.5))

		-- Red chunk drains toward the current health after a short pause
		local lag = refs.lagValue or healthScale
		if healthScale >= lag then
			lag = healthScale
			refs.lagHoldUntil = t + 0.45
		elseif t > (refs.lagHoldUntil or 0) then
			lag = math.max(healthScale, lag - dt * 0.9)
		end
		refs.lagValue = lag
		refs.healthLag.Size = UDim2.fromScale(lag, 1)

		local low = health / max < 0.35
		refs.healthFill.BackgroundColor3 = if low then UIKit.LOW else UIKit.HEALTH
		refs.healthText.Text = tostring(math.ceil(health + overshield))
		refs.healthText.TextColor3 = if low
			then UIKit.LOW:Lerp(UIKit.WHITE, (math.sin(os.clock() * 8) + 1) * 0.25)
			elseif overshield > 0 then UIKit.OVERSHIELD
			else UIKit.INK
		refs.healthMax.Text = "/ " .. math.floor(max)
	end

	-- Barrier
	local shieldMax = player:GetAttribute("ShieldMax") or -1
	refs.shieldBack.Visible = shieldMax > 0 and hero ~= nil
	if shieldMax > 0 then
		local shield = math.max(0, player:GetAttribute("ShieldHealth") or 0)
		refs.shieldFill.Size = UDim2.fromScale(shield / shieldMax, 1)
		refs.shieldText.Text = "الدرع " .. math.floor(shield)
		refs.shieldFill.BackgroundTransparency = if player:GetAttribute("ShieldUp") then 0 else 0.45
	end

	-- Abilities
	for slot, ui in refs.slots do
		local def = ClientState.ability(slot)
		ui.cell.Visible = def ~= nil
		if def then
			UIKit.setIcon(ui.icon, heroId, iconSlot(heroId, slot))
			ui.name.Text = def.arabic or def.name
			local remaining = ClientState.readyAt(slot) - t
			local charges = ClientState.charges(slot, def)
			-- Something from this slot is still out (Sakhr's wall, Raad's brace):
			-- the button is live again for the second press
			local recast = ClientState.canRecast(slot)
			local blocked = not recast and (if charges then charges <= 0 else remaining > 0.05)
			local cooling = not recast and remaining > 0.05
			local total = math.max(def.cooldown or 1, 0.1)
			ui.overlay.Size = UDim2.fromScale(1, if blocked then math.clamp(remaining / total, 0, 1) else 0)
			ui.cooldown.Text = if cooling and (blocked or charges ~= nil)
				then (if remaining < 10 then string.format("%.1f", remaining) else tostring(math.ceil(remaining)))
				else ""
			ui.icon.ImageColor3 = if blocked then Color3.fromRGB(120, 114, 108) else UIKit.WHITE
			ui.icon.ImageTransparency = if blocked then 0.35 else 0
			updatePips(ui, charges, def.charges)
			if ui.wasBlocked and not blocked then
				-- Ready again: quick bright flash on the border
				ui.stroke.Color = UIKit.WHITE
				ui.stroke.Transparency = 0
				ui.stroke.Thickness = 4
				TweenService:Create(ui.stroke, TweenInfo.new(0.35), { Color = UIKit.GOLD, Transparency = 0.35, Thickness = 2 }):Play()
			elseif blocked then
				ui.stroke.Color = UIKit.EDGE
				ui.stroke.Transparency = 0.2
			end
			if recast then
				local glow = (math.sin(os.clock() * 6) + 1) * 0.5
				ui.stroke.Color = UIKit.GOLD_HOT
				ui.stroke.Transparency = 0.05 + glow * 0.35
				ui.stroke.Thickness = 3
				ui.wasRecast = true
			elseif ui.wasRecast then
				ui.wasRecast = false
				ui.stroke.Thickness = 2
			end
			ui.wasBlocked = blocked
		end
	end

	-- Ultimate
	local ult = player:GetAttribute("Ult") or 0
	local ready = ult >= 100 and hero ~= nil
	if ready and (refs.lastUlt or 0) < 100 then
		Sounds.play("UltReady")
		refs.ultGlowStroke.Transparency = 0.1
		TweenService:Create(refs.ultGlowStroke, TweenInfo.new(1.2), { Transparency = 1 }):Play()
		refs.ultScale.Scale = 1.25
		TweenService:Create(refs.ultScale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	refs.lastUlt = ult
	refs.ultFillClip.Size = UDim2.fromScale(1, math.clamp(ult / 100, 0, 1))
	UIKit.setIcon(refs.ultIcon, heroId, "Ultimate")
	refs.ultText.Visible = not ready
	refs.ultText.Text = math.floor(ult) .. "%"
	refs.ultReady.Visible = ready
	refs.ultIcon.ImageTransparency = if ready then 0 else 0.72
	refs.ultIcon.ImageColor3 = if ready then UIKit.WHITE else Color3.fromRGB(150, 140, 130)
	local pulse = (math.sin(os.clock() * 5) + 1) * 0.5
	refs.hexFill.ImageColor3 = if ready then UIKit.GOLD_HOT:Lerp(UIKit.WHITE, pulse * 0.5) else UIKit.GOLD
	refs.ultKey.UIStroke.Color = if ready then UIKit.GOLD_HOT else UIKit.EDGE

	-- Primary + ammo
	local primary = ClientState.ability("Primary")
	UIKit.setIcon(refs.primaryIcon, heroId, iconSlot(heroId, "Primary"))
	refs.primaryIcon.Visible = primary ~= nil
	refs.primaryName.Text = if primary then "LMB · " .. (primary.arabic or primary.name) else ""
	local maxAmmo = player:GetAttribute("MaxAmmo") or -1
	if maxAmmo > 0 then
		local ammo = player:GetAttribute("Ammo") or 0
		refs.ammo.RichText = true
		refs.ammo.Text = if player:GetAttribute("Reloading")
			then "يعبّي..."
			else string.format('%d<font size="18" color="#AAA096"> / %d</font>', ammo, maxAmmo)
		refs.ammo.TextScaled = false
		refs.ammo.TextSize = 32
		refs.ammo.TextColor3 = if ammo <= maxAmmo * 0.25 then UIKit.LOW else UIKit.INK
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
	-- Our own health bar replaces Roblox's
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)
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
		local multi = data.multi or 1
		refs.elimText.Text = "قضيت على " .. tostring(data.victim or "")
		refs.elimMulti.Visible = multi >= 2
		refs.elimMulti.Text = "×" .. multi
		refs.elimMulti.TextTransparency = 0
		refs.elimMulti.BackgroundTransparency = 0
		refs.elim.Visible = true
		refs.elimText.TextTransparency = 0
		refs.elimText.TextStrokeTransparency = 0.4
		refs.elimScale.Scale = 1.3
		TweenService:Create(refs.elimScale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local token = (refs.elim:GetAttribute("Token") or 0) + 1
		refs.elim:SetAttribute("Token", token)
		task.delay(1.6, function()
			if refs.elim:GetAttribute("Token") == token then
				TweenService:Create(refs.elimText, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				TweenService:Create(refs.elimMulti, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			end
		end)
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

	RunService.RenderStepped:Connect(function(dt)
		local t = ClientState.now()
		updatePlayer(t, dt)
		updateMatch(t)
	end)
end

function HUD.teamDisplay(name)
	return teamDisplay(name)
end

return HUD
