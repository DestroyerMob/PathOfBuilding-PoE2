-- Path of Building
--
-- Class: Skill List
-- Skill list control.
--
local ipairs = ipairs
local t_insert = table.insert
local t_remove = table.remove
local m_floor = math.floor

-- Card layout for each socket group: the active skill's icon in the in-game skill frame,
-- the group label beside it, and a row of sockets for the support gems underneath
local ROW_HEIGHT = 36
local ICON_SIZE = 30
local LABEL_HEIGHT = 16
local SOCKET_SIZE = 13
local SOCKET_GAP = 3
local iconFrame = NewImageHandle()
local slot_map = {
	["Weapon 1"] 		= { icon = NewImageHandle(), path = "Assets/icon_weapon.png" },
	["Weapon 2"] 		= { icon = NewImageHandle(), path = "Assets/icon_weapon_2.png" },
	["Weapon 1 Swap"] 	= { icon = NewImageHandle(), path = "Assets/icon_weapon_swap.png" },
	["Weapon 2 Swap"] 	= { icon = NewImageHandle(), path = "Assets/icon_weapon_2_swap.png" },
	["Bow"] 			= { icon = NewImageHandle(), path = "Assets/icon_bow.png" },
	["Quiver"] 			= { icon = NewImageHandle(), path = "Assets/icon_quiver.png" },
	["Shield"] 			= { icon = NewImageHandle(), path = "Assets/icon_shield.png" },
	["Shield Swap"] 	= { icon = NewImageHandle(), path = "Assets/icon_shield_swap.png" },
	["Helmet"] 			= { icon = NewImageHandle(), path = "Assets/icon_helmet.png" },
	["Body Armour"] 	= { icon = NewImageHandle(), path = "Assets/icon_body_armour.png" },
	["Gloves"] 			= { icon = NewImageHandle(), path = "Assets/icon_gloves.png" },
	["Boots"] 			= { icon = NewImageHandle(), path = "Assets/icon_boots.png" },
	["Amulet"] 			= { icon = NewImageHandle(), path = "Assets/icon_amulet.png" },
	["Ring 1"] 			= { icon = NewImageHandle(), path = "Assets/icon_ring_left.png" },
	["Ring 2"] 			= { icon = NewImageHandle(), path = "Assets/icon_ring_right.png" },
	["Ring 3"] 			= { icon = NewImageHandle(), path = "Assets/icon_ring_right.png" },
	["Belt"] 			= { icon = NewImageHandle(), path = "Assets/icon_belt.png" },
}

---@class SkillListControl: ListControl
local SkillListClass = newClass("SkillListControl", "ListControl")

---@param anchor Anchor?
---@param rect Rect?
---@param skillsTab SkillsTab
function SkillListClass:SkillListControl(anchor, rect, skillsTab)
	self:ListControl(anchor, rect, ROW_HEIGHT, "VERTICAL", true, skillsTab.socketGroupList)
	self.skillsTab = skillsTab
	self.label = "^7Socket Groups:"
	self.controls.delete = new("ButtonControl"):ButtonControl({ "BOTTOMRIGHT", self, "TOPRIGHT" }, { 0, -2, 60, 18 }, "Delete", function()
		self:OnSelDelete(self.selIndex, self.selValue)
	end)
	self.controls.delete.enabled = function()
		return self.selValue ~= nil and self.selValue.source == nil
	end
	self.controls.deleteAll = new("ButtonControl"):ButtonControl({ "RIGHT", self.controls.delete, "LEFT" }, { -4, 0, 70, 18 }, "Delete All", function()
		main:OpenConfirmPopup("Delete All", "Are you sure you want to delete all socket groups in this build?", "Delete", function()
			wipeTable(self.list)
			skillsTab:SetDisplayGroup()
			skillsTab:AddUndoState()
			skillsTab.build.buildFlag = true
			self.selIndex = nil
			self.selValue = nil
		end)
	end)
	self.controls.deleteAll.enabled = function()
		return #self.list > 0 
	end
	self.controls.new = new("ButtonControl"):ButtonControl({ "RIGHT", self.controls.deleteAll, "LEFT" }, { -4, 0, 60, 18 }, "New", function()
		local newGroup = { 
			label = "", 
			enabled = true, 
			gemList = { } 
		}
		t_insert(self.list, newGroup)
		self.selIndex = #self.list
		self.selValue = newGroup
		skillsTab:SetDisplayGroup(newGroup)
		skillsTab:AddUndoState()
		skillsTab.build.buildFlag = true
		return skillsTab.gemSlots[1].nameSpec
	end)
	for k, x in pairs(slot_map) do
		x.icon:Load(x.path)
	end
	iconFrame:Load("Assets/skillpanelskilliconframe.png", "CLAMP")
	return self
