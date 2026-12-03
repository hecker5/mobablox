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
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)

local CameraShake = require(script.Parent.CameraShake)
local ClientState = require(script.Parent.ClientState)
local MeleeFeel = require(script.Parent.MeleeFeel)
local Particles = require(script.Parent.Particles)
local ScopeUI = require(script.Parent.ScopeUI)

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
local SCOPED_OFFSET = Vector3.zero -- first person while scoped
local SCOPE_BLEND_TIME = 0.15 -- seconds for the view to move into the eye when scoping
local SLIDE_OFFSET = Vector3.new(2.2, -0.2, 0)

local slideUntil = 0
local fovKick = 0 -- extra field of view that fades out (dashes)

local held = {} -- [slot] = true
local buffered = nil -- { slot, def, at }: a melee click that came a little before the swing was ready
local lastUpdate = {}
local scoped = false
local scopedAt = 0
local scopeFrom = nil -- where the camera was when the scope opened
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

-- The crosshair ray. Uses the camera without its shake or recoil kick, so a
-- shot always goes where the player is really aiming.
local function aim()
	local view = CameraShake.cleanCFrame()
	return view.Position, view.LookVector
end

local function send(slot: string, phase: string, extra)
	local origin, direction = aim()
	UseAbility:FireServer(slot, phase, origin, direction, extra)
end

local function flatCameraLook(): Vector3
	local look = CameraShake.cleanCFrame().LookVector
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

-- A dash that starts strong and eases out, then keeps some momentum.
local function easedDash(root: BasePart, humanoid: Humanoid, direction: Vector3, speed: number, duration: number)
	local force = Instance.new("LinearVelocity")
	force.Name = "KafuMove"
	force.Attachment0 = attachmentOf(root)
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	force.VectorVelocity = direction * speed
	force.MaxForce = 1e6
	force.Parent = root
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - started) / duration
		if t >= 1 or not root.Parent then
			connection:Disconnect()
			force:Destroy()
			if root.Parent then
				-- Keep part of the speed so the dash flows into running
				local carry = direction * math.max(humanoid.WalkSpeed * 1.4, speed * 0.3)
				root.AssemblyLinearVelocity = Vector3.new(carry.X, math.max(root.AssemblyLinearVelocity.Y, carry.Y * 0.5), carry.Z)
			end
			return
		end
		-- Ease out: full speed at the start, 55% at the end
		force.VectorVelocity = direction * speed * (1 - 0.45 * t * t)
	end)
	fovKick = math.max(fovKick, 12)
end

movement.Dash = function(def, humanoid, root)
	local direction = flatCameraLook()
	if def.useMoveDirection and humanoid.MoveDirection.Magnitude > 0.1 then
		direction = humanoid.MoveDirection.Unit
	end
	if def.allowVertical then
		-- Dash where the camera looks, a little up or down
		local look = Workspace.CurrentCamera.CFrame.LookVector
		local vertical = math.clamp(look.Y, -0.35, 0.6)
		direction = (direction * (1 - math.abs(vertical)) + Vector3.new(0, vertical, 0)).Unit
	end
	if def.anim == "Slide" then
		slideUntil = os.clock() + def.duration + 0.15
	end
	-- A little faster at the start so the eased dash still covers the full distance
	local speed = def.distance / def.duration * 1.18
	easedDash(root, humanoid, direction, speed, def.duration)
end

