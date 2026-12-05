-- Path of Building
--
-- Class: Character Window
-- Path of Exile 2 style Character panel (C): the character's attributes, pools, defences and offence
-- at a glance, sliding in from the left over whatever tab is open.
--
local m_floor = math.floor
local m_max = math.max
local s_format = string.format

---@class CharacterWindow: SideWindow
local CharacterWindowClass = newClass("CharacterWindow", "SideWindow")

function CharacterWindowClass:CharacterWindow(build)
	self:SideWindow("LEFT", 340, "Character")
	self.build = build
	return self
end

local function num(value)
	return formatNumSep(s_format("%d", m_floor((value or 0) + 0.5)))
end

local function decimal(value, places)
	return formatNumSep(s_format("%." .. (places or 1) .. "f", value or 0))
end

local function percent(value)
	return s_format("%d%%", m_floor((value or 0) + 0.5))
end

function CharacterWindowClass:GetOutput()
	local calcsTab = self.build.calcsTab
	return calcsTab and calcsTab.mainOutput or { }
end

function CharacterWindowClass:GetMainSkillName()
	local env = self.build.calcsTab and self.build.calcsTab.mainEnv
	local skill = env and env.player and env.player.mainSkill
	local effect = skill and skill.activeEffect
	local granted = effect and effect.grantedEffect
	return granted and granted.name
end