end

local function getGrantedEffect(gemInstance)
	return gemInstance.gemData and gemInstance.gemData.grantedEffect or gemInstance.grantedEffect
end

-- Attribute colour of a gem (red, green or blue), as an {r, g, b} table
local function getGemColour(grantedEffect)
	local code = grantedEffect and data.skillColorMap[grantedEffect.color] or colorCodes.NORMAL
	return hexToRGB(code) or { 0.8, 0.8, 0.8 }
end

-- Shortens text with "..." so that it fits in the given width
local function fitText(text, height, width)
	if DrawStringWidth(height, "VAR", text) <= width then
		return text
	end
	local clipIndex = DrawStringCursorIndex(height, "VAR", text, width - DrawStringWidth(height, "VAR", "..."), 0)
	return text:sub(1, clipIndex - 1) .. "..."
end

-- Draws one support gem as a socket: its own icon where the game data has one, otherwise a gem in its attribute colour
local function drawSupportSocket(x, y, grantedEffect, enabled)
	local alpha = enabled and 1 or 0.35
	SetDrawColor(0.45, 0.45, 0.45, alpha)
	DrawImage(nil, x, y, SOCKET_SIZE, SOCKET_SIZE)
	SetDrawColor(0, 0, 0)
	DrawImage(nil, x + 1, y + 1, SOCKET_SIZE - 2, SOCKET_SIZE - 2)
	local icon = grantedEffect and grantedEffect.icon and getSkillAsset(grantedEffect.icon, true)
	if icon then
		SetDrawColor(1, 1, 1, alpha)
		DrawImage(icon.handle, x + 1, y + 1, SOCKET_SIZE - 2, SOCKET_SIZE - 2, unpack(icon))
	else
		local colour = getGemColour(grantedEffect)
		SetDrawColor(colour[1], colour[2], colour[3], alpha)
		local centre = SOCKET_SIZE / 2
		local radius = SOCKET_SIZE / 2 - 2
		DrawImageQuad(nil, x + centre, y + centre - radius, x + centre + radius, y + centre, x + centre, y + centre + radius, x + centre - radius, y + centre)
	end
end

function SkillListClass:DrawRowContent(column, index, socketGroup, x, y, width, height)
	if column ~= 1 then
		return
	end
	local activeEffect, supports = nil, { }
	for _, gemInstance in ipairs(socketGroup.gemList) do
		local grantedEffect = getGrantedEffect(gemInstance)
		if grantedEffect and grantedEffect.support then
			t_insert(supports, { grantedEffect = grantedEffect, enabled = gemInstance.enabled })
		elseif grantedEffect and not activeEffect then
			activeEffect = grantedEffect
		end
	end
	local groupEnabled = socketGroup.enabled

	-- Active skill icon in the in-game skill frame
	local iconX, iconY = x + 2, y + m_floor((height - ICON_SIZE) / 2)
	SetDrawColor(0.08, 0.08, 0.08)
	DrawImage(nil, iconX, iconY, ICON_SIZE, ICON_SIZE)
	local icon = activeEffect and activeEffect.icon and getSkillAsset(activeEffect.icon, true)
	if icon then
		local shade = groupEnabled and 1 or 0.4
		SetDrawColor(shade, shade, shade)
		DrawImage(icon.handle, iconX + 1, iconY + 1, ICON_SIZE - 2, ICON_SIZE - 2, unpack(icon))
	end
	SetDrawColor(1, 1, 1)
	DrawImage(iconFrame, iconX, iconY, ICON_SIZE, ICON_SIZE)

	-- Equipment slot the group is socketed in, at the right
	local textX = iconX + ICON_SIZE + 6
	local textRight = x + width - 6
	local slotIcon = self:GetRowIcon(column, index, socketGroup)
	if slotIcon then
		SetDrawColor(1, 1, 1)
		DrawImage(slotIcon, textRight - 16, y + 2, 16, 16)
		textRight = textRight - 20
	end

	-- Group label with its status tags
	SetDrawColor(1, 1, 1)
	local label = fitText(self:GetRowValue(column, index, socketGroup) or "", LABEL_HEIGHT, textRight - textX)
	DrawString(textX, y + 2, "LEFT", LABEL_HEIGHT, "VAR", label)

	-- Support gem sockets
	local socketY = y + height - SOCKET_SIZE - 4
	if #supports == 0 then
		DrawString(textX, socketY - 1, "LEFT", 12, "VAR", "^8No supports")
	else
		local socketX = textX
		for _, support in ipairs(supports) do
			if socketX + SOCKET_SIZE > textRight then
				break
			end
			drawSupportSocket(socketX, socketY, support.grantedEffect, support.enabled and groupEnabled)
			socketX = socketX + SOCKET_SIZE + SOCKET_GAP
		end
	end
	SetDrawColor(1, 1, 1)
