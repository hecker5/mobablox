-- Health bars above heads. Enemies: red, only in combat range and in line of
-- sight. Allies: team color, a little farther and through walls.
-- Replaces Roblox's default name/health display.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SegmentBar = require(script.Parent.SegmentBar)
local UIKit = require(script.Parent.UIKit)

local Nameplates = {}

local player = Players.LocalPlayer

local ENEMY_RANGE = 70
local ALLY_RANGE = 120
local BAR_WIDTH = 124
local LOS_INTERVAL = 0.1
local MAX_MARKS = 4
local MARK_COLOR = Color3.fromRGB(255, 205, 100)

local create = UIKit.create
local plates = {} -- [model] = refs
local playerGui
local losTimer = 0

local function teamOf(model: Model): string?
	local owner = Players:GetPlayerFromCharacter(model)
	if owner then
		return owner.Team and owner.Team.Name
	end
	return model:GetAttribute("KafuTeam")
end

local function units()
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			table.insert(list, other.Character)
		end
	end
	local dummies = Workspace:FindFirstChild("KafuDummies")
	if dummies then
		for _, dummy in dummies:GetChildren() do
			if dummy:IsA("Model") then -- targets (NoPlate) only get mark diamonds
				table.insert(list, dummy)
			end
		end
	end
	return list
end

-- Overhead bars use 6-10 chips: 250, 500 or 1000 health per chip
local function plateStep(total: number): number
	for _, step in { 250, 500, 1000 } do
		if total / step <= 10 then
			return step
		end
	end
	return 2000
end

local function buildPlate(model: Model, head: BasePart)
	-- Straight under PlayerGui with ResetOnSpawn off (a Folder there is cleared on respawn)
	local billboard = create("BillboardGui", {
		Name = "KafuPlate",
		Adornee = head,
		Size = UDim2.fromOffset(BAR_WIDTH + 8, 34),
		StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = playerGui,
	})
	local name = UIKit.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 60, 0, 16),
		Text = "",
		Font = UIKit.FONT_BLACK,
		TextStrokeColor3 = UIKit.OUTLINE,
		TextStrokeTransparency = 0.25,
		Parent = billboard,
	})
	local bar = SegmentBar.new({
		name = "Bar",
		parent = billboard,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -3),
		size = UDim2.new(1, -8, 0, 12),
		gap = 2,
		radius = 2,
		step = plateStep,
		fill = UIKit.ENEMY,
		trail = Color3.fromRGB(255, 236, 222),
		shield = UIKit.SHIELD,
		outline = UIKit.OUTLINE,
		outlineThickness = 1.5,
		outlineTransparency = 0,
		back = Color3.fromRGB(20, 14, 14),
		backTransparency = 0.15,
	})
	return {
		billboard = billboard,
		name = name,
		bar = bar,
		head = head,
		visible = false,
	}
end

local function inSight(origin: Vector3, model: Model, head: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, player.Character }
	params.IgnoreWater = true
	local target = head.Position
	local result = Workspace:Raycast(origin, target - origin, params)
	if not result then
		return true
	end
	-- Ignore see-through things (effects, glass, other units)
	local hit = result.Instance
	return hit.Transparency > 0.6 or hit:FindFirstAncestorOfClass("Model") ~= nil and hit:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") ~= nil
end

-- Siraj's light marks: a row of diamonds over a marked enemy, one lit per mark.
-- Its own billboard, so it shows on units without a health bar too.
local markBoards = {} -- [model] = { billboard, pips, head, visible }

local function buildMarks(head: BasePart)
	local billboard = create("BillboardGui", {
		Name = "KafuMarks",
		Adornee = head,
		Size = UDim2.fromOffset(MAX_MARKS * 15, 14),
		StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = playerGui,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	})
	local pips = {}
	for i = 1, MAX_MARKS do
		pips[i] = create("Frame", {
			Size = UDim2.fromOffset(9, 9),
			Rotation = 45,
			BackgroundColor3 = MARK_COLOR,
			BorderSizePixel = 0,
			LayoutOrder = i,
			Parent = billboard,
		}, { UIKit.stroke(Color3.fromRGB(40, 25, 5), 1.5, 0.1) })
	end
	return { billboard = billboard, pips = pips, head = head, visible = false }
