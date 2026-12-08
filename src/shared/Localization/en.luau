--[[
	English (second language)
	Mirrors de.luau key for key; tools/luau_check.py checks that both tables have the same
	keys. A key missing here would fall back to German at runtime.

	Placeholders: {name}. Content must match docs/STORY_BIBLE.md (timeline, reveal schedule).
]]

return {
	-- Actions (controls, touch buttons) -------------------------------------------------
	["action.sprint"] = "Sprint",
	["action.crouch"] = "Crouch",
	["action.flashlight"] = "Flashlight",
	["action.toggle_perspective"] = "Switch camera",
	["action.pause"] = "Pause / Settings",
	["action.interact"] = "Interact",
	["action.light_attack"] = "Light attack",
	["action.heavy_attack"] = "Heavy attack",
	["action.block"] = "Block",
	["action.dodge"] = "Dodge",
	["action.inventory"] = "Inventory",
	["action.journal"] = "Journal",
	["action.use_medical"] = "Heal",
	["key.mouse_left"] = "Left mouse button",
	["key.mouse_right"] = "Right mouse button",
	["key.mouse_middle"] = "Middle mouse button",

	-- Loading screen --------------------------------------------------------------------
	["loading.tagline"] = "Nobody just disappears.",
	["loading.world"] = "Building Blackwood…",
	["loading.session"] = "Joining the party…",
	["loading.character"] = "Loading your character…",
	["loading.menu"] = "Almost there…",
	["loading.tip.1"] = "Important clues one of you finds go into everyone's journal.",
	["loading.tip.2"] = "Your flashlight runs on batteries. Take what you find.",
	["loading.tip.3"] = "Stay together. Whoever falls behind is alone in the woods.",
	["loading.tip.4"] = "You can change the language at any time in the settings.",
	["loading.tip.5"] = "Not every door opens, but some still tell you something.",

	-- Main menu and lobby ---------------------------------------------------------------
	["menu.subtitle"] = "THE MISSING",
	["menu.start"] = "Start game",
	["menu.join"] = "Join",
	["menu.ready"] = "Ready",
	["menu.unready"] = "Not ready",
	["menu.settings"] = "Settings",
	["menu.party"] = "PARTY",
	["menu.coop_hint"] = "Co-op for 1–4 players. Everyone on this server plays together.",
	["menu.recap.title"] = "THE STORY SO FAR",
	["menu.recap.start"] = "The party has only just set out.",
	["menu.status.countdown"] = "Everyone is ready. Starting in {seconds}…",
	["menu.status.host"] = "You are the host. Start when everyone is here, or wait until all are ready.",
	["menu.status.in_progress"] = "The party is already on its way. Join whenever you like.",
	["menu.status.joining"] = "Joining…",
	["menu.status.waiting"] = "Waiting for the host, or for everyone to be ready.",
	["menu.tag.host"] = "(Host)",
	["menu.tag.you"] = "(You)",
	["menu.tag.in_game"] = "In game",
	["menu.tag.in_menu"] = "In menu",
	["menu.tag.ready"] = "Ready",
	["menu.tag.not_ready"] = "Not ready",

	-- Saves (Phase 7) ------------------------------------------------------------------
	["menu.continue"] = "Continue",
	["menu.new_game"] = "New game",
	["menu.new_game_confirm"] = "Really start over?",
	["menu.new_game_warning"] = "A new game resets your story, your items and your rewards. Settings are kept.",
	["menu.save.continue_from"] = "Continue at: {checkpoint}",
	["menu.save.host_continues"] = "The host continues at: {checkpoint}",
	["menu.save.loading"] = "Loading your save …",
	["menu.save.mock"] = "Studio test: saves only last until this test ends.",
	["menu.save.unavailable"] = "Saving is not possible right now.",
	["checkpoint.chapter1_done"] = "Chapter 1 complete – free exploration",
	["save.error.unavailable"] = "Your save could not be loaded (Roblox storage is not reachable). Nothing was overwritten – please join again in a moment.",
	["save.error.locked"] = "Your save is still in use by another server. Please try again in a few minutes.",
	["save.error.newer"] = "Your save comes from a newer version of the game. Please join a new server.",
	["save.error.corrupt"] = "Your save could not be read. It was not overwritten. Please report this to the developers.",
	["save.error.taken"] = "Another server took over your save. Please join again.",

	-- Cutscenes -------------------------------------------------------------------------
	["cinematic.skip_keyboard"] = "Hold [Space] to skip ({votes}/{needed})",
	["cinematic.skip_gamepad"] = "Hold [A] to skip ({votes}/{needed})",
	["cinematic.skip_touch"] = "Tap to skip ({votes}/{needed})",
	["cinematic.skip_waiting"] = "Waiting for the others… ({votes}/{needed})",

	["cut.intro.1"] = "Blackwood, Northfield County. Thursday, October 17, 2024.",
	["cut.intro.2"] = "The third blackout this month. Northfield blames \"aging lines\".",
	["cut.intro.3"] = "Ethan Miller wanted to show you something tonight. He hasn't answered his phone in hours.",
	["cut.intro.4"] = "He left you a message at home.",
	["cut.ch1_end.1"] = "Tomorrow morning, at my workshop. And you don't tell anyone about this.",
	["cut.ch1_end.2"] = "Behind you, on the tower, the red light keeps blinking. Perfectly steady. As if it were counting.",

	["chapter.1.label"] = "CHAPTER ONE",
	["chapter.1.title"] = "The Disappearance",
	["chapter.1.complete"] = "END OF CHAPTER ONE",
	["chapter.2.teaser"] = "Coming soon: The First Clue",

	-- In-game captions (Chapter 1) ------------------------------------------------------
	["cap.lookout_empty"] = "Nobody here. Ethan should have been here long ago.",
	["cap.signal.hum"] = "A deep hum. It comes from no direction, and from every direction.",
	["cap.signal.radio"] = "Up in the tower cab, a radio switches on. By itself.",
	["cap.signal.tone"] = "A tone like a dial tone held too long. Up at the cab, the padlock snaps open.",
	["cap.signal.after"] = "As suddenly as it came, it's over.",
	["cap.stranger"] = "Footsteps on the logging road. And a light, coming closer.",

	-- Objectives (HUD, journal) ---------------------------------------------------------
	["quest.find_ethan.title"] = "Where's Ethan?",
	["quest.find_ethan.read_note"] = "Look around the house",
	["quest.find_ethan.read_note.detail"] = "Ethan said he'd leave you something.",
	["quest.find_ethan.go_lookout"] = "Meet Ethan at the old lookout",
	["quest.find_ethan.go_lookout.detail"] = "Take the logging road north from the east end of Main Street.",
	["quest.find_ethan.search"] = "Ethan isn't here",
	["quest.find_ethan.search.detail"] = "Search around the tower and the ranger cabin for any sign of him.",
	["quest.find_ethan.signal"] = "What is that?",
	["quest.find_ethan.stranger"] = "Someone's coming",
	["quest.find_ethan.stranger.detail"] = "A light is coming up the logging road.",
	["quest.find_ethan.talk_arthur"] = "Talk to the stranger",
	["quest.find_ethan.talk_arthur.detail"] = "He seems to know what's going on here.",
	["quest.free_roam.title"] = "After the tower",
	["quest.free_roam.explore"] = "Explore Blackwood",
	["quest.free_roam.explore.detail"] = "Chapter 2 arrives in a later update. Until then, the town is yours to explore.",
	-- Side quests (Phase 6)
	["quest.millie_delivery.title"] = "Millie's Delivery",
	["quest.millie_delivery.summary"] = "Millie's supplier dropped a crate at the Northway gas station instead of the diner.",
	["quest.millie_delivery.fetch"] = "Get Millie's crate from the gas station",
	["quest.millie_delivery.fetch.detail"] = "It should be next to the Northway gas station kiosk.",
	["quest.millie_delivery.deliver"] = "Bring the crate to Millie",
	["quest.millie_delivery.deliver.detail"] = "Millie is waiting behind the diner counter.",
	["quest.northfield_office.title"] = "The Shaft 2 Office",
	["quest.northfield_office.summary"] = "There is a locked site office on Northfield's land. What are those men guarding out here?",
	["quest.northfield_office.get_in"] = "Get into the site office",
	["quest.northfield_office.get_in.detail"] = "The door is locked. A crowbar could pry it open.",
	["quest.northfield_office.search"] = "Search the office",
	["quest.northfield_office.search.detail"] = "Maybe there is something in there that explains what Northfield is doing out here.",

	-- Recap for players who join later --------------------------------------------------
	["recap.find_ethan.read_note"] = "Ethan Miller wanted to show you something tonight and can't be reached. The party is searching the house for his message.",
	["recap.find_ethan.go_lookout"] = "Ethan left a message: meet at 9 PM at the old lookout tower in the woods. The party is on its way there.",
	["recap.find_ethan.search"] = "There's no sign of Ethan at the lookout. The party is searching the tower and the ranger cabin.",
	["recap.find_ethan.signal"] = "The party found Ethan's phone at the tower. Then the humming started…",
	["recap.find_ethan.stranger"] = "A strange signal switched on the radio in the tower. Now someone is coming up the logging road.",
	["recap.find_ethan.talk_arthur"] = "An old man with a flashlight found the party at the tower. He seems to know more.",
	["recap.free_roam.explore"] = "Ethan is missing. Arthur Blackwell, a retired radio repairman, wants to see the party at his workshop tomorrow morning. Chapter 2 arrives in a later update.",
	["recap.millie_delivery.fetch"] = "Millie asked you to fetch her delivery crate from the Northway gas station.",
	["recap.millie_delivery.deliver"] = "You found Millie's crate. She is waiting for it at the diner.",
	["recap.northfield_office.get_in"] = "There is a locked Northfield site office at SHAFT 2.",
	["recap.northfield_office.search"] = "You pried open the door of the site office at SHAFT 2.",

	-- People ----------------------------------------------------------------------------
	["npc.arthur.name"] = "Arthur Blackwell",
	["npc.millie.name"] = "Millie",
	["npc.stranger"] = "Stranger",
	["enemy.northfield_guard"] = "Northfield guard",

	-- Conversation: Arthur at the tower (party conversation) ----------------------------
	["dlg.arthur_intro.greet"] = "Easy, I'm not going to hurt you. I saw your flashlights from the road. What are you doing up here at this hour?",
	["dlg.arthur_intro.greet.c1"] = "Who are you?",
	["dlg.arthur_intro.greet.c2"] = "We're looking for our friend Ethan. Have you seen him?",
	["dlg.arthur_intro.greet.c3"] = "Did you hear that too? That humming?",
	["dlg.arthur_intro.northfield_first"] = "I did. And if I were you, I wouldn't talk about it so loudly up here.",
	["dlg.arthur_intro.name"] = "Arthur. Arthur Blackwell. I fix radios, down in town. Used to work in radio engineering.",
	["dlg.arthur_intro.name.c1"] = "We're looking for Ethan Miller. He was supposed to meet us here.",
	["dlg.arthur_intro.name.c2"] = "And why are you sneaking around the woods at night?",
	["dlg.arthur_intro.rude"] = "Because I saw lights up here where there shouldn't be any. That's all. So, who are you looking for?",
	["dlg.arthur_intro.ethan_first"] = "Ethan Miller… I know the boy. I'm Arthur, Arthur Blackwell. I fix radios, down in town.",
	["dlg.arthur_intro.ethan"] = "Ethan spent a lot of time in my workshop. I taught him how to build a radio. If he was up here tonight, it was because of that signal.",
	["dlg.arthur_intro.phone_question"] = "You found something, I can see it on your faces. Did he have anything with him? A phone, a recorder?",
	["dlg.arthur_intro.phone_question.c1"] = "Yes. His phone was lying by the tower.",
	["dlg.arthur_intro.phone_question.c2"] = "No. We didn't find anything.",
	["dlg.arthur_intro.show_phone"] = "Let me see… A voice memo, two minutes forty-seven. The file is damaged, but not lost. I can fix that.",
	["dlg.arthur_intro.lie"] = "Hm. Suit yourselves. But if you do find something, don't leave it out here.",
	["dlg.arthur_intro.warning"] = "I've been hearing that hum on my equipment for weeks. Every time just before a blackout. And every time a little stronger.",
	["dlg.arthur_intro.advice"] = "If you hear it again: lights off, get down, not a sound. Don't ask why. Just do it.",
	["dlg.arthur_intro.advice2"] = "And save your batteries. There's no store up here, and the night is long.",
	["dlg.arthur_intro.plan"] = "Go home. There's nothing more you can do here tonight. Tomorrow we'll see. Together.",
	["dlg.arthur_intro.plan.c1"] = "We're not leaving without Ethan.",
	["dlg.arthur_intro.plan.c2"] = "Okay. Tomorrow morning.",
	["dlg.arthur_intro.stubborn"] = "Five years ago someone said that too. She never came home.",
	["dlg.arthur_intro.agree"] = "Good. You're more sensible than I was at your age.",
	["dlg.arthur_intro.goodbye"] = "My truck's down at the gate. I'll drive the road once more. Maybe somebody saw him.",

	-- Conversation: Millie at the diner (personal conversation) -------------------------
	["dlg.millie_talk.greet"] = "Hey, sweetheart. Kitchen's about to close, but there's still coffee.",
	["dlg.millie_talk.menu"] = "What can I do for you?",
	["dlg.millie_talk.menu.c1"] = "Have you seen Ethan Miller today?",
	["dlg.millie_talk.menu.c2"] = "What's going on with all the blackouts?",
	["dlg.millie_talk.menu.c3"] = "Do you know Arthur Blackwell?",
	["dlg.millie_talk.menu.c4"] = "Nothing, thanks. Have a good night.",
	["dlg.millie_talk.ethan"] = "Ethan? He was in this afternoon. Ordered two burgers to go and kept staring at his phone the whole time.",
	["dlg.millie_talk.ethan2"] = "He asked if you can still get up the old logging road. I told him not to go out there at night. Same as I tell everybody.",
	["dlg.millie_talk.blackouts"] = "Northfield says it's old lines. Funny how the dogs start up every time before it happens, though. And then that hum.",
	["dlg.millie_talk.arthur"] = "Arthur? Comes in for coffee every few weeks and doesn't talk to anybody. Used to work for some big company. He won't talk about it.",
	["dlg.millie_talk.bye"] = "Take care of yourself, sweetheart. And stay off the north roads after dark.",
	["dlg.millie_talk.menu.c5"] = "Is there anything I can help you with?",
	["dlg.millie_talk.menu.c6"] = "I've got your crate from the gas station.",
	["dlg.millie_talk.menu.c7"] = "There was a crate with your name on it at the gas station.",
	["dlg.millie_talk.crate_offer"] = "Oh, sweetheart, since you ask… My supplier dropped my crate off at the Northway gas station at noon. He wanted to be out of town before dark.",
	["dlg.millie_talk.crate_ask"] = "I can't leave the place alone. Would you get it for me? It's next to the kiosk. There's coffee in it – and bandages, you'll get some of those.",
	["dlg.millie_talk.crate_ask.c1"] = "Sure, I'll get it.",
	["dlg.millie_talk.crate_ask.c2"] = "Maybe later.",
	["dlg.millie_talk.crate_accepted"] = "You're a treasure. But stay on the main road, okay? No shortcuts through the woods.",
	["dlg.millie_talk.crate_declined"] = "That's all right. The crate won't run away. I hope.",
	["dlg.millie_talk.crate_thanks"] = "Oh, thank God! Here, for all of you: bandages. The way you look, you need them more than I do.",
	["dlg.millie_talk.crate_early"] = "My delivery! So that fool really did drop it at the gas station. And you just bring it over to me?",

	-- Conversation panel ----------------------------------------------------------------
	["dialogue.votes"] = "Votes: {votes}",
	["dialogue.vote_waiting"] = "Vote cast. Waiting for the others…",
	["dialogue.choose_keyboard"] = "Choose with [1]–[4] or click",
	["dialogue.choose_gamepad"] = "Select an answer and press [A]",
	["dialogue.choose_touch"] = "Tap an answer",
	["dialogue.continue_keyboard"] = "[E] Continue",
	["dialogue.continue_gamepad"] = "[A] Continue",
	["dialogue.continue_touch"] = "Tap to continue",
	["dialogue.continue_party_keyboard"] = "[E] Continue ({ready}/{total} ready)",
	["dialogue.continue_party_gamepad"] = "[A] Continue ({ready}/{total} ready)",
	["dialogue.continue_party_touch"] = "Tap to continue ({ready}/{total} ready)",

	-- Tutorial hints --------------------------------------------------------------------
	["hint.title"] = "TIP",
	["hint.touch_button"] = "on-screen button",
	["hint.touch_tap"] = "Tap",
	["hint.move.keyboard"] = "Move with [W] [A] [S] [D], look around with the mouse.",
	["hint.move.gamepad"] = "Left stick: move. Right stick: look around.",
	["hint.move.touch"] = "Drag on the left: move. Swipe on the right: look around.",
	["hint.flashlight"] = "It's dark. [{key}] turns your flashlight on and off. The battery won't last forever.",
	["hint.interact"] = "When a prompt appears on an object: [{key}] to interact.",
	["hint.sprint"] = "Hold [{key}] to sprint. Keep an eye on your stamina.",
	["hint.journal"] = "Whatever you read goes into your journal. Open it with [{key}].",
	["hint.crouch"] = "[{key}] to crouch. Crouched, you are smaller and move more slowly.",
	["hint.perspective"] = "[{key}] switches between first and third person.",
	["hint.stealth"] = "Guards see poorly at night – unless your flashlight is on. Crouching keeps you unseen and unheard for longer.",
	["hint.attack"] = "Danger! [{key}] throws a punch. You fight bare-handed, so staying unseen is often smarter.",
	["hint.heavy"] = "[{key}]: heavy attack. Slow and tiring, but it hits hard.",
	["hint.block"] = "Hold [{key}] to block. A block stops hits from the front and costs stamina.",
	["hint.dodge"] = "[{key}] plus a direction: dodge. No hit can touch you while you dodge.",
	["hint.revive"] = "Someone in your group is down! Go to them and hold [{key}] to revive them.",
	["hint.inventory"] = "[{key}] opens your inventory. There you can use, equip and drop items.",
	["hint.medical"] = "You are hurt. [{key}] uses the right medical supplies from your inventory. It takes a few seconds, and you move slowly meanwhile.",
	["hint.weapon"] = "You found a crowbar. Equip it as a weapon in your inventory ([{key}]). It also opens some doors.",

	-- HUD -------------------------------------------------------------------------------
	["hud.health"] = "HEALTH",
	["hud.stamina"] = "STAMINA",
	["hud.light"] = "LIGHT",
	["hud.objective"] = "OBJECTIVE",
	["hud.objective_new"] = "NEW OBJECTIVE",
	["hud.objective_progress"] = "{done}/{total}",
	["hud.host_tag"] = "(Host)",
	["hud.downed"] = "DOWN",
	["hud.side"] = "SIDE QUEST",
	["hud.using"] = "Using: {item}",

	-- Death -----------------------------------------------------------------------------
	["death.title"] = "YOU BLACKED OUT",
	["death.countdown"] = "Waking up in {seconds}…",
	["death.waking"] = "Waking up…",
	["downed.title"] = "YOU ARE DOWN",
	["downed.help"] = "Someone in your group can revive you. You can still crawl.",
	["downed.countdown"] = "Without help you will pass out in {seconds} s.",

	-- Notifications ---------------------------------------------------------------------
	["notify.battery_added"] = "Batteries: flashlight +{amount}%",
	["notify.battery_full"] = "Your flashlight is already fully charged.",
	["notify.battery_dead"] = "The batteries are dead.",
	["notify.flashlight_died"] = "Your flashlight died. You need batteries.",
	["notify.party_found"] = "{player} found something: {item}",
	["notify.player_joined"] = "{player} joined the party.",
	["notify.player_left"] = "{player} left the game.",
	["notify.player_downed"] = "{player} is down and needs help!",
	["notify.player_revived"] = "{player} is back on their feet.",
	["notify.revived_by"] = "{player} got you back on your feet.",
	["notify.player_bled_out"] = "{player} passed out.",
	["notify.party_wiped"] = "Nobody is left standing. You wake up at home.",
	-- Inventory (Phase 6)
	["notify.item_added"] = "+{count} {item}",
	["notify.inventory_full"] = "Your pockets are full: there is no room for {item}.",
	["notify.inventory_partial"] = "Not everything fits in your pockets: took {count} × {item}.",
	["notify.item_dropped"] = "Dropped: {count} × {item}",
	["notify.item_handed_over"] = "Handed over: {item}",
	["notify.use_cancelled"] = "Interrupted: {item}",
	["notify.health_full"] = "You are not hurt.",
	["notify.no_medical"] = "You have nothing to patch yourself up with.",
	["notify.healed"] = "+{amount} health",
	["notify.cannot_use_now"] = "You can't do that right now.",
	["notify.equipped"] = "Equipped: {item}",
	["notify.unequipped"] = "Weapon put away. You fight with your fists.",
	["notify.battery_inserted"] = "Fresh batteries in.",
	["notify.no_flashlight"] = "You don't have a flashlight.",
	["notify.door_pried"] = "You pry the door open with the crowbar.",
	["notify.side_started"] = "New side quest: {quest}",
	["notify.side_done"] = "Side quest complete: {quest}",
	["notify.reward"] = "Reward: {count} × {item}",
	["notify.reward_dropped"] = "No room: {item} is lying at your feet.",
	["notify.reward_already"] = "You already received this reward.",
	["notify.checkpoint"] = "Progress saved: {checkpoint}",
	["notify.continued"] = "Save loaded: {checkpoint}",

	-- Interaction -----------------------------------------------------------------------
	["prompt.open"] = "Open",
	["prompt.close"] = "Close",
	["prompt.examine"] = "Examine",
	["prompt.read"] = "Read",
	["prompt.read_log"] = "Read log",
	["prompt.read_newspaper"] = "Read newspaper",
	["prompt.read_note"] = "Read note",
	["prompt.switch"] = "Flip switch",
	["prompt.take"] = "Take",
	["prompt.talk"] = "Talk",
	["prompt.revive"] = "Revive",
	["prompt.use"] = "Use",
	["prompt.tap"] = "Tap",
	["prompt.locked_suffix"] = "{object} (locked)",

	["obj.door"] = "Door",
	["obj.front_door"] = "Front door",
	["obj.back_door"] = "Back door",
	["obj.light_switch"] = "Light switch",
	["obj.batteries"] = "Batteries",
	["obj.police"] = "Police Department",
	["obj.pharmacy"] = "Pharmacy",
	["obj.vacant_shop"] = "Vacant shop",
	["obj.laundromat"] = "Laundromat",
	["obj.lookout_cab"] = "Lookout cab",
	["obj.ranger_cabin"] = "Ranger cabin",
	["obj.ethan_phone"] = "Phone",
	["obj.millie_crate"] = "Crate (Millie's Diner)",
	["obj.site_office"] = "Site office",
	["obj.clipboard"] = "Clipboard",

	["item.ethan_phone"] = "Ethan's phone",
	["item.ethan_phone.desc"] = "Cracked screen, 3% battery. The voice memo SIGNAL_1017 won't play.",
	["item.flashlight"] = "Flashlight",
	["item.flashlight.desc"] = "A heavy metal flashlight. When the battery is dead, switching it on loads fresh batteries – if you carry any.",
	["item.battery"] = "Batteries",
	["item.battery.desc"] = "A set of batteries. Charges the flashlight by {charge}%.",
	["item.bandage"] = "Bandage",
	["item.bandage.desc"] = "Restores {amount} health. Takes a few seconds to apply.",
	["item.first_aid_kit"] = "First aid kit",
	["item.first_aid_kit.desc"] = "Restores {amount} health. Treatment takes a while – find a quiet corner first.",
	["item.crowbar"] = "Crowbar",
	["item.crowbar.desc"] = "Rusty, heavy, reliable. Equipped, you hit harder and reach further. Opens some locked doors.",
	["item.millie_crate"] = "Millie's delivery crate",
	["item.millie_crate.desc"] = "A wooden crate stamped MILLIE'S DINER. Heavy. Something rattles inside.",
	["inv.category.weapon"] = "Weapons",
	["inv.category.tool"] = "Tools",
	["inv.category.medical"] = "Medical",
	["inv.category.supply"] = "Supplies",
	["inv.category.quest"] = "Key items",

	["locked.default"] = "It's locked.",
	["locked.diner_back"] = "Bolted from the outside.",
	["locked.mart_back"] = "Storage. Locked.",
	["locked.police"] = "Closed for the night. A note on the glass: \"Emergencies: dial 911.\"",
	["locked.hardware"] = "Closed. Hours: 8 AM - 6 PM.",
	["locked.gazette"] = "The Gazette office is dark.",
	["locked.pharmacy"] = "Closed. A sign says the pharmacist is \"out sick until further notice.\"",
	["locked.vacant"] = "Empty. Dust on the floor inside.",
	["locked.tavern"] = "Closed. Handwritten: \"Back Monday.\"",
	["locked.laundromat"] = "Closed. The machines inside are still turning.",
	["locked.bank"] = "Locked. The ATM screen reads OUT OF SERVICE.",
	["locked.video"] = "Closed for good. Faded movie posters still hang inside.",
	["locked.foodmart"] = "Locked, though it should still be open. The lights are on inside, but nobody is at the register.",
	["locked.lookout_cab"] = "Padlocked. The lock is brand new. Someone has been up here recently.",
	["locked.northfield_office"] = "Locked. A cheap lock – a crowbar could pry this door open.",
	["locked.knock_1"] = "No one answers.",
	["locked.knock_2"] = "You knock. Somewhere inside, a dog starts barking, then stops.",
	["locked.knock_3"] = "Newspapers are piling up on the step. Nobody has been home for days.",
	["locked.knock_4"] = "A TV flickers behind the curtains. No one comes to the door.",
	["locked.knock_5"] = "Locked. A FOR SALE sign leans in the window.",
	["locked.knock_6"] = "You knock. The porch light goes out.",
	["locked.knock_7"] = "Locked. Muddy boot prints lead around the back.",
	["locked.knock_8"] = "You hear footsteps inside. They stop right behind the door.",
	["locked.knock_9"] = "Nobody's home.",

	-- Places ----------------------------------------------------------------------------
	["zone.blackwood.name"] = "BLACKWOOD",
	["zone.blackwood.subtitle"] = "Population 4,212",
	["zone.downtown.name"] = "MAIN STREET",
	["zone.downtown.subtitle"] = "Downtown Blackwood",
	["zone.maple_street.name"] = "MAPLE STREET",
	["zone.maple_street.subtitle"] = "Residential district",
	["zone.northway_gas.name"] = "NORTHWAY GAS",
	["zone.northway_gas.subtitle"] = "Open 6 AM - 11 PM",
	["zone.forest.name"] = "BLACKWOOD FOREST",
	["zone.forest.subtitle"] = "Northfield County",
	["zone.logging_road.name"] = "OLD LOGGING ROAD",
	["zone.logging_road.subtitle"] = "No vehicles beyond this point",
	["zone.ranger_lookout.name"] = "RANGER STATION 4",
	["zone.ranger_lookout.subtitle"] = "Blackwood State Forest",
	["zone.northfield_site.name"] = "SHAFT 2",
	["zone.northfield_site.subtitle"] = "Northfield Energy – restricted area",
	["zone.home.name"] = "HOME",
	["zone.home.subtitle"] = "Maple Street",
	["zone.millies_diner.name"] = "MILLIE'S DINER",
	["zone.millies_diner.subtitle"] = "Open late",
	["zone.corner_mart.name"] = "CORNER MART",
	["zone.corner_mart.subtitle"] = "Open 24 hours",

	-- Documents -------------------------------------------------------------------------
	["doc.ethan_note.title"] = "Sticky note",
	["doc.ethan_note.subtitle"] = "Ethan's handwriting",
	["doc.ethan_note.body"] = "Tonight. 9 PM.\n"
		.. "The old lookout tower at the end of the logging road.\n\n"
		.. "The signal came back. Same pattern, same frequency, and it's NOT a radio station. "
		.. "I recorded it this time. You need to hear it.\n\n"
		.. "Bring flashlights. Don't tell my mom.\n\n"
		.. "- E",

	["doc.gazette_blackout.title"] = "THE BLACKWOOD GAZETTE",
	["doc.gazette_blackout.subtitle"] = "Tuesday, October 15",
	["doc.gazette_blackout.body"] = "THIRD BLACKOUT THIS MONTH LEAVES NORTH SIDE IN THE DARK\n\n"
		.. "Residents north of Main Street lost power for nearly four hours on Monday night, "
		.. "the third outage this month and the fifth since September. A spokesperson for "
		.. "Northfield Energy, which operates the research campus off Route 9, blamed "
		.. "\"aging distribution lines\" and declined to comment further.\n\n"
		.. "Several residents described a low humming from the direction of the forest shortly "
		.. "before the lights failed. \"It's the same every time,\" said one Maple Street resident. "
		.. "\"The dogs start first. Then the hum. Then everything goes dark.\"\n\n"
		.. "Northfield says repairs will be completed before the end of the month.",

	["doc.missing_clara.title"] = "MISSING",
	["doc.missing_clara.subtitle"] = "Blackwood Police Department",
	["doc.missing_clara.body"] = "CLARA REYES, 17\n\n"
		.. "Last seen October 3, 2019, near the Cedar Lake trailhead.\n"
		.. "Brown hair, green rain jacket, silver headphones.\n\n"
		.. "If you have any information, contact the Blackwood Police Department.\n\n"
		.. "(Someone has written underneath in marker:)\n"
		.. "FIVE YEARS. THEY STOPPED LOOKING AFTER TWO WEEKS.",

	["doc.diner_notice.title"] = "Notice",
	["doc.diner_notice.subtitle"] = "Taped to the register",
	["doc.diner_notice.body"] = "Kitchen now closes at 10 PM.\n\n"
		.. "With these blackouts we can't keep the freezers running overnight. "
		.. "Coffee is still on until midnight for anybody who needs it.\n\n"
		.. "Stay safe out there, and stay off the north roads after dark.\n\n"
		.. "- Millie",

	["doc.ranger_log.title"] = "Ranger Station 4 - Logbook",
	["doc.ranger_log.subtitle"] = "Last entry",
	["doc.ranger_log.body"] = "OCT 2\n"
		.. "Heard it again past midnight. Not elk. Not wind. Something under the ridge, like a "
		.. "dial tone held too long. The radio picked it up on every channel at once.\n\n"
		.. "Reported it to the county. County says it's \"Northfield's business\" and to log "
		.. "it and leave it alone.\n\n"
		.. "Requested transfer. Station 4 is closed until further notice.\n\n"
		.. "- R. Dawes",

	["doc.ethan_phone.title"] = "Ethan's phone",
	["doc.ethan_phone.subtitle"] = "Thu, October 17 · Battery 3%",
	["doc.ethan_phone.body"] = "MISSED CALLS (6)\n"
		.. "Last at 8:39 PM\n\n"
		.. "MESSAGE FROM MOM · 6:31 PM\n"
		.. "At the hospital from 7, night shift. Food's in the fridge. Love you\n\n"
		.. "DRAFT · NOT SENT · 8:47 PM\n"
		.. "already up here. the signal is WAY stronger up here. there's a radio running in the cab "
		.. "even though everything's locked. come quick\n\n"
		.. "VOICE MEMO\n"
		.. "SIGNAL_1017 · 2:47\n"
		.. "Playback not possible. File damaged.",
	["doc.northfield_roster.title"] = "Night Shift Roster – Shaft 2",
	["doc.northfield_roster.subtitle"] = "Northfield Energy · Site Security · October 14–20",
	["doc.northfield_roster.body"] = "POSTS\n"
		.. "Route 9 gate: Kowalski, Brandt\n"
		.. "Shaft 2 fence: Ortega, Lindqvist\n"
		.. "Logging road patrol: Hale (up to marker 14, NO further)\n\n"
		.. "STANDING ORDERS\n"
		.. "– No civilians on site. Anyone who shows up at the fence is not to be spoken to but reported to control.\n"
		.. "– If you hear the hum: hold your post, ear protection on, report to control. No open radio.\n"
		.. "– Ranger Station 4 has been cleared since Oct 5. The logging road is ours at night.\n"
		.. "– Thu Oct 17: night shift extended to 6 AM. Orders from above. No questions.\n\n"
		.. "– Shift supervisor",

	-- Pause menu and settings -----------------------------------------------------------
	["pause.resume"] = "Resume",
	["pause.tab.journal"] = "Journal",
	["pause.tab.settings"] = "Settings",
	["pause.tab.controls"] = "Controls",
	["pause.tab.inventory"] = "Inventory",
	["pause.coop_note"] = "Co-op: other players keep playing while this menu is open.",
	["pause.rebind_note"] = "Rebinding from this menu arrives with settings persistence (Phase 7).",
	["journal.tasks"] = "OBJECTIVES",
	["journal.no_task"] = "No objective right now.",
	["journal.documents"] = "DOCUMENTS",
	["journal.empty"] = "Nothing yet. Notes, papers and logs you read will be kept here.",
	["journal.side"] = "SIDE QUESTS",
	["journal.side_done"] = "done",
	["inv.slots"] = "Slots: {used}/{max}",
	["inv.select_hint"] = "Select an item to use, equip or drop it.",
	["inv.count"] = "Count: {count}",
	["screen.hint.keyboard"] = "[{key}] or [E]: close  ·  [{switch}]: {other}",
	["screen.hint.gamepad"] = "[B]: close  ·  [L1] / [R1]: {other}",
	["controls.journal_gamepad"] = "DPadLeft, then R1",
	["inv.empty"] = "Your pockets are empty.",
	["inv.party"] = "FOR THE PARTY",
	["inv.party_note"] = "Key items belong to the whole party and take up no slot.",
	["inv.use"] = "Use",
	["inv.equip"] = "Equip",
	["inv.unequip"] = "Put away",
	["inv.drop"] = "Drop",
	["inv.equipped"] = "EQUIPPED",
	["inv.weapon_fists"] = "Weapon: fists",
	["inv.weapon"] = "Weapon: {item}",
	["inv.medical_hint"] = "[{key}] patches you up with the right medical supplies.",

	["settings.category.general"] = "GENERAL",
	["settings.category.controls"] = "CONTROLS",
	["settings.category.camera"] = "CAMERA",
	["settings.category.audio"] = "AUDIO",
	["settings.category.graphics"] = "GRAPHICS",
	["settings.language"] = "Language",
	["settings.language.auto"] = "Automatic",
	["settings.tutorial_hints"] = "Show tips",
	["settings.camera_sensitivity"] = "Camera sensitivity",
	["settings.perspective"] = "Camera perspective",
	["settings.perspective.first"] = "First person",
	["settings.perspective.third"] = "Third person",
	["settings.fov"] = "Field of view",
	["settings.camera_shake"] = "Camera shake",
	["settings.view_bobbing"] = "View bobbing",
	["settings.show_body"] = "Show body in first person",
	["settings.master_volume"] = "Master volume",
	["settings.music_volume"] = "Music",
	["settings.sfx_volume"] = "Effects",
	["settings.ambience_volume"] = "Ambience",
	["settings.post_processing"] = "Post-processing",
	["settings.flashlight_shadows"] = "Flashlight shadows",

	["ui.close"] = "Close",
	["ui.close_hint.keyboard"] = "[E] or [Backspace]: close",
	["ui.close_hint.gamepad"] = "[B]: close",
	["ui.on"] = "On",
	["ui.off"] = "Off",
}
