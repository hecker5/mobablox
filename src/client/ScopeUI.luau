-- Theeb's scope: dark ring around the view, fine crosshair, and a charge bar.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ScopeUI = {}

local player = Players.LocalPlayer

local gui
local frame
local chargeFill
local chargeLabel
local scopedSince = 0
local chargeTime = 1.2
local visible = false

local function create(className: string, props)
	local instance = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	instance.Parent = props.Parent
	return instance
end

function ScopeUI.start()
	gui = create("ScreenGui", {
		Name = "KafuScope",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 3,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	frame = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })

	-- Dark lens edge: a big ring made of a thick UIStroke around a circle
	local lens = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.78, 0.78),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		Parent = frame,
	})
	create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = lens })
	create("UIStroke", { Thickness = 2000, Color = Color3.fromRGB(8, 8, 10), Transparency = 0.05, Parent = lens })
	local rim = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = lens,
	})
	create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = rim })
	create("UIStroke", { Thickness = 3, Color = Color3.fromRGB(140, 220, 120), Transparency = 0.3, Parent = rim })

	-- Fine crosshair with a gap in the middle
	local color = Color3.fromRGB(200, 255, 190)
	for _, info in {
		{ UDim2.new(0.5, 0, 0.5, -60), UDim2.fromOffset(2, 50) },
		{ UDim2.new(0.5, 0, 0.5, 60), UDim2.fromOffset(2, 50) },
		{ UDim2.new(0.5, -60, 0.5, 0), UDim2.fromOffset(50, 2) },
		{ UDim2.new(0.5, 60, 0.5, 0), UDim2.fromOffset(50, 2) },
	} do
		create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = info[1],
			Size = info[2],
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = frame,
		})
	end
	create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = Color3.fromRGB(255, 90, 90),
		BorderSizePixel = 0,
		Parent = frame,
	})

	-- Charge bar under the crosshair
	local bar = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 100),
		Size = UDim2.fromOffset(220, 8),
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Parent = frame,
	})
	create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
	chargeFill = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(140, 220, 120),
		BorderSizePixel = 0,
		Parent = bar,
	})
	create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = chargeFill })
	chargeLabel = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 112),
		Size = UDim2.fromOffset(220, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = color,
		Text = "",
		Parent = frame,
	})

	RunService.RenderStepped:Connect(function()
		if not visible then
			return
		end
		local charge = math.clamp((os.clock() - scopedSince) / chargeTime, 0, 1)
		-- Wolf's Eye: every scoped shot is fully charged
		if workspace:GetServerTimeNow() < (player:GetAttribute("EyeUntil") or 0) then
			charge = 1
		end
		chargeFill.Size = UDim2.fromScale(charge, 1)
		if charge >= 1 then
			chargeFill.BackgroundColor3 = Color3.fromRGB(255, 220, 90)
			chargeLabel.Text = "جاهز! 150"
		else
			chargeFill.BackgroundColor3 = Color3.fromRGB(140, 220, 120)
			chargeLabel.Text = string.format("%d", math.floor(75 + 75 * charge))
		end
	end)
end

-- Called when the scope opens/closes. charge = seconds to full charge.
function ScopeUI.set(on: boolean, charge: number?)
	visible = on
	chargeTime = charge or chargeTime
	scopedSince = os.clock()
	if gui then
		gui.Enabled = on
	end
	if frame and on then
		frame.Position = UDim2.fromScale(0, 0.03)
		TweenService:Create(frame, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0, 0) }):Play()
	end
end

-- After each shot the charge starts again (like on the server)
function ScopeUI.resetCharge()
	scopedSince = os.clock()
end

function ScopeUI.isScoped(): boolean
	return visible
end


return ScopeUI
