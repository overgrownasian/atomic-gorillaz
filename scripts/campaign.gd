extends RefCounted

const STAGES := [
	{"name": "REACTOR ROW", "subtitle": "Wake the sleeping city", "color": "b9f273", "art": "reactor", "boss": "COBALT WARDEN", "reward": "SPLIT SHOT", "weapon": "SPLIT", "brief": "Cross the cooling towers. Free the Warden from the Crown signal.", "quote": "A city is more than the sum of its reactors."},
	{"name": "FALLOUT FLATS", "subtitle": "No gorilla left behind", "color": "ffb475", "art": "flats", "boss": "DUST COLOSSUS", "reward": "QUAKE PULSE", "weapon": "QUAKE", "brief": "Ride the ruined rooftops. Break the Colossus's control collar.", "quote": "Big hands. Small friend. Same team."},
	{"name": "CRYO HARBOR", "subtitle": "A spark beneath the ice", "color": "74ddff", "art": "port", "boss": "FROST FANG", "reward": "FROST LANCE", "weapon": "FROST", "brief": "Jump the frozen docks. Catch the gaps in Frost Fang's volleys.", "quote": "Even a frozen heart remembers its rhythm."},
	{"name": "GAMMA CITY", "subtitle": "Unchain the skyline", "color": "ff78bb", "art": "city", "boss": "THE CROWN", "reward": "CITY LIBERATED", "weapon": "CROWN", "brief": "Reach the Crown spire. Bring your sister Nova home.", "quote": "We were never meant to carry the city alone."}
]

const INTRO := [
	["SYSTEM", "YEAR 20XX. The reactors gave the gorillas power. The Crown gave that power a price.", "city"],
	["NOVA", "Zed! The Crown is rewriting the district guardians. I'm inside the spire, but the doors just...", "pink"],
	["SYSTEM", "CONNECTION LOST. New quest: bring your sister home.", "city"],
	["ZED", "Four districts. One very bad idea. Sounds like our kind of night.", "cyan"],
	["NIB", "Hey! Down here! Tiny maintenance drone. Big emergency. Could you open this cage?", "nib"],
	["ZED", "Hang on, little bolt. Nobody gets left in a box.", "cyan"],
	["NIB", "Then take me with you! Your dash can catch enemy shots. Hold FIRE and spend that energy on an Overcharge blast!", "nib"],
	["ZED", "Catch lightning. Punch a hole in tomorrow. Let's go.", "cyan"]
]

const BRIEFINGS := [
	[["NIB", "Reactor Row! The Warden's armor is sealed until it fires. Dash through the bolts, then hit it while it cools.", "nib"], ["ZED", "Borrow its thunder. Return with interest.", "cyan"]],
	[["NOVA", "Zed... if you hear this, the Flats evacuation lifts are still alive. Please get them moving.", "pink"], ["NIB", "The Colossus guards the switches. That Split Shot you earned should help us clear the road.", "nib"], ["ZED", "Coming, Nova. Just taking the scenic disaster.", "cyan"]],
	[["NIB", "Cryo Harbor. Frost Fang is freezing the city's backup water. Watch for the fan of ice shots!", "nib"], ["ZED", "I miss when our biggest problem was warm banana soda.", "cyan"], ["NOVA", "I can still hear you, you know. Save me one.", "pink"]],
	[["NOVA", "The Crown isn't a king. It's a ranking system. It thinks the strongest gorilla should carry everyone else's reactor load.", "pink"], ["NIB", "That would burn you out. Zed, its shield cables are too narrow for your fists...", "nib"], ["ZED", "Good thing I brought a small friend.", "cyan"]]
]

const BOSS_INTROS := [
	[["WARDEN", "UNRANKED LIFEFORM. RETURN YOUR BORROWED ENERGY.", "enemy"], ["ZED", "Sure. All at once?", "cyan"]],
	[["COLOSSUS", "LOAD EXCEEDS CAPACITY. REMOVE THE WEAK.", "enemy"], ["NIB", "Funny. The weak one just opened your cooling vents.", "nib"]],
	[["FROST FANG", "PRESERVE THE CITY. FREEZE ALL MOTION.", "enemy"], ["ZED", "Not much of a city without a little dancing.", "cyan"]],
	[["THE CROWN", "RANK ONE MAY ASCEND. ALL OTHERS WILL BE DISCONNECTED.", "enemy"], ["NOVA", "Zed, don't take its place. Break the ladder.", "pink"], ["NIB", "Remember that cage? My turn. Shield cables disconnected!", "nib"], ["ZED", "New party rule. Everybody gets home.", "cyan"]]
]

const ENDING := [
	["SYSTEM", "CROWN SIGNAL: OFFLINE. District guardians: free. Quest complete.", "city"],
	["NOVA", "You could have taken the whole reactor network. Highest rank in the city.", "pink"],
	["ZED", "And miss you telling me what a terrible idea that was?", "cyan"],
	["NIB", "I divided the load between every district. Nobody gets a crown. Everybody gets a light.", "nib"],
	["SYSTEM", "PARTY UPGRADE: SHARED CIRCUIT. When one of us shines, we all level up.", "city"],
	["NOVA", "Come on, hero. You owe me a banana soda.", "pink"],
	["ZED", "Make it three.", "cyan"]
]
