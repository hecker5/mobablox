-- Keyboard/mouse input, the over-the-shoulder camera, and client-side movement
-- for dashes, leaps, hovering and gliding.
--
--   LMB  Primary      RMB  Secondary
--   Shift Mobility    E    Ability     Q  Ultimate
--   R    Reload       H    Change hero (in spawn or while dead)
--   K    Ability info U    Full ultimate (test mode only)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local ClientState = require(script.Parent.ClientState)

local InputController = {}

local player = Players.LocalPlayer
local UseAbility = Remotes.get("UseAbility")
local TestCommand = Remotes.get("TestCommand")

local KEY_SLOTS = {
	[Enum.KeyCode.LeftShift] = "Mobility",
	[Enum.KeyCode.E] = "Ability",
	[Enum.KeyCode.Q] = "Ultimate",
	[Enum.KeyCode.R] = "Reload",
}
local MOUSE_SLOTS = {
	[Enum.UserInputType.MouseButton1] = "Primary",
	[Enum.UserInputType.MouseButton2] = "Secondary",
}

local DEFAULT_FOV = 70
local SHOULDER_OFFSET = Vector3.new(2.2, 1.3, 0)
local SCOPED_OFFSET = Vector3.new(1.1, 1.3, 0)

local held = {} -- [slot] = true
local lastUpdate = {}
local scoped = false
local menuOpen = function()
	return false
end
local onChangeHero = function() end
local onToggleInfo = function() end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function getCharacter()
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil
	end
	return character, humanoid, root
end

local function isStunned(character): boolean
	return (character:GetAttribute("StunnedUntil") or 0) > ClientState.now()
end

local function aim()
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local ray = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)
	return ray.Origin, ray.Direction
end

local function send(slot: string, phase: string)
	local origin, direction = aim()
	UseAbility:FireServer(slot, phase, origin, direction)
end

local function flatCameraLook(): Vector3
	local look = Workspace.CurrentCamera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
end

---------------------------------------------------------------------------
-- Client movement (dash, leap, hover, glide)
---------------------------------------------------------------------------

local function attachmentOf(root: BasePart): Attachment
	local attachment = root:FindFirstChild("RootAttachment")
	if not attachment then
		attachment = Instance.new("Attachment")
		attachment.Name = "RootAttachment"
		attachment.Parent = root
	end
	return attachment
end

-- Pushes the character with a LinearVelocity for a short time.
local function pushVelocity(root: BasePart, velocity: Vector3, duration: number)
	local force = Instance.new("LinearVelocity")
	force.Name = "KafuMove"
	force.Attachment0 = attachmentOf(root)
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	force.VectorVelocity = velocity
	force.MaxForce = 1e6
	force.Parent = root
	task.delay(duration, function()
		force:Destroy()
	end)
end

-- Controls only vertical speed, so the player can still steer sideways.
local function pushVertical(root: BasePart, speed: number, duration: number)
	local force = Instance.new("LinearVelocity")
	force.Name = "KafuLift"
	force.Attachment0 = attachmentOf(root)
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	force.LineDirection = Vector3.yAxis
	force.LineVelocity = speed
	force.MaxForce = 1e6
	force.Parent = root
	task.delay(duration, function()
		force:Destroy()
	end)
end

local movement = {}

movement.Dash = function(def, humanoid, root)
	local direction = flatCameraLook()
	if def.useMoveDirection and humanoid.MoveDirection.Magnitude > 0.1 then
		direction = humanoid.MoveDirection.Unit
	end
	local speed = def.distance / def.duration
	pushVelocity(root, direction * speed, def.duration)
	task.delay(def.duration, function()
		if root.Parent then
			root.AssemblyLinearVelocity = direction * humanoid.WalkSpeed
		end
	end)
end

movement.Leap = function(def, humanoid, root)
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	task.defer(function()
		root.AssemblyLinearVelocity = flatCameraLook() * def.forward + Vector3.new(0, def.up, 0)
	end)
end

movement.Hover = function(def, _, root)
	local liftTime = math.min(0.45, def.duration)
	pushVertical(root, def.lift, liftTime)
	task.delay(liftTime, function()
		if root.Parent then
			pushVertical(root, 0, def.duration - liftTime)
		end
	end)
end

movement.Glide = function(def, _, root)
	local boostTime = 0.25
	pushVertical(root, def.boost, boostTime)
	task.delay(boostTime, function()
		if root.Parent then
			pushVertical(root, -4, def.duration)
		end
	end)
end

---------------------------------------------------------------------------
-- Ability input
---------------------------------------------------------------------------

local function canAct(): boolean
	local character = getCharacter()
	if not character or menuOpen() or not ClientState.hero() then
		return false
	end
	return not isStunned(character)
