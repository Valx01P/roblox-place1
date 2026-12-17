-- ModuleScript → Client.UI.Corner
-- The screen's bottom right corner, and who stands where in it (2026-12-17, the owner: "move the
-- minimap to the bottom right, move the p and n buttons to be to the left of it or somethin";
-- Shared.Config's MiniMapCorner). On a keyboard-and-mouse screen, from the corner inward:
--   • a gauge, while you ride, drive or fly (the scooter's, a pack's, a car's, the helicopter's:
--     each its own module's panel, GAUGE_EDGE off the corner, each its own height);
--   • the minimap (client Career/Map), in the corner itself, or over the gauge while one shows;
--   • the two chips, MUSIC (N, client Career/Heat) and MENU (P, client Career/Session): to the
--     minimap's left, on its foot (level with the hotbar's squares) where a full hotbar leaves
--     them room, and otherwise level with its top, over the hotbar's row.
-- Nobody here builds anything: each of those asks where it stands (`mini`, `chip`), and the bag's
-- column on the right edge (client Career/Bag) asks how high the corner's stack reaches (`top`),
-- so it ends over it. Everything is read off the screen as it is, a few times a second.
-- With the switch off, or on a touch screen (its own buttons take this corner), the minimap is
-- not here and `chip` answers exactly as the chips stood before: the corner, or over a gauge.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Theme)

local Corner = {}

Corner.CHIP_W, Corner.CHIP_H = 56, 64 -- a chip (the hotbar chips' size)
local EDGE, FOOT = 18, 14 -- px off the screen's right edge and its foot: a chip's, and the minimap's
local GAUGE_EDGE = 24 -- px a gauge's panel stands off the corner, both ways
local GAP = 8 -- px between two things in the corner
local HOTBAR = 880 -- px, a full hotbar page: ten squares, the two page chips and the bag's
local ROOM = 10 -- px kept between the hotbar and a chip beside it
local OVER_BAR = 92 -- px from the screen's foot that clears the hotbar's squares (64 and their margin)

local player = Players.LocalPlayer

-- The gauges that take the corner (the ScreenGui, the panel in it).
local GAUGES = {
	{ "CareerScooterHUD", "Speedo" },
	{ "CareerPackHUD", "Pack" },
	{ "FreeCarHUD", "Speedo" },
	{ "ChopperHUD", "Panel" },
}

-- How far up from the screen's foot something must sit to stand clear of whichever gauge is
-- showing (0: none is).
function Corner.raise(): number
	local raise = 0
	local pg = player:FindFirstChildOfClass("PlayerGui")
	for _, path in GAUGES do
		local g = pg and pg:FindFirstChild(path[1])
		local panel = g and g:FindFirstChild(path[2])
		if panel and panel:IsA("GuiObject") and panel.Visible then
			raise = math.max(raise, math.ceil(panel.AbsoluteSize.Y) + GAUGE_EDGE + GAP)
		end
	end
	return raise
end

-- Is the minimap this corner's (the switch, and not a touch screen)?
function Corner.on(): boolean
	return Config.MiniMap == true and Config.MiniMapCorner == true and not Theme.isTouch()
end

-- The minimap's panel while it stands here and shows, or nil.
local function miniPanel(): GuiObject?
	if not Corner.on() then
		return nil
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local screen = pg and pg:FindFirstChild("CareerMap")
	local panel = screen and screen:FindFirstChild("Mini")
	if screen and screen:IsA("ScreenGui") and screen.Enabled and panel and panel:IsA("GuiObject") and panel.Visible then
		return panel
	end
	return nil
end

-- Where the minimap stands (its bottom right corner: an AnchorPoint of 1, 1).
function Corner.mini(): UDim2
	local raise = Corner.raise()
	return if raise > 0 then UDim2.new(1, -GAUGE_EDGE, 1, -raise) else UDim2.new(1, -EDGE, 1, -FOOT)
end

-- Where chip `i` stands (1: MUSIC, the one nearer the corner; 2: MENU), by its bottom right
-- corner (an AnchorPoint of 1, 1).
function Corner.chip(i: number): UDim2
	local step = (i - 1) * (Corner.CHIP_W + GAP)
	local raise = Corner.raise()
	local right = if raise > 0 then GAUGE_EDGE else EDGE
	local foot = if raise > 0 then raise else FOOT
	local panel = miniPanel()
	if not panel then
		return UDim2.new(1, -right - step, 1, -foot) -- (as they stood: the corner, or over a gauge)
	end
	local size = panel.AbsoluteSize
	local beside = right + size.X + GAP
	-- (Over a gauge they're above the hotbar's row. On the foot they share it with the hotbar: a
	-- full page of it, whatever page is showing, so they don't move as the pages turn.)
	local fits = raise > 0
	if not fits then
		local screen = panel:FindFirstAncestorWhichIsA("ScreenGui")
		local wide = if screen then screen.AbsoluteSize.X else 0
		local free = (wide - math.min(HOTBAR, wide - 24)) / 2
		fits = free >= beside + 2 * Corner.CHIP_W + GAP + ROOM
	end
	if fits then
		return UDim2.new(1, -beside - step, 1, -foot)
	end
	-- (No room on the foot: level with the minimap's top, which is over the hotbar's row.)
	return UDim2.new(1, -beside - step, 1, -math.max(OVER_BAR, foot + size.Y - Corner.CHIP_H))
end

-- How far up from the screen's foot the corner's stack reaches at the right edge with the
-- minimap in it (0: the minimap isn't here; the gauges alone are the asker's own to allow for).
function Corner.top(): number
	local panel = miniPanel()
	if not panel then
		return 0
	end
	local raise = Corner.raise()
	return math.ceil((if raise > 0 then raise else FOOT) + panel.AbsoluteSize.Y)
end

return Corner
