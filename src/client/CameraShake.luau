-- Small camera shake for explosions, ultimates and heavy hits, and a short
-- recoil kick for heavy guns.
--
-- Both are only visual: the offset is taken off again before Roblox's camera
-- updates the next frame. (The camera reads its own look direction back from
-- Camera.CFrame, so an offset left in place would push the aim a little every
-- time something shook it.) Code that aims should use CameraShake.cleanCFrame().

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = {}

local intensity = 0
local kick = 0 -- recoil pitch in degrees, springs back to 0
local applied = CFrame.identity -- the offset on the camera right now

-- amount ~ 0.3 (light) to 1.5 (heavy). With a position, it fades with distance.
function CameraShake.shake(amount: number, position: Vector3?, radius: number?)
	if position then
		local camera = Workspace.CurrentCamera
		local distance = (camera.CFrame.Position - position).Magnitude
		amount *= math.clamp(1 - distance / (radius or 70), 0, 1)
	end
	intensity = math.max(intensity, amount)
end

-- A gun's recoil: the view tips up by `degrees` and settles back on target.
function CameraShake.kick(degrees: number)
	kick = math.max(kick, degrees)
end

-- The camera without the current shake or kick: where the player is really aiming.
function CameraShake.cleanCFrame(): CFrame
	return Workspace.CurrentCamera.CFrame * applied:Inverse()
end

function CameraShake.start()
	-- Before the camera updates: take last frame's offset off again
	RunService:BindToRenderStep("KafuCameraShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
		if applied ~= CFrame.identity then
			local camera = Workspace.CurrentCamera
			camera.CFrame *= applied:Inverse()
			applied = CFrame.identity
		end
	end)
	-- After the camera (and the shoulder camera code): put this frame's offset on
	RunService:BindToRenderStep("KafuCameraShake", Enum.RenderPriority.Camera.Value + 5, function(dt)
		if intensity < 0.01 then
			intensity = 0
		end
		if kick < 0.01 then
			kick = 0
		end
		if intensity == 0 and kick == 0 then
			return
		end
		local offset = CFrame.identity
		if intensity > 0 then
			local t = os.clock() * 40
			local angle = math.rad(intensity * 1.6)
			offset = CFrame.Angles(math.noise(t, 0) * angle, math.noise(0, t) * angle, math.noise(t, t) * angle * 0.5)
			intensity *= math.exp(-dt * 7)
		end
		if kick > 0 then
			offset = CFrame.Angles(math.rad(kick), 0, 0) * offset
			kick *= math.exp(-dt * 14)
		end
		local camera = Workspace.CurrentCamera
		camera.CFrame *= offset
		applied = offset
	end)
end

return CameraShake
