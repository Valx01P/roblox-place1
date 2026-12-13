-- ModuleScript → Server.Nights.Night1.Story
-- What happened at Willow Creek, told in the notes you find. Each note is a title + body; the
-- client shows it on a sheet of paper (client/Nights/Night1, event "N1Note"). A few are
-- dynamic (the gate notice names this round's two places the bolt cutters might be).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Story = {}

-- Landmark ids → how people out here talk about them.
Story.PLACE = {
	Shed = "old tool shed",
	Campsite = "campsite",
	Bus = "bus yard",
	Well = "well",
	Graveyard = "graveyard",
	Playground = "old playground",
	Tower = "fire tower",
	Blind = "hunting blind",
}

local NOTES: { [string]: { title: string, body: string, kind: string? } } = {
	gate = {
		title = "NOTICE · Willow Creek School District",
		kind = "notice",
		body = 'THIS SCHOOL IS CLOSED BY ORDER OF THE COUNTY.\nNo entry. Keys are held by the groundskeeper, H. Pike (cabin, east woods, past the old tool shed).\n\nPinned underneath, in pencil:\n"Harold, your bolt cutters are NOT in the shed. I left them at the %s, or maybe the %s. Don\'t go in there after dark. - R."',
	},
	glovebox = {
		title = "Road map",
		body = 'Your road map, the route traced in red pen. In the margin, in your handwriting: "Shortcut through Willow Creek. Saves 20 min."\n\nUnderneath, in thick wax crayon that wasn\'t there this morning:\nSTAY AND PLAY',
	},
	gazette = {
		title = "Willow Creek Gazette · June 14, 1987",
		kind = "news",
		body = "CLASS VANISHES FROM END-OF-YEAR PARTY\n\nTwelve children from Miss Eleanor Avery's class 2B, and Miss Avery herself, have not been seen since Friday's party in the school gym.\n\nParents arriving at 4 p.m. found the gym empty, the cake uncut, every chair still in its circle.\n\nThe class's substitute that week, a very tall man the district never hired, has not been identified. The school will remain closed.",
	},
	camper = {
		title = "A damp notebook page",
		body = "Day 3. Kids whispering again last night, out past the creek. Rachel says it's an owl.\n\nOwls don't count. These counted, slowly, to twenty, like hide and seek.\n\nThen it went quiet, and something small circled the tent until dawn.\n\nWe're leaving. If you find this, don't stay.",
	},
	ranger = {
		title = "Ranger's log · Willow Creek Tower",
		body = "Sep 2. Lights in the old school again. It's had no power since '87.\n\nSep 9. Footprints in the ash by Pike's cabin. Small. Barefoot. Dozens.\n\nSep 16. Pike says he hid the boiler room key in his maintenance shed so nobody can get the power back on. His own keys are 'safe in the cellar where they can't get them.' Who is they, Harold?\n\nSep 23. Someone climbed my ladder last night. Little wet handprints all the way up. I'm asking for a transfer.",
	},
	hunter = {
		title = "Hunting journal",
		body = "A man in the clearing by the old playground. Very tall. Shirt and tie, like a teacher, watching the school in the rain.\n\nThrough the scope, he was already looking back at me. Smiling.\n\nThe children pushing the merry-go-round behind him were pale as dough, heads too big, faces like masks with holes for eyes.\n\nThey stop moving when you shine a light on them. They don't like being looked at.",
	},
	pike = {
		title = "A letter on the hearth",
		body = "To whoever finds this,\n\nI kept the grounds at Willow Creek thirty years. I locked that school myself in '87, and hid the boiler room key in the maintenance shed so nobody turns the power back on. When the lights come on, he wakes up proper.\n\nMy keys are down in the cellar. The hatch is heavy: it takes two. I hear them whispering under the floor at night, so tonight I'm burning the place down.\n\nForgive me.\n- H. Pike",
	},
	coach = {
		title = "A photo, taped inside the lid",
		body = "WILLOW CREEK WILDCATS · Field Day · June 12, 1987. Coach Rourke kneels at the front with his whistle, the children behind him.\n\nPast the bleachers, out of focus, a very tall man in a shirt and tie watches them. Nobody on staff was that tall.\n\nOn the back, in the coach's blocky capitals: I SAW HIM AT THE PARTY. NOBODY BELIEVES ME. THE SPARE FUSE STAYS LOCKED UP WHERE HE CAN'T GET IT.\n\nUnder that, in wax crayon: WE CAN",
	},
	plaque = {
		title = "Memorial plaque",
		kind = "plaque",
		body = "IN MEMORY OF CLASS 2B\nand their teacher, Miss Eleanor Avery,\nwho went out to play on June 12, 1987\nand did not come home.\n\nTHEY ARE NEVER FAR AWAY",
	},
	shrine = {
		title = "A paper plate, nailed to the sign",
		kind = "crayon",
		body = "WE MISS YOU\nCOME HOME\n\nTommy  Sarah  Lucas  Ben  Maya  Josie\nNoah  Lily  Sam  Ava  Owen  Rosie\n\nOn the back, in a smaller, shakier crayon:\nWE ARE HOME. COME PLAY WITH US.",
	},
	drawing_park = {
		title = "A crayon drawing, taped to the sign",
		kind = "crayon",
		body = "A very tall man in a tie, holding hands with a long line of children.\n\nOUR NEW TEACHER KEEPS US AFTER SCHOOL\n\nUnderneath, scribbled out and written again harder:\nHE NEVER LETS US GO HOME",
	},
	janitor = {
		title = "Maintenance log · H. Pike",
		body = "Boiler room key stays on the board. DO NOT give it to anyone.\n\nFuses in the generator bring the lights back. If the lights come back, so does HE.\n\nNote: the choke sticks. Takes two: one holds the CHOKE, one pulls the CORD. Pulling without the choke floods it, and it's LOUD.",
	},
	memo = {
		title = "Memo · Principal R. Hale",
		kind = "memo",
		body = "TO: All staff\nRE: Substitute, 2B\n\nI did NOT hire a substitute for Miss Avery's class. He is not on any list. Whoever let that man into 2B, see me.\n\nAlso: the boiler room stays LOCKED. Mr. Pike has the only key.",
	},
	diary1 = {
		title = "Miss Avery's diary · May 30",
		body = "The children keep talking about a 'new teacher' who plays with them at recess. Very tall, always smiling. Nobody else ever sees him.\n\nTommy drew him again today: in our classroom, standing behind my desk.",
	},
	diary2 = {
		title = "Miss Avery's diary · June 8",
		body = 'Sarah asked if their new teacher could come to the end-of-year party. I said of course, as a joke.\n\nShe said, "Good. He already said yes."\n\nThere was a balloon tied to my car this morning. Red. Nobody will say who left it.',
	},
	diary3 = {
		title = "Miss Avery's diary · June 12",
		body = "2 p.m. He came to the party. I never invited him. The children are so happy.\n\nHe wants to play a game. We all close our eyes and count to twenty, and when we open them we never have to go home.\n\nI'm writing this down so somebody kn",
	},
	drawing_friend = {
		title = '"MY NEW TEACHER" by Tommy, 2B',
		kind = "crayon",
		body = "A very tall man in a shirt and tie, holding a red balloon. Twelve stick children dance around him, smiling.\n\nIn the corner, a small frowning lady with glasses: MISS AVERY.\n\nEveryone has the same face: a big round white head, two empty holes for eyes. Underneath: SO WE ALL MATCH",
	},
	detention = {
		title = "Detention slip",
		kind = "memo",
		body = 'Student: Tommy (2B)\nReason: Kept saying "he\'s behind you" during the spelling test and would not stop laughing. Upset the other children.\n\nSigned, E. Avery',
	},
	lunchnote = {
		title = "Note in a lunchbox",
		body = "Have a GREAT last day sweetheart!\nLove, Mom\n\nP.S. Be home by 4!",
	},
}

local hints = { "campsite", "well" }

-- This round's two places for the cutters (named on the gate notice).
function Story.setCutterHint(a: string, b: string)
	hints = { Story.PLACE[a] or a, Story.PLACE[b] or b }
end

function Story.text(id: string): (string, string, string?)
	local n = NOTES[id]
	if not n then
		return "A scrap of paper", "The writing has run in the damp.", nil
	end
	if id == "gate" then
		return n.title, string.format(n.body, string.upper(hints[1]), string.upper(hints[2])), n.kind
	end
	return n.title, n.body, n.kind
end

function Story.title(id: string): string
	return (NOTES[id] and NOTES[id].title) or "Note"
end

function Story.show(player: Player, id: string)
	local title, body, kind = Story.text(id)
	Net.Event:FireClient(player, "N1Note", title, body, kind)
end

-- One-line finds for empty-ish containers (Search `text` loot).
Story.FLAVOUR = {
	"A party hat, crushed flat.",
	"A juice box, still full. Best before June 1987.",
	"Crayons, all worn down except the red.",
	"A class photo. Every face scratched out but one: a very tall man, smiling.",
	"A child's party mask: fat white face, empty eye holes. It's still warm.",
	"A note in crayon: DON'T TURN THE LIGHTS ON",
	"A yo-yo with the string cut.",
	"Somebody's milk teeth, in an envelope.",
	'A party invitation: "You\'re invited! Gym, 2 p.m. Bring a friend!"',
	"A whistle. You decide not to blow it.",
}

return Story
