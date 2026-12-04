-- Path of Building
--
-- Class: Skill Gem Panel
-- A visual gem picker laid out like the in-game Skill Gems panel: category tabs on the left,
-- and a grid of gems on the right grouped into rows by gem tier. Support gems get a tab per tier,
-- and only show the supports that can support the skills in the socket group.
--
local ipairs = ipairs
local pairs = pairs
local t_insert = table.insert
local t_sort = table.sort
local m_floor = math.floor
local m_max = math.max
local m_min = math.min

local gemTooltip = LoadModule("Classes/GemTooltip")

local TAB_WIDTH = 180
local TAB_HEIGHT = 34
local TAB_GAP = 4
local SUPPORT_TAB_HEIGHT = 28
local HEADING_HEIGHT = 28
local TIER_LABEL_WIDTH = 30
local CELL_HEIGHT = 86
local ROW_GAP = 6
local ICON_SIZE = 44
local MIN_CELL_WIDTH = 150
local SEARCH_HEIGHT = 20

local iconFrame = NewImageHandle()
iconFrame:Load("Assets/skillpanelskilliconframe.png", "CLAMP")

-- The game sorts skill gems into these tabs. The game files that hold its own grouping aren't exported,
-- so the weapon tabs come from each gem's weapon requirement and the spell tabs from its tags.
local CATEGORIES = {
	{ id = "Elemental", label = "Elemental" },
	{ id = "Occult", label = "Occult" },
	{ id = "Primal", label = "Primal" },
	{ id = "Mace", label = "Mace" },
	{ id = "Crossbow", label = "Crossbow" },
	{ id = "Spear", label = "Spear" },
	{ id = "Bow", label = "Bow" },
	{ id = "Quarterstaff", label = "Quarterstaff" },
	{ id = "General", label = "General" },
	{ id = "All", label = "All Skill Gems" },
	-- Support gems come in five tiers; lineage supports and a few others have no tier
	{ id = "Support1", label = "Tier I", supportTier = 1, heading = "Support Gems" },
	{ id = "Support2", label = "Tier II", supportTier = 2 },
	{ id = "Support3", label = "Tier III", supportTier = 3 },
	{ id = "Support4", label = "Tier IV", supportTier = 4 },
	{ id = "Support5", label = "Tier V", supportTier = 5 },
	{ id = "Support0", label = "Lineage & Other", supportTier = 0 },
}

local WEAPON_CATEGORY = {
	["One Hand Mace"] = "Mace",
	["Two Hand Mace"] = "Mace",
	["Crossbow"] = "Crossbow",
	["Spear"] = "Spear",
	["Bow"] = "Bow",
	["Quarterstaff"] = "Quarterstaff",
	["Talisman"] = "Primal",
}

local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX" }

-- Returns the set of tabs (other than "All") a skill gem belongs to
local function getSkillCategories(gemData)
	local categories = { }
	local requirements = gemData.weaponRequirements
	if requirements then
		for weapon in requirements:gmatch("[^,]+") do
			weapon = weapon:gsub("^%s+", ""):gsub("%s+$", "")
			categories[WEAPON_CATEGORY[weapon] or "General"] = true
		end
		return categories
	end
	local tags = gemData.tags or { }
	if tags.plant or tags.wind or tags.shapeshift or (tags.strength and tags.intelligence and not tags.dexterity) then
		-- Druid-style nature, storm and shapeshifting skills
		categories.Primal = true
	elseif tags.intelligence and (tags.minion or tags.chaos or tags.curse or tags.physical) then
		-- Witch-style minion, chaos, curse and bone skills
		categories.Occult = true
	elseif tags.intelligence and (tags.fire or tags.cold or tags.lightning) then
		categories.Elemental = true
	elseif tags.warcry then
		categories.Mace = true
	else
		categories.General = true
	end
	return categories
end

-- Support gems sort by attribute colour: strength, dexterity, intelligence, then the rest
local function getColourIndex(gemData)
	local color = gemData.grantedEffect.color
	return (color == 1 or color == 2 or color == 3) and color or 4
end

local function getSupportTierOrder(gemData)
	local tier = gemData.Tier or 0
	return (tier >= 1 and tier <= 5) and tier or 6
end

