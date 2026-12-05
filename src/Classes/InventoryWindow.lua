-- Path of Building
--
-- Class: Inventory Window
-- Path of Exile 2 style Inventory panel (I): the equipped items laid out like the character's paper doll,
-- sliding in from the right. Hover an item for its tooltip (hold Alt to keep it, then pin it); click one to edit it.
--
local m_floor = math.floor
local m_max = math.max
local m_min = math.min
local s_format = string.format

---@class InventoryWindow: SideWindow
local InventoryWindowClass = newClass("InventoryWindow", "SideWindow")

local CELL = 36
local GRID_COLUMNS = 10

-- Slot layout in grid cells: column, row, width, height. Matches the in game arrangement:
-- weapons either side, helmet over body armour, rings beside it, gloves, belt and boots below, then flasks and charms.
local LAYOUT = {
	{ slot = "Weapon 1", col = 0, row = 0.6, w = 2, h = 4, icon = "icon_weapon" },
	{ slot = "Helmet", col = 4, row = 0, w = 2, h = 2, icon = "icon_helmet" },
	{ slot = "Weapon 2", col = 8, row = 0.6, w = 2, h = 4, icon = "icon_weapon_2" },
	{ slot = "Amulet", col = 6.35, row = 1.1, w = 1, h = 1, icon = "icon_amulet" },
	{ slot = "Body Armour", col = 4, row = 2.2, w = 2, h = 3, icon = "icon_body_armour" },
	{ slot = "Ring 1", col = 2.65, row = 3.2, w = 1, h = 1, icon = "icon_ring_left" },
	{ slot = "Ring 2", col = 6.35, row = 3.2, w = 1, h = 1, icon = "icon_ring_right" },
	{ slot = "Gloves", col = 1.4, row = 4.9, w = 2, h = 2, icon = "icon_gloves" },
	{ slot = "Belt", col = 4, row = 5.4, w = 2, h = 1, icon = "icon_belt" },
	{ slot = "Boots", col = 6.6, row = 4.9, w = 2, h = 2, icon = "icon_boots" },
	{ slot = "Flask 1", col = 2.75, row = 6.75, w = 1, h = 2, label = "Life" },
	{ slot = "Charm 1", col = 3.95, row = 7.25, w = 0.7, h = 1, label = "Charm" },
	{ slot = "Charm 2", col = 4.65, row = 7.25, w = 0.7, h = 1, label = "Charm" },
	{ slot = "Charm 3", col = 5.35, row = 7.25, w = 0.7, h = 1, label = "Charm" },
	{ slot = "Flask 2", col = 6.25, row = 6.75, w = 1, h = 2, label = "Mana" },
}

local icons = { }
local function getIcon(name)
	if not name then
		return nil
	end
	if not icons[name] then
		icons[name] = NewImageHandle()
		icons[name]:Load("Assets/" .. name .. ".png", "CLAMP")
	end
	return icons[name]
end

function InventoryWindowClass:InventoryWindow(build)
	self:SideWindow("RIGHT", CELL * GRID_COLUMNS + 48, "Inventory")
	self.build = build
	self.tooltip = new("Tooltip"):Tooltip()
	return self
end

function InventoryWindowClass:GetLayout()
	return LAYOUT
end

-- The slot actually holding the item for a layout entry, following the active weapon set
function InventoryWindowClass:GetSlotName(entry)
	if entry.slot:match("^Weapon") and self.build:GetWeaponSet() == 2 then
		return entry.slot .. " Swap"
	end
	return entry.slot
end

function InventoryWindowClass:GetEquippedItem(slotName)
	local itemsTab = self.build.itemsTab
	local slot = itemsTab and itemsTab.slots[slotName]
	if slot and slot.selItemId and slot.selItemId ~= 0 then
		return itemsTab.items[slot.selItemId], slot
	end
	return nil, slot
end