-- The living unit closest to the crosshair within range: an enemy (pounces and
-- lunges) or, with wantAlly, a teammate (Siraj's touch).
local function unitInCrosshair(range: number, maxAngle: number, wantAlly: boolean?): Model?
	local _, _, root = getCharacter()
	if not root then
		return nil
	end
	local origin, direction = aim()
	local myTeam = player.Team and player.Team.Name
	local function wanted(team: string?): boolean
		if wantAlly then
			return team ~= nil and team == myTeam
		end
		return team ~= nil and team ~= myTeam
	end
	local candidates = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character and other.Team and wanted(other.Team.Name) then
			table.insert(candidates, other.Character)
		end
	end
	local dummies = Workspace:FindFirstChild("KafuDummies")
	if dummies then
		for _, dummy in dummies:GetChildren() do
			if dummy:IsA("Model") and wanted(dummy:GetAttribute("KafuTeam")) then
				table.insert(candidates, dummy)
			end
		end
	end
	local best, bestAngle = nil, math.rad(maxAngle)
	-- Only the world blocks the line of sight: another unit in the way does not
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local blockers = { player.Character }
	for _, model in candidates do
		table.insert(blockers, model)
	end
	params.FilterDescendantsInstances = blockers
	for _, model in candidates do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local targetRoot = model:FindFirstChild("HumanoidRootPart")
		if humanoid and targetRoot and humanoid.Health > 0 and (targetRoot.Position - root.Position).Magnitude <= range then
			local offset = targetRoot.Position - origin
			local angle = math.acos(math.clamp(offset.Unit:Dot(direction), -1, 1))
			if angle < bestAngle then
				if not Workspace:Raycast(origin, offset, params) then
					best, bestAngle = model, angle
				end
			end
		end
	end
	return best
end

local function enemyInCrosshair(range: number, maxAngle: number): Model?
	return unitInCrosshair(range, maxAngle, false)
end

-- Velocity that throws the character onto a point, in a short arc.
local function arcTo(root: BasePart, goal: Vector3)
	local offset = goal - root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local airTime = math.clamp(flat.Magnitude / 55, 0.35, 0.75)
	local gravity = Workspace.Gravity
	local up = offset.Y / airTime + gravity * airTime / 2
	-- Air control would slow the jump down: hold the flat speed for the whole arc
	local flatVelocity = flat / airTime
	root.AssemblyLinearVelocity = flatVelocity + Vector3.new(0, up, 0)
	local start = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if os.clock() - start >= airTime or not root.Parent then
			connection:Disconnect()
			return
		end
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(flatVelocity.X, v.Y, flatVelocity.Z)
	end)
end

local leapTarget = nil -- the enemy chosen for the current targeted leap

movement.Leap = function(def, humanoid, root)
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local target = leapTarget
	leapTarget = nil
	local targetRoot = target and target:FindFirstChild("HumanoidRootPart")
	-- Reem leaps backward to escape
	local direction = if def.backward then -flatCameraLook() else flatCameraLook()
	task.defer(function()
		if targetRoot then
			-- Dirgham's pounce lands on the chosen enemy
			local offset = targetRoot.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local away = if flat.Magnitude > 0.1 then flat.Unit else flatCameraLook()
			-- land in front of the prey, not on top of it
			arcTo(root, targetRoot.Position - away * 4)
		elseif def.distance then
			-- A blast-off jump (Raad): air control would cut it short, so the
			-- flat speed is held for the whole arc to cover the full distance
			local airTime = 2 * def.up / Workspace.Gravity
			local flatVelocity = direction * (def.distance / airTime)
			root.AssemblyLinearVelocity = flatVelocity + Vector3.new(0, def.up, 0)
			local start = os.clock()
			local connection
			connection = RunService.Heartbeat:Connect(function()
				if os.clock() - start >= airTime or not root.Parent then
					connection:Disconnect()
					return
				end
				local v = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(flatVelocity.X, v.Y, flatVelocity.Z)
			end)
		else
			root.AssemblyLinearVelocity = direction * def.forward + Vector3.new(0, def.up, 0)
		end
	end)
	fovKick = math.max(fovKick, 8)
end

-- Hassad's reaping circles: a very short step forward right after each circle
movement.Sweep = function(def, humanoid, root)
	task.delay(0.08, function()
		if root.Parent then
			local direction = if humanoid.MoveDirection.Magnitude > 0.1 then humanoid.MoveDirection.Unit else flatCameraLook()
			easedDash(root, humanoid, direction, def.step / def.stepTime * 1.18, def.stepTime)
		end
	end)