-- The window's rows, built from the current calculation output. Each row is
-- { heading = text } or { label, value, color } so tests can check what is shown.
function CharacterWindowClass:GetRows()
	local o = self:GetOutput()
	local rows = { }
	local function heading(text)
		rows[#rows + 1] = { heading = text }
	end
	local function row(label, value, color)
		rows[#rows + 1] = { label, value, color }
	end

	heading("Defences")
	row("Life", num(o.Life), colorCodes.LIFE)
	if (o.EnergyShield or 0) > 0 then
		row("Energy Shield", num(o.EnergyShield), colorCodes.ES)
	end
	row("Mana", num(o.Mana), colorCodes.MANA)
	row("Spirit", num(o.Spirit), colorCodes.SPIRIT)
	row("Armour", num(o.Armour), colorCodes.ARMOUR)
	row("Evasion Rating", num(o.Evasion), colorCodes.EVASION)
	if (o.EffectiveBlockChance or 0) > 0 then
		row("Block Chance", percent(o.EffectiveBlockChance))
	end
	for _, res in ipairs({ { "Fire", colorCodes.FIRE }, { "Cold", colorCodes.COLD }, { "Lightning", colorCodes.LIGHTNING }, { "Chaos", colorCodes.CHAOS } }) do
		local name, color = res[1], res[2]
		local value = percent(o[name .. "Resist"])
		local overCap = o[name .. "ResistOverCap"] or 0
		if overCap > 0 then
			value = value .. s_format(" ^8(+%d%%)", m_floor(overCap + 0.5))
		end
		row(name .. " Resistance", value, color)
	end
	if (o.TotalEHP or 0) > 0 then
		row("Effective Hit Pool", num(o.TotalEHP))
	end

	heading("Offence")
	local skillName = self:GetMainSkillName()
	if skillName then
		row("Main Skill", skillName, colorCodes.GEM)
	end
	row("Total DPS", num(o.CombinedDPS or o.TotalDPS), colorCodes.OFFENCE)
	if (o.AverageHit or 0) > 0 then
		row("Average Hit", num(o.AverageHit))
	end
	if (o.Speed or 0) > 0 then
		row("Uses per Second", decimal(o.Speed, 2))
	end
	if (o.CritChance or 0) > 0 then
		row("Critical Hit Chance", decimal(o.CritChance, 2) .. "%")
		row("Critical Damage Bonus", percent((o.CritMultiplier or 1) * 100 - 100))
	end
	if o.HitChance and o.HitChance < 100 then
		row("Hit Chance", percent(o.HitChance))
	end

	heading("Miscellaneous")
	row("Movement Speed", s_format("%+.0f%%", o.EffectiveMovementSpeedMod and (o.EffectiveMovementSpeedMod - 1) * 100 or 0))
	if (o.LifeRegenRecovery or 0) ~= 0 then
		row("Life Recovery /s", decimal(o.LifeRegenRecovery, 1), colorCodes.LIFE)
	end
	return rows
end

function CharacterWindowClass:DrawContent(x, y, width)
	local build = self.build
	local o = self:GetOutput()
	local startY = y
	y = y + 8

	-- Name, level and class
	UITheme.SetTextColor("title")
	DrawString(x + width / 2, y, "CENTER_X", 22, "FONTIN SC", build.buildName or "")
	y = y + 24
	local spec = build.spec
	local className = spec and (spec.curAscendClassName ~= "None" and spec.curAscendClassName or spec.curClassName) or ""
	UITheme.SetTextColor("dim")
	DrawString(x + width / 2, y, "CENTER_X", 16, "FONTIN", s_format("Level %d %s", build.characterLevel or 1, className or ""))
	y = y + 26

	-- Attributes: three plaques, as in game
	local plaqueGap = 8
	local plaqueW = m_floor((width - 20 - plaqueGap * 2) / 3)
	local attributes = {
		{ "Strength", o.Str, colorCodes.STRENGTH },
		{ "Dexterity", o.Dex, colorCodes.DEXTERITY },
		{ "Intelligence", o.Int, colorCodes.INTELLIGENCE },
	}
	for i, attr in ipairs(attributes) do
		local px = x + 10 + (i - 1) * (plaqueW + plaqueGap)
		UITheme.DrawBox(px, y, plaqueW, 50, "normal", "normal")
		SetDrawColor(attr[3])
		DrawImage(nil, px + 1, y + 1, plaqueW - 2, 2)
		SetDrawColor(1, 1, 1)
		DrawString(px + plaqueW / 2, y + 6, "CENTER_X", 22, "FONTIN", attr[3] .. num(attr[2]))
		UITheme.SetTextColor("dim")
		DrawString(px + plaqueW / 2, y + 31, "CENTER_X", 12, "FONTIN SC", attr[1])
	end
	y = y + 64

	-- Stat rows grouped under ornamented headings
	local rowHeight = 20
	local rowIndex = 0
	for _, row in ipairs(self:GetRows()) do
		if row.heading then
			y = y + 6
			UITheme.DrawHeading(x + 4, y, width - 8, row.heading, 16)
			y = y + 24
			rowIndex = 0
		else
			rowIndex = rowIndex + 1
			if rowIndex % 2 == 0 then
				SetDrawColor(1, 0.9, 0.7, 0.03)
				DrawImage(nil, x + 10, y - 1, width - 20, rowHeight)
			end
			UITheme.SetTextColor("dim")
			DrawString(x + 16, y + 1, "LEFT", 15, "VAR", row[1])
			SetDrawColor(1, 1, 1)
			DrawString(x + width - 16, y + 1, "RIGHT_X", 15, "VAR", (row[3] or UITheme.TextCode("normal")) .. tostring(row[2]))
			y = y + rowHeight
		end
	end

	-- Way into the full breakdown
	y = y + 12
	local buttonW = 220
	local bx = x + m_floor((width - buttonW) / 2)
	local hover = self.hoverButton
	UITheme.DrawBox(bx, y, buttonW, 24, hover and "hover" or "normal", hover and "hover" or "normal")
	UITheme.SetTextColor("normal")
	DrawString(bx + buttonW / 2, y + 4, "CENTER_X", 16, "VAR", "Full calculations (Ctrl+4)")
	self.hoverButton = false
	self:AddHotspot(bx, y, buttonW, 24, function()
		self:Close()
		build:SetViewMode("CALCS")
	end, function()
		self.hoverButton = true
	end)
	y = y + 24 + 14
	return y - startY
end

return CharacterWindowClass
