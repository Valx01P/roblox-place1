-- ModuleScript → ReplicatedStorage.Shared.BrawlClones
-- The town brawl's clone ring: its switch, its numbers and its hotbar square (server
-- Nights/Career/Clones keeps who wears it and fires the clones' shots; client Nights/Career/Clones
-- builds the two bodies and moves them). A town brawl only: the square is a fighter's while a brawl
-- is on, lent by the server part each tick and gone the moment the brawl is over. Nothing here is
-- gear, nothing is bought, nothing is saved.
--   • Its square (a switch: UI/Hotbar.addSwitch, as a ride's): on, and two clones of you stand out
--     to your sides, a little ahead (C.offset: where, off your body, the same sum on the server and
--     on every client); the square again and they're gone. Your hands stay free.
--   • They keep that place wherever you are: on your feet, in the air, on a pack, a broom or a
--     carpet at its fastest, through a wall. They are nothing solid: nobody walks into one, no
--     round stops at one, and they can't be hurt. They are bodies only on the clients (a copy of
--     yours, what you hold and what you ride, posed as you are every frame, in one colour's sheen).
--   • What you fire or throw, each fires or throws from where it stands, at the same moment, for
--     real: the server's own shot, its own damage, and whoever falls to it fell to you. A clone's
--     shot goes to the thing you hit when you hit something, and beside yours when you hit nothing.
--     Share is how much of a shot's damage a clone's does (1: all of it).
--   • They're away while you're down or in a seat (C.out) and back when you're up; off with the
--     square, or when the brawl ends.

local Career = require(script.Parent.Nights.Career)
local Config = require(script.Parent.Config)
require(script.Parent.BrawlRides) -- (its squares are in the bar first: the ring's goes after them)

-- 2026-12-17, the owner: "another cool thing would be a clone ring, that makes 2 clones of you
-- that follow you in midair or wherever, and they copy your moves, gun shots, and whatever else,
-- its an equippable ring, only in brawl mode, that way players can spam even more attacks in the
-- sky haha". false: no ring: no square on a brawl's hotbar, no clones, and every shot, throw and
-- swing is one, as it was (the server and client parts do nothing, and nothing else reads this).
local BRAWL_CLONES = true

local C = {
	On = BRAWL_CLONES and Career.Brawl ~= nil,
	Item = "BrawlCloneRing", -- its hotbar square
	Have = "BrawlCloneRing", -- player attribute: the square's yours (a fighter, a brawl on)
	Attr = "BrawlClones", -- player attribute: true while you wear it (the server's)
	Denied = "BrawlClonesDenied", -- ...a count of the presses refused (the square's blink)
	Event = "BrawlClone", -- Net.Event: whose clone the shots that follow are (the server's)
	Group = "BrawlClone", -- the collision group a clone's parts are in: it meets nothing
	Count = 2, -- clones a wearer has
	Side = 7, -- studs out to your side a clone stands...
	Ahead = 6, -- ...and ahead of you (so it's in the edge of your own view, first person)
	-- The share of a shot's damage a clone's does: 1 is all of it (three of you, three times the
	-- damage); 0.5 and a clone's round, blast, flame or swing takes half what yours does.
	Share = 1,
	-- A clone turns its shot to what yours struck when that's this many studs or more from the
	-- clone and no more than Turn degrees off your own line (so not something beside or behind
	-- it: a wall you're stood against); else it fires beside yours.
	Converge = 4,
	Turn = 60,
	Loud = 0.55, -- a clone's gunshot, of the gun's own loudness
	Tint = Color3.fromRGB(96, 226, 255), -- the one colour a clone's lit in
}

-- The server's side of a shot (server Career/Clones sets `server` to itself as it starts; unset,
-- with the switch off or on a client, each of these does nothing and changes nothing). They're
-- here so that the few places a shot is taken, flown or landed can ask in one line.
C.server = nil :: any

-- Something of `player`'s has just been fired or thrown from `from` along `look`: each clone of
-- theirs that's out does `fire(from, look)` again from its own place. `what`: the gun's row or
-- the weapon's name. opts.lob: lobbed or thrown (turned level to what the wearer's look struck,
-- its rise kept).
function C.again(
	player: Player,
	what: any,
	from: Vector3,
	look: Vector3,
	fire: (Vector3, Vector3) -> (),
	opts: { [string]: any }?
)
	local s = C.server
	if s then
		s.again(player, what, from, look, fire, opts)
	end
end

-- server/Gun.use: gun `gun` has just been fired (the click checked) and `fire(from, look)` is that
-- shot again from somewhere else.
function C.gun(player: Player, gun: any, from: Vector3, look: Vector3, fire: (Vector3, Vector3) -> ())
	local s = C.server
	if s then
		s.gun(player, gun, from, look, fire)
	end
end

-- Career/Brawl's melee: a swing of `weapon` from `root` along `look`, `range` studs.
function C.swing(player: Player, weapon: string, root: BasePart, look: Vector3, range: number)
	local s = C.server
	if s then
		s.swing(player, weapon, root, look, range)
	end
end

-- Career/Brawl's `hurt`: `amount` as it lands on `victim`. A clone's shot: its Share of it.
function C.scaled(amount: number, victim: any, weapon: string?): number
	local s = C.server
	return if s then s.scaled(amount, victim, weapon) else amount
end

-- Who a shot of `player`'s is fired as: a word of the clone's own when a clone of theirs is
-- firing it, else `player` (Career/BrawlGuns: whose count a shot is on, who it's drawn from).
function C.as(player: Player): any
	local s = C.server
	return if s then s.as(player) else player
end

-- What lands later than it was fired (a shell, a grenade's fuse). `bound(fn)`: `fn`, to be called
-- then, as the clone's that's firing now (`fn` itself when none is). `mark(record)` and
-- `run(record, fn, ...)`: the same for something in the air that's kept as a table: marked as
-- it's launched, and `fn(...)` run as the clone's that launched it when it lands.
function C.bound<T>(fn: T): T
	local s = C.server
	return if s then s.bound(fn) else fn
end

function C.mark(record: any)
	local s = C.server
	if s then
		s.mark(record)
	end
end

function C.run(record: any, fn: (...any) -> ...any, ...: any): ...any
	local s = C.server
	if s then
		return s.run(record, fn, ...)
	end
	return fn(...)
end

-- A client's side of a shot (client Career/Clones sets `drawn`; unset, with the switch off or on
-- the server, nothing). While the clients are drawing a clone's shot, the modules that draw a
-- shot from its shooter (client/Gun, client/Flame, client Career/Arms) ask:
--   firing(shooter)  is the shot being drawn now one of `shooter`'s clones'? (nil: anybody's)
--   held(shooter)    that clone's body, to look in where the shooter's character would be looked
--                    in: what the wearer holds is in it under the same names ("Held<Id>", its
--                    Muzzle). Nil when it isn't one, or the body isn't on show here.
--   loud(gun)        how loud its gunshot is: Loud of the gun's own, and nothing for a gun that
--                    fires many times a second (the wearer's own roar is the one that's heard).
C.drawn = nil :: ((shooter: any) -> (boolean, Model?))?

function C.firing(shooter: any): boolean
	local f = C.drawn
	if not f then
		return false
	end
	return (f(shooter))
end

function C.held(shooter: any): Model?
	local f = C.drawn
	if not f then
		return nil
	end
	local _, body = f(shooter)
	return body
end

function C.loud(gun: any): number
	if not C.firing(nil) then
		return 1
	end
	return if gun and gun.SpinUp then 0 else C.Loud
end

-- A shot's drawing put off to later in the frame (client/Gun's Gun.late, OWN_SHOT_ORIGIN: your own
-- shots wait for the frame's render step): `later(fn)` is `fn` to be run then as whoever's shot
-- is being drawn NOW, a clone's or nobody's, whatever the server has said since. Without it a
-- wearer's own client drew its clones' shots as the wearer's own, from the wearer's gun, since
-- the word that the clones were done had come in before the frame's render step. (Client
-- Career/Clones sets `wrap`; unset, `fn` itself.)
C.wrap = nil :: ((fn: () -> ()) -> () -> ())?

function C.later(fn: () -> ()): () -> ()
	local f = C.wrap
	return if f then f(fn) else fn
end

-- Whether `player` wears the ring.
function C.worn(player: Instance): boolean
	return C.On and player:GetAttribute(C.Attr) == true
end

-- Whether `player`'s clones are out: the ring's on and they're a fighter on their feet or in the
-- air, not fallen and in no seat. (Read the same on the server, for a shot, and on every client,
-- for the bodies: attributes and the body's own, nothing else.)
function C.out(player: Player): boolean
	if not C.worn(player) or Career.Brawl == nil or player:GetAttribute(Career.Brawl.Attr) ~= true then
		return false
	elseif player:GetAttribute("BrawlBackAt") ~= nil or player:GetAttribute("Status") ~= "Alive" then
		return false
	elseif
		player:GetAttribute("FreeCarSeat")
		or player:GetAttribute("Riding")
		or player:GetAttribute("ChopperSeat")
	then
		return false
	end
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0 and h.SeatPart == nil
end

-- Where clone `i` (1 to Count) stands off a body at `cf` (its root): a step in the world, level
-- whatever the body's tipped to, the odd ones to its left and the even to its right.
function C.offset(cf: CFrame, i: number): Vector3
	local _, yaw = cf:ToOrientation()
	local s, c = math.sin(yaw), math.cos(yaw)
	local side = (if i % 2 == 1 then -1 else 1) * C.Side * math.ceil(i / 2)
	return Vector3.new(c * side - s * C.Ahead, 0, -s * side - c * C.Ahead)
end

-- The square: a switch, after the rides' (or the packs', or the scooter's, or last).
if C.On then
	local at = 0
	for i, id in Config.ItemOrder do
		local info = Config.Items[id]
		if id == "CareerScooter" or (info and info.Toggle and info.Only == "Career") then
			at = i
		end
	end
	if at == 0 then
		at = #Config.ItemOrder
	end
	Config.Items[C.Item] = {
		Icon = "💍",
		Name = "CLONE RING",
		OnName = "CLONES OUT",
		Hint = "Its square: on, off · 2 clones fire what you fire",
		Attr = C.Have,
		Only = "Career",
		Toggle = true,
	}
	if not table.find(Config.ItemOrder, C.Item) then
		table.insert(Config.ItemOrder, at + 1, C.Item)
	end
end

return C
