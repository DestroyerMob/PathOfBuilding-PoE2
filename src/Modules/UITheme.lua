-- Path of Building
--
-- Module: UI Theme
-- Colours and frame drawing shared by the controls, so the interface can look like Path of Exile 2
-- (dark stone panels, bronze borders, gold highlights) or keep the classic grey boxes.
--
local m_floor = math.floor
local m_max = math.max
local m_min = math.min

UITheme = { }
local theme = UITheme

local palettes = {
	poe2 = {
		border = {
			normal = { 0.38, 0.30, 0.19 },
			hover = { 0.80, 0.65, 0.38 },
			active = { 0.88, 0.72, 0.42 },
			focus = { 0.90, 0.74, 0.44 },
			disabled = { 0.19, 0.16, 0.12 },
		},
		fill = {
			normal = { 0.070, 0.058, 0.046 },
			hover = { 0.150, 0.118, 0.078 },
			active = { 0.200, 0.150, 0.085 },
			pressed = { 0.300, 0.228, 0.130 },
			disabled = { 0.040, 0.035, 0.030 },
			field = { 0.020, 0.018, 0.016 },
			fieldFocus = { 0.055, 0.046, 0.036 },
		},
		text = {
			normal = { 0.92, 0.86, 0.72 },
			disabled = { 0.40, 0.36, 0.30 },
			dim = { 0.62, 0.56, 0.46 },
			title = { 0.93, 0.79, 0.52 },
		},
		window = {
			shadow = { 0, 0, 0, 0.55 },
			outer = { 0.22, 0.17, 0.11 },
			trim = { 0.66, 0.53, 0.32 },
			fill = { 0.043, 0.038, 0.033 },
			headerTop = { 0.150, 0.115, 0.075 },
			headerBottom = { 0.060, 0.050, 0.040 },
			ornament = { 0.86, 0.71, 0.43 },
		},
		background = { 0.032, 0.029, 0.026 },
	},
	-- The original Path of Building look
	classic = {
		border = {
			normal = { 0.5, 0.5, 0.5 },
			hover = { 1, 1, 1 },
			active = { 1, 1, 1 },
			focus = { 1, 1, 1 },
			disabled = { 0.33, 0.33, 0.33 },
		},
		fill = {
			normal = { 0, 0, 0 },
			hover = { 0.33, 0.33, 0.33 },
			active = { 0.33, 0.33, 0.33 },
			pressed = { 0.5, 0.5, 0.5 },
			disabled = { 0, 0, 0 },
			field = { 0, 0, 0 },
			fieldFocus = { 0.15, 0.15, 0.15 },
		},
		text = {
			normal = { 1, 1, 1 },
			disabled = { 0.33, 0.33, 0.33 },
			dim = { 0.66, 0.66, 0.66 },
			title = { 1, 1, 1 },
		},
		window = {
			shadow = { 0, 0, 0, 0 },
			outer = { 0.8, 0.8, 0.8 },
			trim = { 0.8, 0.8, 0.8 },
			fill = { 0.1, 0.1, 0.1 },
			headerTop = { 0.1, 0.1, 0.1 },
			headerBottom = { 0.1, 0.1, 0.1 },
			ornament = { 1, 1, 1 },
		},
		background = { 8 / 255, 12 / 255, 17 / 255 },
	},
}

-- True unless the Classic interface is picked in Options
function theme.IsPoE2()
	return not (main and main.classicUI)
end

function theme.Palette()
	return theme.IsPoE2() and palettes.poe2 or palettes.classic
end

local function setColor(col, alpha)
	SetDrawColor(col[1], col[2], col[3], alpha or col[4] or 1)
end

function theme.SetBorderColor(state)
	setColor(theme.Palette().border[state or "normal"])
end

function theme.SetFillColor(state)
	setColor(theme.Palette().fill[state or "normal"])
end

function theme.SetTextColor(state)
	setColor(theme.Palette().text[state or "normal"])
end

function theme.GetColor(group, state)
	return theme.Palette()[group][state]
end

-- Colour code for text drawn with DrawString, so strings can start in the theme's colours
function theme.TextCode(state)
	local col = theme.Palette().text[state or "normal"]
	return string.format("^x%02X%02X%02X", m_floor(col[1] * 255 + 0.5), m_floor(col[2] * 255 + 0.5), m_floor(col[3] * 255 + 0.5))
end

function theme.DrawDiamond(cx, cy, r)
	DrawImageQuad(nil, cx, cy - r, cx + r, cy, cx, cy + r, cx - r, cy)
end

