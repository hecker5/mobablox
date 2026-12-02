-- The local player's melee swings: they start on the click (no waiting for
-- the server), keep the combo step, and give the hit its weight: when the
-- blade touches an enemy the swing freezes for a moment (hit-stop) and the
-- camera gives a small kick. The server still decides the damage (MeleeSweep);
-- this only predicts the moment of impact so it feels instant.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local SwingStyles = require(Shared.SwingStyles)

local CameraShake = require(script.Parent.CameraShake)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local WeaponAnimator = require(script.Parent.WeaponAnimator)

local MeleeFeel = {}

local player = Players.LocalPlayer

local combo = { step = 0, last = -math.huge }
local current = nil -- { style, name, heavy, hit = bool }

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

-- Melee abilities that follow the weapon (Siraj's flame does not)
function MeleeFeel.isWeaponSwing(def): boolean
	return def ~= nil and def.type == "Melee" and def.visual ~= "Flame"
end

-- The combo step the next swing will use (same rule as the server)
function MeleeFeel.nextStep(def): number
	if not def.combo then
		return 1
	end
	local now = ClientState.now()
	if now - combo.last > def.combo.window then
		combo.step = 0
	end
	return combo.step % def.combo.count + 1
end

local function enemyModels()
	local myTeam = player.Team and player.Team.Name
	local list = {}
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if other ~= player and character and other.Team and other.Team.Name ~= myTeam then
			table.insert(list, character)
		end
	end
	local dummies = Workspace:FindFirstChild("KafuDummies")
	if dummies then
		for _, dummy in dummies:GetChildren() do
			local team = dummy:GetAttribute("KafuTeam")
			if team and team ~= myTeam then
				table.insert(list, dummy)
			end
		end
	end
	return list
end

-- The striking segment of the local character right now (as animated)
local function segment(character: Model, style, fromGrip: boolean)
	if style.limb == "Left" then
		local hand = character:FindFirstChild("LeftHand")
		if not hand then
			return nil
		end
		local down = -hand.CFrame.UpVector
		return hand.Position - down * 0.3, hand.Position + down * (hand.Size.Y * 0.5 + 0.35)
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local a = handle and handle:FindFirstChild("TrailA")
	local b = handle and handle:FindFirstChild("TrailB")
	if not a or not b then
		return nil
	end
	return if fromGrip then handle.Position else b.WorldPosition, a.WorldPosition
end

local function impact(character: Model, heavy: boolean)
	WeaponAnimator.hitStop(character, Config.MeleeHitStop)
	CameraShake.shake(if heavy then 0.45 else 0.25)
end

-- Starts the local player's swing. Returns the extra data sent to the server.
function MeleeFeel.swing(def, hero)
	local character = player.Character
	local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
	if not head then
		return nil
	end
	local step = MeleeFeel.nextStep(def)
	combo.step = step
	combo.last = ClientState.now()
	local name = SwingStyles.forAbility(def, step)
	local style = SwingStyles.get(name)
	local heavy = def.combo ~= nil and step == def.combo.count and def.combo.finisher > def.damage
	Effects.playSwing({
		model = character,
		style = name,
		origin = head.Position,
		direction = Workspace.CurrentCamera.CFrame.LookVector,
		range = def.range,
		arc = def.arc,
		color = hero and hero.color or Color3.new(1, 1, 1),
		heavy = heavy,
	})
	current = {
		style = style,
		name = name,
		heavy = heavy,
		hit = false,
		radius = def.hitRadius or Config.MeleeHitRadius,
		fromGrip = def.hitFromGrip == true,
	}
	return { t = ClientState.now(), step = step }
end

function MeleeFeel.start()
	-- Predict the impact from the weapon as it is drawn on screen
	RunService.PostSimulation:Connect(function()
		local swing = current
		if not swing then
			return
		end
		local character = player.Character
		local elapsed, name = WeaponAnimator.swingTime(character)
		if not elapsed or name ~= swing.name then
			current = nil
			return
		end
		local style = swing.style
		local t = elapsed / style.duration
		if swing.hit or not style.active or t < style.active[1] then
			return
		end
		if t > style.active[2] then
			current = nil
			return
		end
		local a, b = segment(character, style, swing.fromGrip)
		if not a then
			return
		end
		local length = (b - a).Magnitude
		local cf = if length > 0.01 then CFrame.lookAt((a + b) / 2, b) else CFrame.new(a)
		overlapParams.FilterDescendantsInstances = enemyModels()
		for _, part in Workspace:GetPartBoundsInBox(cf, Vector3.new(swing.radius * 2, swing.radius * 2, length + swing.radius * 2), overlapParams) do
			if part.Name ~= "HumanoidRootPart" then
				swing.hit = true
				impact(character, swing.heavy)
				break
			end
		end
	end)

	-- The server confirmed a hit the prediction missed (lag): freeze now if still swinging
	Effects.onOwnMeleeHit = function(data)
		local swing = current
		if swing and not swing.hit then
			swing.hit = true
			impact(player.Character, data.heavy or data.crit)
		end
	end

	player.CharacterAdded:Connect(function()
		current = nil
		combo.step = 0
	end)
end

return MeleeFeel
