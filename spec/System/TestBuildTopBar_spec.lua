-- Labels and explanations on the build screen's top bar and the Items tab
describe("TestBuildTopBar", function()
	before_each(function()
		newBuild()
		runCallback("OnFrame")
	end)

	after_each(function()
		while main.popups[1] do
			main:ClosePopup()
		end
	end)

	it("explains each passive point counter", function()
		local legend = build.controls.pointDisplay.legend
		assert.is_not_nil(legend)
		assert.are.equal(4, #legend)
		assert.is_truthy(legend[1]:find("Passive points", 1, true))
		assert.is_truthy(legend[2]:find("Weapon set 1", 1, true))
		assert.is_truthy(legend[3]:find("Weapon set 2", 1, true))
		assert.is_truthy(legend[4]:find("Ascendancy points", 1, true))
		assert.has_no.errors(function()
			build.controls.pointDisplay:Draw()
		end)
	end)

	it("labels the class, ascendancy and loadout dropdowns", function()
		assert.is_truthy(build.controls.classDrop.tooltipText)
		assert.is_truthy(build.controls.ascendDrop.tooltipText)
		assert.are.equal("No Ascendancy", build.controls.ascendDrop.list[1].label)
		assert.are.equal("Loadout", build.controls.buildLoadouts.prefixLabel)
	end)

	it("keeps the build name in the side bar whatever the window width", function()
		local buildName = build.controls.buildName
		local _, y = buildName:GetPos()
		local _, sideBarY = build.anchorSideBar:GetPos()
		assert.is_true(y < sideBarY)
		assert.are.equal(60, sideBarY)
	end)

	it("keeps the item tips one click away", function()
		local tips = build.itemsTab.controls.displayItemTips
		assert.is_truthy(tips.tooltipText:find("Ctrl + Click", 1, true))
		tips:Click()
		assert.is_not_nil(main.popups[1])
		assert.are.equal("Item Tips", main.popups[1].title)
	end)
end)
