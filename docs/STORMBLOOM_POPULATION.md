# Stormbloom residents

Launch Explore Stormbloom.cmd in the GodotJS development folder. The scene opens in the market at 10 AM. Press 1 for the market or 3 for the wharf. T cycles normal speed, 6×, 30× and pause. N jumps to the next period. H hides the HUD. At normal speed a simulated minute takes six seconds. Approach a resident at street level to see their name, trade and current activity.

## Inspect a resident

Click a visible resident, or press I to open the inspector near the centre of the view. Dragging still turns the camera. The gold pointer marks the selected resident when visible. Search by name, trade or home number. Select a relative to see their own explanation, or use Visit home to move the player to the household’s front door. Escape closes the inspector first. Time continues unless paused with T.

The inspector keeps the resident ID when the visible body is reused. It shows the current stage of the walk or furniture routine, destination, schedule reason, next event, last meal and bedtime. These are schedule details. The simulation does not currently model hunger, fatigue or changing relationships.

For a quick check, search for 267 and select Signe Kall. Visit the door and go inside. Use N to reach 17:06 and T to speed up until 18:21. Signe and Lars share supper at this time.

## Families and shared meals

storm_family.gd groups residents by their actual home before furniture paths are prepared. A resident can live alone, with a spouse, with a sibling or in a parent and child household. Parent and child links are reciprocal. The same home and resident IDs generate the same ages and relationships on launch. Younger family members aged 14–17 use smaller versions of the POLYGON residents, keep their workshop routes as apprentices and have earlier bedtimes. Watch shifts and late visits remain adult assignments.

The scheduler can delay a supper reservation by up to 75 game minutes to overlap with a relative at another seat. It protects every meal booking on the same chair and requires enough time for both walks and the next departure. Household links and changed times are computed in memory from the local town data. No save conversion is needed.

## Walking styles

Press 7 to move to a clear street view of a current walker and open their inspector. Press again to compare another walk. The camera prefers styles you have not seen in this cycle. The clock keeps its current time and speed. Try the opening market at 10 AM for variety. The view stays put if nobody is on a long enough clear stretch of street.

Each resident has a consistent temperament. Reserved, Outgoing, Curious, Purposeful, Easygoing and Spirited affect pace, stride, arm swing, glances and how broadly a speaker gestures. The inspector shows the temperament and the current walking style. Age and work shape the movement too. Apprentices have springier steps, older walkers shorten their stride, heavy trades shift their weight, couriers lean into deliveries and the watch scans the street on patrol. Shoppers steady the basket on the way home.

The motion profile belongs to the resident, so it survives a change of visible actors. Distance along the route drives foot placement. Indoor walks use a shorter stride. Flexible journeys can change speed within the available time. Scheduled meals and market meetings keep their reserved timing. Temperament leaves household relationships and the choice of destinations intact.

The --people-check run checks travel times across the day and through midnight. It tests six representative walks for valid poses and planted foot movement, then checks four street views and the inspector at 10 AM.

## Crowd movement

The visible walkers use a shared spatial grid. Each cell keeps all its occupants. Approaching walkers anticipate crossings about a second ahead and share the sidestep. The pass uses a capsule sweep to limit lateral movement near walls and furniture. It resolves remaining contacts after smoothing, with separate treatment for different elevations and fixed poses at furniture or on stairs. This adjusts visible positions while the schedule and assigned paths stay intact.

The population check compares planned and rendered positions in the market and on the west road at three times of day. It measures the minimum distance between moving centres over each sampled interval and flags distances under 55 cm. A separate test sends a pair down the same narrow lane in opposite directions and verifies that both pass and continue. The measurements concern body centres, so swinging arms and carried objects can still touch.

## Street recognition

Press 8 at normal speed to visit a wave, a short conversation and a nod in turn. This moves the player and advances or rewinds the clock to just before an actual meeting. T still controls time. The inspector shows the other person's name and connection during the exchange. Press 7 instead to observe walkers without changing the time.

