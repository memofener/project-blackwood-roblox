--[[
	Constants
	Names shared between server and client: CollectionService tags, attribute names and
	well-known instance names. Using these constants instead of string literals keeps both
	sides in sync and makes renames safe.
]]

local Constants = {}

Constants.Tags = {
	Interactable = "Interactable", -- server creates a ProximityPrompt for these
	NightLight = "NightLight", -- Light objects the client enables only at night
	NightLamp = "NightLamp", -- BaseParts that glow (Neon) at night
	FlickerLight = "FlickerLight", -- Light objects that flicker (client-side visual)
	BlinkLight = "BlinkLight", -- Light/part pairs that blink (traffic signal)
	SwitchLight = "SwitchLight", -- Lights controlled by a LightSwitch interactable
	NPC = "NPC", -- NPC models (client draws name tags)
	StoryProp = "StoryProp", -- world props the story script controls (attribute PropId)
	Enemy = "Enemy", -- enemy models (client draws health bars and alert icons)
	Vehicle = "Vehicle", -- drivable vehicle models (Phase 8a, VehicleService)
	SecurityCamera = "SecurityCamera", -- Blackwood Research cameras (Phase 8a)
	TrafficCar = "TrafficCar", -- cars driving round town (Phase 8b, TrafficService)
	Pedestrian = "Pedestrian", -- townspeople walking the sidewalks (Phase 8b, PedestrianService)
}