end

-- Hassad's step: part of his weight is carried while it lasts, so he runs and
-- jumps light. Ends early when the server clears StepUntil (his circle strike).
movement.Buff = function(def, _, root)
	if not def.gravityScale then
		return
	end
	local character = root.Parent
	local force = Instance.new("VectorForce")
	force.Name = "KafuFloat"
	force.Attachment0 = attachmentOf(root)
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Parent = root
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local stepUntil = character and character:GetAttribute("StepUntil") or 0
		local ended = os.clock() - started > 0.3 and stepUntil < ClientState.now()
		if os.clock() - started >= def.duration or ended or not root.Parent then
			connection:Disconnect()
			force:Destroy()
			return
		end
		force.Force = Vector3.new(0, root.AssemblyMass * Workspace.Gravity * (1 - def.gravityScale), 0)
	end)
end

-- Hassad's plunge: rise, hang in the air while aiming, then dive onto the crosshair.
local plunge = nil -- { def, lift, diveAt } while hanging in the air

local function plungeTarget(def, root): Vector3
	local origin, direction = aim()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, Workspace:FindFirstChild("KafuEffects") }
	local hit = Workspace:Raycast(origin, direction * (def.maxRange + 30), params)
	local point = if hit then hit.Position else origin + direction * (def.maxRange + 30)
	-- No farther than maxRange from where he hangs (measured flat)
	local flat = Vector3.new(point.X - root.Position.X, 0, point.Z - root.Position.Z)
	if flat.Magnitude > def.maxRange then
		point = Vector3.new(root.Position.X, point.Y, root.Position.Z) + flat.Unit * def.maxRange
	end
	-- Always land on the ground, never on top of a body: look straight down past characters
	local ignore = { player.Character, Workspace:FindFirstChild("KafuEffects") }
	for _ = 1, 4 do
		params.FilterDescendantsInstances = ignore
		local down = Workspace:Raycast(point + Vector3.new(0, 12, 0), Vector3.new(0, -200, 0), params)
		if not down then
			break
		end
		local model = down.Instance:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, model)
		else
			point = down.Position
			break
		end
	end
	return point
end

local function plungeDive()
	local current = plunge
	if not current then
		return
	end
	plunge = nil
	if current.lift then
		current.lift:Destroy()
	end
	local _, humanoid, root = getCharacter()
	send("Ultimate", "begin") -- the server's second press: the dive
	if not root then
		return
	end
	local def = current.def
	local target = plungeTarget(def, root)
	-- Stop just short of the spot so he lands beside a target, not inside it
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if flat.Magnitude > 3 then
		target -= flat.Unit * 2.5
	end
	local goal = target + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local offset = goal - root.Position
	if offset.Magnitude < 1 then
		return
	end
	local duration = math.clamp(offset.Magnitude / def.diveSpeed, 0.12, 0.7)
	pushVelocity(root, offset / duration, duration)
	fovKick = math.max(fovKick, 14)
	task.delay(duration, function()
		-- Land on the spot: drop the dive's momentum so he does not skid on
		if root.Parent then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(0, math.min(v.Y, 0), 0)
		end
	end)
end