The town plans these encounters once per launch from its repeating day. Household ties, nearby front doors, shared workplaces, regular market conversations and a small circle in each trade establish who knows whom. The planner checks approaching paths, a clear sightline and sufficient passing room. Each person can greet at most once per journey, with extra time between repeat meetings of the same pair.

Reserved residents favour nods. Outgoing and spirited residents wave more readily, and each person can answer differently. A basket or lantern leaves the other hand free to wave. On flexible journeys, both residents can slow down, face one another for a brief conversation and then resume walking. The scheduler checks both arrival deadlines. Deliveries, patrols and reserved meals keep moving. The planner spends any pause out of spare time at the destination, preserving the following departure.

The resident checks sample every planned encounter on both timelines, check the separation of passing walkers and exercise all three preview types. Press 8 at normal speed for a spoken example. The town assigns each resident a stable voice from six adult and two teen performers. The Hero Characters Bundle supplies 14 phrases for each voice. A reserved pair can pass with only a nod. A wave can draw a short reply, while a stop allows time for a greeting, question, answer and farewell. Recorded clip lengths determine the timing of replies and the inspector's speaker changes.

A single foreground voice follows the speaker at head height. Speech starts only within ten metres with a clear sightline outdoors. Time jumps, room changes, pause, fast time and overhead view reset playback. The resident check verifies scheduled speech timing, the active speaker and actual playback of all three street previews.

## Social animation

Press 6 to watch a market conversation. This moves the player to a meeting already underway, or to the next meeting point during quiet hours. It keeps the clock running at the current rate. The resident inspector identifies the other shopper and the current speaker or listener.

storm_social.gd matches the two scheduled stops at each market meeting and the opposing seats at dining tables. Only the interval when both residents are present is animated. Morning, midday and evening meals can all include conversation. A shared timeline drives gestures and replies even after jumping forward or reloading the visible actors. At tables the speaker lowers the bread and gestures with the free hand. The lighting routine takes priority for the hand tending a wick.

The scheduled market meetings and shared meals still use silent gestures. Conversation does not change a resident’s relationships, trade or schedule. The checks sample each pair near both ends of its meeting, confirm that the roles are complementary and measure hand movement on a live market pair.

## How the day works

Each of the 543 homes contributes one to four residents. The count depends on floor area and available ground-floor space. Residents retain a home, appearance, walking speed and job for the generated town. Shift assignments favour nearby workers. Market traders and customers occupy opposite sides of the same table. Pairs meet after shopping. Neighbourhood workshops reserve space for deliveries and trade visits. Fishers and stevedores work on the piers. Day and night watches alternate. The same day repeats, including journeys spanning midnight. Time resets on launch.

The simulation evaluates each journey by elapsed time along its measured path. Remote residents keep their schedules while the 112 nearest eligible actors share a rendering pool. The city handles doorway animation. A local movement pass steers nearby walkers around one another. Residents do not block the player. Nearby furnished rooms stay populated behind windows. At mealtimes, table bookings are staggered and include a return walk to the original stop. Residents reserve one pillow per sleeper, climb the actual stairs and return before their next scheduled departure. Night workers can sleep in the daytime. Some housework, sorting and off-duty stops use desks. Indoor activities use procedural poses on the same rig. Trades do not change inventory or money.

## Bedtime

Residents bend beside the bed and swap their combined outdoor mesh for a linen nightshirt with bare feet. The face, hair and beard stay on the resident's original skeleton. Boots and watch helmets appear by the bed. Each half of the quilt rises independently as its occupant settles onto the pillow. On waking, the same sequence runs in reverse. Clothing is visual and does not affect inventories.

## Resident audio

At normal speed, a resident's alternating foot contacts trigger spatial sounds. Outdoors, the pavement and cobble layers use 28 Fantasy Game stone steps. Apprentices, younger walkers and older walkers use lighter takes, heavy trades and the watch use heavier takes, and other residents use the medium set. The docks and indoor furniture routes use the 12 Action Sounds Pack wood steps. Outside, the listener hears up to four simultaneous footfalls within 7.5 metres. A ray checks for obstructions on each contact. A paused conversation, an actor entering the visible pool or a jump in time should not trigger a footstep.