Constants.Attributes = {
	-- Player (replicated to every client so party UI works even when characters stream out)
	Stamina = "Stamina",
	MaxStamina = "MaxStamina",
	Exhausted = "Exhausted",
	MovementState = "MovementState",
	FlashlightBattery = "FlashlightBattery",
	Health = "Health",
	MaxHealth = "MaxHealth",
	Alive = "Alive",
	Zone = "Zone",
	InGame = "InGame", -- has entered the game world (false while in the main menu)
	Ready = "Ready", -- lobby ready flag
	Downed = "Downed", -- on the ground, waiting for a teammate (Phase 5)
	BleedOutEndsAt = "BleedOutEndsAt", -- server time when a downed player dies
	RespawnAt = "RespawnAt", -- server time of the next respawn while dead
	InventoryPrefix = "Inv_", -- Inv_<itemId> = count in the player's own inventory (Phase 6)
	EquippedItem = "EquippedItem", -- item id of the equipped weapon, nil = bare hands
	DataLoaded = "DataLoaded", -- the player's saved data is loaded (Phase 7, DataService)

	-- Character
	FlashlightOn = "FlashlightOn",
	LookVector = "LookVector",
	SpeedMultiplier = "SpeedMultiplier", -- combat and item use slow down; 1 = normal
	UsingItem = "UsingItem", -- item id while an item is being used (bandaging), else nil
	UseStartedAt = "UseStartedAt", -- server time the use started
	UseEndsAt = "UseEndsAt", -- server time the use completes

	-- Combat (player characters AND enemy models; clients animate from these)
	CombatAction = "CombatAction", -- "Light" | "Heavy" | "Dodge" | "Attack" | "Stagger" | ""
	CombatActionAt = "CombatActionAt", -- server time the action started
	Blocking = "Blocking",

	-- Enemies (model attributes; Health/MaxHealth are shared with players above)
	EnemyType = "EnemyType", -- key in Data/Enemies
	AIState = "AIState", -- EnemyBrain state name
	Awareness = "Awareness", -- 0..1, rounded to tenths (stealth feedback on the client)

	-- Workspace (world / environment state)
	WorldReady = "WorldReady",
	ClockTime = "ClockTime",
	ClockStamp = "ClockStamp",
	ClockScale = "ClockScale",
	Weather = "Weather",
	LightningPosition = "LightningPosition", -- Vector3 of the latest strike (Phase 8)
	LightningAt = "LightningAt", -- server time of the latest strike
	SignalInterference = "SignalInterference", -- 0..1 while the ECHO signal is active

	-- Vehicles (model attributes, Phase 8a)
	VehicleType = "VehicleType", -- key in Config/Vehicles Types
	VehicleId = "VehicleId",
	SeatIndex = "SeatIndex", -- on each seat: 1 = the driver's VehicleSeat
	ExitOffset = "ExitOffset", -- on each seat: where its passenger gets out (vehicle space)
	Headlights = "Headlights", -- true while the headlights are on

	-- Security cameras (model attributes, Phase 8a)
	CameraState = "CameraState", -- "Off" | "Scan" | "Suspicious" | "Alarm"
	CameraYaw = "CameraYaw", -- base yaw in degrees (the sweep is computed from the server time)
	CameraSweep = "CameraSweep", -- sweep width in degrees
	CameraPeriod = "CameraPeriod", -- seconds for one sweep back and forth
	CameraPhase = "CameraPhase", -- 0..1 offset so neighbouring cameras do not move in step
	CameraPitch = "CameraPitch", -- degrees, negative looks down

	-- Town life (model attributes, Phase 8b)
	TrafficRoute = "TrafficRoute", -- Data/TrafficRoutes id the car drives on
	TrafficPlan = "TrafficPlan", -- encoded motion plan (TrafficMath.EncodePlan)
	BarkKey = "BarkKey", -- localization key of what a pedestrian just said
	BarkAt = "BarkAt", -- server time when it was said

	-- Interactables
	InteractionType = "InteractionType",
	ActionText = "ActionText",
	ObjectText = "ObjectText",
	HoldDuration = "HoldDuration",
	Locked = "Locked",
	LockedMessage = "LockedMessage",
	Open = "Open",
	DocumentId = "DocumentId",
	PickupId = "PickupId",
	PickupAmount = "PickupAmount",
	LightGroup = "LightGroup",
	LightOn = "LightOn",
	BaseBrightness = "BaseBrightness",
	BlinkPeriod = "BlinkPeriod", -- optional per-instance override for BlinkLight
	Baked = "Baked",
	ItemId = "ItemId", -- StoryItem interactables
	DoorId = "DoorId", -- doors that quests listen to (event DoorOpened)
	KeyItem = "KeyItem", -- item id that opens a locked door (e.g. "crowbar")
	DropExpiresAt = "DropExpiresAt", -- server time a dropped item disappears
	PropId = "PropId", -- StoryProp tag
	-- StoryTrigger interactables (Phase 9a): the prompt shows only while TriggerActive is
	-- true; using it starts the party conversation DialogueId, or else reports the quest
	-- event "Story" with TriggerId
	TriggerId = "TriggerId",
	TriggerActive = "TriggerActive",

	-- NPCs
	NPCId = "NPCId",
	NameKey = "NameKey", -- localization key of the name currently shown
	DialogueId = "DialogueId", -- conversation started by the Talk prompt (nil = cannot talk)

	-- Client-local (set and read only on the client, never replicated)
	ClientLoaded = "ClientLoaded", -- LocalPlayer: the loading screen has finished

	-- Session state (on ReplicatedStorage.SessionState)
	HostUserId = "HostUserId",
	Phase = "Phase", -- Constants.Phases
	StartCountdownEndsAt = "StartCountdownEndsAt", -- server time of the lobby auto-start
	SaveStore = "SaveStore", -- "Mock" | "DataStore" | "Unavailable" (Phase 7)
	HostCheckpoint = "HostCheckpoint", -- the host's saved checkpoint id: "Continue" starts there
	Checkpoint = "Checkpoint", -- the checkpoint this session started from or reached last
	CutsceneId = "CutsceneId",
	CutsceneStartedAt = "CutsceneStartedAt", -- server time (workspace:GetServerTimeNow)
	CutsceneSkipVotes = "CutsceneSkipVotes",
	CutsceneSkipNeeded = "CutsceneSkipNeeded",
	QuestId = "QuestId",
	QuestStep = "QuestStep", -- 1-based index into Data/Quests[QuestId].Steps
	QuestProgress = "QuestProgress", -- requirements met in the current step
	QuestTotal = "QuestTotal", -- requirements in the current step (0 = none / scripted)
	FlagPrefix = "Flag_",
	CounterPrefix = "Counter_",
	-- side quests, one set per quest id (Phase 6): Side_<id> = current step index,
	-- SideProgress_<id> / SideTotal_<id> as for the main quest, SideDone_<id> = true
	SideQuestPrefix = "Side_",
	SideProgressPrefix = "SideProgress_",
	SideTotalPrefix = "SideTotal_",
	SideDonePrefix = "SideDone_",
}

-- Session phases (SessionState.Phase).
Constants.Phases = {
	Lobby = "Lobby", -- main menu, waiting for the host to start
	Intro = "Intro", -- the opening cinematic is playing
	Playing = "Playing",
}

Constants.MovementStates = {
	Walk = "Walk",
	Sprint = "Sprint",
	Crouch = "Crouch",
	Downed = "Downed", -- crawling; set by the server only, never requested by clients
}

Constants.Names = {
	Remotes = "Remotes",
	SessionState = "SessionState",
	Drops = "Drops", -- Workspace folder for items players dropped
	World = "World",
	FlashlightAttachment = "FlashlightAttachment",
	FlashlightLight = "Flashlight",
	NPCs = "NPCs",
	CutsceneFocus = "CutsceneFocus",
	Enemies = "Enemies",
	Vehicles = "Vehicles", -- Workspace folder of the drivable vehicles (Phase 8a)
	Traffic = "Traffic", -- Workspace folder of the traffic cars (Phase 8b)
	Pedestrians = "Pedestrians", -- Workspace folder of the pedestrians (Phase 8b)
}

return Constants