-- A control's box: border, fill and, in the Path of Exile 2 style, a faint bevel so it reads as a raised stone button
function theme.DrawBox(x, y, width, height, borderState, fillState)
	theme.SetBorderColor(borderState)
	DrawImage(nil, x, y, width, height)
	theme.SetFillColor(fillState or "normal")
	DrawImage(nil, x + 1, y + 1, width - 2, height - 2)
	if theme.IsPoE2() and width > 6 and height > 6 and fillState ~= "field" and fillState ~= "fieldFocus" then
		-- Light catches the top edge, the bottom sits in shadow
		SetDrawColor(1, 0.86, 0.6, fillState == "pressed" and 0.03 or 0.07)
		DrawImage(nil, x + 1, y + 1, width - 2, m_floor((height - 2) / 2))
		local col = theme.Palette().border[borderState or "normal"]
		SetDrawColor(col[1], col[2], col[3], 0.45)
		DrawImage(nil, x + 2, y + 1, width - 4, 1)
		SetDrawColor(0, 0, 0, 0.45)
		DrawImage(nil, x + 1, y + height - 2, width - 2, 1)
	end
end

-- A text entry box: sunk into the panel rather than raised
function theme.DrawField(x, y, width, height, borderState, focused)
	theme.DrawBox(x, y, width, height, borderState, focused and "fieldFocus" or "field")
	if theme.IsPoE2() and height > 6 then
		SetDrawColor(0, 0, 0, 0.6)
		DrawImage(nil, x + 1, y + 1, width - 2, 1)
	end
end

-- Horizontal gold rule with a diamond at each end
function theme.DrawRule(x1, x2, y)
	if x2 - x1 < 4 then
		return
	end
	setColor(theme.Palette().window.ornament, 0.75)
	DrawImage(nil, x1, y, x2 - x1, 1)
	setColor(theme.Palette().window.ornament)
	theme.DrawDiamond(x1, y + 0.5, 2.5)
	theme.DrawDiamond(x2, y + 0.5, 2.5)
end

-- A section heading: centred title between two gold rules
function theme.DrawHeading(x, y, width, label, size)
	size = size or 16
	local font = theme.IsPoE2() and "FONTIN SC" or "VAR BOLD"
	local labelWidth = DrawStringWidth(size, font, label)
	local cx = x + m_floor(width / 2)
	local midY = y + m_floor(size / 2)
	theme.DrawRule(x + 6, cx - m_floor(labelWidth / 2) - 10, midY)
	theme.DrawRule(cx + m_floor(labelWidth / 2) + 10, x + width - 6, midY)
	theme.SetTextColor("title")
	DrawString(cx, y, "CENTER_X", size, font, label)
end

local function drawCornerBracket(x, y, dx, dy, len)
	-- dx, dy point into the window from the corner
	DrawImage(nil, dx > 0 and x or x - len, y, len, 2)
	DrawImage(nil, x, dy > 0 and y or y - len, 2, len)
end

