-- Path of Exile 2 style keys (P, G, I, C, X, Esc) and the build menu
describe("TestBuildMenu", function()
	local function press(key)
		runCallback("OnKeyDown", key, false)
		runCallback("OnFrame")
		runCallback("OnKeyUp", key)
		runCallback("OnFrame")
	end

	local function closeAllPopups()
		while main.popups[1] do
			main:ClosePopup()
		end
	end

	before_each(function()
		newBuild()
		-- An earlier spec's unsaved build can leave a "couldn't save" popup behind, which would swallow key presses
		while main.popups[1] do
			main:ClosePopup()
		end
		build.viewMode = "TREE"
		runCallback("OnFrame")
	end)

	after_each(function()
		closeAllPopups()
		build:CloseSideWindows()
		build.treeTab:SelectControl()
		build:SelectControl()
		-- Otherwise loading the next build tries to save this one as a temporary file first
		build.unsaved = false
	end)

	it("opens each panel with its Path of Exile 2 key", function()
		press("g")
		assert.are.equal("SKILLS", build.viewMode)
		press("p")
		assert.are.equal("TREE", build.viewMode)
		-- C and I toggle the side panels, like the Character and Inventory panels in game
		press("c")
		assert.is_true(build.characterWindow:IsOpen())
		press("i")
		assert.is_true(build.inventoryWindow:IsOpen())
		assert.are.equal("TREE", build.viewMode)
		press("c")
		assert.is_false(build.characterWindow:IsOpen())
		press("i")
		assert.is_false(build.inventoryWindow:IsOpen())
	end)

	it("changes tab on release, and not if the mouse is clicked while the key is held", function()
		-- Holding I and clicking an attribute node picks Intelligence on the tree
		runCallback("OnKeyDown", "i", false)
		runCallback("OnFrame")
		assert.are.equal("TREE", build.viewMode)
		runCallback("OnKeyDown", "LEFTBUTTON", false)
		runCallback("OnFrame")
		runCallback("OnKeyUp", "LEFTBUTTON")
		runCallback("OnFrame")
		runCallback("OnKeyUp", "i")
		runCallback("OnFrame")
		assert.are.equal("TREE", build.viewMode)
		assert.is_false(build.inventoryWindow:IsOpen())
		assert.is_nil(build.armedGameKey)
	end)

	it("leaves P alone on the tree tab, where it toggles the heat map", function()
		assert.is_false(build:HandleGameKey("p"))
		assert.is_nil(build.armedGameKey)
	end)

	it("lets letters through while typing in a text box", function()
		build.treeTab:SelectControl(build.treeTab.controls.treeSearch)
		runCallback("OnKeyDown", "g", false)
		runCallback("OnChar", "g")
		runCallback("OnFrame")
		runCallback("OnKeyUp", "g")
		runCallback("OnFrame")
		assert.are.equal("TREE", build.viewMode)
		assert.are.equal("g", build.treeTab.controls.treeSearch.buf)
		-- Esc goes to the text box too, rather than opening the menu
		assert.is_true(build:IsTextInputFocused())
		assert.is_false(build:HandleGameKey("ESCAPE"))
		assert.is_nil(main.popups[1])
	end)

	it("swaps weapon sets with X and the top bar buttons", function()
		assert.are.equal(1, build:GetWeaponSet())
		assert.is_true(build.controls.weaponSet1:GetProperty("locked"))
		press("x")
		assert.are.equal(2, build:GetWeaponSet())
		assert.is_true(build.itemsTab.activeItemSet.useSecondWeaponSet)
		assert.is_true(build.controls.weaponSet2:GetProperty("locked"))
		assert.is_false(build.controls.weaponSet1:GetProperty("locked"))
		build.controls.weaponSet1:Click()
		assert.are.equal(1, build:GetWeaponSet())
		assert.has_no.errors(function()
			build.controls.weaponSet1:Draw()
			build.controls.weaponSet2:Draw()
		end)
	end)

	it("opens and closes the build menu with Esc", function()
		press("ESCAPE")
		local popup = main.popups[1]
		assert.is_not_nil(popup)
		assert.are.equal("Menu", popup.title)
		for _, id in ipairs({ "resume", "save", "saveAs", "importExport", "notes", "party", "compare", "shortcuts", "options", "help", "close" }) do
			assert.is_not_nil(popup.controls[id], id)
		end
		assert.has_no.errors(function()
			popup:Draw(main.viewPort)
		end)
		-- A new build has no file yet, so there is nothing to Save As
		assert.is_falsy(popup.controls.saveAs:IsEnabled())
		press("ESCAPE")
		assert.is_nil(main.popups[1])
	end)

	it("opens the Menu button's menu, and its entries go where they say", function()
		build.controls.menu:Click()
		assert.are.equal("Menu", main.popups[1].title)
		main.popups[1].controls.notes:Click()
		assert.is_nil(main.popups[1])
		assert.are.equal("NOTES", build.viewMode)

		build:OpenBuildMenu().controls.compare:Click()
		assert.are.equal("COMPARE", build.viewMode)

		build:OpenBuildMenu().controls.shortcuts:Click()
		assert.are.equal("Keyboard Shortcuts", main.popups[1].title)
		assert.are.equal(1, #main.popups)
		assert.has_no.errors(function()
			main.popups[1]:Draw(main.viewPort)
		end)
		closeAllPopups()

		build:OpenBuildMenu().controls.options:Click()
		assert.are.equal("Options", main.popups[1].title)
		closeAllPopups()

		build:OpenBuildMenu().controls.help:Click()
		assert.are.equal("About", main.popups[1].title)
		closeAllPopups()
	end)

	it("asks to save before closing an unsaved build from the menu", function()
		build.unsaved = true
		build:OpenBuildMenu().controls.close:Click()
		assert.is_not_nil(main.popups[1])
		assert.are.equal("BUILD", main.mode)
	end)

	it("lists the Path of Exile 2 keys first in the shortcuts", function()
		local list = build:GetShortcutList()
		assert.is_truthy(list[1].heading:find("Path of Exile 2", 1, true))
		local keys = { }
		for _, entry in ipairs(list) do
			if entry[1] then
				keys[entry[1]] = true
			end
		end
		for _, key in ipairs({ "P", "G", "I", "C", "X", "Esc", "Ctrl+S" }) do
			assert.is_true(keys[key], key)
		end
	end)
end)
