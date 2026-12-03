-- Shared look for the Phase 4 HUD ("Clean Pro"): colors, small builders,
-- ability icon tiles and hero portraits with drawn fallbacks when an image
-- is not uploaded yet (see src/shared/UIAssets.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local UIAssets = require(Shared.UIAssets)

local UIKit = {}

UIKit.FONT = Enum.Font.GothamBold
UIKit.FONT_BLACK = Enum.Font.GothamBlack
UIKit.WHITE = Color3.new(1, 1, 1)
UIKit.INK = Color3.fromRGB(244, 235, 221) -- cream text
UIKit.MUTED = Color3.fromRGB(170, 160, 150)
UIKit.SLATE = Color3.fromRGB(28, 26, 31) -- tile / panel fill
UIKit.EDGE = Color3.fromRGB(80, 74, 70) -- idle border
UIKit.GOLD = Color3.fromRGB(240, 200, 140) -- warm gold accent
UIKit.GOLD_HOT = Color3.fromRGB(255, 214, 102)
UIKit.HEALTH = Color3.fromRGB(240, 240, 236)
UIKit.LOW = Color3.fromRGB(255, 86, 74)
UIKit.ENEMY = Color3.fromRGB(235, 64, 52)
UIKit.OVERSHIELD = Color3.fromRGB(255, 200, 70)
UIKit.BARRIER = Color3.fromRGB(110, 190, 255)
-- HUD v2 (Phase 4b)
UIKit.SHIELD = Color3.fromRGB(140, 220, 255) -- pale-blue shield layer at the end of a bar
UIKit.ALLY = Color3.fromRGB(64, 222, 206) -- turquoise ally bars
UIKit.TRAIL = Color3.fromRGB(255, 70, 70) -- recent damage
UIKit.CRIT = Color3.fromRGB(255, 206, 60)
UIKit.POISON = Color3.fromRGB(196, 116, 255)
UIKit.HEAL = Color3.fromRGB(120, 250, 80)
UIKit.OUTLINE = Color3.fromRGB(16, 10, 8)

function UIKit.create(className: string, props, children)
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
local create = UIKit.create

function UIKit.label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or UIKit.FONT
	props.TextColor3 = props.TextColor3 or UIKit.INK
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.7
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	return create("TextLabel", props)
end

function UIKit.corner(radius: number)
	return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function UIKit.stroke(color: Color3, thickness: number, transparency: number?)
	return create("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Dark glass panel with a thin warm edge.
function UIKit.panel(props)
	props.BackgroundColor3 = props.BackgroundColor3 or UIKit.SLATE
	props.BackgroundTransparency = props.BackgroundTransparency or 0.2
	props.BorderSizePixel = 0
	local frame = create("Frame", props, { UIKit.corner(props.Radius or 8) })
	return frame
end

function UIKit.teamColor(name: string?): Color3
	local info = Config.getTeam(name)
	return if info then info.color else Color3.fromRGB(200, 200, 200)
end

-- A thin Sadu-style band of small gold triangles (the Najdi accent under panels).
function UIKit.saduStrip(parent: Instance, position: UDim2, width: number, anchor: Vector2?)
	local holder = create("Frame", {
		Name = "Sadu",
		AnchorPoint = anchor or Vector2.zero,
		Position = position,
		Size = UDim2.fromOffset(width, 9),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = parent,
	})
	create("Frame", {
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = UIKit.GOLD,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = holder,
	})
	UIKit.label({
		Size = UDim2.new(1, 0, 1, -1),
		Text = string.rep("▲", math.ceil(width / 9)),
		TextScaled = false,
		TextSize = 9,
		TextColor3 = UIKit.GOLD,
		TextTransparency = 0.25,
		TextStrokeTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.None,
		Parent = holder,
	})
	return holder
end

-- Key hint chip ("RMB", "SHIFT", "E", "Q").
function UIKit.keyChip(text: string, parent: Instance, position: UDim2, anchor: Vector2?)
	local width = 16 + #text * 8
	local chip = create("Frame", {
		Name = "Key",
		AnchorPoint = anchor or Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(width, 20),
		BackgroundColor3 = Color3.fromRGB(14, 13, 16),
		BackgroundTransparency = 0.05,
		ZIndex = 6,
		Parent = parent,
	}, { UIKit.corner(5), UIKit.stroke(UIKit.EDGE, 1) })
	UIKit.label({
		Size = UDim2.fromScale(1, 1),
		Text = string.upper(text),
		TextColor3 = UIKit.INK,
		TextScaled = false,
		TextSize = 12,
		TextStrokeTransparency = 1,
		ZIndex = 7,
		Parent = chip,
	})
	return chip
end

-- Short glyph used when an ability icon image is missing.
local FALLBACK_GLYPH = {
	Primary = "●",
	Secondary = "◆",
	Mobility = "»",
	Ability = "✦",
	Ultimate = "★",
	ShieldPrimary = "◆",
	ShieldMobility = "»",
	ShieldAbility = "✦",
}

-- An ImageLabel showing an ability icon, or a text glyph if there is no image.
-- Returns the ImageLabel; call UIKit.setIcon to change it later.
function UIKit.icon(parent: Instance, size: UDim2, position: UDim2?, anchor: Vector2?)
	local image = create("ImageLabel", {
		Name = "Icon",
		AnchorPoint = anchor or Vector2.new(0.5, 0.5),
		Position = position or UDim2.fromScale(0.5, 0.5),
		Size = size,
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 3,
		Parent = parent,
	})
	UIKit.label({
		Name = "Glyph",
		Size = UDim2.fromScale(0.7, 0.7),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Text = "",
		TextColor3 = UIKit.GOLD,
		ZIndex = 3,
		Parent = image,
	})
	return image
end

function UIKit.setIcon(image: ImageLabel, heroId: string?, slot: string)
	if image:GetAttribute("Key") == (heroId or "") .. slot then
		return
	end
	image:SetAttribute("Key", (heroId or "") .. slot)
	local ok = UIAssets.apply(image, UIAssets.icon(heroId, slot))
	local glyph = image:FindFirstChild("Glyph")
	if glyph then
		glyph.Text = if ok then "" else (FALLBACK_GLYPH[slot] or "●")
	end
end

-- Square hero portrait with rounded corners; falls back to the hero's
-- first Arabic letter on the hero color.
function UIKit.portrait(parent: Instance, size: UDim2, position: UDim2?, anchor: Vector2?, radius: number?)
	local holder = create("Frame", {
		Name = "Portrait",
		AnchorPoint = anchor or Vector2.new(0, 0),
		Position = position or UDim2.new(),
		Size = size,
		BackgroundColor3 = UIKit.SLATE,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = parent,
	}, { UIKit.corner(radius or 8) })
	local image = create("ImageLabel", {
		Name = "Image",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = holder,
	}, { UIKit.corner(radius or 8) })
	UIKit.label({
		Name = "Letter",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.7),
		Text = "",
		Font = UIKit.FONT_BLACK,
		ZIndex = 3,
		Parent = holder,
	})
	return holder
end

function UIKit.setPortrait(holder: Frame, heroId: string?)
	if holder:GetAttribute("Hero") == (heroId or "") then
		return
	end
	holder:SetAttribute("Hero", heroId or "")
	local image = holder:FindFirstChild("Image")
	local letter = holder:FindFirstChild("Letter")
	local ok = UIAssets.apply(image, UIAssets.portrait(heroId))
	local hero = Heroes.get(heroId)
	if letter then
		letter.Text = if ok then "" elseif hero then utf8.char(utf8.codepoint(hero.arabic, 1)) else "?"
	end
	holder.BackgroundColor3 = if ok then UIKit.SLATE elseif hero and hero.color then hero.color:Lerp(UIKit.SLATE, 0.45) else UIKit.SLATE
end

return UIKit
