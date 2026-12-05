-- Path of Building
--
-- Class: Side Window
-- A panel that slides in from the left or right edge of the build view, like Path of Exile 2's
-- Character and Inventory panels. Subclasses draw their content with DrawContent(x, y, width) and
-- return its height; the window scrolls when the content is taller than the window.
--
local m_floor = math.floor
local m_max = math.max
local m_min = math.min
local t_remove = table.remove

local SLIDE_TIME = 0.14 -- seconds to slide fully in or out
local HEADER_HEIGHT = 30
local CLOSE_SIZE = 18
local SCROLL_STEP = 40

---@class SideWindow: ControlHost, Control
local SideWindowClass = newClass("SideWindow", "ControlHost", "Control")

function SideWindowClass:SideWindow(side, width, title)
	self:ControlHost()
	self:Control(nil, { 0, 0, width, 0 })
	self.side = side
	self.windowWidth = width
	self.title = title
	self.isOpen = false
	self.openFrac = 0
	self.scrollY = 0
	self.contentHeight = 0
	self.hotspots = { }
	return self
end

function SideWindowClass:IsOpen()
	return self.isOpen
end

-- True while the window is on screen at all, including while it slides out
function SideWindowClass:IsVisible()
	return self.isOpen or self.openFrac > 0
end

function SideWindowClass:Open()
	if not self.isOpen then
		self.isOpen = true
		self.lastTime = nil
		self.scrollY = 0
		if not main.showAnimations then
			self.openFrac = 1
		end
	end
end

function SideWindowClass:Close()
	if self.isOpen then
		self.isOpen = false
		self.lastTime = nil
		if not main.showAnimations then
			self.openFrac = 0
		end
	end
end

function SideWindowClass:Toggle()
	if self.isOpen then
		self:Close()
	else
		self:Open()
	end
end

function SideWindowClass:UpdateSlide()
	local target = self.isOpen and 1 or 0
	if self.openFrac == target then
		self.lastTime = nil
		return
	end
	local now = GetTime() / 1000
	local dt = self.lastTime and (now - self.lastTime) or 0
	self.lastTime = now
	-- Always move a little each frame so the slide finishes even if the clock stalls
	local step = m_max(dt / SLIDE_TIME, 0.08)
	if target > self.openFrac then
		self.openFrac = m_min(1, self.openFrac + step)
	else
		self.openFrac = m_max(0, self.openFrac - step)
	end
end

-- The window's rectangle inside the given view port, taking the slide into account
function SideWindowClass:GetWindowRect(viewPort)
	local width = m_min(self.windowWidth, viewPort.width)
	-- Ease out, so the window decelerates as it settles
	local t = 1 - (1 - self.openFrac) ^ 3
	local x
	if self.side == "LEFT" then
		x = viewPort.x - width + m_floor(width * t)
	else
		x = viewPort.x + viewPort.width - m_floor(width * t)
	end
	return x, viewPort.y, width, viewPort.height
end

-- How much of the view port's width the window covers on its side
function SideWindowClass:GetCoveredWidth(viewPort)
	if not self:IsVisible() then
		return 0
	end
	local x, _, width = self:GetWindowRect(viewPort)
	if self.side == "LEFT" then
		return m_max(0, x + width - viewPort.x)
	else
		return m_max(0, viewPort.x + viewPort.width - x)
	end
end

function SideWindowClass:IsMouseOverWindow(viewPort)
	if not self:IsVisible() or not viewPort then
		return false
	end
	local x, y, width, height = self:GetWindowRect(viewPort)
	local cx, cy = GetCursorPos()
	return cx >= x and cx < x + width and cy >= y and cy < y + height
end

function SideWindowClass:GetCloseRect(viewPort)
	local x, y, width = self:GetWindowRect(viewPort)
	return x + width - CLOSE_SIZE - 10, y + m_floor((HEADER_HEIGHT - CLOSE_SIZE) / 2) + 1, CLOSE_SIZE, CLOSE_SIZE
end

local function inRect(px, py, x, y, width, height)
	return px >= x and px < x + width and py >= y and py < y + height
end

