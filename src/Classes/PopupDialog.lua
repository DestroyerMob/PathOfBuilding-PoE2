-- Path of Building
--
-- Class: Popup Dialog
-- Popup Dialog Box with a configurable list of controls
--
local m_floor = math.floor

-- Height of the Path of Exile 2 style title bar drawn above a dialog
local POPUP_TITLE_HEIGHT = 28

---@class PopupDialog: ControlHost, Control
local PopupDialogClass = newClass("PopupDialog", "ControlHost", "Control")

function PopupDialogClass:PopupDialog(width, height, title, controls, enterControl, defaultControl, escapeControl, scrollBarFunc, resizeFunc)
	self:ControlHost()
	self:Control(nil, {0, 0, width, height})
	self.x = function()
		return m_floor((main.screenW - width) / 2)
	end
	self.y = function()
		-- Leave room for the title bar above the dialog
		return m_floor((main.screenH - height) / 2) + (UITheme.IsPoE2() and m_floor(POPUP_TITLE_HEIGHT / 2) or 0)
	end
	self.title = title
	self.controls = controls
	self.enterControl = enterControl
	self.escapeControl = escapeControl
	for id, control in pairs(self.controls) do
		if not control.anchor.point then
			control:SetAnchor("TOP", self, "TOP")
		elseif not control.anchor.other then
			control.anchor.other = self
		elseif type(control.anchor.other) ~= "table" then
			control.anchor.other = self.controls[control.anchor.other]
		end
	end
	if defaultControl then
		self:SelectControl(self.controls[defaultControl])
	end
	-- allow scrollbar functionality inside of popups
	self.scrollBarFunc = scrollBarFunc
	-- allow resizing of popup
	self.resizeFunc = resizeFunc
	return self
end

function PopupDialogClass:Draw(viewPort)
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	-- Draw the window frame. In the Path of Exile 2 style the title bar sits on top of the dialog,
	-- so the controls laid out inside it keep their places.
	local title = self:GetProperty("title")
	if UITheme.IsPoE2() then
		UITheme.DrawWindow(x, y - POPUP_TITLE_HEIGHT, width, height + POPUP_TITLE_HEIGHT, title, POPUP_TITLE_HEIGHT)
	else
		UITheme.DrawWindow(x, y, width, height, title)
	end
	SetDrawColor(1, 1, 1)
	if self.scrollBarFunc then
		self.scrollBarFunc()
	end
	if self.resizeFunc then
		self.resizeFunc()
	end
	-- Draw controls
	self:DrawControls(viewPort)
end

function PopupDialogClass:ProcessInput(inputEvents, viewPort)
	self:ProcessControlsInput(inputEvents, viewPort)
	for id, event in ipairs(inputEvents) do
		if event.type == "KeyDown" then
			if event.key == "ESCAPE" then
				if self.escapeControl then
					self.controls[self.escapeControl]:Click()
				else
					main:ClosePopup()
				end
				return
			elseif event.key == "RETURN" then
				if self.enterControl then
					self.controls[self.enterControl]:Click()
					return
				end
			end
		elseif self.scrollBarFunc and event.type == "KeyUp" then
			if self.controls.scrollBar:IsScrollDownKey(event.key) then
				self.controls.scrollBar:Scroll(1)
			elseif self.controls.scrollBar:IsScrollUpKey(event.key) then
				self.controls.scrollBar:Scroll(-1)
			end
		end
	end
end