Inside a house, local effects include chain mail, two leather drops for the boots, short wood creaks for the bed, a fabric handling sound for the covers, a mug touching a table and two quiet idle breaths for sleeping residents. Breathing is limited to 3.8 metres. Time jumps and room changes clear pending sounds. Overhead view, acceleration and pause silence these effects.

## Household lighting

Occupied floors light up from 18:31 to about 18:38, with the minute set by household. A seated resident reaches to light a nearby candle when dusk arrives. The hearth and other candles follow floor occupancy automatically. Each sleeper has an independent brass lamp. Where the bedside is accessible they turn and reach to put it out after changing, reversing the action on a dark morning. Empty floors and sleeping residents do not request light. Outside door lanterns still provide street lighting.

The room generator records the positions of the wicks and fires as it places the furniture. The population refresh computes demand for the whole city, even for residents outside the actor pool. Flame meshes are reused within 36 metres, with up to 22 nearby interior lights and up to five shadowed sources in the player's home.

## Source and checks

The development scene needs storm_city.gd, storm_water.gdshader, storm_population.gd, storm_motion.gd, storm_crowd.gd, storm_street.gd, storm_speech.gd, storm_social.gd, storm_family.gd, storm_inspector.gd, storm_cast.gd, storm_routines.gd, storm_lighting.gd, storm_joinery.gd, storm_houses.gd, storm_night.gd, storm_night.bin, storm_home.json, storm_people.bin, storm_walk.json and storm_day.json alongside its existing resources. Keep the POLYGON assets local.

* scripts/storm-citizens.py runs inside Blender with the local Viking Realm SourceFiles pack. Regenerate storm_people.bin only for changes to meshes, rig or atlases.
* Run scripts/storm-night.py with NumPy after rebuilding storm_people.bin. It uses the local rig and atlas for sleepwear and calls scripts/storm_foley.py to read 50 sound effects and 112 voice lines from nine packs in H:/Sound Library. Set STORM_SOUND_LIBRARY to override the library root. The read-only catalog and original ZIP files are build inputs. The generated storm_night.bin contains 24 kHz mono PCM and the source archive name, member path and SHA-256 for each clip. Playback only needs the compiled bank. Keep the pack content local.
* After geometry changes run scripts/storm-walk.py with NumPy and Shapely 2.1, then scripts/storm-day.py with Python. The former reads the Watabou geometry, room and street data and checks connectivity. The latter assigns jobs, compiles A* journeys and checks every departure against travel time. Ship both generated JSON files together.
* Run scripts/storm-home.py after changes to layouts or schedules. It uses the actual floor counts from .local/storm-levels.json written by --people-check. It generates storm_home.json with furniture adjustments, per-stop walk paths and seat assignments. Keep the original room and schedule data together with this file. For a new town regenerate the floor list before fitting household furniture.
* In the existing town press 4 for the door of house 7. The next-period key N includes 17:06 for two residents sharing a table, 18:32 just before the supper candle is lit, 18:36 for supper, 19:55 for the watch returning to bed, 21:12 for a second sleeper, 23:00 for upstairs sleep and 05:40 for breakfast.
* Follow the project's process and engine checks before deploying. For automated runs use the engine option --audio-driver Dummy before the -- separator to keep the household sound test silent while measuring the mix. Run the usual development project with user arguments --stormbloom --people-check and AP_CAPTURE pointing to the local repository with a writable .local folder. The check verifies all relationship links and seating times, follows a selected resident through family navigation and tests search, home visits, dragging and sleep. It also follows a watchman in real time and reports sound events and peak output. It verifies his clothing after waking and checks the meal cue, street mix, simultaneous voice limit and time controls. The lights captures show the dinner candle, exterior window, bedside lamp, sleeping household and early breakfast. Review the scene captures, city counts, threshold cycle and bidirectional collision report. The route test uses the player capsule with all doors open. The older --storm-check still isolates architecture.
