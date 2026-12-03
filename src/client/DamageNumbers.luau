-- Floating combat numbers (Phase 4b HUD v2, assets/ui/references/v2/hud_B.png).
-- Numbers stack neatly over each target: the newest pops in at the bottom and pushes
-- the older ones up. White = normal hit, big gold with a small burst = crit / headshot,
-- small purple = poison ticks (their own column), green "+" = heals. Very fast ticks of
-- the same kind on the same target merge into one growing number so the screen never
-- floods (Raad's minigun, Hassad's poison, Najma's beam).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UIKit = require(script.Parent.UIKit)

local create = UIKit.create

local DamageNumbers = {}

local player = Players.LocalPlayer
local playerGui

local FACE = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

-- kind -> look and timing. merge: seconds since the last tick in which a new tick of the
-- same kind adds to the same number.
local STYLE = {
	damage = { size = 30, color = UIKit.WHITE, life = 0.85, merge = 0.25, pop = 1.5 },
	head = { size = 42, color = UIKit.CRIT, life = 1.15, merge = 0, pop = 2.0, burst = true },
	crit = { size = 42, color = UIKit.CRIT, life = 1.15, merge = 0, pop = 2.0, burst = true },
	poison = { size = 20, color = UIKit.POISON, life = 0.75, merge = 0.2, pop = 1.35, column = "side" },
	heal = { size = 30, color = UIKit.HEAL, life = 0.95, merge = 0.3, pop = 1.4, plus = true },
}
local MAX_MAIN = 4 -- numbers kept in the main column at once
local MAX_SIDE = 3

local stacks = {} -- [key] = stack

local function textOf(style, amount: number): string
	return (if style.plus then "+" else "-") .. tostring(math.floor(amount + 0.5))
end

-- A small star burst behind a crit number: thin rays that shoot out and fade.
local function burst(parent: Instance, color: Color3)
	local holder = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		ZIndex = 1,
		Parent = parent,
	})
	for i = 0, 9 do
		local long = i % 2 == 0
		local ray = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(if long then 4 else 3, 8),
			Rotation = i * 36 + 8,
			BackgroundColor3 = if long then color else UIKit.WHITE,
			BorderSizePixel = 0,
			ZIndex = 1,
			Parent = holder,
		}, { UIKit.corner(2) })
		local length = if long then 66 else 46
		TweenService:Create(ray, TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(if long then 4 else 3, length),
			BackgroundTransparency = 1,
		}):Play()
	end
	-- a soft flash disc
	local disc = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = holder,
	}, { UIKit.corner(40) })
	TweenService:Create(disc, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(70, 70),
		BackgroundTransparency = 1,
	}):Play()
	task.delay(0.4, function()
		holder:Destroy()
	end)
end

local function newEntry(stack, style, amount: number)
	local height = style.size + 6
	local holder = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(if style.column == "side" then 0.78 else 0.5, 0, 1, 0),
		Size = UDim2.fromOffset(if style.column == "side" then 90 else 180, height),
		BackgroundTransparency = 1,
		Parent = stack.board,
	})
	local scale = create("UIScale", { Scale = style.pop, Parent = holder })
	local function text(offset: Vector2, color: Color3, transparency: number, z: number)
		local l = create("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, offset.X, 0.5, offset.Y),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = FACE,
			TextSize = style.size,
			TextColor3 = color,
			TextTransparency = transparency,
			Text = textOf(style, amount),
			ZIndex = z,
			Parent = holder,
		})
		return l
	end
	-- drop shadow, then the number with a dark outline
	local shadow = text(Vector2.new(2, 3), Color3.new(0, 0, 0), 0.45, 2)
	local label = text(Vector2.zero, style.color, 0, 3)
	local stroke = create("UIStroke", {
		Color = UIKit.OUTLINE,
		Thickness = if style.size >= 40 then 3 else 2.2,
		Transparency = 0.05,
		Parent = label,
	})
	if style.burst then
		burst(holder, style.color)
	end
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local now = os.clock()
	return {
		style = style,
		amount = amount,
		holder = holder,
		scale = scale,
		label = label,
		shadow = shadow,
		stroke = stroke,
		height = height,
		born = now,
		lastTick = now,
		dieAt = now + style.life,
		fading = false,
	}
end

local function layout(list, gap: number)
	-- newest at the bottom, older ones above it
	local y = 0
	for i = #list, 1, -1 do
		local entry = list[i]
		local target = UDim2.new(entry.holder.Position.X.Scale, 0, 1, -y)
		if entry.y ~= y then
			entry.y = y
			TweenService:Create(entry.holder, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = target }):Play()
		end
		y += entry.height * (if entry.fading then 0.8 else 1) + gap
	end
