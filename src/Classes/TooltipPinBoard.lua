-- Path of Building
--
-- Class: Tooltip Pin Board
-- Lets a hover tooltip be kept for reading. Holding Alt (Option on a Mac) keeps the hovered
-- tooltip open where it is, so the mouse can move onto it; clicking its pin button turns it
-- into a window that stays on screen, can be dragged around, and is closed with its X.
--
local ipairs = ipairs
local pairs = pairs
local t_insert = table.insert
local t_remove = table.remove
local m_max = math.max
local m_min = math.min
local m_floor = math.floor

local BUTTON_SIZE = 18
local TITLE_HEIGHT = 22
local HINT_HEIGHT = 18

---@class TooltipPinBoard
local PinBoardClass = newClass("TooltipPinBoard")

function PinBoardClass:TooltipPinBoard()
	self.pins = { }
	self.frame = 0
	return self
end

-- A copy of a tooltip that won't change when its owner rebuilds the original for another hover.
-- Rebuilding empties the tooltip's own tables (its lines and blocks) and adds new entries, so
-- copying those tables one level deep is enough; the entries themselves are shared.
local function cloneTooltip(source)
	local tooltip = new("Tooltip"):Tooltip()
	for key, value in pairs(source) do
		if key ~= "updateParams" then
			tooltip[key] = type(value) == "table" and copyTable(value, true) or value
		end
	end
	return tooltip
end

local function isInRect(cursorX, cursorY, rect)
	return rect and cursorX >= rect.x and cursorY >= rect.y and cursorX < rect.x + rect.width and cursorY < rect.y + rect.height
end

local function drawPinIcon(x, y, size, active)
	if active then
		SetDrawColor(1, 0.85, 0.45)
	else
		SetDrawColor(0.8, 0.8, 0.8)
	end
	local centreX = x + size / 2
	-- Round head, then the needle below it
	DrawImageQuad(nil, centreX, y + 2, centreX + 5, y + 6, centreX, y + 11, centreX - 5, y + 6)
	DrawImage(nil, x + 3, y + 10, size - 6, 2)
	DrawImage(nil, centreX - 1, y + 11, 2, size - 13)
end

local function drawButton(rect, hovered)
	if hovered then
		SetDrawColor(1, 1, 1)
	else
		SetDrawColor(0.5, 0.5, 0.5)
	end
	DrawImage(nil, rect.x, rect.y, rect.width, rect.height)
	if hovered then
		SetDrawColor(0.33, 0.33, 0.33)
	else
		SetDrawColor(0.1, 0.1, 0.1)
	end
	DrawImage(nil, rect.x + 1, rect.y + 1, rect.width - 2, rect.height - 2)
end

-- Called by a control each frame it would draw a hover tooltip; the pin board draws it on top,
-- with the pin button and a hint. While Alt is held the shown tooltip stays put, even if the
-- mouse moves off what it belongs to.
function PinBoardClass:ShowHover(tooltip, x, y, width, height, title)
	if self.hover and self.hover.frozen then
		return
	end
	self.hover = { tooltip = tooltip, x = x, y = y, width = width, height = height, title = title, frame = self.frame }
end

function PinBoardClass:IsHoverFrozen()
	return self.hover ~= nil and self.hover.frozen == true
end

function PinBoardClass:Pin(tooltip, x, y, title)
	t_insert(self.pins, { tooltip = cloneTooltip(tooltip), x = x, y = y - TITLE_HEIGHT, title = title or "" })
end

function PinBoardClass:Clear()
	wipeTable(self.pins)
	self.hover = nil
	self.drag = nil
end

-- The pinned window under the cursor, topmost first
function PinBoardClass:GetPinAt(cursorX, cursorY)
	for index = #self.pins, 1, -1 do
		local pin = self.pins[index]
		if isInRect(cursorX, cursorY, pin.rect) then
			return pin, index
		end
	end
end

-- Takes the mouse input meant for the pin button and the pinned windows, so it doesn't reach what's underneath
function PinBoardClass:ProcessInput(inputEvents)
	local cursorX, cursorY = GetCursorPos()
	if self.drag then
		local pin = self.drag.pin
		pin.x = m_floor(cursorX - self.drag.offsetX)
		pin.y = m_floor(cursorY - self.drag.offsetY)
	end
	for id = #inputEvents, 1, -1 do
		local event = inputEvents[id]
		local consumed = false
		if event.type == "KeyDown" and event.key == "LEFTBUTTON" then
			if self.hover and isInRect(cursorX, cursorY, self.hover.pinRect) then
				local hover = self.hover
				self:Pin(hover.tooltip, hover.drawX, hover.drawY, hover.title)
				self.hover = nil
				consumed = true
			else
				local pin, index = self:GetPinAt(cursorX, cursorY)
				if pin then
					if isInRect(cursorX, cursorY, pin.closeRect) then
						t_remove(self.pins, index)
					else
						-- Bring it to the front and start dragging
						t_remove(self.pins, index)
						t_insert(self.pins, pin)
						self.drag = { pin = pin, offsetX = cursorX - pin.x, offsetY = cursorY - pin.y }
					end
					consumed = true
				end
			end
		elseif event.type == "KeyUp" and event.key == "LEFTBUTTON" and self.drag then
			self.drag = nil
			consumed = true
		elseif event.key and event.key:match("BUTTON") or event.key == "WHEELUP" or event.key == "WHEELDOWN" then
			consumed = self:GetPinAt(cursorX, cursorY) ~= nil
		end
		-- A tooltip held open with Alt sits over other controls; clicks on it shouldn't reach them
		if not consumed and self:IsHoverFrozen() and event.key and event.key:match("BUTTON") and isInRect(cursorX, cursorY, self.hover.rect) then
			consumed = true
		end
		if consumed then
			t_remove(inputEvents, id)
		end
	end