local function getGemColour(grantedEffect)
	local code = grantedEffect and data.skillColorMap[grantedEffect.color] or colorCodes.NORMAL
	return hexToRGB(code) or { 0.8, 0.8, 0.8 }
end

local function fitText(text, height, font, width)
	if DrawStringWidth(height, font, text) <= width then
		return text
	end
	local clipIndex = DrawStringCursorIndex(height, font, text, width - DrawStringWidth(height, font, "..."), 0)
	return text:sub(1, clipIndex - 1) .. "..."
end

local function drawGemIcon(grantedEffect, x, y, size, alpha)
	SetDrawColor(0, 0, 0, alpha)
	DrawImage(nil, x, y, size, size)
	local icon = grantedEffect and grantedEffect.icon and getSkillAsset(grantedEffect.icon, true)
	if icon then
		SetDrawColor(1, 1, 1, alpha)
		DrawImage(icon.handle, x + 3, y + 3, size - 6, size - 6, unpack(icon))
	else
		-- No icon art for this gem: draw an uncut gem in its attribute colour
		local colour = getGemColour(grantedEffect)
		SetDrawColor(colour[1], colour[2], colour[3], alpha)
		local centre = size / 2
		local radius = size / 2 - 9
		DrawImageQuad(nil, x + centre, y + centre - radius, x + centre + radius, y + centre, x + centre, y + centre + radius, x + centre - radius, y + centre)
	end
	SetDrawColor(1, 1, 1, alpha)
	DrawImage(iconFrame, x, y, size, size)
end

---@class SkillGemPanelControl: Control
local SkillGemPanelClass = newClass("SkillGemPanelControl", "Control")

---@param anchor Anchor?
---@param rect Rect?
---@param gemSelect GemSelectControl the gem slot this panel picks a gem for
---@param scrollBar ScrollBarControl
---@param searchEdit EditControl
---@param onPick fun(gemId: string)
function SkillGemPanelClass:SkillGemPanelControl(anchor, rect, gemSelect, scrollBar, searchEdit, onPick)
	self:Control(anchor, rect)
	self.gemSelect = gemSelect
	self.skillsTab = gemSelect.skillsTab
	self.build = self.skillsTab.build
	self.scrollBar = scrollBar
	self.searchEdit = searchEdit
	self.onPick = onPick
	self.tooltip = new("Tooltip"):Tooltip()
	-- The search box sits above the grid, and the scroll bar down its right side
	searchEdit:SetAnchor("TOPLEFT", self, "TOPLEFT", TAB_WIDTH + 10, 0)
	searchEdit.width = 260
	searchEdit.height = SEARCH_HEIGHT
	scrollBar:SetAnchor("TOPRIGHT", self, "TOPRIGHT", 0, SEARCH_HEIGHT + 8)
	scrollBar.width = 18
	scrollBar.height = function()
		return select(2, self:GetSize()) - SEARCH_HEIGHT - 8
	end
	scrollBar.step = CELL_HEIGHT
	searchEdit.changeFunc = function()
		scrollBar:SetOffset(0)
	end
	self.compatibleOnly = true
	self:BuildCategories()
	self.categoryId = self:GetInitialCategory()
	return self
end

-- The active skills a support picked here would apply to: the group's own skills, or for a group
-- socketed in an item that grants a skill, that item's skills
function SkillGemPanelClass:GetSupportTargets()
	local displayGroup = self.skillsTab.displayGroup
	if not displayGroup then
		return { }
	end
	if displayGroup.displaySkillList and displayGroup.displaySkillList[1] then
		return displayGroup.displaySkillList
	end
	local targets = { }
	if displayGroup.slot then
		for _, group in ipairs(self.skillsTab.socketGroupList) do
			if group ~= displayGroup and group.source and group.slot == displayGroup.slot and group.displaySkillList then
				for _, activeSkill in ipairs(group.displaySkillList) do
					t_insert(targets, activeSkill)
				end
			end
		end
	end
	return targets
end

function SkillGemPanelClass:CanSupportTargets(gemData)
	for _, activeSkill in ipairs(self.supportTargets) do
		if calcLib.canGrantedEffectSupportActiveSkill(gemData.grantedEffect, activeSkill) then
			return true
		end
	end
	return false
end

-- Whether the support tabs only list supports that work with the group's skills
function SkillGemPanelClass:IsFilteringSupports()
	return self.compatibleOnly and #self.supportTargets > 0
