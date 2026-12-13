-- ModuleScript → Client.Nights.Career.StorePics
-- The shop computer's pictures (client Career/Session, "The shop computer"), in before they're
-- looked at. Roblox fetches an image the first time something showing it is drawn, and in the
-- store most aren't: an item's page is hidden till its row is picked, a row past the list's foot
-- is clipped, the other sections' lists are hidden. So a picture came a moment after its page
-- did, each row's first time (2026-12-13: "it loads the image as soon as you are on it"). Two
-- things, then:
--   • Every picture is loaded ahead (ContentProvider:PreloadAsync, as client/Audio does the
--     sounds), BATCH at a time in the background: the picked row's, then the rows either side of
--     it going outward (the way the pick last moved first), then the sections beside its own.
--   • A copy of every picture is drawn for as long as the store is up, out of sight: under a
--     cover of the page's colour, behind the pages. (Loaded ahead for something that isn't drawn,
--     a texture is on disk but the engine may drop it from memory again; one that's drawn stays.)
--     A row's thumbnail and its page's picture are the same asset as the copy: there with the row.
-- An item with no uploaded image shows its own model (UI/ItemView): its copy is a view of it, and
-- the model's meshes and textures are what's loaded.
-- Nothing is dropped when the computer closes: the copies are tens of labels, built once, and pin
-- no texture while the store isn't drawn. (While it is: some forty 512 px pictures, about 50 MB.
-- The copies' holder hidden, `Kept`, they'd only be loaded ahead.)
--   StorePics.under(pages, size, colour)          where the copies go: `pages`' top left, `size`
--                                                 square, under a cover of `colour`
--   StorePics.add(section, order, icon?, model?)  an item's picture (with neither, it has none)
--   StorePics.look(section, order)                the picked row: what's loaded next starts there
--   StorePics.warm()                              load them all (again costs little: they're in)

local ContentProvider = game:GetService("ContentProvider")

local ItemView = require(script.Parent.Parent.Parent.UI.ItemView)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local StorePics = {}

local BATCH = 4 -- pictures asked for at once (few: a round's own loading isn't queued up behind them)
local STALL = 5 -- seconds a batch may take before the next is asked for anyway (one that never comes)

type Pic = {
	order: number,
	assets: { Instance }, -- (what's loaded: the copy's label, or every part of its model)
	wanted: boolean,
}
type Section = { name: string, rows: { Pic } }

local kept: Frame? = nil
local sections: { Section } = {} -- (in the store's own order; each one's rows top to bottom)
local at = { section = "", order = 0, dir = 1 } -- the picked row, and which way the pick last moved
local loading = false

function StorePics.under(pages: GuiObject, size: number, colour: Color3)
	local holder = Theme.new("Frame", {
		Name = "Kept",
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 0, -- (behind every page)
		Parent = pages,
	})
	Theme.new("Frame", {
		Name = "Cover",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colour,
		BorderSizePixel = 0,
		ZIndex = 2, -- (over the copies)
		Parent = holder,
	})
	kept = holder
end

function StorePics.add(section: string, order: number, icon: string?, model: string?)
	if not kept or not (icon or ItemView.has(model)) then
		return
	end
	-- (A hair inside the cover: at a scale between pixels no edge of a copy shows round it.)
	local copy = Theme.new(if icon then "ImageLabel" else "Frame", {
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundTransparency = 1,
		Parent = kept,
	})
	local assets: { Instance }
	if icon then
		copy.Image = icon
		copy.ScaleType = Enum.ScaleType.Fit
		assets = { copy }
	else
		ItemView.set(copy, model)
		-- (Each part by itself: PreloadAsync loads what the instances it's handed link to, and
		-- doesn't promise to look inside them.)
		assets = copy:GetDescendants()
	end
	local rows: { Pic }? = nil
	for _, s in sections do
		if s.name == section then
			rows = s.rows
		end
	end
	if not rows then
		rows = {}
		table.insert(sections, { name = section, rows = rows })
	end
	local i = #rows + 1
	while i > 1 and rows[i - 1].order > order do
		i -= 1
	end
	table.insert(rows, i, { order = order, assets = assets, wanted = false })
end

function StorePics.look(section: string, order: number)
	if section ~= at.section then
		at.dir = 1 -- (a list just opened: it's read downward)
	elseif order ~= at.order then
		at.dir = if order > at.order then 1 else -1
	end
	at.section, at.order = section, order
end

-- The next BATCH still to load: the picked row's, the rows either side of it going outward (the
-- way the pick last moved first), then the other sections', the nearest first, top to bottom.
local function nextFew(): { Pic }
	local few = {}
	local function take(p: Pic?)
		if p and p.wanted and #few < BATCH then
			table.insert(few, p)
		end
	end
	local function takeAll(s: Section?)
		if s then
			for _, p in s.rows do
				take(p)
			end
		end
	end
	local k = 1
	for j, s in sections do
		if s.name == at.section then
			k = j
		end
	end
	local mine = sections[k]
	if mine and mine.name == at.section then
		local i = 1 -- (the picked row's; with no picture of its own, the last one above it)
		for j, p in mine.rows do
			if p.order <= at.order then
				i = j
			end
		end
		take(mine.rows[i])
		for step = 1, #mine.rows do
			take(mine.rows[i + step * at.dir])
			take(mine.rows[i - step * at.dir])
		end
	else
		takeAll(mine)
	end
	for d = 1, #sections do
		takeAll(sections[k + d])
		takeAll(sections[k - d])
	end
	return few
end

-- A batch, waited on till it's in: STALL at most (the rest don't wait on one that never comes).
local function load(assets: { Instance })
	local done = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(assets)
		end)
		done = true
	end)
	local t = os.clock()
	while not done and os.clock() - t < STALL do
		task.wait()
	end
end

function StorePics.warm()
	for _, s in sections do
		for _, p in s.rows do
			p.wanted = true
		end
	end
	if loading then
		return -- (already at it: the loop below takes these in too)
	end
	loading = true
	task.spawn(function()
		while true do
			local few = nextFew()
			if #few == 0 then
				break
			end
			local assets = {}
			for _, p in few do
				p.wanted = false
				table.move(p.assets, 1, #p.assets, #assets + 1, assets)
			end
			load(assets)
			task.wait() -- (a frame between batches: the picked row may have moved, and never a burst)
		end
		loading = false
	end)
end

return StorePics