-- Register a clickable area while drawing content: { x, y, width, height, onClick, onHover }
function SideWindowClass:AddHotspot(x, y, width, height, onClick, onHover)
	self.hotspots[#self.hotspots + 1] = { x = x, y = y, width = width, height = height, onClick = onClick, onHover = onHover }
end

function SideWindowClass:GetHotspotAt(cx, cy)
	for i = #self.hotspots, 1, -1 do
		local spot = self.hotspots[i]
		if inRect(cx, cy, spot.x, spot.y, spot.width, spot.height) then
			return spot
		end
	end
end

function SideWindowClass:GetContentRegion(viewPort)
	local x, y, width, height = self:GetWindowRect(viewPort)
	return x + 4, y + HEADER_HEIGHT + 3, width - 8, height - HEADER_HEIGHT - 7
end

function SideWindowClass:ScrollBy(delta, viewPort)
	local _, _, _, height = self:GetContentRegion(viewPort)
	local maxScroll = m_max(0, self.contentHeight - height)
	self.scrollY = m_max(0, m_min(maxScroll, self.scrollY + delta))
end

-- Takes the mouse events that land on the window so the tab underneath doesn't also act on them
function SideWindowClass:ProcessInput(inputEvents, viewPort)
	if not self:IsVisible() then
		return
	end
	local cx, cy = GetCursorPos()
	local over = self:IsMouseOverWindow(viewPort)
	for i = #inputEvents, 1, -1 do
		local event = inputEvents[i]
		if event and (event.type == "KeyDown" or event.type == "KeyUp") then
			local key = event.key
			local isMouse = key:match("BUTTON") or key == "WHEELUP" or key == "WHEELDOWN"
			if isMouse and (over or self.pressed) then
				if event.type == "KeyDown" and key == "LEFTBUTTON" and over then
					self.pressed = { x = cx, y = cy }
				elseif event.type == "KeyUp" and key == "LEFTBUTTON" and self.pressed then
					local start = self.pressed
					self.pressed = nil
					if self.isOpen and over then
						if inRect(cx, cy, self:GetCloseRect(viewPort)) and inRect(start.x, start.y, self:GetCloseRect(viewPort)) then
							self:Close()
						else
							local spot = self:GetHotspotAt(cx, cy)
							if spot and spot.onClick and spot == self:GetHotspotAt(start.x, start.y) then
								spot.onClick()
							end
						end
					end
				elseif event.type == "KeyUp" and key == "WHEELDOWN" and over then
					self:ScrollBy(SCROLL_STEP, viewPort)
				elseif event.type == "KeyUp" and key == "WHEELUP" and over then
					self:ScrollBy(-SCROLL_STEP, viewPort)
				end
				t_remove(inputEvents, i)
			end
		end
	end
end

-- Override in subclasses: draw the content with its top at y and return its height
function SideWindowClass:DrawContent(x, y, width)
	return 0
end

function SideWindowClass:Draw(viewPort)
	self:UpdateSlide()
	if not self:IsVisible() then
		return
	end
	self.lastViewPort = viewPort
	local x, y, width, height = self:GetWindowRect(viewPort)
	if UITheme.IsPoE2() then
		UITheme.DrawWindow(x, y, width, height, self.title, HEADER_HEIGHT)
	else
		-- Classic look: a plain grey frame with the title in its top bar
		UITheme.DrawWindow(x, y, width, height)
		SetDrawColor(0.2, 0.2, 0.2)
		DrawImage(nil, x + 2, y + 2, width - 4, HEADER_HEIGHT - 2)
		SetDrawColor(1, 1, 1)
		DrawString(x + 10, y + 7, "LEFT", 16, "VAR BOLD", self.title)
	end

	-- Close button
	local closeX, closeY, closeW, closeH = self:GetCloseRect(viewPort)
	local cx, cy = GetCursorPos()
	local closeHover = inRect(cx, cy, closeX, closeY, closeW, closeH)
	UITheme.DrawBox(closeX, closeY, closeW, closeH, closeHover and "hover" or "normal", closeHover and "hover" or "normal")
	UITheme.SetBorderColor(closeHover and "focus" or "hover")
	UITheme.DrawCloseGlyph(closeX, closeY, closeW)

	-- Content, clipped to the window and scrolled
	local contentX, contentY, contentW, contentH = self:GetContentRegion(viewPort)
	wipeTable(self.hotspots)
	SetViewport(contentX, contentY, contentW, contentH)
	self.drawOriginX, self.drawOriginY = contentX, contentY - self.scrollY
	self.contentHeight = self:DrawContent(0, -self.scrollY, contentW) or 0
	SetViewport()
	-- Hotspots were registered in content coordinates: move them to the screen, and drop the parts scrolled out of view
	for i = #self.hotspots, 1, -1 do
		local spot = self.hotspots[i]
		spot.x = spot.x + contentX
		spot.y = spot.y + contentY
		local top, bottom = m_max(spot.y, contentY), m_min(spot.y + spot.height, contentY + contentH)
		if bottom <= top then
			t_remove(self.hotspots, i)
		else
			spot.y, spot.height = top, bottom - top
		end
	end
	self:ScrollBy(0, viewPort)

	-- Scroll hint: a thin bronze bar on the window's inner edge
	if self.contentHeight > contentH then
		local trackX = self.side == "LEFT" and (contentX + contentW - 3) or contentX
		local knobH = m_max(20, m_floor(contentH * contentH / self.contentHeight))
		local knobY = contentY + m_floor((contentH - knobH) * self.scrollY / (self.contentHeight - contentH))
		UITheme.SetBorderColor("normal")
		DrawImage(nil, trackX, contentY, 3, contentH)
		UITheme.SetBorderColor("hover")
		DrawImage(nil, trackX, knobY, 3, knobH)
	end

	-- Hover feedback for content
	if self.isOpen and inRect(cx, cy, contentX, contentY, contentW, contentH) then
		local spot = self:GetHotspotAt(cx, cy)
		if spot and spot.onHover then
			spot.onHover(spot)
		end
	end
	SetDrawColor(1, 1, 1)
end

return SideWindowClass