end

local function fade(entry)
	if entry.fading then
		return
	end
	entry.fading = true
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(entry.label, info, { TextTransparency = 1 }):Play()
	TweenService:Create(entry.shadow, info, { TextTransparency = 1 }):Play()
	TweenService:Create(entry.stroke, info, { Transparency = 1 }):Play()
	TweenService:Create(entry.scale, info, { Scale = 0.85 }):Play()
	task.delay(0.26, function()
		entry.holder:Destroy()
		entry.dead = true
	end)
end

local function getStack(key, adornee: BasePart, offset: Vector3)
	local stack = stacks[key]
	if stack and (stack.board.Parent == nil or stack.board.Adornee ~= adornee) then
		stack.board:Destroy()
		stack = nil
	end
	if not stack then
		local board = create("BillboardGui", {
			Name = "KafuNumbers",
			Adornee = adornee,
			Size = UDim2.fromOffset(260, 230),
			SizeOffset = Vector2.new(0, 0.5), -- the bottom edge sits on the anchor point
			StudsOffsetWorldSpace = offset,
			AlwaysOnTop = true,
			LightInfluence = 0,
			ResetOnSpawn = false,
			MaxDistance = 400,
			Parent = playerGui,
		})
		stack = { board = board, main = {}, side = {}, adornee = adornee }
		stacks[key] = stack
	end
	stack.lastUsed = os.clock()
	return stack
end

-- data = { amount, kind = "damage"|"head"|"crit"|"poison"|"heal", target = Model?, position = Vector3? }
function DamageNumbers.show(data)
	if not playerGui or not data.amount or data.amount < 1 then
		return
	end
	local style = STYLE[data.kind] or STYLE.damage
	local target = data.target
	local key, adornee
	local offset = Vector3.new(0, 3.1, 0)
	if typeof(target) == "Instance" and target.Parent then
		adornee = target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
		key = target
		if adornee and adornee.Name ~= "Head" then
			offset = Vector3.new(0, 4.2, 0)
		end
	end
	if not adornee then
		if not data.position then
			return
		end
		-- no unit to follow: a still anchor at the hit point
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Transparency = 1
		anchor.Size = Vector3.one * 0.2
		anchor.CFrame = CFrame.new(data.position)
		anchor.Parent = Workspace
		task.delay(2, function()
			anchor:Destroy()
		end)
		adornee, key, offset = anchor, anchor, Vector3.new(0, 0.5, 0)
	end

	local stack = getStack(key, adornee, offset)
	local column = if style.column == "side" then stack.side else stack.main
	local now = os.clock()

	-- merge a very fast tick into the newest number of the same kind
	local last = column[#column]
	if style.merge > 0 and last and not last.fading and last.style == style and now - last.lastTick <= style.merge then
		last.amount += data.amount
		last.label.Text = textOf(style, last.amount)
		last.shadow.Text = last.label.Text
		last.lastTick = now
		last.dieAt = math.max(last.dieAt, now + style.life * 0.7)
		last.scale.Scale = 1.18
		TweenService:Create(last.scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		return
	end

	table.insert(column, newEntry(stack, style, data.amount))
	local max = if column == stack.side then MAX_SIDE else MAX_MAIN
	local live = 0
	for i = #column, 1, -1 do
		if not column[i].fading then
			live += 1
			if live > max then
				fade(column[i])
			end
		end
	end
	layout(column, 3)
end

local function step()
	local now = os.clock()
	for key, stack in stacks do
		for _, column in { stack.main, stack.side } do
			local changed = false
			for i = #column, 1, -1 do
				local entry = column[i]
				if entry.dead then
					table.remove(column, i)
					changed = true
				elseif not entry.fading and now >= entry.dieAt then
					fade(entry)
					changed = true
				end
			end
			if changed then
				layout(column, 3)
			end
		end
		-- drop stacks of units that are gone, or idle ones
		local adornee = stack.adornee
		local gone = adornee == nil or adornee.Parent == nil
		if (gone or now - (stack.lastUsed or 0) > 3) and #stack.main == 0 and #stack.side == 0 then
			stack.board:Destroy()
			stacks[key] = nil
		elseif gone then
			stack.board.Enabled = false
		end
	end
end

function DamageNumbers.start()
	playerGui = player:WaitForChild("PlayerGui")
	RunService.RenderStepped:Connect(step)
end

return DamageNumbers