-- A window frame in the Path of Exile 2 style: shadow, dark bronze edge, gold trim, ornamented corners and a title bar.
-- Returns the height of the title bar so callers can lay out content below it.
function theme.DrawWindow(x, y, width, height, title, headerHeight)
	local pal = theme.Palette()
	local win = pal.window
	headerHeight = title and (headerHeight or 30) or 0
	if not theme.IsPoE2() then
		-- Classic: grey border and a boxed title sitting on the top edge
		SetDrawColor(0.8, 0.8, 0.8)
		DrawImage(nil, x, y, width, height)
		SetDrawColor(0.1, 0.1, 0.1)
		DrawImage(nil, x + 2, y + 2, width - 4, height - 4)
		if title then
			local titleWidth = DrawStringWidth(16, "VAR", title)
			local titleX = x + m_floor((width - titleWidth - 8) / 2)
			SetDrawColor(1, 1, 1)
			DrawImage(nil, titleX, y - 10, titleWidth + 8, 24)
			SetDrawColor(0, 0, 0)
			DrawImage(nil, titleX + 2, y - 8, titleWidth + 4, 20)
			SetDrawColor(1, 1, 1)
			DrawString(titleX + 4, y - 7, "LEFT", 16, "VAR", title)
		end
		return title and 14 or 0
	end
	setColor(win.shadow)
	DrawImage(nil, x + 4, y + 5, width, height)
	setColor(win.outer)
	DrawImage(nil, x, y, width, height)
	setColor(win.trim)
	DrawImage(nil, x + 2, y + 2, width - 4, height - 4)
	setColor(win.fill)
	DrawImage(nil, x + 3, y + 3, width - 6, height - 6)
	if headerHeight > 0 then
		-- Title bar: a warm gradient fading down into the panel
		local bands = 8
		local top, bottom = win.headerTop, win.headerBottom
		local bandHeight = (headerHeight - 3) / bands
		for i = 0, bands - 1 do
			local t = i / (bands - 1)
			SetDrawColor(top[1] + (bottom[1] - top[1]) * t, top[2] + (bottom[2] - top[2]) * t, top[3] + (bottom[3] - top[3]) * t)
			DrawImage(nil, x + 3, y + 3 + m_floor(i * bandHeight), width - 6, m_floor((i + 1) * bandHeight) - m_floor(i * bandHeight))
		end
		local titleSize = 18
		local titleWidth = DrawStringWidth(titleSize, "FONTIN SC", title)
		local cx = x + m_floor(width / 2)
		local titleY = y + m_floor((headerHeight - titleSize) / 2) + 1
		theme.SetTextColor("title")
		DrawString(cx, titleY, "CENTER_X", titleSize, "FONTIN SC", title)
		-- Rules either side of the title, and one under the bar
		local ruleY = titleY + m_floor(titleSize / 2)
		theme.DrawRule(x + 18, cx - m_floor(titleWidth / 2) - 12, ruleY)
		theme.DrawRule(cx + m_floor(titleWidth / 2) + 12, x + width - 18, ruleY)
		setColor(win.trim, 0.8)
		DrawImage(nil, x + 3, y + headerHeight, width - 6, 1)
		SetDrawColor(0, 0, 0, 0.5)
		DrawImage(nil, x + 3, y + headerHeight + 1, width - 6, 2)
	end
	-- Gold corner brackets with a diamond stud
	setColor(win.ornament)
	local len = m_min(14, m_floor(m_min(width, height) / 4))
	drawCornerBracket(x + 1, y + 1, 1, 1, len)
	drawCornerBracket(x + width - 3, y + 1, -1, 1, len)
	drawCornerBracket(x + 1, y + height - 3, 1, -1, len)
	drawCornerBracket(x + width - 3, y + height - 3, -1, -1, len)
	theme.DrawDiamond(x + 2, y + 2, 3)
	theme.DrawDiamond(x + width - 2, y + 2, 3)
	theme.DrawDiamond(x + 2, y + height - 2, 3)
	theme.DrawDiamond(x + width - 2, y + height - 2, 3)
	return headerHeight
end

-- A framed group inside a window, with its label on the top edge
function theme.DrawSectionFrame(x, y, width, height)
	if not theme.IsPoE2() then
		SetDrawColor(0.66, 0.66, 0.66)
		DrawImage(nil, x, y, width, height)
		SetDrawColor(0.1, 0.1, 0.1)
		DrawImage(nil, x + 2, y + 2, width - 4, height - 4)
		return
	end
	local win = theme.Palette().window
	setColor(win.outer)
	DrawImage(nil, x, y, width, height)
	setColor(win.fill)
	DrawImage(nil, x + 1, y + 1, width - 2, height - 2)
	setColor(win.trim, 0.35)
	DrawImage(nil, x + 1, y + 1, width - 2, 1)
end

function theme.DrawSectionLabel(x, y, label)
	if not theme.IsPoE2() then
		local labelWidth = DrawStringWidth(14, "VAR", label)
		SetDrawColor(0.66, 0.66, 0.66)
		DrawImage(nil, x + 6, y - 8, labelWidth + 6, 18)
		SetDrawColor(0, 0, 0)
		DrawImage(nil, x + 7, y - 7, labelWidth + 4, 16)
		SetDrawColor(1, 1, 1)
		DrawString(x + 9, y - 6, "LEFT", 14, "VAR", label)
		return
	end
	local win = theme.Palette().window
	local labelWidth = DrawStringWidth(14, "FONTIN SC", label)
	setColor(win.fill)
	DrawImage(nil, x + 8, y - 7, labelWidth + 16, 14)
	setColor(win.ornament)
	theme.DrawDiamond(x + 11, y, 2.5)
	theme.DrawDiamond(x + labelWidth + 21, y, 2.5)
	theme.SetTextColor("title")
	DrawString(x + 16, y - 7, "LEFT", 14, "FONTIN SC", label)
end

function theme.DrawSection(x, y, width, height, label)
	theme.DrawSectionFrame(x, y, width, height)
	if label then
		theme.DrawSectionLabel(x, y, label)
	end
end

function theme.DrawBackground(x, y, width, height)
	setColor(theme.Palette().background)
	DrawImage(nil, x, y, width, height)
end

-- Draws an "x" close glyph in a square
function theme.DrawCloseGlyph(x, y, size)
	local a, b = size * 0.25, size * 0.75
	local t = m_max(1, size * 0.08)
	DrawImageQuad(nil, x + a - t, y + a, x + a, y + a - t, x + b + t, y + b, x + b, y + b + t)
	DrawImageQuad(nil, x + b, y + a - t, x + b + t, y + a, x + a, y + b + t, x + a - t, y + b)
end

return theme