end

local function setScoped(value: boolean, def)
	scoped = value
	Workspace.CurrentCamera.FieldOfView = if value and def then def.fov or 30 else DEFAULT_FOV
end

local function tryUse(slot: string, def): boolean
	if slot == "Ultimate" then
		if (player:GetAttribute("Ult") or 0) < 100 then
			return false
		end
	elseif not ClientState.isReady(slot, def) then
		return false
	end
	if def.ammo then
		if player:GetAttribute("Reloading") then
			return false
		end
		if (player:GetAttribute("Ammo") or 0) <= 0 then
			send("Reload", "begin")
			return false
		end
	end
	send(slot, "begin")
	if slot ~= "Ultimate" then
		ClientState.predictUse(slot, def)
	end
	local move = movement[def.type]
	if move then
		local _, humanoid, root = getCharacter()
		if humanoid then
			move(def, humanoid, root)
		end
	end
	return true
end

local function press(slot: string)
	if not canAct() then
		return
	end
	if slot == "Reload" then
		send("Reload", "begin")
		return
	end
	local def = ClientState.ability(slot)
	if not def then
		return
	end
	if def.input == "hold" then
		if held[slot] then
			return
		end
		held[slot] = def
		send(slot, "begin")
		if def.type == "Scope" then
			setScoped(true, def)
		end
	elseif def.input == "repeat" then
		held[slot] = def
		tryUse(slot, def)
	else
		tryUse(slot, def)
	end
end

local function release(slot: string)
	local def = held[slot]
	if not def then
		return
	end
	held[slot] = nil
	if def.input == "hold" then
		send(slot, "end")
		if def.type == "Scope" then
			setScoped(false)
		end
	end
end

local function releaseAll()
	for slot in held do
		release(slot)
	end
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------

function InputController.start(options)
	menuOpen = options.isMenuOpen or menuOpen
	onChangeHero = options.onChangeHero or onChangeHero
	onToggleInfo = options.onToggleInfo or onToggleInfo

	-- The hotbar would let players put their weapon away
	task.spawn(function()
		for _ = 1, 10 do
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			if ok then
				break
			end
			task.wait(1)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.H and not processed then
			releaseAll()
			onChangeHero()
			return
		end
		if input.KeyCode == Enum.KeyCode.K and not processed then
			onToggleInfo()
			return
		end
		if input.KeyCode == Enum.KeyCode.U and not processed then
			-- Test mode: full ultimate (the server ignores this outside test mode)
			TestCommand:FireServer("ult")
			return
		end
		local slot = KEY_SLOTS[input.KeyCode] or MOUSE_SLOTS[input.UserInputType]
		if not slot then
			return
		end
		-- Mouse clicks over UI buttons should not fire weapons
		if processed and input.UserInputType ~= Enum.UserInputType.MouseButton2 then
			return
		end
		press(slot)
	end)

	UserInputService.InputEnded:Connect(function(input)
		local slot = KEY_SLOTS[input.KeyCode] or MOUSE_SLOTS[input.UserInputType]
		if slot then
			release(slot)
		end
	end)

	Remotes.get("Impulse").OnClientEvent:Connect(function(velocity)
		local _, humanoid, root = getCharacter()
		if not root or typeof(velocity) ~= "Vector3" then
			return
		end
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		task.defer(function()
			root.AssemblyLinearVelocity = velocity
		end)
	end)

	player.CharacterAdded:Connect(function()
		table.clear(held)
		setScoped(false)
	end)

	-- Over-the-shoulder camera: the character always faces where the camera looks
	RunService:BindToRenderStep("KafuCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local character, humanoid, root = getCharacter()
		if not character or menuOpen() then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			if humanoid then
				humanoid.AutoRotate = true
			end
			if scoped then
				setScoped(false)
			end
			return
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		humanoid.AutoRotate = false
		humanoid.CameraOffset = if scoped then SCOPED_OFFSET else SHOULDER_OFFSET
		local flat = flatCameraLook()
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
	end)

	-- Repeat-fire abilities and aim updates for held abilities
	RunService.Heartbeat:Connect(function()
		if not canAct() then
			if next(held) and not getCharacter() then
				table.clear(held)
			end
			return
		end
		local t = os.clock()
		for slot, heldDef in held do
			local def = ClientState.ability(slot)
			if def and def.input == "repeat" then
				tryUse(slot, def)
			elseif heldDef.input == "hold" and t - (lastUpdate[slot] or 0) > 0.2 then
				lastUpdate[slot] = t
				send(slot, "update")
			end
		end
	end)
end

function InputController.isScoped(): boolean
	return scoped
end

return InputController
