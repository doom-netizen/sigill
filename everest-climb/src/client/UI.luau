-- UI: shared helpers for building Roblox GUIs in code.

local UI = {}

UI.FONT = Enum.Font.Arcade
UI.BODY = Enum.Font.GothamBold
UI.EERIE = Enum.Font.SpecialElite
UI.PANEL = Color3.fromRGB(16, 22, 36)

function UI.new(class: string, props: { [string]: any }, children: { Instance }?): any
	local i = Instance.new(class)
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" then
			(i :: any)[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = i
	end
	if parent then
		i.Parent = parent
	end
	return i
end

function UI.corner(r: number): UICorner
	return UI.new("UICorner", { CornerRadius = UDim.new(0, r) })
end

function UI.stroke(color: Color3, th: number): UIStroke
	return UI.new("UIStroke", { Color = color, Thickness = th, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function UI.text(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = UI.FONT,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.5,
	}
	for k, v in props do
		base[k] = v
	end
	return UI.new("TextLabel", base)
end

function UI.button(props: { [string]: any }): TextButton
	local base: { [string]: any } = {
		Font = UI.FONT,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	local b = UI.new("TextButton", base)
	UI.corner(6).Parent = b
	return b
end

function UI.fmtTime(s: number): string
	s = math.max(0, math.floor(s))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
	end
	return string.format("%02d:%02d", s // 60, s % 60)
end

function UI.has(list: string?, id: string): boolean
	return string.find("," .. (list or "") .. ",", "," .. id .. ",", 1, true) ~= nil
end

return UI
