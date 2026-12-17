-- Subtle "where to go" markers for the current objective (server: Nights.setMarkers, replicated
-- as GameState.Markers). Each is a small, faint warm dot over the place; off-screen it sits at
-- the edge of the screen, fainter still, on the side you'd turn to. It stays up however close
-- you get (it used to vanish within 9 studs, just when you wanted the exact spot); it only
-- shrinks and dims a little over the last few studs. It breathes very slowly so it reads as a
-- hint, not a waypoint. Hidden outside the Playing phase, while dead or spectating, and during
-- cutscenes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Theme)
local Cutscene = require(script.Parent.Parent.Cutscene)
local CineView = require(script.Parent.Parent.CineView)

local Markers = {}

local COLOR = Color3.fromRGB(232, 214, 184)
local SIZE = 7 -- px
local EDGE = 34 -- px from the screen edge for off-screen markers
local NEAR = 4 -- studs: at its smallest and faintest from here in (never hidden)
local FADE_IN = 22 -- studs: full size and strength from here out
local NEAR_SIZE = 5 -- px, right up close
local NEAR_DIM = 0.12 -- extra transparency right up close
local SHOWN = 0.5 -- transparency when fully shown (on screen)
local OFFSCREEN = 0.72 -- transparency at the screen edge

type Dot = { frame: Frame, value: ValueBase? }

-- Where a world point goes on the screen: its own place while it's in view, else pinned inside
-- the screen's edge on the side you'd turn to (flipped when it's behind the camera, where the
-- projection mirrors). `left`, `top`, `right`, `bottom`: px kept clear of each edge. `strict`: a
-- point in view but out in that margin is pinned as well (client Career/Crew: the others' marks
-- keep off the HUD round the edges). Returns the place, whether that's the point's own, and the
-- way to it from the screen's middle (a pinned mark's arrow).
function Markers.project(
	cam: Camera,
	at: Vector3,
	left: number,
	top: number,
	right: number,
	bottom: number,
	strict: boolean?
): (Vector2, boolean, Vector2)
	local view = cam.ViewportSize
	-- (Through the lens this frame is drawn from: the cinematic view's is not the camera's own.)
	local p, onScreen = CineView.toViewport(cam, at)
	local centre = view / 2
	local dir = Vector2.new(p.X, p.Y) - centre
	if onScreen and p.Z > 0 then
		local inMargin = strict and (p.X < left or p.X > view.X - right or p.Y < top or p.Y > view.Y - bottom)
		if not inMargin then
			return Vector2.new(p.X, p.Y), true, if dir.Magnitude > 1e-3 then dir.Unit else Vector2.new(0, 1)
		end
	end
	if p.Z < 0 then
		dir = -dir
	end
	if dir.Magnitude < 1e-3 then
		dir = Vector2.new(0, 1)
	end
	local halfX = centre.X - (if dir.X > 0 then right else left)
	local halfY = centre.Y - (if dir.Y > 0 then bottom else top)
	local k = math.min(halfX / math.max(math.abs(dir.X), 1e-3), halfY / math.max(math.abs(dir.Y), 1e-3))
	return centre + dir * k, false, dir.Unit
end

function Markers.init()
	local player = Players.LocalPlayer
	local gs = Net.gameState()
	local gui = Theme.screen("Markers", 2)
	local dots: { Dot } = {}

	local function dot(): Dot
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(SIZE, SIZE)
		f.BackgroundColor3 = COLOR
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = f
		-- A soft halo, so it reads as a glimmer rather than a UI pip.
		local halo = Instance.new("UIStroke")
		halo.Color = COLOR
		halo.Thickness = 2
		halo.Transparency = 1
		halo.Parent = f
		f.Parent = gui
		return { frame = f, value = nil }
	end

	local function where(v: ValueBase?): Vector3?
		if not v or not v.Parent then
			return nil
		end
		if v:IsA("Vector3Value") then
			return v.Value
		elseif v:IsA("ObjectValue") then
			local part = v.Value
			if part and part:IsA("BasePart") and part:IsDescendantOf(workspace) then
				-- (Config.TruckMark: on a job the crew's truck has a mark of its own, client
				-- Career/Crew, and not this dot under it.)
				if Config.TruckMark and part:FindFirstAncestor("CareerTruck") then
					return nil
				end
				return part.Position
			end
		end
		return nil
	end

	RunService.RenderStepped:Connect(function()
		local folder = gs:FindFirstChild("Markers")
		local list = if folder then folder:GetChildren() else {}
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local active = gs:GetAttribute("Phase") == "Playing"
			and player:GetAttribute("Status") == "Alive"
			and root ~= nil
			and not Cutscene.active()
		local cam = workspace.CurrentCamera
		local breathe = 0.06 * math.sin(os.clock() * 1.6)
		for i = 1, math.max(#list, #dots) do
			local d = dots[i]
			local v = list[i] :: ValueBase?
			if v and not d then
				d = dot()
				dots[i] = d
			end
			if not d then
				continue
			end
			local at = if active then where(v) else nil
			if not at or not root then
				d.frame.Visible = false
				continue
			end
			local dist = (at - root.Position).Magnitude
			local close = 1 - math.clamp((dist - NEAR) / (FADE_IN - NEAR), 0, 1) -- 0 far .. 1 right there
			-- (Off screen: pinned to the edge in the direction of the target.)
			local pos, onScreen = Markers.project(cam, at, EDGE, EDGE, EDGE, EDGE)
			local base = if onScreen then SHOWN else OFFSCREEN
			local t = base + NEAR_DIM * close
			local size = SIZE + (NEAR_SIZE - SIZE) * close
			d.frame.Size = UDim2.fromOffset(size, size)
			d.frame.Position = UDim2.fromOffset(pos.X, pos.Y)
			d.frame.BackgroundTransparency = math.clamp(t + breathe, 0, 1)
			local halo = d.frame:FindFirstChildOfClass("UIStroke")
			if halo then
				halo.Transparency = math.clamp(0.55 + 0.45 * t + breathe, 0, 1)
			end
			d.frame.Visible = true
		end
	end)
end

return Markers
