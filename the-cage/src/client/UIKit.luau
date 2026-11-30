--!strict
-- Tiny UI toolkit: declarative instance creation + the B3 look (concrete, chalk, sodium orange).

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)

local UI = {}

UI.Colors = {
	Bg = Color3.fromRGB(9, 9, 11),
	Panel = Color3.fromRGB(17, 17, 19),
	PanelLight = Color3.fromRGB(28, 28, 31),
	Line = Color3.fromRGB(52, 52, 56),
	Chalk = Color3.fromRGB(238, 236, 228),
	Muted = Color3.fromRGB(140, 138, 132),
	Accent = Color3.fromRGB(255, 148, 40),
	AccentDim = Color3.fromRGB(150, 86, 24),
	Blood = Color3.fromRGB(196, 28, 28),
	Good = Color3.fromRGB(90, 210, 120),
	Steel = Color3.fromRGB(120, 170, 220),
}

UI.Fonts = {
	Chalk = Enum.Font.PermanentMarker,
	Head = Enum.Font.Oswald,
	Body = Enum.Font.GothamMedium,
	Bold = Enum.Font.GothamBold,
	Black = Enum.Font.GothamBlack,
}

type Props = { [any]: any }

-- UI.new("Frame", { Size = ..., [UI.Children] = {...} })
UI.Children = newproxy(false)

function UI.new(className: string, props: Props?): any
	local inst = Instance.new(className)
	local children = nil
	if props then
		for k, v in props do
			if k == UI.Children then
				children = v
			elseif typeof(k) == "string" then
				(inst :: any)[k] = v
			end
		end
	end
	if inst:IsA("GuiObject") and not (props and props.BorderSizePixel) then
		(inst :: any).BorderSizePixel = 0
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	return inst
end

function UI.corner(r: number?): UICorner
	return UI.new("UICorner", { CornerRadius = UDim.new(0, r or 6) })
end

