-- Path of Exile 2 style side panels (Character and Inventory) and the interface theme
describe("TestSideWindows", function()
	local function press(key)
		runCallback("OnKeyDown", key, false)
		runCallback("OnFrame")
		runCallback("OnKeyUp", key)
		runCallback("OnFrame")
	end

	local function settle(window)
		for _ = 1, 30 do
			runCallback("OnFrame")
			if window.openFrac == (window:IsOpen() and 1 or 0) then
				break
			end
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
		while main.popups[1] do
			main:ClosePopup()
		end
		build:CloseSideWindows()
		main.classicUI = false
		build.unsaved = false
	end)

	it("slides the Character panel in from the left and out again", function()
		press("c")
		local window = build.characterWindow
		assert.is_true(window:IsOpen())
		settle(window)
		assert.are.equal(1, window.openFrac)
		local viewPort = build:GetSideWindowViewPort()
		local x, y, width = window:GetWindowRect(viewPort)
		assert.are.equal(viewPort.x, x)
		assert.are.equal(340, width)
		assert.are.equal(340, window:GetCoveredWidth(viewPort))
		press("c")
		settle(window)
		assert.are.equal(0, window.openFrac)
		assert.is_false(window:IsVisible())
	end)

	it("shows attributes, defences and offence on the Character panel", function()
		local rows = build.characterWindow:GetRows()
		local headings, labels = { }, { }
		for _, row in ipairs(rows) do
			if row.heading then
				headings[#headings + 1] = row.heading
			else
				labels[row[1]] = row[2]
			end
		end
		assert.are.same({ "Defences", "Offence", "Miscellaneous" }, headings)
		assert.is_not_nil(labels["Life"])
		assert.is_not_nil(labels["Fire Resistance"])
		assert.is_not_nil(labels["Total DPS"])
		build.characterWindow:Open()
		settle(build.characterWindow)
		assert.has_no.errors(function()
			build.characterWindow:Draw(build:GetSideWindowViewPort())
		end)
		assert.is_true(build.characterWindow.contentHeight > 300)
	end)

	it("lays out the equipped items on the Inventory panel", function()
		build.itemsTab:CreateDisplayItemFromRaw("New Item\nMarauding Mace")
		build.itemsTab:AddDisplayItem()
		runCallback("OnFrame")
		local window = build.inventoryWindow
		local item = window:GetEquippedItem("Weapon 1")
		assert.is_not_nil(item)
		assert.is_nil(window:GetEquippedItem("Helmet"))
		-- Every paper doll slot is a real item slot
		for _, entry in ipairs(window:GetLayout()) do
			assert.is_not_nil(build.itemsTab.slots[entry.slot], entry.slot)
		end
		-- With weapon set II active, the weapon cells show the swap slots
		build:SetWeaponSet(2)
		assert.are.equal("Weapon 1 Swap", window:GetSlotName({ slot = "Weapon 1" }))
		build:SetWeaponSet(1)
		window:Open()
		settle(window)
		assert.has_no.errors(function()
			window:Draw(build:GetSideWindowViewPort())
		end)
		-- Hovering an item builds its tooltip for the pin board
		local spot
		for _, s in ipairs(window.hotspots) do
			local w, h = s.width, s.height
			if w > 50 and h > 100 then
				spot = s
				break
			end
		end
		assert.is_not_nil(spot)
		spot.onHover(spot)
		assert.are.equal(item.name, main.pinBoard.hover.title)
		-- Clicking it opens it in the item editor
		spot.onClick()
		assert.are.equal("ITEMS", build.viewMode)
		assert.is_false(window:IsOpen())
		assert.is_not_nil(build.itemsTab.displayItem)
		assert.are.equal(item.id, build.itemsTab.displayItem.id)
	end)

	it("closes open panels with Esc before opening the menu", function()
		build.characterWindow:Open()
		build.inventoryWindow:Open()
		press("ESCAPE")
		assert.is_false(build.characterWindow:IsOpen())
		assert.is_false(build.inventoryWindow:IsOpen())
		assert.is_nil(main.popups[1])
		press("ESCAPE")
		assert.are.equal("Menu", main.popups[1].title)
	end)

	it("takes mouse clicks and scrolling that land on a panel", function()
		local window = build.characterWindow
		window:Open()
		window.openFrac = 1
		-- The headless cursor sits at 0, 0, so put the panel there
		local viewPort = { x = 0, y = 0, width = 800, height = 200 }
		window:Draw(viewPort)
		assert.is_true(window:IsMouseOverWindow(viewPort))
		local events = {
			{ type = "KeyDown", key = "LEFTBUTTON" },
			{ type = "KeyUp", key = "LEFTBUTTON" },
			{ type = "KeyUp", key = "WHEELDOWN" },
			{ type = "KeyDown", key = "g" },
		}
		window:ProcessInput(events, viewPort)
		assert.are.equal(1, #events)
		assert.are.equal("g", events[1].key)
		-- The content is taller than this short panel, so the wheel scrolled it
		assert.is_true(window.scrollY > 0)
	end)

	it("toggles the panels from the top bar buttons", function()
		build.controls.characterPanel:Click()
		assert.is_true(build.characterWindow:IsOpen())
		assert.is_true(build.controls.characterPanel:GetProperty("locked"))
		build.controls.inventoryPanel:Click()
		assert.is_true(build.inventoryWindow:IsOpen())
		build.controls.characterPanel:Click()
		assert.is_false(build.characterWindow:IsOpen())
	end)

	it("draws every tab, panel and popup in both interface styles", function()
		for _, classic in ipairs({ false, true }) do
			main.classicUI = classic
			assert.are.equal(not classic, UITheme.IsPoE2())
			build.characterWindow:Open()
			build.inventoryWindow:Open()
			for _, mode in ipairs({ "TREE", "SKILLS", "ITEMS", "CALCS", "CONFIG", "NOTES", "PARTY", "IMPORT", "COMPARE" }) do
				build.viewMode = mode
				runCallback("OnFrame")
				runCallback("OnFrame")
				assert.is_nil(main.popups[1], mode)
			end
			build:OpenBuildMenu()
			assert.has_no.errors(function()
				main.popups[1]:Draw(main.viewPort)
			end)
			main:ClosePopup()
			main:OpenOptionsPopup()
			assert.has_no.errors(function()
				main.popups[1]:Draw(main.viewPort)
			end)
			assert.is_not_nil(main.popups[1].controls.classicUI)
			main:ClosePopup()
			build:CloseSideWindows()
		end
	end)

	it("gives theme colours as text colour codes", function()
		assert.is_truthy(UITheme.TextCode("title"):match("^%^x%x%x%x%x%x%x$"))
		main.classicUI = true
		assert.are.equal("^xFFFFFF", UITheme.TextCode("normal"))
	end)
end)