end

function SkillListClass:GetRowValue(column, index, socketGroup)
	if column == 1 then
		local label = socketGroup.displayLabel or "?"
		local currentMainSkill = self.skillsTab.build.mainSocketGroup == index
		local disabled = not socketGroup.enabled
		if disabled then
			local colour = currentMainSkill and "" or "^x7F7F7F"
			label = colour .. label .. " (Disabled)"
		end
		if currentMainSkill then 
			local activeLabel = disabled and " (Forced Active)" or " (Active)"
			label = label .. colorCodes.RELIC .. activeLabel
		end
		if socketGroup.includeInFullDPS then 
			label = label .. colorCodes.CUSTOM .. " (FullDPS)"
		end
		return label
	end
end

function SkillListClass:AddValueTooltip(tooltip, index, socketGroup)
	if not socketGroup.displaySkillList then
		tooltip:Clear()
		return
	end
	if tooltip:CheckForUpdate(socketGroup, self.skillsTab.build.outputRevision) then
		self.skillsTab:AddSocketGroupTooltip(tooltip, socketGroup)
	end
end

function SkillListClass:OnOrderChange(selIndex, selDragIndex)
	local skillsTabIndex = self.skillsTab.build.mainSocketGroup
	if skillsTabIndex == selIndex then
		self.skillsTab.build.mainSocketGroup = selDragIndex
	elseif skillsTabIndex > selIndex and skillsTabIndex <= selDragIndex then
		self.skillsTab.build.mainSocketGroup = skillsTabIndex - 1
	elseif skillsTabIndex < selIndex and skillsTabIndex >= selDragIndex then
		self.skillsTab.build.mainSocketGroup = skillsTabIndex + 1
	end
	local calcsTabIndex = self.skillsTab.build.calcsTab.input.skill_number
	if calcsTabIndex == selIndex then
		self.skillsTab.build.calcsTab.input.skill_number = selDragIndex
	elseif calcsTabIndex > selIndex and calcsTabIndex <= selDragIndex then
		self.skillsTab.build.calcsTab.input.skill_number = calcsTabIndex - 1
	elseif calcsTabIndex < selIndex and calcsTabIndex >= selDragIndex then
		self.skillsTab.build.calcsTab.input.skill_number = calcsTabIndex + 1
	end
	self.skillsTab:AddUndoState()
	self.skillsTab.build.buildFlag = true
end

function SkillListClass:OnSelect(index, socketGroup)
	self.skillsTab:SetDisplayGroup(socketGroup)
end

function SkillListClass:OnSelCopy(index, socketGroup)
	if not socketGroup.source then	
		self.skillsTab:CopySocketGroup(socketGroup)
	end
end

