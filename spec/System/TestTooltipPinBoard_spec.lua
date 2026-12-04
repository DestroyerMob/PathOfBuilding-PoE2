-- Hover tooltips can be held open with Alt and pinned as draggable windows.
-- The headless runtime puts the cursor at 0, 0 with no keys held.
describe("TestTooltipPinBoard", function()
	local viewPort = { x = 0, y = 0, width = 1920, height = 1080 }
	local board

	local function makeTooltip(text)
		local tooltip = new("Tooltip"):Tooltip()
		tooltip:AddLine(16, text)
		return tooltip
	end

	before_each(function()
		board = new("TooltipPinBoard"):TooltipPinBoard()
	end)

	it("keeps its own copy of a pinned tooltip", function()
		local tooltip = makeTooltip("Ice Nova")
		board:Pin(tooltip, 100, 100, "Ice Nova")
		tooltip:Clear()
		assert.are.equal(1, #board.pins)
		assert.are.equal(1, #board.pins[1].tooltip.lines)
		assert.has_no.errors(function()
			board:Draw(viewPort)
		end)
	end)

	it("drops the hover tooltip once its control stops showing it", function()
		board:ShowHover(makeTooltip("Ice Nova"), 10, 10, 50, 50, "Ice Nova")
		board:Draw(viewPort)
		assert.is_not_nil(board.hover)
		assert.is_not_nil(board.hover.pinRect)
		board:Draw(viewPort)
		assert.is_nil(board.hover)
	end)

	it("pins the hover tooltip when its pin button is clicked", function()
		board:ShowHover(makeTooltip("Ice Nova"), 10, 10, 50, 50, "Ice Nova")
		board:Draw(viewPort)
		board.hover.pinRect = { x = -5, y = -5, width = 10, height = 10 }
		local events = { { type = "KeyDown", key = "LEFTBUTTON" } }
		board:ProcessInput(events)
		assert.are.equal(0, #events)
		assert.are.equal(1, #board.pins)
		assert.are.equal("Ice Nova", board.pins[1].title)
		assert.is_nil(board.hover)
	end)

	it("drags pinned windows and closes them with their X", function()
		board:Pin(makeTooltip("Ice Nova"), 100, 100, "Ice Nova")
		board:Draw(viewPort)
		assert.is_not_nil(board.pins[1].rect)
		board.pins[1].rect = { x = -5, y = -5, width = 200, height = 100 }
		board.pins[1].closeRect = { x = 150, y = -5, width = 10, height = 10 }

		-- Clicking the window starts a drag and doesn't reach the controls underneath
		local events = { { type = "KeyDown", key = "LEFTBUTTON" } }
		board:ProcessInput(events)
		assert.are.equal(0, #events)
		assert.is_not_nil(board.drag)
		events = { { type = "KeyUp", key = "LEFTBUTTON" } }
		board:ProcessInput(events)
		assert.are.equal(0, #events)
		assert.is_nil(board.drag)

		-- Clicks away from any window are left alone
		board.pins[1].rect = { x = 500, y = 500, width = 10, height = 10 }
		events = { { type = "KeyDown", key = "LEFTBUTTON" } }
		board:ProcessInput(events)
		assert.are.equal(1, #events)

		board.pins[1].rect = { x = -5, y = -5, width = 200, height = 100 }
		board.pins[1].closeRect = { x = -5, y = -5, width = 10, height = 10 }
		board:ProcessInput({ { type = "KeyDown", key = "LEFTBUTTON" } })
		assert.are.equal(0, #board.pins)
	end)

	it("is cleared when the build changes", function()
		main.pinBoard:Pin(makeTooltip("Ice Nova"), 100, 100, "Ice Nova")
		newBuild()
		runCallback("OnFrame")
		assert.are.equal(0, #main.pinBoard.pins)
	end)
end)