end

function PinBoardClass:DrawPin(pin, viewPort, cursorX, cursorY)
	local tooltip = pin.tooltip
	local width = pin.width or tooltip:GetSize()
	-- Keep at least the title bar on screen
	pin.x = m_max(viewPort.x - width + 60, m_min(pin.x, viewPort.x + viewPort.width - 60))
	pin.y = m_max(viewPort.y, m_min(pin.y, viewPort.y + viewPort.height - TITLE_HEIGHT))
	local _, _, _, _, drawWidth, drawHeight = tooltip:Draw(pin.x, pin.y + TITLE_HEIGHT, nil, nil, viewPort)
	pin.width = drawWidth or width
	local bodyHeight = drawHeight or 0

	-- Title bar, for dragging, with the close button
	SetDrawColor(0.55, 0.45, 0.25)
	DrawImage(nil, pin.x, pin.y, pin.width, TITLE_HEIGHT)
	SetDrawColor(0.16, 0.13, 0.09)
	DrawImage(nil, pin.x + 1, pin.y + 1, pin.width - 2, TITLE_HEIGHT - 1)
	drawPinIcon(pin.x + 3, pin.y + 2, BUTTON_SIZE, true)
	pin.closeRect = { x = pin.x + pin.width - BUTTON_SIZE - 2, y = pin.y + 2, width = BUTTON_SIZE, height = BUTTON_SIZE }
	DrawString(pin.x + BUTTON_SIZE + 6, pin.y + 3, "LEFT", 16, "VAR", "^xE0C890" .. pin.title)
	local closeHovered = isInRect(cursorX, cursorY, pin.closeRect)
	drawButton(pin.closeRect, closeHovered)
	local rect = pin.closeRect
	SetDrawColor(closeHovered and 1 or 0.8, closeHovered and 1 or 0.8, closeHovered and 1 or 0.8)
	DrawImageQuad(nil, rect.x + 4, rect.y + 5, rect.x + 5, rect.y + 4, rect.x + rect.width - 4, rect.y + rect.height - 5, rect.x + rect.width - 5, rect.y + rect.height - 4)
	DrawImageQuad(nil, rect.x + rect.width - 5, rect.y + 4, rect.x + rect.width - 4, rect.y + 5, rect.x + 5, rect.y + rect.height - 4, rect.x + 4, rect.y + rect.height - 5)
	pin.rect = { x = pin.x, y = pin.y, width = pin.width, height = TITLE_HEIGHT + bodyHeight }
end

function PinBoardClass:DrawHover(viewPort, cursorX, cursorY)
	local hover = self.hover
	local _, _, drawX, drawY, drawWidth, drawHeight = hover.tooltip:Draw(hover.x, hover.y, hover.width, hover.height, viewPort)
	if not drawX then
		return
	end
	hover.drawX, hover.drawY = drawX, drawY
	hover.rect = { x = drawX, y = drawY, width = drawWidth, height = drawHeight }
	hover.pinRect = { x = drawX + drawWidth - BUTTON_SIZE - 4, y = drawY + 4, width = BUTTON_SIZE, height = BUTTON_SIZE }
	local pinHovered = isInRect(cursorX, cursorY, hover.pinRect)
	drawButton(hover.pinRect, pinHovered)
	drawPinIcon(hover.pinRect.x, hover.pinRect.y, BUTTON_SIZE, pinHovered)

	-- A hint under the tooltip saying how to keep it
	local hint = hover.frozen and "Click the pin to keep this on screen.  Let go of Alt to close it."
		or "Hold Alt (Option on Mac) to keep this open, then click the pin."
	local hintY = drawY + drawHeight
	if hintY + HINT_HEIGHT > viewPort.y + viewPort.height then
		hintY = drawY - HINT_HEIGHT
	end
	SetDrawColor(0, 0, 0, 0.85)
	DrawImage(nil, drawX, hintY, drawWidth, HINT_HEIGHT)
	DrawString(drawX + 6, hintY + 2, "LEFT", 14, "VAR", (hover.frozen and "^xE0C890" or "^8") .. hint)
end

-- Draws the pinned windows and the current hover tooltip on top of everything else
function PinBoardClass:Draw(viewPort)
	local cursorX, cursorY = GetCursorPos()
	local hover = self.hover
	if hover then
		if IsKeyDown("ALT") then
			if not hover.frozen then
				-- Keep a copy, so hovering something else on the way to the pin doesn't change it
				hover.tooltip = cloneTooltip(hover.tooltip)
				hover.frozen = true
			end
		elseif hover.frozen or hover.frame ~= self.frame then
			-- Alt was let go, or the control stopped showing its tooltip
			self.hover = nil
		end
	end
	for _, pin in ipairs(self.pins) do
		self:DrawPin(pin, viewPort, cursorX, cursorY)
	end
	if self.hover then
		self:DrawHover(viewPort, cursorX, cursorY)
	end
	self.frame = self.frame + 1
end