-- Splits text into lines that fit the width, at most maxLines, ending in "..." if cut short
local function wrapText(text, size, width, maxLines)
	local lines = { }
	local line = ""
	for word in text:gmatch("%S+") do
		local candidate = line == "" and word or (line .. " " .. word)
		if DrawStringWidth(size, "VAR", candidate) <= width then
			line = candidate
		else
			if line ~= "" then
				lines[#lines + 1] = line
			end
			line = word
		end
	end
	if line ~= "" then
		lines[#lines + 1] = line
	end
	if #lines > maxLines then
		local kept = { }
		for i = 1, maxLines do
			kept[i] = lines[i]
		end
		kept[maxLines] = kept[maxLines] .. "..."
		lines = kept
	end
	return lines
end

function InventoryWindowClass:OpenItem(slotName)
	local build = self.build
	local item = self:GetEquippedItem(slotName)
	self:Close()
	build:SetViewMode("ITEMS")
	if item then
		-- Open a copy in the item editor, the same as double-clicking it in the item list
		local editItem = new("Item"):Item(item:BuildRaw())
		editItem.id = item.id
		build.itemsTab:SetDisplayItem(editItem)
	end
end

function InventoryWindowClass:DrawSlot(entry, ox, oy)
	local slotName = self:GetSlotName(entry)
	local item, slot = self:GetEquippedItem(slotName)
	local x = ox + m_floor(entry.col * CELL)
	local y = oy + m_floor(entry.row * CELL)
	local width = m_floor(entry.w * CELL) - 2
	local height = m_floor(entry.h * CELL) - 2
	local hovered = self.hoverSlot == slotName

	if item then
		local rarityColor = colorCodes[item.rarity] or colorCodes.NORMAL
		-- Rarity coloured frame over a dark tinted cell
		SetDrawColor(rarityColor)
		DrawImage(nil, x, y, width, height)
		UITheme.SetFillColor(hovered and "hover" or "field")
		DrawImage(nil, x + 1, y + 1, width - 2, height - 2)
		SetDrawColor(1, 1, 1, 0.04)
		DrawImage(nil, x + 1, y + 1, width - 2, m_floor(height / 3))
		local size = 12
		local lines = wrapText(item.title or item.name or "", size, width - 6, m_max(1, m_floor((height - 6) / 13)))
		if item.baseName and item.title and #lines < m_floor((height - 6) / 13) then
			for _, baseLine in ipairs(wrapText(item.baseName, size, width - 6, m_floor((height - 6) / 13) - #lines)) do
				lines[#lines + 1] = "^8" .. baseLine
			end
		end
		local textY = y + m_floor((height - #lines * 13) / 2)
		SetDrawColor(1, 1, 1)
		for i, line in ipairs(lines) do
			DrawString(x + width / 2, textY + (i - 1) * 13, "CENTER_X", size, "VAR", (line:sub(1, 1) == "^" and "" or rarityColor) .. line)
		end
	else
		UITheme.DrawBox(x, y, width, height, hovered and "hover" or "normal", "field")
		local icon = getIcon(entry.icon)
		if icon then
			local iconSize = m_min(28, width - 6, height - 6)
			SetDrawColor(1, 1, 1, 0.35)
			DrawImage(icon, x + m_floor((width - iconSize) / 2), y + m_floor((height - iconSize) / 2), iconSize, iconSize)
		elseif entry.label then
			UITheme.SetTextColor("disabled")
			DrawString(x + width / 2, y + m_floor(height / 2) - 6, "CENTER_X", 11, "VAR", entry.label)
		end
	end

	self:AddHotspot(x, y, width, height, function()
		self:OpenItem(slotName)
	end, function(spot)
		self.nextHoverSlot = slotName
		if item then
			if self.tooltip:CheckForUpdate(item, self.build.outputRevision, slotName) then
				self.build.itemsTab:AddItemTooltip(self.tooltip, item, slot)
			end
			main.pinBoard:ShowHover(self.tooltip, spot.x, spot.y, spot.width, spot.height, item.name)
		end
	end)
end

function InventoryWindowClass:DrawContent(x, y, width)
	local build = self.build
	local startY = y
	y = y + 8

	-- Weapon set tabs, as above the weapons in game
	local tabW, tabH = 70, 22
	local tabsX = x + m_floor((width - tabW * 2 - 4) / 2)
	for set = 1, 2 do
		local tx = tabsX + (set - 1) * (tabW + 4)
		local active = build:GetWeaponSet() == set
		local hover = self.hoverTab == set
		UITheme.DrawBox(tx, y, tabW, tabH, active and "active" or (hover and "hover" or "normal"), active and "active" or (hover and "hover" or "normal"))
		UITheme.SetTextColor(active and "title" or "normal")
		DrawString(tx + tabW / 2, y + 3, "CENTER_X", 15, "FONTIN SC", set == 1 and "Set I" or "Set II")
		self:AddHotspot(tx, y, tabW, tabH, function()
			build:SetWeaponSet(set)
		end, function()
			self.nextHoverTab = set
		end)
	end
	UITheme.SetTextColor("disabled")
	DrawString(x + width / 2, y + tabH + 3, "CENTER_X", 11, "VAR", "Press X to swap weapon sets")
	y = y + tabH + 22

	-- Paper doll
	local gridX = x + m_floor((width - CELL * GRID_COLUMNS) / 2)
	self.hoverSlot = self.nextHoverSlot
	self.hoverTab = self.nextHoverTab
	self.nextHoverSlot = nil
	self.nextHoverTab = nil
	local bottom = y
	for _, entry in ipairs(LAYOUT) do
		self:DrawSlot(entry, gridX, y)
		bottom = m_max(bottom, y + m_floor((entry.row + entry.h) * CELL))
	end
	y = bottom + 14

	-- Hint and a way into the full item editor
	UITheme.SetTextColor("disabled")
	DrawString(x + width / 2, y, "CENTER_X", 12, "VAR", "Click an item to edit it. Hold Alt on a tooltip to pin it.")
	y = y + 22
	local buttonW = 200
	local bx = x + m_floor((width - buttonW) / 2)
	local hover = self.hoverButton
	UITheme.DrawBox(bx, y, buttonW, 24, hover and "hover" or "normal", hover and "hover" or "normal")
	UITheme.SetTextColor("normal")
	DrawString(bx + buttonW / 2, y + 4, "CENTER_X", 16, "VAR", "Items tab (Ctrl+3)")
	self.hoverButton = false
	self:AddHotspot(bx, y, buttonW, 24, function()
		self:Close()
		build:SetViewMode("ITEMS")
	end, function()
		self.hoverButton = true
	end)
	y = y + 24 + 14
	return y - startY
end

return InventoryWindowClass