function SkillListClass:OnSelDelete(index, socketGroup)
	local function updateActiveSocketGroupIndex()
		local skillsTabIndex = self.skillsTab.build.mainSocketGroup
		if skillsTabIndex > self.selIndex then
			self.skillsTab.build.mainSocketGroup = skillsTabIndex - 1
		end
		local calcsTabIndex = self.skillsTab.build.calcsTab.input.skill_number
		if calcsTabIndex > self.selIndex then
			self.skillsTab.build.calcsTab.input.skill_number = calcsTabIndex - 1
		end
	end
	if socketGroup.source then
		main:OpenMessagePopup("Delete Socket Group", "This socket group cannot be deleted as it is created by an equipped item.")
	elseif not socketGroup.gemList[1] then
		t_remove(self.list, index)
		if self.skillsTab.displayGroup == socketGroup then
			self.skillsTab.displayGroup = nil
		end
		updateActiveSocketGroupIndex()
		self.skillsTab:AddUndoState()
		self.skillsTab.build.buildFlag = true
		self.selValue = nil
	else
		main:OpenConfirmPopup("Delete Socket Group", "Are you sure you want to delete '"..socketGroup.displayLabel.."'?", "Delete", function()
			t_remove(self.list, index)
			if self.skillsTab.displayGroup == socketGroup then
				self.skillsTab:SetDisplayGroup()
			end
			updateActiveSocketGroupIndex()
			self.skillsTab:AddUndoState()
			self.skillsTab.build.buildFlag = true
			self.selValue = nil
		end)
	end
end

function SkillListClass:OnHoverKeyUp(key)
	local item = self.ListControl:GetHoverValue()
	if item then
		if itemLib.wiki.matchesKey(key) then
			-- Get the first gem in the group
			local gem = item.gemList[1]
			if gem then
				-- either the skill is from a gem or granted from an item/passive
				itemLib.wiki.openGem(gem.gemData or gem.grantedEffect.name)
			end
		elseif key == "RIGHTBUTTON" then
			if IsKeyDown("CTRL") then
				item.includeInFullDPS = not item.includeInFullDPS
				if item == self.skillsTab.displayGroup then
					self.skillsTab:SetDisplayGroup(item)
				end
				self.skillsTab:AddUndoState()
				self.skillsTab.build.buildFlag = true
			else
				local index = self.ListControl:GetHoverIndex()
				if index then
					self.skillsTab.build.mainSocketGroup = index
					self.skillsTab:AddUndoState()
					self.skillsTab.build.buildFlag = true
				end
			end
		elseif key == "LEFTBUTTON" and IsKeyDown("CTRL") then
			item.enabled = not item.enabled
			if item == self.skillsTab.displayGroup then
				self.skillsTab:SetDisplayGroup(item)
			end
			self.skillsTab:AddUndoState()
			self.skillsTab.build.buildFlag = true
		end
	end
end


function SkillListClass:Draw(viewPort)
	self.ListControl.Draw(self, viewPort)
end

function SkillListClass:GetRowIcon(column, index, socketGroup)
	if column == 1 then
		local slot = socketGroup.slot
		local itemsTab = self.skillsTab.build.itemsTab
		local weapon1Sel = itemsTab.activeItemSet["Weapon 1"].selItemId or 0
		local weapon1Type = itemsTab.items[weapon1Sel] and itemsTab.items[weapon1Sel].base.type or "None"
		local weapon1SwapSel = itemsTab.activeItemSet["Weapon 1 Swap"].selItemId or 0
		local weapon1SwapType = itemsTab.items[weapon1SwapSel] and itemsTab.items[weapon1SwapSel].base.type or "None"
		local weapon2Sel = itemsTab.activeItemSet["Weapon 2"].selItemId or 0
		local weapon2Type = itemsTab.items[weapon2Sel] and itemsTab.items[weapon2Sel].base.type or "None"
		local weapon2SwapSel = itemsTab.activeItemSet["Weapon 2 Swap"].selItemId or 0
		local weapon2SwapType = itemsTab.items[weapon2SwapSel] and itemsTab.items[weapon2SwapSel].base.type or "None"
		if slot == "Weapon 1" and weapon1Type == "Bow" then
			slot = weapon1Type
		end
		if slot == "Weapon 1 Swap" and weapon1SwapType == "Bow" then
			slot = weapon1SwapType.." Swap"
		end
		if slot == "Weapon 2" and (weapon2Type == "Quiver" or weapon2Type == "Shield") then
			slot = weapon2Type
		end
		if slot == "Weapon 2 Swap" and (weapon2SwapType == "Quiver" or weapon2SwapType == "Shield") then
			slot = weapon2SwapType.." Swap"
		end
		return slot_map[slot] and slot_map[slot].icon
	end
end
