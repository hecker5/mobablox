-- Segmented health bar (Phase 4b HUD v2, assets/ui/references/v2/hud_B.png): a row of
-- separate rounded chips, one per `step` health. Each chip shows the health fill, a
-- "recent damage" trail that drains after a hit, and the shield (overshield) layer that
-- extends the bar at the right end. Used by the player panel and the overhead bars.

local UIKit = require(script.Parent.UIKit)

local create = UIKit.create

local SegmentBar = {}
SegmentBar.__index = SegmentBar

-- opts: parent, position, size (UDim2), anchor, gap (px), radius (px), step (health per chip,
-- or a function(total) -> step), fill, trail, shield, back (colours), glow (bool: soft halo
-- on full chips), trailHold (s before the trail drains), trailSpeed (health fraction / s)
function SegmentBar.new(opts)
	local self = setmetatable({}, SegmentBar)
	self.opts = opts
	self.frame = create("Frame", {
		Name = opts.name or "SegmentBar",
		AnchorPoint = opts.anchor or Vector2.zero,
		Position = opts.position or UDim2.new(),
		Size = opts.size,
		BackgroundTransparency = 1,
		Parent = opts.parent,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, opts.gap or 3),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	self.chips = {}
	self.count = 0
	self.trail = nil -- trail health value
	self.trailHold = 0
	return self
end

function SegmentBar:_rebuild(count: number)
	for _, chip in self.chips do
		chip.root:Destroy()
	end
	self.chips = {}
	self.count = count
	local opts = self.opts
	local gap = opts.gap or 3
	local radius = opts.radius or 3
	for i = 1, count do
		local root = create("Frame", {
			Name = "Chip" .. i,
			LayoutOrder = i,
			-- equal widths that leave room for the gaps
			Size = UDim2.new(1 / count, -gap * (count - 1) / count, 1, 0),
			BackgroundColor3 = opts.back or Color3.fromRGB(14, 12, 16),
			BackgroundTransparency = opts.backTransparency or 0.25,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Parent = self.frame,
		}, { UIKit.corner(radius) })
		local outline = UIKit.stroke(opts.outline or Color3.new(0, 0, 0), opts.outlineThickness or 1, opts.outlineTransparency or 0.35)
		outline.Parent = root
		local function layer(color, z)
			return create("Frame", {
				Size = UDim2.fromScale(0, 1),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				ZIndex = z,
				Parent = root,
			}, {
				UIKit.corner(radius),
				-- a soft top-lit sheen so the chips read as glossy plates
				create("UIGradient", {
					Rotation = 90,
					Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 200)),
				}),
			})
		end
		local trail = layer(opts.trail or UIKit.LOW, 1)
		local fill = layer(opts.fill or UIKit.HEALTH, 2)
		local shield = layer(opts.shield or UIKit.SHIELD, 3)
		local glow
		if opts.glow then
			glow = UIKit.stroke(opts.fill or UIKit.HEALTH, 2, 1)
			glow.Parent = fill
		end
		self.chips[i] = { root = root, trail = trail, fill = fill, shield = shield, glow = glow, outline = outline }
	end
end

local function span(frame: Frame, from: number, to: number)
	-- show [from, to] of a chip (fractions 0..1)
	from, to = math.clamp(from, 0, 1), math.clamp(to, 0, 1)
	if to <= from then
		frame.Visible = false
		return
	end
	frame.Visible = true
	frame.Position = UDim2.fromScale(from, 0)
	frame.Size = UDim2.fromScale(to - from, 1)
end

-- health, max, overshield; dt drives the trail. Returns nothing.
function SegmentBar:set(health: number, max: number, overshield: number?, dt: number?)
	overshield = overshield or 0
	health = math.max(0, health)
	max = math.max(1, max)
	local total = math.max(max, health + overshield)
	local step = self.opts.step
	if type(step) == "function" then
		step = step(total)
	end
	step = step or 250
	local count = math.max(1, math.ceil(total / step - 1e-6))
	if count ~= self.count then
		self:_rebuild(count)
	end

	-- trail: holds a moment after a hit, then drains to the health; jumps up with heals
	local now = os.clock()
	local trail = self.trail or health
	if health >= trail then
		trail = health
		self.trailHold = now + (self.opts.trailHold or 0.45)
	elseif now > self.trailHold then
		trail = math.max(health, trail - (dt or 0) * total * (self.opts.trailSpeed or 0.9))
	end
	self.trail = trail

	for i, chip in self.chips do
		local a = (i - 1) * step
		local b = math.min(i * step, total)
		local width = math.max(b - a, 1)
		-- the last chip may cover less than a full step: shrink it so every chip is the same "health per pixel"
		if i == count and count > 1 then
			chip.root.Size = UDim2.new((b - a) / total, -(self.opts.gap or 3) * (count - 1) / count, 1, 0)
		elseif count > 1 then
			chip.root.Size = UDim2.new(step / total, -(self.opts.gap or 3) * (count - 1) / count, 1, 0)
		end
		span(chip.fill, 0, (health - a) / width)
		span(chip.trail, 0, (trail - a) / width)
		span(chip.shield, (health - a) / width, (health + overshield - a) / width)
		if chip.glow then
			chip.glow.Transparency = if health >= b then 0.72 else 1
		end
	end
end

function SegmentBar:setColors(fill: Color3?, trail: Color3?, shield: Color3?)
	for _, chip in self.chips do
		if fill then
			chip.fill.BackgroundColor3 = fill
			if chip.glow then
				chip.glow.Color = fill
			end
		end
		if trail then
			chip.trail.BackgroundColor3 = trail
		end
		if shield then
			chip.shield.BackgroundColor3 = shield
		end
	end
	if fill then
		self.opts.fill = fill
	end
	if trail then
		self.opts.trail = trail
	end
	if shield then
		self.opts.shield = shield
	end
end

-- Forget the trail (new target / respawn) so it doesn't drain from an old value
function SegmentBar:reset()
	self.trail = nil
end

return SegmentBar
