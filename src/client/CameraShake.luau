-- Small camera shake for explosions, ultimates and heavy hits.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = {}

local intensity = 0

-- amount ~ 0.3 (light) to 1.5 (heavy). With a position, it fades with distance.
function CameraShake.shake(amount: number, position: Vector3?, radius: number?)
	if position then
		local camera = Workspace.CurrentCamera
		local distance = (camera.CFrame.Position - position).Magnitude
		amount *= math.clamp(1 - distance / (radius or 70), 0, 1)
	end
	intensity = math.max(intensity, amount)
end

function CameraShake.start()
	-- Runs after the camera (and after the shoulder camera code) so the offset is applied on top
	RunService:BindToRenderStep("KafuCameraShake", Enum.RenderPriority.Camera.Value + 5, function(dt)
		if intensity < 0.01 then
			intensity = 0
			return
		end
		local camera = Workspace.CurrentCamera
		local t = os.clock() * 40
		local angle = math.rad(intensity * 1.6)
		camera.CFrame *= CFrame.Angles(math.noise(t, 0) * angle, math.noise(0, t) * angle, math.noise(t, t) * angle * 0.5)
		intensity *= math.exp(-dt * 7)
	end)
end

return CameraShake
