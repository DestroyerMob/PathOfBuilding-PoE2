-- The Skills tab's socket group list draws each group as a card: the active
-- skill's icon, the group label, and one socket per support gem.
describe("TestSkillListCards", function()
	before_each(function()
		newBuild()
		runCallback("OnFrame")
	end)

	local ICE_SHOT = "Metadata/Items/Gems/SkillGemIceShot"
	local RAPID_ATTACKS = "Metadata/Items/Gems/SkillGemRapidAttacksSupport"

	local function gem(gemId, enabled)
		return {
			gemId = gemId, level = 1, quality = 0, enabled = enabled ~= false, count = 1,
			enableGlobal1 = true, enableGlobal2 = true,
		}
	end

	local function addGroup(groupEnabled, ...)
		local group = { enabled = groupEnabled, gemList = { } }
		for _, gemInstance in ipairs({ ... }) do
			table.insert(group.gemList, gemInstance)
		end
		table.insert(build.skillsTab.socketGroupList, group)
		build.skillsTab:ProcessSocketGroup(group)
		return group
	end

	local function drawList()
		build.viewMode = "SKILLS"
		-- Recalculate so each group gets its display label
		build.buildFlag = true
		runCallback("OnFrame")
		local groupList = build.skillsTab.controls.groupList
		groupList:Draw({ x = 0, y = 0, width = 1920, height = 1080 })
		return groupList
	end

	it("uses tall rows so the cards fit an icon and a socket row", function()
		assert.is_true(build.skillsTab.controls.groupList.rowHeight >= 30)
	end)

	it("draws groups with and without supports, enabled and disabled", function()
		addGroup(true, gem(ICE_SHOT), gem(RAPID_ATTACKS), gem(RAPID_ATTACKS, false))
		addGroup(true, gem(ICE_SHOT))
		addGroup(false, gem(ICE_SHOT), gem(RAPID_ATTACKS))
		addGroup(true)
		assert.has_no.errors(drawList)
	end)

	it("keeps the plain text label for dragging and tooltips", function()
		addGroup(true, gem(ICE_SHOT), gem(RAPID_ATTACKS))
		local groupList = drawList()
		local label = groupList:GetRowValue(1, 1, build.skillsTab.socketGroupList[1])
		assert.is_truthy(label:find("Ice Shot", 1, true))
	end)
end)