function UI.stroke(color: Color3?, thickness: number?, transparency: number?): UIStroke
	return UI.new("UIStroke", { Color = color or UI.Colors.Line, Thickness = thickness or 1, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function UI.padding(px: number): UIPadding
	local u = UDim.new(0, px)
	return UI.new("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u })
end

function UI.list(dir: Enum.FillDirection?, pad: number?, align: Enum.HorizontalAlignment?): UIListLayout
	return UI.new("UIListLayout", {
		FillDirection = dir or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, pad or 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	})
end

function UI.text(props: Props): TextLabel
	local defaults: Props = {
		BackgroundTransparency = 1,
		TextColor3 = UI.Colors.Chalk,
		Font = UI.Fonts.Body,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
	}
	for k, v in props do
		defaults[k] = v
	end
	return UI.new("TextLabel", defaults)
end

function UI.tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

function UI.click()
	local id = Config.SOUNDS.Click
	if id ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = 0.35
		s.Parent = SoundService
		s:Play()
		s.Ended:Connect(function()
			s:Destroy()
		end)
	end
end

-- Primary button: dark slab, orange edge bar + glow on hover, press squash.
function UI.button(props: Props, onClick: () -> ()): TextButton
	local primary = props.Primary == true
	local b = UI.new("TextButton", {
		Size = props.Size or UDim2.fromOffset(220, 46),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		BackgroundColor3 = if primary then UI.Colors.Accent else UI.Colors.PanelLight,
		AutoButtonColor = false,
		Text = "",
		Name = props.Name or "Button",
		[UI.Children] = {
			UI.corner(4),
			UI.stroke(if primary then UI.Colors.Accent else UI.Colors.Line, 1, 0),
			UI.text({
				Name = "Label",
				Size = UDim2.fromScale(1, 1),
				Text = props.Text or "BUTTON",
				Font = UI.Fonts.Head,
				TextSize = props.TextSize or 20,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = if primary then UI.Colors.Bg else UI.Colors.Chalk,
			}),
		},
	})
	local scale = UI.new("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		UI.tween(b, 0.15, { BackgroundColor3 = if primary then Color3.fromRGB(255, 176, 90) else UI.Colors.Line })
		UI.tween(scale, 0.15, { Scale = 1.03 })
	end)
	b.MouseLeave:Connect(function()
		UI.tween(b, 0.2, { BackgroundColor3 = if primary then UI.Colors.Accent else UI.Colors.PanelLight })
		UI.tween(scale, 0.2, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function()
		UI.tween(scale, 0.06, { Scale = 0.96 })
	end)
	b.MouseButton1Up:Connect(function()
		UI.tween(scale, 0.12, { Scale = 1.03 })
	end)
	b.Activated:Connect(function()
		UI.click()
		onClick()
	end)
	return b
end

-- Segmented toggle: returns frame + setter
function UI.segmented(options: { string }, initial: number, onChange: (number) -> (), width: number?): (Frame, (number) -> ())
	local frame = UI.new("Frame", {
		Size = UDim2.fromOffset(width or 240, 34),
		BackgroundColor3 = UI.Colors.Bg,
		[UI.Children] = { UI.corner(4), UI.stroke(UI.Colors.Line), UI.list(Enum.FillDirection.Horizontal, 0) },
	})
	local buttons: { TextButton } = {}
	local function set(i: number)
		for j, b in buttons do
			local on = j == i
			UI.tween(b, 0.15, { BackgroundTransparency = if on then 0 else 1 })
			local label = b:FindFirstChild("Label") :: TextLabel
			label.TextColor3 = if on then UI.Colors.Bg else UI.Colors.Muted
		end
	end
	for i, name in options do
		local b = UI.new("TextButton", {
			Size = UDim2.new(1 / #options, 0, 1, 0),
			BackgroundColor3 = UI.Colors.Accent,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = i,
			Parent = frame,
			[UI.Children] = {
				UI.corner(4),
				UI.text({ Name = "Label", Size = UDim2.fromScale(1, 1), Text = name, Font = UI.Fonts.Head, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center }),
			},
		})
		b.Activated:Connect(function()
			UI.click()
			set(i)
			onChange(i)
		end)
		table.insert(buttons, b)
	end
	set(initial)
	return frame, set
end

-- Horizontal bar with a delayed "damage trail" behind the fill
function UI.bar(props: Props): (Frame, (number, boolean?) -> ())
	local frame = UI.new("Frame", {
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundColor3 = Color3.fromRGB(20, 20, 22),
		BackgroundTransparency = 0.1,
		ClipsDescendants = true,
		[UI.Children] = { UI.corner(props.Corner or 3), UI.stroke(Color3.fromRGB(0, 0, 0), 1, 0.4) },
	})
	local flip = props.Flip == true
	local anchor = if flip then Vector2.new(1, 0) else Vector2.new(0, 0)
	local pos = if flip then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 0)
	local trail = UI.new("Frame", { AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.15, Parent = frame, [UI.Children] = { UI.corner(props.Corner or 3) } })
	local fill = UI.new("Frame", {
		AnchorPoint = anchor,
		Position = pos,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = props.Color or UI.Colors.Blood,
		Parent = frame,
		[UI.Children] = {
			UI.corner(props.Corner or 3),
			UI.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)) }),
		},
	})
	local current = 1
	local function set(frac: number, instant: boolean?)
		frac = math.clamp(frac, 0, 1)
		if instant then
			fill.Size = UDim2.fromScale(frac, 1)
			trail.Size = UDim2.fromScale(frac, 1)
		else
			UI.tween(fill, 0.12, { Size = UDim2.fromScale(frac, 1) })
			if frac < current then
				task.delay(0.35, function()
					UI.tween(trail, 0.5, { Size = UDim2.fromScale(frac, 1) }, Enum.EasingStyle.Quad)
				end)
			else
				UI.tween(trail, 0.12, { Size = UDim2.fromScale(frac, 1) })
			end
		end
		current = frac
	end
	return frame, set
end

-- Edge vignette made from four gradient frames
function UI.vignette(parent: Instance, color: Color3, thickness: number, transparency: number): Frame
	local holder = UI.new("Frame", { Name = "Vignette", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = parent, ZIndex = 0 })
	local sides = {
		{ UDim2.new(1, 0, thickness, 0), UDim2.fromScale(0, 0), 90 },
		{ UDim2.new(1, 0, thickness, 0), UDim2.fromScale(0, 1 - thickness), -90 },
		{ UDim2.new(thickness * 0.6, 0, 1, 0), UDim2.fromScale(0, 0), 0 },
		{ UDim2.new(thickness * 0.6, 0, 1, 0), UDim2.fromScale(1 - thickness * 0.6, 0), 180 },
	}
	for _, s in sides do
		UI.new("Frame", {
			Size = s[1],
			Position = s[2],
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			ZIndex = 0,
			Parent = holder,
			[UI.Children] = {
				UI.new("UIGradient", { Rotation = s[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, transparency), NumberSequenceKeypoint.new(1, 1) }) }),
			},
		})
	end
	return holder
end

-- Key glyph chip, e.g. [L]
function UI.keyChip(key: string, color: Color3?): Frame
	return UI.new("Frame", {
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = color or UI.Colors.PanelLight,
		[UI.Children] = {
			UI.corner(4),
			UI.stroke(UI.Colors.Line),
			UI.text({ Size = UDim2.fromScale(1, 1), Text = key, Font = UI.Fonts.Black, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center }),
		},
	})
end

return UI