end

function SkillGemPanelClass:SetCompatibleOnly(state)
	self.compatibleOnly = state
	self:BuildCategories()
	self.searchCache = nil
	if not self.categoryGems[self.categoryId] or not self:FindTab(self.categoryId) then
		self.categoryId = self:GetInitialCategory()
	end
end

function SkillGemPanelClass:FindTab(categoryId)
	for _, tab in ipairs(self.tabs) do
		if tab.id == categoryId then
			return tab
		end
	end
end

-- Sorts every pickable gem into its tabs: skill gems by category, support gems by tier
function SkillGemPanelClass:BuildCategories()
	self.gemLevels = self.gemLevels or { }
	self.categoryGems = { }
	self.supportGems = { }
	self.tabs = { }
	self.supportTargets = self:GetSupportTargets()
	local filtering = self:IsFilteringSupports()
	for _, category in ipairs(CATEGORIES) do
		self.categoryGems[category.id] = { }
	end
	for gemId, gemData in pairs(self.build.data.gems) do
		local grantedEffect = gemData.grantedEffect
		if grantedEffect and not grantedEffect.fromItem and not grantedEffect.fromTree and self.gemSelect:FilterSupport(gemId, gemData) then
			if grantedEffect.support then
				if not filtering or self:CanSupportTargets(gemData) then
					local tierOrder = getSupportTierOrder(gemData)
					t_insert(self.categoryGems["Support" .. (tierOrder <= 5 and tierOrder or 0)], gemData)
					t_insert(self.supportGems, gemData)
				end
			else
				t_insert(self.categoryGems.All, gemData)
				for categoryId in pairs(getSkillCategories(gemData)) do
					t_insert(self.categoryGems[categoryId], gemData)
				end
			end
		end
	end
	local function sortSupports(a, b)
		local tierA, tierB = getSupportTierOrder(a), getSupportTierOrder(b)
		if tierA ~= tierB then
			return tierA < tierB
		end
		local colourA, colourB = getColourIndex(a), getColourIndex(b)
		if colourA ~= colourB then
			return colourA < colourB
		end
		return a.name < b.name
	end
	local function sortSkills(a, b)
		if (a.Tier or 0) ~= (b.Tier or 0) then
			return (a.Tier or 0) > 0 and ((b.Tier or 0) == 0 or a.Tier < b.Tier)
		end
		return a.name < b.name
	end
	t_sort(self.supportGems, sortSupports)
	for _, category in ipairs(CATEGORIES) do
		local gems = self.categoryGems[category.id]
		local isSupport = category.supportTier ~= nil
		t_sort(gems, isSupport and sortSupports or sortSkills)
		-- Skill tabs with no gems are left out; the five support tiers always show, as in the game
		if #gems > 0 or (isSupport and category.supportTier > 0) then
			-- A skill tab shows the icon of its first gem that has art
			local icon
			if not isSupport then
				for _, gemData in ipairs(gems) do
					icon = gemData.grantedEffect.icon and getSkillAsset(gemData.grantedEffect.icon, true)
					if icon then
						break
					end
				end
			end
			t_insert(self.tabs, { id = category.id, label = category.label, heading = category.heading, support = isSupport, icon = icon, count = #gems })
		end
	end
end

-- Opens on the tab of the gem already in the slot, or on support gems for a slot after the active skill
function SkillGemPanelClass:GetInitialCategory()
	local displayGroup = self.skillsTab.displayGroup
	local gemInstance = displayGroup and displayGroup.gemList[self.gemSelect.index]
	local gemData = gemInstance and gemInstance.gemData
	local function firstSupportTab()
		for _, tab in ipairs(self.tabs) do
			if tab.support and tab.count > 0 then
				return tab.id
			end
		end
		return "Support1"
	end
	if gemData and gemData.grantedEffect then
		if gemData.grantedEffect.support then
			local tierOrder = getSupportTierOrder(gemData)
			local tabId = "Support" .. (tierOrder <= 5 and tierOrder or 0)
			local tab = self:FindTab(tabId)
			return tab and tab.count > 0 and tabId or firstSupportTab()
		end
		for _, tab in ipairs(self.tabs) do
			if tab.id ~= "All" and not tab.support and getSkillCategories(gemData)[tab.id] then
				return tab.id
			end
		end
	end
	if self.gemSelect.index > 1 and displayGroup then
		local first = displayGroup.gemList[1]
		if first and first.gemData and not first.gemData.grantedEffect.support then
			return firstSupportTab()
		end
	end
	return self.tabs[1] and self.tabs[1].id
end

function SkillGemPanelClass:SetCategory(categoryId)
	self.categoryId = categoryId
	self.searchEdit:SetText("")
	self.scrollBar:SetOffset(0)
end

-- The gems on show: the current tab, or every gem matching the search text
function SkillGemPanelClass:GetShownGems()
	local search = self.searchEdit.buf:lower():gsub("^%s+", ""):gsub("%s+$", "")
	if search == "" then
		return self.categoryGems[self.categoryId] or { }, false
	end
	if self.searchCache and self.searchCache.text == search then
		return self.searchCache.gems, true
	end
	local gems = { }
	for _, list in ipairs({ self.categoryGems.All, self.supportGems }) do
		for _, gemData in ipairs(list) do
			if gemData.name:lower():find(search, 1, true) then
				t_insert(gems, gemData)
			end
		end
	end
	self.searchCache = { text = search, gems = gems }
	return gems, true
end

function SkillGemPanelClass:GetGemLevel(gemData)
	local level = self.gemLevels[gemData]
	if not level then
		level = self.skillsTab:ProcessGemLevel(gemData)
		self.gemLevels[gemData] = level
	end
	return level
end

-- Whether the character is too low level to use the gem yet; the game shows these greyed out
function SkillGemPanelClass:IsGemLocked(gemData)
	local levels = gemData.grantedEffect.levels
	local requirement = levels and levels[1] and levels[1].levelRequirement or 0
	return requirement > (self.build.characterLevel or 1)
end

function SkillGemPanelClass:GetGridRegion()
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	local gridX = x + TAB_WIDTH + 10
	local gridY = y + SEARCH_HEIGHT + 8
	return gridX, gridY, width - TAB_WIDTH - 10 - 20, height - SEARCH_HEIGHT - 8
end

-- Which row a gem goes in: skill gems by tier; support gems by colour within a tier tab,
-- or by tier in search results
function SkillGemPanelClass:GetRowKey(gemData, searching)
	if gemData.grantedEffect.support then
		if searching then
			return "S" .. (gemData.Tier or 0)
		end
		return "C" .. getColourIndex(gemData)
	end
	return "T" .. (gemData.Tier or 0)
end

-- Lays out the shown gems as rows of cells; returns the rows and the content height
function SkillGemPanelClass:LayoutRows(gridWidth)
	local gems, searching = self:GetShownGems()
	local columns = m_max(1, m_floor((gridWidth - TIER_LABEL_WIDTH) / MIN_CELL_WIDTH))
	local rows = { }
	local current
	local offsetY = 0
	for _, gemData in ipairs(gems) do
		local key = self:GetRowKey(gemData, searching)
		if not current or current.key ~= key or #current.gems == columns then
			if current then
				offsetY = offsetY + CELL_HEIGHT + (current.key ~= key and ROW_GAP or 0)
			end
			current = { key = key, gemData = gemData, gems = { }, y = offsetY, first = not current or current.key ~= key }
			t_insert(rows, current)
		end
		t_insert(current.gems, gemData)
	end
	local contentHeight = current and (offsetY + CELL_HEIGHT) or 0
	return rows, contentHeight, columns
end

-- Where a row's first cell starts: rows are centred in the grid, as the game centres short rows
local function getRowStartX(row, columns, cellWidth)
	return TIER_LABEL_WIDTH + m_floor((columns - #row.gems) * cellWidth / 2)
end

-- Positions of the tabs down the left side, with a heading over the support tiers
function SkillGemPanelClass:GetTabLayout()
	local x, y = self:GetPos()
	local layout = { }
	local tabY = y
	for _, tab in ipairs(self.tabs) do
		local headingY
		if tab.heading then
			headingY = tabY + 6
			tabY = tabY + HEADING_HEIGHT
		end
		local height = tab.support and SUPPORT_TAB_HEIGHT or TAB_HEIGHT
		t_insert(layout, { tab = tab, x = x, y = tabY, height = height, headingY = headingY })
		tabY = tabY + height + TAB_GAP
	end
	return layout
end

function SkillGemPanelClass:GetTabAt(cursorX, cursorY)
	for _, entry in ipairs(self:GetTabLayout()) do
		if cursorX >= entry.x and cursorX < entry.x + TAB_WIDTH and cursorY >= entry.y and cursorY < entry.y + entry.height then
			if entry.tab.count > 0 then
				return entry.tab, entry.y
			end
			return
		end
	end
end

-- Returns the gem under the cursor and its cell's position
function SkillGemPanelClass:GetGemAt(cursorX, cursorY)
	local gridX, gridY, gridWidth, gridHeight = self:GetGridRegion()
	if cursorX < gridX or cursorX >= gridX + gridWidth or cursorY < gridY or cursorY >= gridY + gridHeight then
		return
	end
	local rows, _, columns = self:LayoutRows(gridWidth)
	local cellWidth = m_floor((gridWidth - TIER_LABEL_WIDTH) / columns)
	local offsetY = cursorY - gridY + self.scrollBar.offset
	for _, row in ipairs(rows) do
		if offsetY >= row.y and offsetY < row.y + CELL_HEIGHT then
			local startX = getRowStartX(row, columns, cellWidth)
			local relativeX = cursorX - gridX - startX
			local column = relativeX >= 0 and m_floor(relativeX / cellWidth) + 1
			local gemData = column and row.gems[column]
			if gemData then
				return gemData, gridX + startX + (column - 1) * cellWidth, gridY + row.y - self.scrollBar.offset, cellWidth
			end
		end
	end
end

function SkillGemPanelClass:IsMouseOver()
	if not self:IsShown() then
		return false
	end
	-- The strip above the grid (search box, filter checkbox) and the scroll bar sit inside the
	-- panel's area and take their own clicks
	if self.searchEdit:IsMouseOver() or self.scrollBar:IsMouseOver() then
		return false
	end
	local gridX, gridY = self:GetGridRegion()
	local cursorX, cursorY = GetCursorPos()
	if cursorX >= gridX and cursorY < gridY then
		return false
	end
	return self:IsMouseInBounds()
end

function SkillGemPanelClass:DrawTabs()
	local cursorX, cursorY = GetCursorPos()
	local hoverTab = self:IsMouseOver() and self:GetTabAt(cursorX, cursorY)
	local searching = select(2, self:GetShownGems())
	for _, entry in ipairs(self:GetTabLayout()) do
		local tab, x, tabY, height = entry.tab, entry.x, entry.y, entry.height
		if entry.headingY then
			SetDrawColor(0.35, 0.3, 0.2)
			DrawImage(nil, x, entry.headingY - 2, TAB_WIDTH, 1)
			DrawString(x + 4, entry.headingY + 2, "LEFT", 14, "FONTIN SC", "^xC8B896" .. tab.heading)
			if self:IsFilteringSupports() then
				DrawString(x + TAB_WIDTH - 4, entry.headingY + 4, "RIGHT_X", 12, "VAR", "^8for this group")
			end
		end
		local empty = tab.count == 0
		local selected = tab.id == self.categoryId and not searching
		if selected then
			SetDrawColor(0.75, 0.6, 0.3)
		elseif hoverTab == tab then
			SetDrawColor(0.5, 0.45, 0.35)
		else
			SetDrawColor(0.25, 0.23, 0.2)
		end
		DrawImage(nil, x, tabY, TAB_WIDTH, height)
		if selected then
			SetDrawColor(0.24, 0.21, 0.16)
		else
			SetDrawColor(0.12, 0.11, 0.1)
		end
		DrawImage(nil, x + 1, tabY + 1, TAB_WIDTH - 2, height - 2)
		local textX = x + 10
		if tab.icon then
			SetDrawColor(1, 1, 1)
			DrawImage(tab.icon.handle, x + 4, tabY + 3, height - 6, height - 6, unpack(tab.icon))
			textX = x + height + 4
		end
		local textColour = empty and "^8" or (selected and "^xF2E3C0" or "^xC8B896")
		local textSize = tab.support and 14 or 16
		DrawString(textX, tabY + m_floor((height - textSize) / 2), "LEFT", textSize, "FONTIN SC", textColour .. tab.label)
		DrawString(x + TAB_WIDTH - 8, tabY + m_floor((height - 12) / 2), "RIGHT_X", 12, "VAR", "^8" .. tab.count)
	end
end

-- The label at the start of a row: the tier's numeral, or for support gems in a tier tab, the gem colour
function SkillGemPanelClass:DrawRowLabel(row, rowY)
	local kind, value = row.key:sub(1, 1), tonumber(row.key:sub(2))
	local labelHeight = 20
	if kind == "C" then
		local colour = getGemColour(row.gemData.grantedEffect)
		SetDrawColor(0.35, 0.33, 0.3)
		DrawImage(nil, 0, rowY + 4, TIER_LABEL_WIDTH - 2, labelHeight)
		SetDrawColor(0.12, 0.11, 0.1)
		DrawImage(nil, 1, rowY + 5, TIER_LABEL_WIDTH - 4, labelHeight - 2)
		SetDrawColor(colour[1], colour[2], colour[3])
		local centreX, centreY, radius = (TIER_LABEL_WIDTH - 2) / 2, rowY + 4 + labelHeight / 2, 6
		DrawImageQuad(nil, centreX, centreY - radius, centreX + radius, centreY, centreX, centreY + radius, centreX - radius, centreY)
		return
	end
	local numeral = value > 0 and (ROMAN[value] or tostring(value)) or "-"
	if kind == "S" then
		-- Support tiers in search results get a cooler tint than skill tiers
		SetDrawColor(0.35, 0.45, 0.55)
	else
		SetDrawColor(0.55, 0.45, 0.25)
	end
	DrawImage(nil, 0, rowY + 4, TIER_LABEL_WIDTH - 2, labelHeight)
	SetDrawColor(0.2, 0.16, 0.1)
	DrawImage(nil, 1, rowY + 5, TIER_LABEL_WIDTH - 4, labelHeight - 2)
	DrawString((TIER_LABEL_WIDTH - 2) / 2, rowY + 7, "CENTER_X", 14, "FONTIN SC", (kind == "S" and "^xA8C8E0" or "^xE0C890") .. numeral)
end

function SkillGemPanelClass:DrawGrid(viewPort)
	local gridX, gridY, gridWidth, gridHeight = self:GetGridRegion()
	local rows, contentHeight, columns = self:LayoutRows(gridWidth)
	local cellWidth = m_floor((gridWidth - TIER_LABEL_WIDTH) / columns)
	self.scrollBar:SetContentDimension(contentHeight, gridHeight)
	local scroll = self.scrollBar.offset

	local displayGroup = self.skillsTab.displayGroup
	local currentInstance = displayGroup and displayGroup.gemList[self.gemSelect.index]
	local currentGem = currentInstance and currentInstance.gemData
	local cursorX, cursorY = GetCursorPos()
	local hoverGem, hoverX, hoverY
	if self:IsMouseOver() then
		hoverGem, hoverX, hoverY = self:GetGemAt(cursorX, cursorY)
	end

	SetViewport(gridX, gridY, gridWidth, gridHeight)
	if #rows == 0 then
		local message = "^8No gems match your search."
		if not select(2, self:GetShownGems()) then
			message = "^8None of the supports in this tier can support this group's skills."
		end
		DrawString(gridWidth / 2, 20, "CENTER_X", 16, "VAR", message)
	end
	for _, row in ipairs(rows) do
		local rowY = row.y - scroll
		if rowY + CELL_HEIGHT >= 0 and rowY < gridHeight then
			-- Row background, with the tier's numeral tab on the left
			SetDrawColor(0.2, 0.19, 0.17)
			DrawImage(nil, TIER_LABEL_WIDTH - 2, rowY, gridWidth - TIER_LABEL_WIDTH + 2, CELL_HEIGHT)
			SetDrawColor(0.09, 0.085, 0.08)
			DrawImage(nil, TIER_LABEL_WIDTH - 1, rowY + 1, gridWidth - TIER_LABEL_WIDTH, CELL_HEIGHT - 2)
			if row.first then
				self:DrawRowLabel(row, rowY)
			end
			local startX = getRowStartX(row, columns, cellWidth)
			for column, gemData in ipairs(row.gems) do
				local cellX = startX + (column - 1) * cellWidth
				local locked = self:IsGemLocked(gemData)
				local alpha = locked and 0.4 or 1
				if column > 1 then
					SetDrawColor(0.2, 0.19, 0.17)
					DrawImage(nil, cellX, rowY + 6, 1, CELL_HEIGHT - 12)
				end
				if gemData == currentGem then
					SetDrawColor(0.75, 0.6, 0.3)
					DrawImage(nil, cellX + 2, rowY + 2, cellWidth - 4, CELL_HEIGHT - 4)
					SetDrawColor(0.16, 0.14, 0.1)
					DrawImage(nil, cellX + 3, rowY + 3, cellWidth - 6, CELL_HEIGHT - 6)
				elseif gemData == hoverGem then
					SetDrawColor(0.22, 0.21, 0.19)
					DrawImage(nil, cellX + 2, rowY + 2, cellWidth - 4, CELL_HEIGHT - 4)
				end
				drawGemIcon(gemData.grantedEffect, cellX + m_floor((cellWidth - ICON_SIZE) / 2), rowY + 6, ICON_SIZE, alpha)
				local name = fitText(gemData.name, 14, "FONTIN SC", cellWidth - 8)
				DrawString(cellX + cellWidth / 2, rowY + ICON_SIZE + 12, "CENTER_X", 14, "FONTIN SC", (locked and "^8" or "^xE8E0D0") .. name)
				DrawString(cellX + cellWidth / 2, rowY + ICON_SIZE + 28, "CENTER_X", 12, "VAR", "^8Level " .. self:GetGemLevel(gemData))
			end
		end
	end
	SetViewport()

	if hoverGem then
		self:DrawGemTooltip(hoverGem, hoverX, hoverY, cellWidth, viewPort)
	end
end

-- Hover tooltip: the gem itself, and what picking it would change, like the gem dropdown shows
function SkillGemPanelClass:DrawGemTooltip(gemData, x, y, cellWidth, viewPort)
	local calcFunc, calcBase = self.build.calcsTab:GetMiscCalculator(self.build)
	if self.tooltip:CheckForUpdate(gemData, self.build.outputRevision, self.skillsTab.displayGroup) then
		self.tooltip.maxWidth = 500
		local gemInstance = {
			level = self:GetGemLevel(gemData),
			quality = self.skillsTab.defaultGemQuality or 0,
			count = 1,
			enabled = true,
			enableGlobal1 = true,
			enableGlobal2 = true,
			gemId = gemData.id,
			nameSpec = gemData.name,
			skillId = gemData.grantedEffectId,
			gemData = gemData,
			corruptLevel = self.skillsTab.defaultCorruptionLevel,
			corrupted = self.skillsTab.defaultCorruptionState == true,
		}
		gemTooltip.AddGemTooltip(self.tooltip, self.build, gemInstance, { })
		if self:IsGemLocked(gemData) then
			self.tooltip:AddLine(14, "^8Your character is below this gem's level requirement.")
		end
		if calcFunc and self.skillsTab.displayGroup then
			local output = self.gemSelect:CalcOutputWithThisGem(calcFunc, gemData, self.skillsTab.sortGemsByDPSField == "FullDPS")
			self.tooltip:AddSeparator(10)
			self.build:AddStatComparesToTooltip(self.tooltip, calcBase, output, "^7Selecting this gem will give you:")
		end
	end
	-- Drawn on top by the pin board, which lets it be held open with Alt and pinned
	main.pinBoard:ShowHover(self.tooltip, x, y, cellWidth, CELL_HEIGHT, gemData.name)
end

function SkillGemPanelClass:Draw(viewPort)
	self:DrawTabs()
	self:DrawGrid(viewPort)
end

function SkillGemPanelClass:OnKeyDown(key)
	if key ~= "LEFTBUTTON" or not self:IsMouseOver() then
		return
	end
	local cursorX, cursorY = GetCursorPos()
	local tab = self:GetTabAt(cursorX, cursorY)
	if tab then
		self:SetCategory(tab.id)
		return
	end
	local gemData = self:GetGemAt(cursorX, cursorY)
	if gemData then
		self.onPick(gemData.id)
	end
end

function SkillGemPanelClass:OnHoverKeyUp(key)
	if self.scrollBar:IsScrollDownKey(key) then
		self.scrollBar:Scroll(1)
	elseif self.scrollBar:IsScrollUpKey(key) then
		self.scrollBar:Scroll(-1)
	end
end