end

local function updateMarks(model: Model, head: BasePart, ally: boolean, alive: boolean, origin: Vector3, checkSight: boolean)
	local count = if ally or not alive then 0 else (model:GetAttribute("LightMarks") or 0)
	local board = markBoards[model]
	if count <= 0 then
		if board then
			board.billboard.Enabled = false
		end
		return
	end
	if board and (board.head ~= head or board.billboard.Parent == nil) then
		board.billboard:Destroy()
		board = nil
	end
	if not board then
		board = buildMarks(head)
		markBoards[model] = board
		board.visible = inSight(origin, model, head)
	elseif checkSight then
		board.visible = inSight(origin, model, head)
	end
	local vanished = (model:GetAttribute("VanishUntil") or 0) > Workspace:GetServerTimeNow()
	board.billboard.Enabled = board.visible and not vanished and (head.Position - origin).Magnitude <= ENEMY_RANGE + 20
	for i, pip in board.pips do
		pip.BackgroundTransparency = if i <= count then 0 else 0.8
		pip.BackgroundColor3 = if count >= MAX_MARKS then Color3.fromRGB(255, 250, 225) else MARK_COLOR
	end
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local myTeam = player.Team and player.Team.Name
	local now = Workspace:GetServerTimeNow()
	losTimer -= dt
	local checkSight = losTimer <= 0
	if checkSight then
		losTimer = LOS_INTERVAL
	end

	local seen = {}
	for _, model in units() do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local head = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
		if humanoid and head and head:IsA("BasePart") then
			seen[model] = true
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			local team = teamOf(model)
			local ally = myTeam ~= nil and team == myTeam
			updateMarks(model, head, ally, humanoid.Health > 0, origin, checkSight)
		end
		if humanoid and head and head:IsA("BasePart") and not model:GetAttribute("NoPlate") then
			local refs = plates[model]
			if refs and (refs.head ~= head or refs.billboard.Parent == nil) then
				refs.billboard:Destroy()
				refs = nil
			end
			if not refs then
				refs = buildPlate(model, head)
				plates[model] = refs
			end

			local team = teamOf(model)
			local ally = myTeam ~= nil and team == myTeam
			local distance = (head.Position - origin).Magnitude
			local alive = humanoid.Health > 0
			-- A vanished enemy (Siraj) shows nothing at all
			local vanished = not ally and (model:GetAttribute("VanishUntil") or 0) > now
			local show = alive and not vanished and distance <= (if ally then ALLY_RANGE else ENEMY_RANGE)
			if show and not ally then
				if checkSight then
					refs.visible = inSight(origin, model, head)
				end
				show = refs.visible
			end
			refs.billboard.Enabled = show

			if show then
				local max = math.max(1, humanoid.MaxHealth)
				local health = math.max(0, humanoid.Health)
				local overshield = if (model:GetAttribute("OvershieldUntil") or 0) > now then model:GetAttribute("Overshield") or 0 else 0
				refs.bar:set(health, max, overshield, dt)
				refs.bar:setColors(if ally then UIKit.ALLY else UIKit.ENEMY)

				local owner = Players:GetPlayerFromCharacter(model)
				refs.name.Text = if owner then owner.DisplayName else model.Name
				refs.name.TextColor3 = if ally then Color3.fromRGB(214, 255, 250) else Color3.fromRGB(255, 236, 230)
				-- Shrink a little with distance so far bars don't cover the view
				local size = math.clamp(1.15 - distance / 150, 0.7, 1)
				refs.billboard.Size = UDim2.fromOffset((BAR_WIDTH + 8) * size, 34)
				refs.name.Visible = distance < 45
			end
		end
	end

	for model, refs in plates do
		if not seen[model] or model:GetAttribute("NoPlate") then
			refs.billboard:Destroy()
			plates[model] = nil
		end
	end
	for model, board in markBoards do
		if not seen[model] then
			board.billboard:Destroy()
			markBoards[model] = nil
		end
	end
end

function Nameplates.start()
	playerGui = player:WaitForChild("PlayerGui")
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Nameplates
