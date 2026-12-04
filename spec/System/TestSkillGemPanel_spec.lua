-- The skill gem panel: a visual gem picker laid out like the in-game Skill Gems panel
describe("TestSkillGemPanel", function()
	before_each(function()
		newBuild()
		-- The Skills tab adds gem slots as it draws
		build.viewMode = "SKILLS"
		runCallback("OnFrame")
		local group = { enabled = true, gemList = { } }
		table.insert(build.skillsTab.socketGroupList, group)
		build.skillsTab:SetDisplayGroup(group)
		runCallback("OnFrame")
	end)

	after_each(function()
		while main.popups[1] do
			main:ClosePopup()
		end
	end)

	local ICE_NOVA = "Metadata/Items/Gems/SkillGemIceNova"
	local CONTAGION = "Metadata/Items/Gems/SkillGemContagion"
	local LEAP_SLAM = "Metadata/Items/Gems/SkillGemLeapSlam"

	local function hasGem(gems, name)
		for _, gemData in ipairs(gems) do
			if gemData.name == name then
				return true
			end
		end
		return false
	end

	local function openPanel(index)
		local popup, panel = build.skillsTab:OpenGemPanel(index or 1)
		return panel, popup
	end

	it("sorts gems into the game's tabs", function()
		local panel = openPanel()
		assert.is_true(hasGem(panel.categoryGems.Elemental, "Ice Nova"))
		assert.is_true(hasGem(panel.categoryGems.Occult, "Contagion"))
		assert.is_true(hasGem(panel.categoryGems.Occult, "Raise Zombie"))
		assert.is_true(hasGem(panel.categoryGems.Primal, "Entangle"))
		assert.is_true(hasGem(panel.categoryGems.Mace, "Leap Slam"))
		assert.is_true(hasGem(panel.categoryGems.Bow, "Escape Shot"))
		assert.is_false(hasGem(panel.categoryGems.Bow, "Armour Piercing Rounds"))
		assert.is_true(hasGem(panel.categoryGems.All, "Ice Nova"))
		assert.is_false(hasGem(panel.categoryGems.All, "Lightning Penetration"))
	end)

	it("orders each skill tab by tier, with untiered gems last", function()
		local panel = openPanel()
		for categoryId, gems in pairs(panel.categoryGems) do
			if categoryId:match("^Support") then
				gems = { }
			end
			local lastTier = 1
			for _, gemData in ipairs(gems) do
				local tier = gemData.Tier or 0
				if lastTier == 0 then
					assert.are.equal(0, tier)
				elseif tier ~= 0 then
					assert.is_true(tier >= lastTier)
				end
				lastTier = tier
			end
		end
	end)

	it("opens on support gems for a slot after the active skill", function()
		local panel = openPanel(1)
		assert.are.equal("Elemental", panel.categoryId)
		main:ClosePopup()
		build.skillsTab.gemSlots[1].nameSpec:SelectGem(ICE_NOVA)
		runCallback("OnFrame")
		panel = openPanel(2)
		assert.are.equal("Support1", panel.categoryId)
		main:ClosePopup()
		panel = openPanel(1)
		assert.are.equal("Elemental", panel.categoryId)
	end)

	it("draws every tab and search results without errors", function()
		local panel = openPanel()
		for _, tab in ipairs(panel.tabs) do
			panel:SetCategory(tab.id)
			assert.has_no.errors(function()
				panel:Draw({ x = 0, y = 0, width = 1920, height = 1080 })
			end)
		end
		panel.searchEdit:SetText("bolt")
		local gems, searching = panel:GetShownGems()
		assert.is_true(searching)
		assert.is_true(hasGem(gems, "Frostbolt"))
		assert.has_no.errors(function()
			panel:Draw({ x = 0, y = 0, width = 1920, height = 1080 })
		end)
		panel.searchEdit:SetText("no gem has this name")
		assert.are.equal(0, #panel:GetShownGems())
		assert.has_no.errors(function()
			panel:Draw({ x = 0, y = 0, width = 1920, height = 1080 })
		end)
	end)

	it("builds the hover tooltip for skill and support gems", function()
		local panel = openPanel()
		for _, gemData in ipairs({ panel.categoryGems.Elemental[1], panel.supportGems[1] }) do
			assert.has_no.errors(function()
				panel:DrawGemTooltip(gemData, 0, 0, 150, { x = 0, y = 0, width = 1920, height = 1080 })
			end)
			assert.is_true(#panel.tooltip.lines > 0)
			-- Shown through the pin board, so it can be held open and pinned
			assert.are.equal(gemData.name, main.pinBoard.hover.title)
		end
	end)

	it("gives each of the five support tiers its own tab", function()
		local panel = openPanel()
		local supportTabs = { }
		for _, tab in ipairs(panel.tabs) do
			if tab.support then
				table.insert(supportTabs, tab.id)
			end
		end
		assert.are.same({ "Support1", "Support2", "Support3", "Support4", "Support5", "Support0" }, supportTabs)
		for tier = 1, 5 do
			assert.is_true(#panel.categoryGems["Support" .. tier] > 0)
			for _, gemData in ipairs(panel.categoryGems["Support" .. tier]) do
				assert.are.equal(tier, gemData.Tier)
				assert.is_true(gemData.grantedEffect.support)
			end
		end
	end)

	it("only shows supports that can support the group's skills", function()
		-- With no skill in the group there is nothing to check against, so every support shows
		local panel = openPanel(1)
		assert.is_false(panel:IsFilteringSupports())
		local allSupports = #panel.supportGems
		main:ClosePopup()

		build.skillsTab.gemSlots[1].nameSpec:SelectGem(ICE_NOVA)
		build.buildFlag = true
		runCallback("OnFrame")
		panel = openPanel(2)
		assert.is_true(panel:IsFilteringSupports())
		assert.is_true(#panel.supportGems > 0)
		assert.is_true(#panel.supportGems < allSupports)
		local activeSkill = build.skillsTab.displayGroup.displaySkillList[1]
		for _, gemData in ipairs(panel.supportGems) do
			assert.is_true(calcLib.canGrantedEffectSupportActiveSkill(gemData.grantedEffect, activeSkill), gemData.name)
		end
		-- Ice Nova is a spell, so attack-only supports are hidden
		assert.is_false(hasGem(panel.supportGems, "Rapid Attacks I"))

		-- Search only finds supports that fit too
		panel.searchEdit:SetText("rapid attacks")
		assert.are.equal(0, #panel:GetShownGems())
		panel.searchEdit:SetText("")

		-- The filter can be turned off
		panel:SetCompatibleOnly(false)
		assert.are.equal(allSupports, #panel.supportGems)
		assert.is_true(hasGem(panel.supportGems, "Rapid Attacks I"))
	end)

	it("centres rows that have fewer gems than columns", function()
		local panel = openPanel()
		local gridX, gridY, gridWidth = panel:GetGridRegion()
		local rows, _, columns = panel:LayoutRows(gridWidth)
		local shortRow
		for _, row in ipairs(rows) do
			if #row.gems < columns then
				shortRow = row
				break
			end
		end
		assert.is_not_nil(shortRow)
		local y = gridY + shortRow.y + 20
		-- Nothing at the left edge of a short row, and a gem in the middle of the grid
		assert.is_nil(panel:GetGemAt(gridX + 32, y))
		assert.is_not_nil(panel:GetGemAt(gridX + gridWidth / 2, y))
	end)

	it("puts the picked gem in the slot and closes", function()
		local panel = openPanel(1)
		panel.onPick(CONTAGION)
		assert.is_nil(main.popups[1])
		local gemInstance = build.skillsTab.displayGroup.gemList[1]
		assert.are.equal(CONTAGION, gemInstance.gemId)
		assert.are.equal("Contagion", build.skillsTab.gemSlots[1].nameSpec.buf)

		-- Picking again replaces the gem in the same slot
		panel = openPanel(1)
		panel.onPick(LEAP_SLAM)
		assert.are.equal(LEAP_SLAM, build.skillsTab.displayGroup.gemList[1].gemId)
		assert.are.equal(1, #build.skillsTab.displayGroup.gemList)
	end)
end)