movement.Plunge = function(def, humanoid, root)
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local lift = Instance.new("LinearVelocity")
	lift.Name = "KafuLift"
	lift.Attachment0 = attachmentOf(root)
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lift.LineDirection = Vector3.yAxis
	lift.LineVelocity = def.rise / 0.3
	lift.MaxForce = 1e6
	lift.Parent = root
	-- A landing circle on the ground so he can see where the dive will hit
	local hero = ClientState.hero()
	local color = hero and hero.color or Color3.new(1, 1, 1)
	local marker = Instance.new("Part")
	marker.Name = "KafuPlungeMarker"
	marker.Shape = Enum.PartType.Cylinder
	marker.Size = Vector3.new(0.15, def.radius * 2, def.radius * 2)
	marker.Color = color
	marker.Material = Enum.Material.Neon
	marker.Transparency = 0.82
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker.Parent = Workspace.CurrentCamera
	local current = { def = def, lift = lift, marker = marker }
	plunge = current
	fovKick = math.max(fovKick, 10)
	local follow
	follow = RunService.RenderStepped:Connect(function()
		if plunge ~= current or not root.Parent then
			follow:Disconnect()
			marker:Destroy()
			return
		end
		local spot = plungeTarget(def, root)
		marker.CFrame = CFrame.new(spot + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	end)
	task.delay(0.3, function()
		if plunge == current and lift.Parent then
			lift.LineVelocity = 0 -- hang in the air; he can still drift sideways
		end
	end)
	task.delay(def.float, function()
		if plunge == current then
			plungeDive()
		end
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

local fovTween
local normalZoom = nil -- { min, max } camera zoom before scoping

-- Smooth zoom in/out for Theeb's scope: first person, slower mouse, scope overlay.
local function setScoped(value: boolean, def)
	if scoped == value then
		return
	end
	scoped = value
	scopedAt = os.clock()
	local camera = Workspace.CurrentCamera
	scopeFrom = if value then CameraShake.cleanCFrame().Position else nil
	if fovTween then
		fovTween:Cancel()
	end
	local goal = if value then (def and def.fov or 30) else DEFAULT_FOV
	fovTween = TweenService:Create(camera, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = goal })
	fovTween:Play()
	if not value then
		UserInputService.MouseDeltaSensitivity = 1
		-- Show his body and rifle again (the scope hid them)
		local character = player.Character
		if character then
			for _, item in character:GetDescendants() do
				if item:IsA("BasePart") or item:IsA("Decal") then
					item.LocalTransparencyModifier = 0
				end
			end
		end
	end
	if value then
		normalZoom = { player.CameraMinZoomDistance, player.CameraMaxZoomDistance }
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
	elseif normalZoom then
		player.CameraMaxZoomDistance = normalZoom[2]
		player.CameraMinZoomDistance = normalZoom[1]
		normalZoom = nil
	end
	local primary = ClientState.ability("Primary")
	local chargeTime = primary and primary.scopeScaling and primary.scopeScaling.chargeTime
	ScopeUI.set(value, chargeTime)
end

local function tryUse(slot: string, def): boolean
	local character = player.Character
	if slot ~= "Mobility" and character and (character:GetAttribute("ShadeUntil") or 0) > ClientState.now() then
		-- Barq's shade cannot attack
		return false
	end
	local recast = ClientState.canRecast(slot)
	if recast then
		-- A second press of something still out (Sakhr's wall, Hassad's circles)
		send(slot, "begin")
		if def.type == "Sweep" then
			local _, humanoid, root = getCharacter()
			if humanoid then
				movement.Sweep(def, humanoid, root)
			end
		end
		return true
	end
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
	if buffered and buffered.slot == slot then
		buffered = nil
	end
	if def.type == "Touch" then
		-- Siraj's touch needs an ally under the crosshair (the HUD says so)
		if not unitInCrosshair(def.range, def.angle or 7, true) then
			return false
		end
		send(slot, "begin")
	elseif def.targetRange then
		-- Targeted moves: the client picks the enemy, the server checks it
		local target = enemyInCrosshair(def.targetRange, 12)
		leapTarget = target
		send(slot, "begin", { target = target })
	elseif MeleeFeel.isWeaponSwing(def) then
		-- The swing starts on screen now; the server follows the same blade
		send(slot, "begin", MeleeFeel.swing(def, ClientState.hero()))
	else
		send(slot, "begin")
	end
	if slot ~= "Ultimate" then
		ClientState.predictUse(slot, def)
	end
	if def.scopeScaling and scoped then
		ScopeUI.resetCharge()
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
	if plunge and (slot == "Primary" or slot == "Ultimate") then
		-- Hanging in the air in Hassad's plunge: dive now
		plungeDive()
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
		if not tryUse(slot, def) and MeleeFeel.isWeaponSwing(def) then
			-- Clicked a little early: swing as soon as it is ready
			buffered = { slot = slot, def = def, at = os.clock() }
		end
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

	Remotes.get("Impulse").OnClientEvent:Connect(function(velocity, kind)
		local _, humanoid, root = getCharacter()
		if not root or typeof(velocity) ~= "Vector3" then
			return
		end
		if kind == "shove" then
			-- A melee hit: a short slide, no jump
			pushVelocity(root, Vector3.new(velocity.X, 0, velocity.Z), 0.12)
			return
		end
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		task.defer(function()
			root.AssemblyLinearVelocity = velocity
		end)
	end)

	local function onCharacter(character)
		table.clear(held)
		buffered = nil
		plunge = nil
		setScoped(false)
		local humanoid = character:WaitForChild("Humanoid", 10)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not humanoid or not root then
			return
		end
		local fallSpeed = 0
		humanoid.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Freefall then
				fallSpeed = 0
			elseif new == Enum.HumanoidStateType.Landed and fallSpeed > 45 then
				-- Heavy landing: dust and a small shake
				Particles.burst(root.Position - Vector3.new(0, 2.6, 0), "Dust", nil, math.clamp(fallSpeed / 80, 0.4, 1.2))
				Sounds.play("Land", root.Position)
				CameraShake.shake(math.clamp(fallSpeed / 120, 0.2, 0.6))
			end
		end)
		local tracker
		tracker = RunService.Heartbeat:Connect(function()
			if not character.Parent then
				tracker:Disconnect()
				return
			end
			if humanoid:GetState() == Enum.HumanoidStateType.Freefall then
				fallSpeed = math.max(fallSpeed, -root.AssemblyLinearVelocity.Y)
			end
		end)
	end
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)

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
		local offset = if scoped then SCOPED_OFFSET elseif os.clock() < slideUntil then SLIDE_OFFSET else SHOULDER_OFFSET
		humanoid.CameraOffset = if scoped then offset else humanoid.CameraOffset:Lerp(offset, 0.25)
		local camera = Workspace.CurrentCamera
		if scoped then
			-- Into the eye quickly and on a straight line (the camera's own zoom would
			-- slide through the body from over the shoulder for a third of a second)
			local alpha = math.clamp((os.clock() - scopedAt) / SCOPE_BLEND_TIME, 0, 1)
			alpha = 1 - (1 - alpha) ^ 3
			local eye = camera.Focus.Position
			camera.CFrame = camera.CFrame.Rotation + (scopeFrom or eye):Lerp(eye, alpha)
			-- His own body and rifle stay out of the lens
			for _, item in character:GetDescendants() do
				if item:IsA("BasePart") or item:IsA("Decal") then
					item.LocalTransparencyModifier = 1
				end
			end
			-- The mouse turns the view by the same amount on screen at every zoom
			local fovRatio = math.tan(math.rad(camera.FieldOfView / 2)) / math.tan(math.rad(DEFAULT_FOV / 2))
			UserInputService.MouseDeltaSensitivity = fovRatio
		end
		-- Dash field-of-view kick that fades out
		if not scoped and (not fovTween or fovTween.PlaybackState ~= Enum.PlaybackState.Playing) then
			Workspace.CurrentCamera.FieldOfView = DEFAULT_FOV + fovKick
		end
		fovKick *= 0.88
		if fovKick < 0.1 then
			fovKick = 0
		end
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
		-- Siraj's touch prompt: is an ally under the crosshair right now?
		local touch = ClientState.ability("Secondary")
		ClientState.touchTarget = if touch and touch.type == "Touch" then unitInCrosshair(touch.range, touch.angle or 7, true) else nil
		if buffered then
			local def = ClientState.ability(buffered.slot)
			if t - buffered.at > Config.MeleeBuffer or def ~= buffered.def then
				buffered = nil
			elseif not held[buffered.slot] and tryUse(buffered.slot, def) then
				buffered = nil
			end
		end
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
