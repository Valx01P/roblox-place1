-- A test window makes no sound. (The owner, 2026-12-17: "ensure while you test the audio on roblox
-- is 0, so i can hear my meetings without that noise" and "mute all future test windows as well".)
--
-- qa.sh builds this into every test window's place as a LocalScript in ReplicatedFirst, so each
-- playtest in that window starts silent however it was started. It is not part of the game: the
-- tree's own project file never names it. It can also be run on a window that is already playing:
--   STUDIO_ID=<id> python3 tools/studio/studio.py lua Client tools/studio/QaMute.client.luau
-- which answers with what it did; running it twice is harmless.
--
-- How: every Sound on this client plays into a SoundGroup whose volume is 0 (the game uses no
-- SoundGroups of its own), and every source of the wired audio (the townspeople's and the
-- monster's speech, client/Audio's AudioTextToSpeech) is held at volume 0, as each is made.
-- Nothing is saved and no Studio setting is touched: a Studio setting is saved for every window on
-- the machine, the owner's included. QA_SOUND=1 in qa.sh's environment leaves this out.

local SoundService = game:GetService("SoundService")

local MARK = "QaMute" -- the group's name, and its attribute once this client's services are watched
local SERVICES =
	{ "Workspace", "SoundService", "ReplicatedStorage", "ReplicatedFirst", "Lighting", "Players", "CoreGui" }

local group = SoundService:FindFirstChild(MARK) :: SoundGroup?
if not group then
	local g = Instance.new("SoundGroup")
	g.Name = MARK
	g.Parent = SoundService
	group = g
end
(group :: SoundGroup).Volume = 0

local sounds, voices = 0, 0
-- (The mark is on the group, which is this client's own: one put on SoundService from
-- ReplicatedFirst is wiped when the server's copy of that service arrives.)
local watching = (group :: SoundGroup):GetAttribute(MARK) == true

local function hush(d: Instance)
	if d:IsA("Sound") then
		if d.SoundGroup ~= group then
			d.SoundGroup = group
			sounds += 1
		end
	elseif d:IsA("AudioTextToSpeech") or d:IsA("AudioPlayer") then
		local source = d :: any
		if not d:GetAttribute(MARK) then
			-- (The game sets a voice's loudness each time it speaks: back to nothing each time.)
			d:SetAttribute(MARK, true)
			d:GetPropertyChangedSignal("Volume"):Connect(function()
				if source.Volume ~= 0 then
					source.Volume = 0
				end
			end)
			voices += 1
		end
		source.Volume = 0
	end
end

local watched = 0
for _, name in SERVICES do
	-- (CoreGui, Roblox's own menu sounds, is closed to a LocalScript and open to the bridge:
	-- whichever this is, what it can reach is silenced. qa.sh runs it both ways.)
	pcall(function()
		local service = game:GetService(name)
		for _, d in service:GetDescendants() do
			pcall(hush, d)
		end
		if not watching then
			service.DescendantAdded:Connect(function(d)
				pcall(hush, d)
			end)
		end
		watched += 1
	end)
end
(group :: SoundGroup):SetAttribute(MARK, true)

local said = string.format(
	"[QaMute] sound off: %d sounds and %d voices silenced just now, %d services %s",
	sounds,
	voices,
	watched,
	if watching then "already watched" else "watched from here on"
)
print(said)
return said
