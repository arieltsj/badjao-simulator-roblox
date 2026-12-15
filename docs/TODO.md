# Badjao Simulator: status and TODO

The single place to see what's done, what's next, and the decisions that override the GDD.
Update it at the end of every work session: tick items off, add new ones, and bump "Last updated".

Last updated: 2026-12-15 (day-night cycle, Hall of Fame boards, box buying moved to the Sari-Sari counter; Roblox place version 126; code after commit `f10a6ef`, uncommitted)

---

## Project at a glance

- **Design:** [Game Design Document](Badjao%20Simulator%20-%20Game%20Design%20Document.pdf). Where this file and the GDD disagree, this file wins (see [Design rulings](#design-rulings-that-override-the-gdd)).
- **Roblox experience:** published privately as **"Bah Jaw Simulator"** (renamed 2026-12-13 from "Bah Jao Simulator", which replaced "Badjao Simulator" after Roblox moderation rejected it). Team Create is on.
  - **Since 2026-12-15 the game lives on the user's dev account** as a new experience, "Goodjao Simulator": placeId `75788975013318`, universeId `10788081958` (private, Team Create on). The old game (placeId `112208968728421`, universeId `10784283255`, old account) is kept as a fallback for now.
- **Code** lives in this repo and syncs into Studio with Rojo (`rojo serve`, see [README](../README.md)).
  - `src/server` → ServerScriptService.Server, `src/client` → StarterPlayerScripts.Client, `src/shared` → ReplicatedStorage.Shared
  - Code changes only take effect after restarting the playtest.
- **The map is NOT in this repo.** Everything under `workspace.Map` (districts, buildings, decor) is built in Studio and saved in the Roblox place itself. Save the place (File > Save, or the MCP `save_place` tool) after map edits.
  - Decor lives in `workspace.Map.Decor`. `Decor.Flat` holds flat things (grass, paths, road markings).
  - Build-time world tools live in `tools/worldkit` and sync to `ServerStorage.WorldKit` (not used at runtime):
    - `DecorKit` (trees, palms, lamps, chairs, tables, banderitas, overlap checks), `DecorRestroom`.
    - `BuildKit`: stylized cartoon building kit (shells with real door/window openings, grilles, shed/gable/flat roofs, readable signs, OPEN sign, awnings, canopies, power poles and wires, interior props, `NPCIndoorSpot` markers, parking lots, roads, sidewalks).
    - `SampleBlock`: the style sample street, `require(...WorldKit.SampleBlock).build()`.
    - `Shops`: enterable shop builder (`Shops.build`: sign, glass Bukas Pinto door, display window, themed interior: store / pharmacy / hardware / ukay / eatery / bakery / bank / pawnshop / service / salon / laundry / computer / repair; shopkeeper `VendorSpot`, `NPCIndoorSpot`s, optional `ShopCounter` + `ShopId`, `GuardSpot`, `SafeZone`), `Shops.stall` (open-air food stall), `Shops.residence` (closed 2–3 storey house).
    - `City`: district layouts. `City.commercial()` rebuilds the Commercial district into `Map.Districts.Commercial.New`.
    - Old district buildings and decor are moved to `ServerStorage.OldMap` with their tags stripped (saved in the `OldTags` attribute; `City.restoreTags` puts them back). Systems find tagged parts anywhere, ServerStorage included, so never park tagged parts there.
    - `execute_luau` caches `require`: after editing a kit, clone the `WorldKit` folder and require the clone to get the new code.
- **Studio-only debug commands** (first player in the server):
  `game.ServerStorage.DebugCommand:Invoke(cmd, ...)` with `set` (key, value), `xp`, `coins`, `pay`, `box` (boxId, count), `knockout`, `food` (foodId, count), `equip` (templateId, e.g. `"DRUM_BAGYO"`), `level` (n), `revive` (feed yourself while fainted), `pickpocket` (nearest NPC, from behind), `steal` (yourself while fainted), `spit`, `wanted` (seconds, stolenCoins), `vip` (true/false: VIP perks without the pass), `passpoints` (n), `premium` (as if the Kalye Pass was bought), `receipt` (productKey, purchaseId?: fake purchase through the real receipt handler), `track` (questTrack, amount), `dump` (save data as JSON).
- **Data:** ProfileStore `PlayerProfiles_v1`. Data saves in Studio only if the place is published and *Studio Access to API Services* is on.
- **Analytics** (AnalyticsService funnel, economy and custom events) only record in the published game, not in Studio.

### Working rules
- Commit and push only when asked. Never commit secrets.
- Prefer current Roblox APIs: Input Action System for input, Audio API (`AudioPlayer` / `AudioEmitter` / `Wire`) for sound. An `AudioEmitter` must be parented directly to a part or attachment, or it is silent.
- Uploading assets with the Open Cloud MCP tool needs the file's folder approved in Studio's Assistant Settings → MCP Permissions. Don't copy files elsewhere to get around this.
- UI text is English. Filipino words only as flavor where context explains them (see rulings).

---

## Done

### MVP (GDD phase 1)
- [x] **0. Foundation:** ProfileStore saving, GameData config modules, StreamingEnabled.
- [x] **1. Graybox map:** 9 districts (Plaza, Riverside, Under the Bridge, Tambakan, Commercial, Palengke, Main Avenue, Terminal, Business), 16 home plots, tagged markers.
- [x] **2. Survival stats:** Hunger and Hygiene drain, HUD, food bag and food shops, Gutom knockout at 0 Hunger, public poso, flies at low Hygiene.
- [x] **3. Coins, coin holders, homes:** `Coins.Pay` is the single payout path; coin holders sold at the Bangko; random home plot per player with door, shower, coin bank and banig.
- [x] **4. Begging and roaming NPCs:** the whole Plaza is a begging zone; NPCs run errands (walk, idle, sit on benches) and visibly walk up to beggars to give coins.
- [x] **5. Leveling, scavenging, Bukas Pinto:** 16 shop doors, first-come customers, "Coming out!" / "Going in!" markers; trash can loot tables.
- [x] **6. Kalye Box and inventory:** gacha with pity (30/90) and duplicate → shards; Bag UI; hotbar keys 1–3 (Drum, Wiper, Sign).
- [x] **7. Playtest setup:** goal tracker ("NEXT GOAL" panel, 8-step onboarding funnel), analytics for coin sources and sinks, fainting, minutes to first job. Tuned so a new player reaches Lv 3 in about 4 minutes of begging.
- [x] **8. Feel and polish:** fixed golden-hour lighting, minimal UI with illustrated icons (source: `tools/icons/make_icons.py`), sprint (Shift / L3 / Run button).

### Phase 2 (public launch), started
- [x] **Street drums**, playable anywhere on the map (the game's main selling point).
  - Press 1 to play; tap on the beat with Space, the TAP button or gamepad A; walk or press 1 to stop.
  - The server checks every hit against its own clock; a payout every 20 hits in a row.
  - Free NPCs gather into a crowd (bigger with rarer drums); coins scale with crowd size.
  - Music loop: audio asset `135783221089898` (the user's "badjao Philippines remix", 152.5 BPM). Synced for all players and heard from the drummer's position.
  - Drumming animation: AI-generated, asset `138536366328529` (`Jobs.StreetDrums.AnimationId`).
- [x] **Temporary rarity glow** on held items (`src/shared/RarityGlow.luau`): light, then sparkles, then neon trim, then rainbow for Mythic. Used on the drum and the begging sign.

### World building
- [x] **Plaza decor** (first pass, superseded by the Plaza park rebuild below): paved circle and walkways, grass beds, palm-lined paths, shade trees, lamps.
  - Food court with banderitas, tables and monobloc chairs.
  - Two working stalls with vendor NPCs: **Kwek-Kwek Stall** and **Lugaw Stall** (shops in `Shops.luau`).
  - Public restroom whose sink works like the poso.
- [x] **Whole map:** about 450 trees and palms, street lamps on every sidewalk, road center lines, zebra crossings, grass strips on Main Avenue, restrooms in the Palengke and Terminal, chairs at the sari-sari store, Terminal and Palengke.
  - NPCs sit on any part tagged `Bench`. Chairs set the `FaceFront` attribute so NPCs face the table.
  - Stall vendors spawn on parts tagged `VendorSpot`.

### World polish (in progress, 2026-12-12)
User's request: recognizable buildings, readable signs, NPC outfits, an "OPEN – Come in!" sign on enterable buildings, NPCs walk into buildings and come back out (no teleporting), a disabled Trading button, scattered city layout with some parking lots, food stalls beside indoor establishments, subtle chill background music. Decisions: stylized cartoon look; Claude builds with a part kit plus AI props; full city street-grid re-layout; players and NPCs can both enter buildings.
- [x] **Trading button** (disabled, "SOON" badge, "Trading is coming soon!"): `src/client/Trading.client.luau`.
- [x] **Background music:** `src/client/Music.client.luau`. Shuffled Roblox-licensed APM chill tracks at volume 0.3. Fades out while you drum and dips when another drummer is nearby.
- [x] **NPC outfits:** NPCs and vendors clone a random rig from `ServerStorage.NPCAvatars`, falling back to the painted block body.
  - [x] (Superseded) First tried AI-generated realistic avatars; they rested in an A-pose and looked like they were flying, fixed with `tools/worldkit/AvatarFix.luau`, then replaced by blocky outfits (below).
  - [x] Walk uses the current R15 walk (`913402848`) at speed `WalkSpeed / 8 / (HipHeight / 2)`; NPC stroll speed raised to 7.
  - [x] **Fixed NPCs floating on counters, shelves and tables:** generated avatars have their pivot at the feet, so `Model:PivotTo` placed them ~3 studs high (anchored shopkeepers stayed there). `NPCs.standAt` now places them by the root part. Errand targets are ground-checked by raycast (nothing on top of tables or the fountain). Shop counters moved forward so the shopkeeper fits between the counter and the shelf.
  - [x] **Switched to classic blocky Roblox NPCs with outfits** (user didn't like the realistic AI avatars; place v56). `tools/worldkit/NPCOutfits.luau` → `NPCOutfits.build()` rebuilds `ServerStorage.NPCAvatars` as 19 blocky R15 variants: jeepney drivers (one with a cap), students (boy/girl uniforms), office workers, tinderas (apron), Lola (duster, grey bun), construction worker (hi-vis, hard hat), tambays (sando, "MALIGAYA 23" jersey, shades), nurses (scrubs), casual tees. Uses default R15 animations, so the walk looks normal.
    - Clothing is classic Shirt/Pants templates drawn by `tools/clothing/make_clothing.py` (SVG → PNG with headless Chrome, then uploaded as images). The image ids are in `NPCOutfits.luau`. To add an outfit: draw it in the script, upload, add the id and a variant.
    - Models carry `Outfit=true`; `NPCs.newBody` gives them a random skin tone at spawn. Hair is free catalog hair recolored black/brown/grey; caps and hard hats are built from parts.
    - The old realistic avatars (and the stray Office Worker) are parked in `ServerStorage.OldMap.NPCAvatarsPrevious`. `AvatarFix.luau` is no longer needed (only for those).
    - Playtest: 78/78 NPCs with outfit bodies, 0 off the ground, seated NPCs upright.
- [x] **Indoor NPC visits:** roaming NPCs walk to parts tagged `NPCIndoorSpot`, stay 12–35 s and walk out (`Jobs.NPC.IndoorChance`, `IndoorStay`).
- [x] **Style sample block** off-map at z ≈ 900: Aling Rosa sari-sari (window only), Ihaw-Ihaw stall, Kainan ni Nena carinderia (indoor dining, living quarters upstairs), Kanto Mart 24/7 with parking. **Approved by the user 2026-12-12:** use this style for the whole city.
- [x] **Bigger parking lots:** 12×21-stud stalls, 26-stud aisle, attendant booth at the entrance. Each stall has an invisible marker tagged `ParkingStall` (attributes `Row`, `Col`; LookVector = the way a parked car faces); the booth has a `ParkingBooth` marker.
- [x] **Bukas Pinto customers walk inside** buildings that have `NPCIndoorSpot`s (spots reserved for the door job), stay, and walk out. Buildings without spots still use `Stash`/`Unstash`.
- [x] **Commercial district rebuilt** (place v51): NS side street at x = 0 and EW side street at z = -400 with sidewalks, zebra crossings, trees, lamps and power lines.
  - 11 Bukas Pinto shops: Bangko (counter, guard), Litrato photo studio (was a Lotto outlet; replaced 2026-12-13 so the content rating has no gambling setting), Tibay Hardware, Net Kanto, Panaderia, Labada Express, Sangla pawnshop, Suki Mart (counter, behind a 3-stall parking lot), Bida Burger (counter), Botika (counter), Kainan sa Kanto.
  - 4 food stalls beside the shops (Fishball, Turon, Ihaw-Ihaw, Taho), 2 parking lots, basketball court, small park, barangay hall, gas station (Gasolinahan), ~35 houses.
  - `Jobs.NPC.Areas`: CommercialFront moved onto the avenue sidewalk; new areas on the side streets, the court and the park.
- [x] **Main Avenue district rebuilt** (place v58) with `City.mainAvenue()`.
  - **Streets:** a side street at x = 0 on both sides of the avenue, crossing at Stoplight2 (moved 17 studs west, out of the street mouth). Sidewalks in front of the shops on both sides of the avenue, zebra crossings across the avenue at x = ±16. The tree verges, stoplights and `CarStopPoint`s are kept.
  - **18 Bukas Pinto shops:**
    - Gupit Pogi barbershop, Beauty Ganda salon, Carinderia ni Aling Bebang (counter, new `Carinderia` ShopId in `Shops.luau`: Pandesal, Lugaw, Silog), Tsaan Tayo milk tea;
    - Kapehan, Siomai House, E-Load/GCash, Ukay-Ukay, CP Repair, Padala Center (guard), Panciteria;
    - Agua Refill, Tapsilogan, Sapatos, Mami at Siopao, Ngiti Dental, Maligaya Pension House (3 floors), School Supplies.
  - **Food stalls:** Kwek-Kwek, Halo-Halo, Prutas, Kakanin, Fishball, Lechon Manok.
  - **Also:** 4 parking lots, the San Isidro Parish church (landmark, not enterable), a basketball court, 5 pocket parks/gardens and about 30 houses.
  - **NPC areas:** new `Jobs.NPC.Areas` MainAve*. NPC total is now about 137 (vendors and shop customers included), up from 78; keep an eye on server performance.
  - The first build moved the interior trees/pits to `OldMap.MainAvenue`, split the verge grass and the Plaza-side sidewalk, and set the `MainAvenueCut` attribute so rebuilding doesn't repeat that.
  - Fixed: on 2-floor gable shops the AC unit covered the sign (it now sits high on the top floor; Commercial's Kainan sa Kanto still has the old placement until Commercial is rebuilt).
  - Console: one playtest showed "Asset is not compliant" warnings for 105458959717505 / 127024266628098. No instance or script references them, and they did not appear in the next playtest, so they were transient.
- [x] **Business district rebuilt** (place v60) with `City.business()`.
  - **Streets:** side streets at x = 400 and z = -400 split it into four blocks. The 9 plain tower blocks are parked in `OldMap.Business`.
  - **New kit pieces:** `City.tower` (glass-banded office tower, lobby canopy, rooftop name and antenna; not enterable) and `City.fountain`.
  - **NW block:** Maligaya Corporate Center behind the avenue frontage: Barako Brew cafe, Gadget Fix (phone/laptop repair), Print Hub, a Tusok-Tusok stall and a 3-stall lot. Kwik Mart 24/7 is on the side street.
  - **NE block:** Skyline Tower (tallest, 17 floors) behind a fountain plaza with benches, and a food park on the side street (Ihaw-Ihaw, Shawarma, Buko Juice stalls with tables).
  - **SW block:** Maligaya BPO Hub ("Now Hiring!") with Kainan 24/7, Lugaw Express and Siomai stalls, and a lot.
  - **SE block:** Maligaya Mall (3 floors, enterable, guard, rooftop sign) behind a 5-stall lot, and a Taho stall.
  - **NPC areas:** new `Jobs.NPC.Areas` Business*. The NPC total is now about 169, and the server held 60 fps in Studio (worst frame 21 ms).
  - `B.sign` now uses fewer pixels per stud on boards taller than 3 studs, so big rooftop names fill the board. TextScaled caps at 100 px.
  - **Rojo note:** the Studio plugin disconnected after a playtest. The kit and `Jobs` changes were patched into Studio by hand and match the files; reconnect Rojo before the next session's edits.
- [x] **Shop menus, dine-in and roomier shops** (place v62):
  - **Menus match the shop:** Bida Burger sells Burger, Fries, Burger Meal (and Fast Food), not silog. New foods in `Foods.luau`: Fishball, Crackers, CupNoodles, Siopao, UlamRice, Burger, Fries, BurgerMeal. Sari-sari and Suki Mart sell snacks and bread; the Carinderia sells Ulam + Kanin, Silog, Lugaw. Menu boards in `City.luau` match.
  - **Indoor spots have a `Kind`:** `Queue` (a line at the counter, `Order` 1–3), `Seat` (chairs at tables; `SeatCFrame`, `Table`, `Food`), `Browse` (in front of shelves, racks, display cases, machines, desks). NPCs pick by weight (Seat 3, Browse 2, Queue 1.5) and take the front free place in the line.
  - **Dine-in:** seated NPCs really sit (an invisible Seat is created on demand) and get food on the table that matches the shop (burger, noodles, coffee, bread, meal). The food is 3–7 tiny non-colliding parts per diner (about 12–30 live at once), so there's no lag concern and no need to spawn it only when a player is near. Removed when the NPC leaves. Bukas Pinto customers use the same `NPCs.Occupy` / `NPCs.Vacate`.
  - `Jobs.BukasPinto.MaxInside` 3 → 5.
  - **Shops are 8 studs deeper** (`City.SHOP_EXTRA_DEPTH`). Commercial and Main Avenue rows were shifted to fit; overlap check shows 0 overlaps in Commercial, Main Avenue and Business.
  - **Trees no longer clip buildings:** `City.fixTrees()` moves each clipping tree up to 12 studs to free ground, or parks it in `OldMap.ClippingTrees` (72 moved, 16 removed). **Re-run it after every district rebuild.**
  - Not done yet: the line doesn't step forward when the front customer leaves; the old `SampleBlock` spots have no `Kind`; other eateries/stalls could get their own `ShopId` with a matching menu.
- [x] **Palengke rebuilt** (place v64) with `City.palengke()` (guard attribute `PalengkeCut`; the 24 graybox stalls are in `OldMap.Palengke`).
  - **Pamilihang Bayan market hall** (`City.marketHall`): open-sided steel hall with a corrugated gable roof, entered from the avenue through a "PALENGKE" arch (`City.arch`). Six stall islands by section (Isda, Karne, Gulay, Prutas, Bigas, Tuyo at Itlog) with goods on the counters and hanging meat. 24 vendors and 24 shopper `Browse` spots. A food corner at the back: Palabok, Kakanin and Halo-Halo stalls and 8 dine-in tables (`Seat` spots).
  - **Shops (Bukas Pinto):** Ukay-Ukay (2 floors), Ukay Bodega, RTW Fashion, Bigasan, Kainan sa Palengke (counter, `Carinderia` menu), Gamit Pambahay, Patahian, Tindahan, Lechon Belly, Lugawan, Junkshop (future scavenging sell point?), CP Accessories, Pako Hardware, Botika ng Bayan. Plus 9 food stalls.
  - **Also:** an EW side street at z = -90 ending in a loading yard with two produce trucks (`City.truck`), crates and a 4-stall parking lot; a plaza with umbrella tables; two pocket parks by the public restroom (kept in place).
  - **NPC areas:** `PalengkeNorth`/`PalengkeSouth` replaced by `PalengkeHall`, `PalengkePlaza`, `PalengkeSideSt`, `PalengkeFront`.
  - **Load:** NPCs are now about 231 (102 of them anchored vendors). Server and client both held 60 fps in Studio (worst frames 21 / 27 ms). If it gets heavy on phones, halve the hall vendors (one per island side in `marketIsland`).
  - `Shops` now exports `marker`, `spot`, `browse` and `chairsAround` for open-air builds.
- [x] Moved the old avenue lamp out from in front of the Bangko sign.
- [x] **Plaza rebuilt as the town park** (place v67) with `City.plaza()` (guard attribute `PlazaCut`; old walkways, trees, lamps, benches, the graybox church and sari-sari store are in `OldMap.Plaza`).
  - Lawn over the whole district, a round brick plaza with a **3-tier fountain** (`City.grandFountain`: crown jet, cascades, spouts, light) ringed by 8 benches, planters and lamps.
  - Brick walkways to the four sides plus diagonals; benches and lamps alternate along every walk; palms along the north walk; ~540 trees and shrubs kept clear of paths.
  - **Parish church** (`City.parishChurch`, "Simbahan ng Maligaya"): Spanish-colonial stone facade with a baroque pediment, rose window, saints in niches, twin bell towers with bells, domes and a clock, stained-glass windows between buttresses, clay-tile roof. Enterable: 14 pews, red aisle carpet, chandeliers, raised sanctuary with altar, gold retablo and crucifix.
  - **Also:** a gazebo (`City.gazebo`) on the NW walk, a playground (`City.playground`) NE, the heroes' monument (`City.monument`, "Bantayog ng Bayan") SW, 3 picnic tables by the food court, and a new-style Sari-Sari Store (`ShopId` SariSari) at the NE corner. Kept: begging zone, safe zone, poso, trash cans, food court, restroom, district sign.
  - 63 benches/pews in the park (`City.parkBench`, tagged `Bench`). `City.fixTrees()` re-run (3 moved).
- [x] **Players can sit on any bench:** every bench seat has a "Sit" `ProximityPrompt` (hidden while someone sits; refused while drumming, begging, knocked out or busy).
- [x] **Priests:** `Jobs.NPC.Roles.Priest` spawns 3 priests who stroll only around the church and its patio (`npc.Home`), walk slower, are never premium and are never borrowed by jobs or drum crowds. Outfits `Priest`, `Priest2` (white cassock) and `Priest3` (black) in `NPCOutfits.luau`, chosen by the model's `Role` attribute; clothing drawn by `make_clothing.py` (`cassock_white`, `cassock_black`).
- [x] **Rene Clert Baterbonia memorial** (place v69): the Plaza's SW monument (`City.monument`) is now a painted statue of Rene (`City.reneStatue`), modeled on his memorial statue: blue PILIPINAS #2 jersey and shorts, long white socks, basketball at the hip, looking up. Dark granite pedestal with his name plaque ("Pilipinas #2 • Our MVP • Salamat, Idol!"), flowers and candles.
  - **Pay Respect** (`src/server/Services/Memorials.luau`): a hold prompt on parts tagged `PayRespect` (attributes `HeroName`, `ShortName`). Gives 5 coins (`Jobs.PayRespect.Coins`) and +2 Honor (`Stats.Honor.Changes.PayRespect`) and lights a candle at the statue for 3 minutes. Cooldown 10 minutes, saved in player data (`RespectAt`), so rejoining doesn't reset it.
  - Spelling on the plaque follows the photo caption ("Baterbonia"); change it in `City.monument` / `City.reneStatue` (back of the jersey) if needed.
- [x] **Terminal rebuilt** (place v71) with `City.terminal()` (guard attribute `TerminalCut`; the graybox roof and old waiting chairs are in `OldMap.Terminal`). Main Avenue's avenue now continues straight into the terminal (the x = 224 sidewalk is split at z 376..424).
  - **Jeepney shed** over the 4 `JeepBay` markers (kept in place): corrugated roof on green steel columns, "TERMINAL NG MALIGAYA" sign, route boards per bay (Bayan – Palengke, Centro – Simbahan, Pier – Ilog, Bagong Nayon), a raised platform with 16 benches and a dispatcher booth. 8 jeepneys (`City.jeepney`: chrome hood with horses, painted stripes, open windows, "God bless our trip"): one per bay, three queueing, one driving in.
  - **Food row facing the platform:** Kainan sa Terminal (counter, `Carinderia` menu), Balut, Mais, Siomai and Buko stalls, Pasalubong Center, Tinapayan bakery, and 6 dine-in tables under banderitas.
  - **Also:** TODA tricycle stand with 6 tricycles (`City.tricycle`) and a waiting shed by the entrance; 2 provincial buses (`City.bus`) with a waiting bench row and the Maligaya Bus Lines ticket office (counter); Vulcanizing, Load • GCash, Terminal Lodge, Sari-Sari, Kwek-Kwek and Taho stalls in the outer rows; a 5-stall parking lot, a pocket park, lawns with trees, houses along the map edge. Public restroom kept.
  - **NPC areas:** `Jobs.NPC.Areas` Terminal* (platform, food walk, TODA, bus, park, front sidewalk). ~150 roaming NPCs + 117 vendors; server and client held 58–60 fps in Studio (worst frames 27 / 43 ms).
  - Not done: stall titles are partly hidden by the stall roof when seen from under the shed (all `Shops.stall` stalls do this); jeepneys are static props (a future barker/dispatcher job can use the `JeepBay` markers).
- [x] **Drum crowd fix:** NPCs that are shopping, eating or sitting (`npc.Busy`) are no longer recruited, and crowd places are picked with `NPCs.OpenGround` (floor at the drummer's level with head room, works under roofs), so watchers always walk over instead of "watching" from inside a shop. Side effect: next to busy stalls (Palengke front) the crowd fills slower, since most NPCs there are browsing.
- [x] **West side rebuilt** (place v72): `City.riverside()`, `City.underBridge()`, `City.tambakan()` (guards `RiversideCut`, `UnderBridgeCut`, `TambakanCut`; old decor in `OldMap.<District>`).
  - **Homes:** all 16 `HomePlot` models restyled by `City.restyleHome` (plywood walls, corrugated roofs, plus a `Dressing` model with laundry lines, water drums, tires and a dirt path). Tagged parts (Door, Shower, Banig, Alkansya, FoodShelf, SpawnPoint, SafeZone) were not moved. Playtest: the owner spawns at home, the door opens for them, 80 home prompts, 60 fps on server and client.
  - **Riverside:** dirt lanes between the house rows, river embankment with a pier, 2 bangkas and laundry basins, "Tindahan ni Aling Puring" (`SariSari` menu), a basketball court, 2 kubos, gardens, chickens, buntings, lamps, trees.
  - **Under the Bridge:** the Maligaya Skyway (deck at y 24 over z ≈ -278, piers with murals, a closed east ramp marked "Sarado sa sasakyan"), a court under the deck, cardboard shelters, a fire barrel, string lights, rows of shacks to the south, "Tindahan sa Tulay" (`SariSari`), karitons.
  - **Tambakan:** the 8 old `TrashPile` parts became garbage heaps (2 of them smoking, flies everywhere), mud ground with puddles, a "TAMBAKAN" gate, a tin fence along the map edge, 2 garbage trucks, a junkshop, shacks. The 12 `TrashCan` cans are untouched (the tag count is 15 because of the 3 Plaza cans).
  - **NPCs:** `Jobs.NPC.Areas` Riverside*, UnderBridge*, Tambakan* (lanes, commons, the area under the skyway, the dump roads). `NPCs.randomPoint` now looks under a high deck (hit above y 18), so NPCs walk under the skyway; lower roofs, like homes, still reject the point, so NPCs stay out of player homes.
- [x] **San Isidro church rebuilt** (place v74) with `City.sanIsidro()` (guard `SanIsidroCut`): the enterable Spanish-colonial church (`City.parishChurch`, now with optional `title`/`sub`) reads "PAROKYA NI SAN ISIDRO", with 42 pew sit prompts. The old landmark is in `OldMap.MainAvenue`. The house south of it was nudged 3.6 studs south, and the street tree in front of the doors was moved down the sidewalk.
  - **Priests:** `Jobs.NPC.Roles.Priest.Areas` lists one area per church, each with its own `Count`: 3 at the Plaza church, 2 at San Isidro.
- [x] **Hygiene tips and the empty-Hygiene penalty** (2026-12-13). The tips describe the game mechanic and don't shame the character; they always end with "A wash at home or at the poso fills it back up."
  - **Tips:** client only (`HUD.client.luau`), shown below the stats panel for 9 s when Hygiene is under 40 (`GuardBlockBelow`).
    - **Activity tips:** when you start begging (the `Begging` attribute) or wipe a windshield (`WipePrompt`), you get "Hygiene 30: begging pays 50%." (or "drivers tip"), at most once a minute per activity.
    - **Idle tip:** when you aren't doing anything (no Begging, Drumming, Busy, ActiveJob, KnockedOut or Detained), there are 3 levels: Low (under 40), Very low (under 20, "the langaw found you") and empty (0). A tip shows when Hygiene drops into a worse level, and repeats every 3 minutes while it's still low. A wash resets it, so the next drop warns you again right away.
  - **At exactly 0** (approved): `Stats.Hygiene.EmptyPayout` = 0.15, down from 0.30, for begging and wiping. Wandering NPCs also step around you (`EmptyAvoidRadius` 7) in `NPCs.luau`: `detourFor`, plus `walk` skipping waypoints next to the player. NPCs claimed by a service (giving to a beggar, customers, the drum crowd) still come close, so begging still works. In the playtest, 9 of 12 NPCs passed about 5 studs away at 0; at 100 they all walked straight through.
  - Hygiene doesn't affect Drums or Bukas Pinto.
- [ ] **Cleanup:** delete `ServerStorage.OldMap` (~9,400 parts, including `NPCAvatarsPrevious` and `ClippingTrees`) and `workspace.SampleBlock` (~1,100 parts at z ≈ 935). Nothing at runtime uses them. Place v74 still has both, so they can be recovered from version history.

---

## Next up (in priority order)

### ★ Map rework: compact zone map (planned 2026-12-14, before anything else)
Goal: a smaller, livelier map. **Current reference: the user's second sketch, "Philippine Street Simulator – Game Map Layout: Level-Based Zone Progression"** (it replaces the first sketch, and the user also rejected a T-junction version). Agreed with the user:
- **Remove all old districts and build fresh** with the same kit (`City`, `BuildKit`, `Shops`, `DecorKit`) and the approved cartoon style. Kit builders such as `parishChurch`, `grandFountain`, `jeepney`, `tricycle`, `stall` can be reused; layouts are new.
- **New mechanics come later, one step each.** This rework builds the map with markers for all of them, and rewires only the existing systems.
- **Zone levels are labels only** (user, 2026-12-14): Slums Lv 1, Highway & TODA Lv 5, Church & Plaza Lv 10, Commercial Lv 15, Business District Lv 20. No gates or barriers anywhere; zone signs can show the level. The levels are stored on the `DistrictZone` markers (`Level`, `Title`).
- **Plaza begging stays Lv 1**, so new players still walk to the Plaza to beg. No tutorial drum kit (user, 2026-12-14): drums stay playable anywhere.
- **Two rivers:** the ilog on the slums' west edge (user's choice) and a river between the Plaza/Commercial strip and the Business District.
- **16 plots**, so `Config.MaxPlayers` goes from 12 to 16 (also set it in the game settings).
- **The slums are safe from police:** no patrols and no chases inside.
- **Day-night cycle:** 24-minute day, 16 min of day and 8 min of night.

**Layout v3** (north up; x -600..480, z -250..250):
```
 ilog  Lv1 SLUMS       Lv5 HWY & TODA   Lv10 CHURCH & PLAZA    river  Lv20 BUSINESS
 x-600 -560     -297   TODA  hwy(-194)  -158               170 215  (avenue x 350) 480
  |~~|  plots,        |frontage| || |  church, court,       |~~|  towers   |  | tunnel
  |~~|  eskinita      |road +  | || |  fountain, stalls     |==| river walk (z -120) = street
  |~~|                |terminal|=||= footbridge (z -20)     |~~|           |  |
  |~~|================|========|=++=|=== main road (z 80) ==|==|== bridge ==+==|== tunnel
  |~~|  Starter Street|        | || |  Lv15 COMMERCIAL      |~~|  stage,   |  |
  |~~|  Corner        |        | || |  + VIP parking        |~~|  parking  |  |
```

**Zones**
- **Lv 1 Slums & Player Plots** (x -560..-337, north of the main road):
  - 16 plots along gravel eskinitas, water drums, laundry, a poso, trash cans/heaps for scavenging.
- **Area B: Food Park** (south of the main road, from the ilog to the highway; user, 2026-12-14):
  - Packed with cheap food stalls, monobloc tables and seats: Kwek-Kwek, Fishball, Silog, Burger, Lugaw, Taho, Isaw and similar low-cost food.
  - **TODA tricycle terminal** on its highway side: a tricycle queue, waiting shed and dispatcher, and a `TricycleStand` marker for the Barker job.
  - **Per-player houses:** `Homes.luau` spawns a house from a template onto a free plot when a player joins and removes it when they leave. The plot keeps its `SpawnPoint` / `SafeZone`; the house carries Door, Shower, Banig, Alkansya and FoodShelf.
  - A police-exclusion zone covers the slums: officers never path in, and chases end at the boundary.
- **Lv 5 National Highway & TODA Terminal** (x -297..-158):
  - Straight 4-lane highway at x = -194 with tunnels in the north and south walls, and a **4-way junction** with the main road.
  - **Light cycle:** 30 s green → 5 s yellow (crosswalk ding, Audio API) → 60 s red. Cars stop at the white lines on red, which is when windshield wiping works.
  - **Barangay road:** the old TODA frontage road (x = -324) runs north from the main road and curves into the highway near the north wall. It stays as a local road.
  - **Area A** (between the Barangay road and the highway, widened to about 107 studs by narrowing the slums; user, 2026-12-14):
    - The **Barangay Hall** with the **BARANGAY HALL OF FAME** leaderboards (Total Money Earned, Total Goodjao Points). Its interior looks like a real barangay hall (captain's desk, blotter counter, benches, flags, bulletin board) with **Tanod NPCs**.
    - The **Sari-Sari store, now the box shop:** all box buying (coins and Robux, with the odds panel) happens only at its counter. The Store window keeps VIP and the Kalye Pass. The Bag still lists the boxes you own and opens them.
  - **Footbridge** at z = -20, from the TODA strip into the Plaza.
  - **Jeepney stop** (lay-by, `JeepneyStop` marker) on the Plaza-side curb.
- **Lv 10 Church & Event Plaza** (x -158..170, north of the main road):
  - The church, the fountain, the **3v3 basketball court**, fiesta stalls along the edges, trees, banderitas.
  - **Begging zone** over the whole paved plaza. No begging mats (the user's ruling, 2026-12-14): players beg anywhere on the paving, sitting on the floor.
  - The **Rene memorial statue** with Pay Respect.
  - (The Hall of Fame moved to the Barangay Hall in area A.)
  - **Seasonal event hooks:** `ServerStorage.Events/<Name>` folders with decorations and special stalls. A server attribute `ActiveEvent` clones the matching folder into `workspace.Map.Event` and removes it when cleared.
- **Lv 15 Commercial Strip & VIP Parking** (x -158..170, south of the main road):
  - **Curbside parallel-parking slots** in the main road's south lane (Bantay-Kotse) and a **VIP parking lot** with a `ParkingBooth` (parking attendant job).
  - A row of storefronts (the sketch's "convenience store" block), including **JellyBig**: red and yellow, a big "JellyBig" sign, its own jelly mascot, a Chickenjoy-style menu, no copied Jollibee logo or bee.
  - **Guarded, valuable stores:** door guard with the hygiene check, **no Bukas Pinto**, higher-value shelves for shoplifting later. Proposed: Bangko, Sangla, Botika, CP/Gadget, Mini Mart, JellyBig.
  - **Unguarded stores with Bukas Pinto:** Bakery, Sari-sari, Carinderia, Ukay-Ukay, Barber, Load/GCash, Laundry.
  - **Shoplifting markers:** shelves tagged `ShopShelf` with a `Value` attribute, higher in guarded stores.
- **Lv 20 Business District (Makati/BGC)** (x 170..480, east of the river):
  - Reached by the main-road bridge (the sketch's "gated" bridge: a decorative gate, no real gate) and the river-walk footbridge.
  - Glass towers, an avenue (x = 350) and a side street (z = -120), **luxury parking**, and the **Golden Street Stage** (a stage for drum performances; mechanic later).

**Day-night cycle**
- The server sets an epoch attribute, and a shared clock module computes the time of day from it, so all clients stay in sync with nothing sent per frame. Same pattern as `TrafficMath`.
- 06:00–18:00 takes 16 real minutes and 18:00–06:00 takes 8.
- At night, lamps, windows and neon signs turn on.
- An `IsNight` attribute is there for future features (night events, NPC counts, shop hours). Nothing in gameplay changes yet.
- This replaces the golden-hour lighting ruling. The old golden-hour look is now the 15:30–17:30 keyframe; the server starts at 09:00.

**Progress:**
- [x] **Step 1** (2026-12-14). Rollback point: **place v97**, the last version with the old map.
  - The old map (`workspace.Map`, 47k parts) and `workspace.SampleBlock` were untagged (tags saved in `OldTags`) and moved to `ServerStorage.OldMap.PreRework`.
  - Tags the code needs: `BeggingZone`, `Bench`, `BukasPintoDoor`, `GuardSpot`, `GuardBarrier`, `HomePlot` (+ `HomeDoor`/`Shower`/`Banig`/`Alkansya`/`FoodShelf`/`Spawn`), `NPCIndoorSpot`, `VendorSpot`, `ShopCounter`, `PayRespect`, `Poso`, `SafeZone`, `TrashCan` (`District` attribute = loot table), `Stoplight`, `CarStopPoint`, `JeepBay`, `ParkingStall`, `ParkingBooth`, `StraySpawn`, `DistrictZone`.
  - Code tied to coordinates: `Jobs.Traffic.Lanes` (runs along X today; the highway runs along Z), `Jobs.NPC.Areas`, `Jobs.Police.Areas`, and the priest areas.
- [x] **Step 2: shell**, built by `tools/worldkit/Town.luau` → `Town.shell()`. **Town uses North = -Z, East = +X**, so a top-down view with north up matches the sketch; `City.luau` used North = +Z.
  - History: v99 (first layout), v100 (T junction + curved highway; the user said that was still wrong), **v101 = layout v3** from the level-based sketch.
  - v101 contents:
    - **Highway:** 4 lanes, straight at x = -194 (`Town.HighwayPath`), tunnels in the north and south walls.
    - **Main road** at z = 80 across the whole map: from the ilog, through the 4-way junction, between the Plaza and Commercial (with a parking lane on the south side, z 92..100), over the river bridge, into the east tunnel.
    - **Markings:** zebras and white stop lines at the junction (`StopLine` parts, `Dir` S/N/E/W; cars drive on the right).
    - **TODA frontage road** (`Town.TodaPath`): straight north from the main road at x = -284, a 40-radius curve, then it merges into the highway at z = -230.
    - **Jeepney bay** at z -120..-60 with a `JeepneyStop` marker.
    - **Footbridge:** covered, at z = -20.
    - **Business district:** avenue at x = 350 and side street at z = -120, each with tunnels; the river walk at z = -120 crosses from the Plaza.
    - **Rivers:** the west ilog and the east river (terrain water, embankments, railings, invisible bank barriers open only at the bridges).
    - **Walls:** 32-stud perimeter walls with invisible caps.
    - **Zones:** `DistrictZone` markers carry `District`, `Level` and `Title`.
  - **v102:** the user approved v101 and asked for area A to be wider; the Barangay road moved from x = -284 to x = -324 (slums now x -560..-337).
- **Step 3 Church & Plaza: done; the user approved it (place version 105, mats removed by 109).**
  - Builder: `tools/worldkit/TownPlaza.luau` (`require(WorldKit.TownPlaza).build()` rebuilds `Map.Zones.Plaza.Build`; about 5,100 parts).
  - **Layout:**
    - church (north-west) facing the fountain;
    - "PISTA SA MALIGAYA" event stage, with a stone promenade from the fountain;
    - north row of 10 fiesta stalls and tents;
    - playground;
    - full 3v3 court (east) with bleachers, light towers and a scoreboard;
    - gazebo;
    - 3-tier fountain under a banderitas canopy;
    - Rene's memorial (west);
    - 3 garden beds and 5 tree planters;
    - restroom (east) and a poso (west);
    - 5 vendor carts (sorbetes, taho, lobo, mais, cotton candy);
    - food-court tables;
    - south row of 15 food stalls and tents;
    - "PLAZA MALIGAYA" arch from the main road.
  - **Tags:**
    - existing systems: `Bench`, `VendorSpot`, `ShopCounter` (KwekKwekStall ×2, LugawStall ×2), `Poso`, `TrashCan` (District Plaza), `PayRespect`, `BeggingZone` (the whole paving), `SafeZone` (110×110 around the fountain only);
    - markers for later: `Hoop` ×2 (`Side`), `CourtSpawn` ×6 (`Team`), `EventStage`, `BasketballCourt`.
  - **Begging pose** (the user asked for a proper seated pose): a floor-sit animation (cross-legged, sign held at the chest, gentle sway). It was made with Studio's animation generator and published to the owner's account as `rbxassetid://123319034277116` (`Jobs.Begging.SitAnimationId`). `Begging.luau` plays it on the beg seat. About 0.4 s later it lifts the seat until the lowest hip, leg or foot centre is `SitHipClearance` (0.25) above the ground, so every avatar size sits flat. Checked in a playtest: begging works, standing up stops the pose and removes the sign.
- **Step 4 Commercial strip: done; the user approved it (place version 109).** The Bangko counter now has `ShopId` Bangko, so the coin holder upgrades work there.
  - Builder: `tools/worldkit/TownCommercial.luau` (`require(WorldKit.TownCommercial).build()` rebuilds `Map.Zones.Commercial.Build`; about 6,400 parts).
  - **Layout, north to south:**
    - 14 curbside slots in the main road's parking lane, tagged `CurbParking` (`Index`; LookVector = the way the car faces, east);
    - **Row A** facing the main road: Bangko*, Panaderia, Botika*, Carinderia, Ukay-Ukay, Suki Mart*, Barberya, Gadget Hub*, Labada, then the driveway (x 58..76), Sangla*, E-Load and **JellyBig***;
    - the **Paseo**, a pedestrian lane (z 140..154) with string lights, benches, and taho and sorbetes carts;
    - **Row B** facing the Paseo: Tibay Hardware, Litrato, Net Kanto, KwikMart*, Kapehan, a lane with a "TIANGGE" arch, Padala*, Panciteria, Siomai House, Refilling;
    - a back alley with 4 dumpsters (`TrashCan`, District Commercial) and a delivery truck;
    - **Shoppers' parking** behind Row B (replaced the back alley and the Tiangge bazaar, user 2026-12-15, place version 123): 34 `ParkingStall`s (Lot "Shoppers") in two rows like the VIP lot, an attendant booth, a "PAY PARKING" arch at the driveway and a "PARKING" arch on the Row B lane; the 4 alley trash cans sit at its corners. Rebuild only this part with `require(...TownCommercial).rebuildBackLot()`. NPC area `CommercialParking` replaces `CommercialAlley` and `CommercialTiangge`;
    - east of the driveway: the JellyBig terrace (tables and the "Hi! I'm Jelly!" mascot statue) and the **VIP parking** lot (14 `ParkingStall`s and the `ParkingBooth`) under a "VIP PARKING" arch.
  - **Guarded shops (\*):** door guard, no Bukas Pinto. `Shops.build` now gives guarded shops a door (the guard needs it) without the `BukasPintoDoor` tag. Each shop model has a `Guarded` attribute.
  - **Shoplifting markers:** `ShopShelf` on shelf models with `Value` (guarded 20, open 6); the values are placeholders.
  - **JellyBig:** a red and yellow 2-storey restaurant. Signs: "JellyBig • Langhap-Sarap na Saya!", plus a rooftop sign and a sign on the back. Its own mascot "Jelly" (a red jelly with a yellow "J" cap) waves from the roof and on the terrace, and a mascot-face medallion is on the facade. The menu board has JellyChicken, Spaghetti, Burger and Pie. There's no Jollibee logo, bee or trademarked menu name. New shop id `JellyBig` (FastFood, BurgerMeal, Burger, Fries) in `GameData/Shops.luau`.

- **Step 5 Slums: done (place version 111).**
  - Builder: `tools/worldkit/TownSlums.luau` (`require(WorldKit.TownSlums).build()` rebuilds `Map.Zones.Slums.Build` and `ServerStorage.HomeTemplates`).
  - **Layout:**
    - two gravel eskinitas (x -513, x -437) run north from the main road, each with a "PUROK MALIGAYA • Lv 1" arch at its mouth;
    - two cross lanes (z -157, z -21) and a riverside boardwalk;
    - **16 plots** in four columns of four, facing the alleys (lots 28×32 with bamboo fences and a "LOTE N" sign);
    - **Starter Corner** by the main road: the Tindahan (new food-only `ShopId` Tindahan, because `SariSari` is the box shop), a poso, a half court and a videoke shed;
    - a small dump in the north with 2 heaps and 4 `TrashCan`s (District Tambakan, so better loot);
    - NPC shacks along the ilog and the Barangay road, bangkas in the ilog, laundry over the alleys, lamps.
  - **Per-player houses:**
    - Each permanent plot (`HomePlot`, `PlotId`) has `Lot`, `HouseAnchor`, `SpawnPoint`, `SafeZone` and its sign.
    - The house (walls, door, shower stall, banig, alkansya, food shelf, table, chair, shack dressing) is in `ServerStorage.HomeTemplates` (`House1..3`), with its tags stashed in a `SpawnTags` attribute.
    - `Homes.luau` clones a template onto the anchor on join. It restores the tags and `PlotId`, paints walls, roof and door per plot (`Paint` attribute), and sets up the prompts. It destroys the house on leave.
    - Checked in a playtest: the house spawns with its prompts, the owner's door opens on their own screen, and leaving removes the house and every home tag.
  - `Config.MaxPlayers` is now 16. **Also set Max Players to 16 in the Creator Hub game settings.**
  - The Slums zone rectangle, Area B's zone and the police exclusion were done in step 8.
- **Step 6 Area A and area B: done (place version 114).**
  - Builder: `tools/worldkit/TownAreas.luau` (`require(WorldKit.TownAreas).build()` rebuilds `Map.Zones.Highway.Build`).
  - **Area A** (x -317..-230):
    - **Rebuilt 2026-12-15 (place version 121; user: face the highway, bigger and taller, one compound, walkable upstairs, CRs, offices, session hall, parking with vehicles, no grass park, trees in rows).** Rebuild only this area with `require(...TownAreas).rebuildAreaA()`. North to south, all fronts facing the highway:
      - **Barangay vehicle bay** off the merge road: patrol car, "RONDA" tricycle, a pickup.
      - **Tanod Outpost** (north wing): desk with a radio, lockers, the ronda schedule; `TanodSpot`s inside and at the door.
      - **Barangay Hall**, 2 storeys of 14 studs, balcony portico over the door. Ground: the **BARANGAY HALL OF FAME wall** (two boards tagged `HallOfFameBoard`, `Stat` = `LifetimeCoins` "Total Money Earned" / `LifetimeHonor` "Total Goodjao Points", each with a SurfaceGui `Leaderboard` holding `Title` and `Row1..Row10` with `Name` and `Value` labels; step 10 fills the rows), trophy shelf, the "BLOTTER • INFORMATION" counter, a waiting area with the "ANUNSYO" board, and men's and women's **comfort rooms** whose sinks are tagged `Poso`. Stairs along the back wall go up to the **session hall** (long table, seal, flags) and the offices of the **Punong Barangay**, **Secretary** and **Treasurer**. `NPCIndoorSpot`s on both floors (pathfinding up the stairs checked). The hall is a `SafeZone`.
      - **Barangay Health Station** (south wing, now enterable): registration counter, waiting benches, an exam bed behind a curtain, a medicine cabinet.
      - A covered walkway joins the three fronts. The forecourt has the flag, two stone markers ("BRGY. MALIGAYA", "HALL OF FAME"), one row of trees in sit-on planters and benches.
      - **Parking lot** (8 `ParkingStall`s, Lot "Barangay") with the barangay ambulance and staff cars, entered from the Barangay road. Parked cars come from `CarModels` (no driver or grime) with an invisible collider.
      - Back side: water tank, generator, trees and lamps in straight rows. The poso is now between the Sari-Sari and the footbridge stairs.
      - NPC areas in `Jobs.NPC.Areas`: `BarangayForecourt` and `BarangayParking` replace `BarangayPark` and `HallForecourt`.
    - **Tanods**: 5 `TanodSpot` markers (hall door x2, blotter counter, Tanod Outpost inside and at the door). `Services/Tanods.luau` puts a Role "Tanod" NPC on each. They only stand for now.
    - **Sari-Sari store** on the main road (x -313..-287, z 30..52): `Shops.build` with Bukas Pinto, its counter is `ShopId` SariSari (the box shop: it already shows "Buy food" and "Gacha boxes"), with mystery box displays and a "MYSTERY BOX!" sign out front.
  - **Area B** (z 102..246):
    - **Food Park** (x -556..-306): 38 stalls on three sides. 26 sell food through new or existing `ShopId`s: KwekKwekStall, Silogan, BurgerStand, LugawStall, IhawIhaw, Siopaohan, Carinderia. The new ids are in `GameData/Shops`. Buko juice, halo-halo, turon and sago't gulaman stalls are decorative.
      - Also: string lights, banderitas over the aisle, the "FOOD PARK" arch, a hugasan sink, trash cans (District FoodPark) and a river wall.
      - Seating redone 2026-12-15 (place version 120; user asked for half the tables, uniform modern colours, a big tree in the middle): a big tree in a round planter in the middle of the aisle, ringed by 8 benches, light bollards and string lights that run out from the tree. 16 white round tables (cream umbrellas, 64 teal chairs) and 6 wooden picnic tables in a staggered grid, plus planter boxes and 8 trash cans. Rebuild only this part with `require(...TownAreas).rebuildFoodParkCourt()`.
    - **TODA terminal** (x -304..-230): two tricycle queue lanes (about 22 tricycles), the dispatcher booth, the PAMASAHE fare board, the "TODA TERMINAL" arch and a waiting shed. The `TricycleStand` marker is in front of the shed (x -243.5, z 150).
  - **Highway**: lamps on both sidewalks (skipping the footbridge and the junction), and the "JEEPNEY STOP" shed with benches on the Plaza-side sidewalk by the bay (x -152, z -90).
  - Checked in a playtest: 4 tanods spawn, the counters have their prompts, and there are no new console errors.
  - Area B's `DistrictZone` (FoodPark) was added in step 8.
- **Step 7 Business District: done (place version 116).** Step 6 was approved when the user said "Continue".
  - Builder: `tools/worldkit/TownBusiness.luau` (`require(WorldKit.TownBusiness).build()` rebuilds `Map.Zones.Business.Build`).
  - **Bridge gate:** the "MALIGAYA BUSINESS DISTRICT • Lv 20" gate (marble pillars, gold beam) at the east end of the main-road bridge. It is decoration only and has no barrier.
  - **NW block:** Maligaya Corporate Center and Sunrise Tower on the side street.
  - **NE block:** Skyline Tower (18 floors, the tallest) with a fountain.
  - **West block:** a fountain park with hedges and benches, and the **Golden Street Stage** plaza.
    - The stage faces east: gold columns, a lighting truss with spotlights, speakers and a backdrop sign.
    - Its gold `PerformSpot` is tagged `GoldenStreetStage` (for the drum performance mechanic later).
    - Bleachers with benches face the stage.
  - **East block:**
    - **Bida Burger**: guarded, its counter is `ShopId` BidaBurger, and it has a menu board.
    - **Barako & Co.** coffee shop: guarded, no counter.
    - **Banco Maligaya** Bank Tower.
    - **Luxury parking**: `B.parking` with 8×2 stalls, `ParkingBooth` at the entrance by the main road, and a "LUXURY PARKING" arch.
  - **SW block:** Grand Maligaya Hotel with flags. **SE block:** The Residences condo tower with gardens.
  - **Streets:** lamps on every walk, trees along the avenue, trash cans (District Business).
  - The towers can't be entered (`City.tower`).
  - Checked in a playtest: both new guards spawn by their doors and the Bida Burger counter has "Buy food".
- **Step 8 Rewire systems: done (place version 118).**
  - **Traffic** (`Traffic.luau`, `Traffic.client.luau`, `Jobs.Traffic`):
    - Lanes are general now: `Axis` ("X"/"Z"), `C` (the fixed coordinate) and `Stops` (stop-line positions). Car models carry `Axis` and `C` instead of `Z`.
    - 4 highway lanes (southbound x -213.5 / -200.5, northbound -187.5 / -174.5), 4 cars each. Cars fade in and out inside the tunnels. They stop at the map's painted stop lines (z 56 southbound, z 112 northbound).
    - Cycle **30 s green / 5 s yellow / 60 s red**.
    - Stoplights: overhead poles with one housing per lane, built by `TownAreas` (`junctionLights`), tagged `Stoplight` and facing the traffic they control. `Traffic` adds the lamps on the housing's front. The old runtime road paint is gone.
    - **Crosswalk ding** on yellow: Audio API, one `AudioPlayer` wired to an `AudioEmitter` on each stoplight; asset `rbxassetid://79138466370636` ("ding", Creator Store). The user should listen to it once.
    - Checked: all 16 cars queue at red, the lamps light, and the ding loads and plays.
  - **Wiping** needed no change (no coordinates).
    - **No main-road traffic** yet: only the highway has cars, as the plan says. Cross traffic would need a second light phase.
  - **NPC areas** (`Jobs.NPC.Areas`): 34 new rectangles over every zone; their `Spawn` values add up to 90 roaming NPCs.
    - In the playtest there were 108 roaming NPCs (with the Bukas Pinto shoppers), 3 priests, 4 police, 10 guards and 4 tanods.
    - There were also **126 vendors**, one per `VendorSpot` (food park stalls, tents and so on; the 32 tiangge vendors are gone since 2026-12-15). Check this in the step 11 performance pass.
  - **Priests:** one group of 3 at the Simbahan (x -112..-64, z -220..-140).
  - **Police:**
    - Patrol areas: Plaza, PlazaMainWalk, JeepneyStop, CommercialFront, CommercialPaseo, AreaA, FoodPark, BizAveWest, BizStagePlaza, BizMainN.
    - **Slums no-chase zone** (`Jobs.Police.NoChaseZones`, x -560..-337, z -250..58): a chase ends when the player crosses in (the officer says a `NoChaseLines` line), and nobody is dispatched after a Wanted player standing there. Checked: the chase ended 0.4 s after crossing.
  - **Bukas Pinto** skips any tagged door whose building has a `GuardSpot`, on top of `Shops.build` not tagging guarded doors.
  - **Begging zone:** unchanged. The Plaza `BeggingZone` (306×282) covers the paving.
  - **Zones:**
    - `Town.Zones` fixes: Slums ends at the main road (z 58); Highway covers the whole west row; new **FoodPark** (Lv 5, "Food Park & TODA Terminal"). The smallest containing rectangle wins.
    - `Town.markZones()` re-creates only the `DistrictZone` markers.
    - New `Zones.client.luau` shows a "Lv N Zone / <Title>" banner when you enter a district.
  - **Onboarding:** goal 2 now says "Walk east to the Plaza: cross the footbridge over the highway". Comments that mentioned Main Avenue are updated.

**Build order** (save the place after each step, and the user reviews screenshots at ★):
1. **Prep:** reconnect Rojo, save the place and note the version (the rollback point), then list every tag the systems need.
2. ★ **Shell:** ground, walls, rivers, roads with tunnels, bridges, footbridge, zone boundaries.
3. ★ **Church & Plaza:** church, fountain, court, stalls, memorial. *(Done.)*
4. ★ **Commercial strip:** storefronts, JellyBig, curbside parking, VIP lot, shelves. *(Done.)*
5. **Slums:** plots, the house template and the per-player spawn and despawn in `Homes.luau`. *(Done, place version 111.)*
6. ★ **Area A and area B:** the Barangay Hall (Hall of Fame boards, interior, Tanods) and the Sari-Sari box shop; the food park with the TODA terminal; the jeepney stop shed and highway lamps. *(Done, place version 114.)*
7. **Business District:** towers, luxury parking, the Golden Street Stage, the decorative gate on the bridge. *(Done, place version 116.)*
8. **Rewire systems:** *(Done, place version 118.)*
   - traffic and wiping;
   - `Jobs.NPC.Areas`, priests, police areas and slum exclusion;
   - guards, with Bukas Pinto skipping guarded shops;
   - the begging zone;
   - zone names, levels and signs;
   - the onboarding goals that mention old places.
9. **Day-night cycle.** *(Done, place version 126.)*
   - `Shared/DayNight.luau` (clock + look keyframes), `Services/DayNight.luau` (epoch, `ClockHour`/`IsNight` attributes), `client/DayNight.client.luau` (lighting + light switching).
   - Outdoor lights carry the `NightLight` tag. The server re-tags at startup by rule (parts named `Bulb`, neon parts in `StringLights`/`Bollard`, lights under sign `Board`s and in the church, court, kiosko, restroom, fountain, stages and Bantayog), so rebuilt areas need no manual pass. Indoor `CeilingLight`s and vehicle lights stay on.
   - Debug: `DebugCommand:Invoke("time", 21)`.
10. **Hall of Fame and box shop.** *(Done, place version 126.)*
   - Saved stats `LifetimeCoins` (job pay that went into the holder; not Pickpocket, Stealing or Debug) and `LifetimeHonor` (Honor gains only).
   - `Services/HallOfFame.luau`: OrderedDataStores `HallOfFame_LifetimeCoins_v1` / `HallOfFame_LifetimeHonor_v1`, keyed by UserId. It writes on join, every minute when changed and on leave, and refreshes both boards every minute (players in the server are merged in). Debug: `DebugCommand:Invoke("fame")`.
   - **User to do (published game only):** register `HallOfFame_LifetimeCoins_v1` as the experience leaderboard in Creator Hub if you want Roblox's built-in Friends/Global tab.
   - Boxes are bought only at the Sari-Sari counter. The server refuses Robux box products away from a vendor, the Store window shows a "Gacha boxes" info card, and the Bag shows Robux rows only at the counter. The purchase flow itself still needs a playtest at the counter.
11. **Playtest pass:**
    - every tagged system works;
    - NPC count fits the smaller map (about 80–100);
    - fps on server and client, and phone performance.
12. **Clean up:** delete the old map, `ServerStorage.OldMap` and `workspace.SampleBlock` (needs the user's OK), then update this file.

**Later, one step each (new mechanics):** the Barker job (jeepney stop and TODA), Bantay-Kotse / parking attendant (needs NPC cars that park), shoplifting, 3v3 basketball, the Golden Street Stage, the first seasonal event.

**Confirmed by the user 2026-12-14:**
- JellyBig has a guard, so it has no Bukas Pinto.
- Leaderboard rules:
  - Money Earned counts every `Coins.Pay` payout, excluding stolen and pickpocketed coins.
  - Goodjao Points count Honor *gains* only.
  - Both start at 0 for everyone when this ships.
- Shoplifting keeps the content rating answer "realistic crime techniques: No". It's a prompt-based game mechanic that doesn't show how to shoplift in real life, the same as pickpocketing.

### ★ Move to the dev account: checklist (checked 2026-12-15)
OK: the dev account owns the game, Rojo is in sync (every repo script is present), the map came across (19.4k parts), StreamingEnabled is on, API access works (DataStore probe OK), Team Create is on, the description is set, and there are no packages.
- [x] Server size set to 16 via Open Cloud.
- [x] VIP pass and 7 dev products recreated under the new game at the same prices; IDs swapped in `Config.luau` (VIP 2121338059; products 3746159577/578/585/632/634/635/655). They use the default icon for now.
- [x] Drum music re-uploaded from the original mp3 under the dev account: `139634022787251` (approved, same 13.607 s length), set in `DrumSongs.luau`.
- [x] New animations under the dev account, redone from the user's reference pictures (2026-12-15):
  - **Begging** `105895496060827` (Studio generator): cross-legged floor sit holding the sign up in both hands, a paper cup (`BegCup`) on the ground in front.
    - The sign is built only after the pose settles, from this avatar's real hand positions: as wide as the gap between the hands (`SignMinWidth`..`SignMaxWidth`), just in front of both hands so nothing clips through the writing, welded to the right hand.
    - "PA-LIMOS PO" in capitals; the SurfaceGui uses `SizingMode = PixelsPerStud`, otherwise the text renders tiny.
  - **Drums** `88503264339827`: a strapped cluster of 4 tin cans at the hip (like real street can drummers), replacing the single drum.
    - The generator can't do fast repeated hits, so this loop was built with IK in Studio: 8 hits per 2 beats (16th notes, about 10 hits a second across both hands), at 152.5 BPM.
    - Pose data and a JSON → `.rbxmx` converter are in `tools/animations/`, uploaded via Open Cloud as an Animation.
    - Keyframes are named `Hit_<can>_<hand>`. `src/server/RigPose.luau` reads them and works out where this avatar's palms land, so the cans go exactly there on any body size; it falls back to `Jobs.StreetDrums.Cans`.
    - The track plays at song tempo / `AnimationBeat` and starts phase-aligned to the song's beat.
  - Verified in Play: palms land within 0.02 studs of every can head's centre, and the hands stay behind the sign through the whole loop.
  - Unused generated clips sit in `ServerStorage.RBX_ASSISTANT_ANIMGEN` and can be deleted.
- User ruling (2026-12-15): **leave the old account out** (no access grants from it). The UI icons will be replaced soon, so don't re-upload them.
- [ ] About 170 images and meshes still credited to the old account: UI icons (to be replaced), clothing templates, NPC avatar meshes and SurfaceAppearance maps. They are Open Use, so **they still load**.
- [ ] Content questionnaire: the age rating still shows as unspecified; finish and submit it.
- [ ] Re-check the `tools/blender/exports` upload approval (Studio MCP Permissions) before the first upload.

### ★ Asset polish: real 3D meshes from Blender (started 2026-12-15)
User decisions (2026-12-15): **Blender only** (no Meshy: not free/unlimited), **semi-realistic** look, one asset type at a time, **trees first** (species really found in Filipino cities, with variety and wind sway).
- **Pipeline:** Blender 5.3.1 (winget). Asset scripts in `tools/blender/assets/<name>.py`, built headless with `tools/blender/build.ps1 <name>`. Helpers: `rbx.py` (1 Blender unit = 1 stud, triangle check against the 20k limit, GLB export, preview renders), `textures.py` (numpy bark and leaf-spray textures), `trees.py` (seeded tree generator with species presets). Outputs go to `tools/blender/exports/` (gitignored, approved as the upload folder in Studio MCP Permissions).
- Uploads go to the dev account (user 12194565041), which owns the game since 2026-12-15.
- [x] Acacia / rain tree: 3 variants (`tree_acacia_A/B/C.glb`), about 38 studs wide, 22 tall, 5–6.6k tris each. Trunk mesh + one canopy mesh per main limb (for sway). Waiting for the user's review of `tree_acacia_preview.png` / `_closeup.png`.
- **Performance rule (user, 2026-12-15): nothing may make phones or low-end PCs lag much.** Budgets for trees:
  - ≤ ~3.5k triangles per tree (the acacia is 5–6.6k, mostly thin bark tubes hidden by leaves: trim those).
  - Textures shared across variants (one bark, one leaf map per species).
  - Canopies with CanCollide/CanTouch/CanQuery off; trunk collision as a simple box or hidden cylinder.
  - Wind sway on the client only, for trees within ~80 studs, and off at low graphics quality. Distant trees stay static (possibly SLIM).
  - Christmas lights glow-only (Neon, no PointLights except at most one centrepiece). Bulbs merged into 2–3 meshes per tree; twinkle by alternating the groups.
  - Measure fps on phone emulation before replacing the 141 trees.
- [x] Known: a visible collar where the limbs leave the trunk (fixed 2026-12-15).
- [ ] Christmas lights: Blender exports bulb positions per variant (data, not mesh); Roblox builds them, on at night (`NightLight`) and only during the Christmas event (`ActiveEvent`).
- [x] Talisay (2026-12-15): 3 variants (`tree_talisay_A/B/C.glb`), about 32 studs wide, 23–25 tall, 3.9–5.2k tris. Straight trunk with 5–6 flat tiers (pagoda shape), leaf rosettes along the tier limbs, about 7% of rosettes with red/orange leaves. One canopy mesh per tier. The generator gained `tiers`, `card_mode = "rosette"`, `leaf_levels`, a 2-column leaf atlas (`atlas_cols`, `alt_leaf_chance`) and `textures.leaf_rosette`. Waiting for the user's review.
- Bark colour ruling (user, 2026-12-15): Philippine city trees should read **brown to dark brown**, not grey. Previews now render with the "Standard" view transform so colours match Roblox.
- [x] Narra (2026-12-15): 3 variants (`tree_narra_A/B/C.glb`), about 34–40 studs wide, 26–28 tall, 4.8–6.1k tris. Buttressed trunk, 3–4 rising limbs plus a central upright `leader` limb (the user asked to fill the hollow top centre), a full dome with weeping outer twigs; half the leaf sprays hang (`card_hang`, `card_hang_share`), the rest rise. Pinnate sprays of alternate, pointed oval leaflets (`leaf_spray` with `alternate`, `leaflet_taper`). Per-level `droop` added to the generator. Waiting for the user's review.
- [x] Fire tree / caballero (2026-12-15): 3 variants (`tree_firetree_A/B/C.glb`) with different bloom (60% / 35% / 10% of leaf cards flowering, via the new per-variant `overrides` argument of `trees.build`). About 37–40 studs wide, 18–19 tall (the lowest, widest crown), 4.4–5.9k tris. Fern-like bipinnate leaves; leaf atlas tile 2 adds red-orange flower clusters (`textures.flower_clusters`). Waiting for the user's review.
- [x] Banaba (2026-12-15): 3 variants (`tree_banaba_A/B/C.glb`), bloom 45% / 30% / 12%. About 24–34 studs wide, 27 tall, 3.6–3.8k tris (the lightest so far). Rounded crown with a central leader, smooth brown bark with tan peel patches, big opposite oval leaves, upright purple flower cones (`textures.panicles`). Waiting for the user's review.
- Lights are parked (user, 2026-12-15): trees first.
- [x] Coconut palm (2026-12-15): new generator `tools/blender/palms.py` (presets in `PALMS`), asset `assets/palm_coconut.py`. 3 variants (`palm_coconut_A/B/C.glb`), about 24 studs wide, 35–37 tall, **only 2.2–2.4k tris**. Leaning, curved, ringed trunk (`textures.palm_trunk`) with a swollen base, 24–28 folded-ribbon fronds (`textures.frond_atlas`: green | dead brown), 2–3 dead fronds hanging, green/brown coconuts. Fronds split into 3 sway groups (`Canopy1..3`); coconuts are a separate `Coconuts` mesh. Waiting for the user's review.
- [x] Royal palm (2026-12-15): `palms.py` preset `royal`, asset `assets/palm_royal.py`. 3 variants (`palm_royal_A/B/C.glb`), about 22 studs wide, 35 tall, **1.6–1.7k tris**. Straight trunk with a slight mid bulge (`mid_swell`), warm tan with faint rings (`palm_trunk` `ring_strength`), glossy green crownshaft (second material on the Trunk mesh, `crownshaft` preset key), 20–23 feathery fronds, no dead fronds or nuts. For the Business District. Waiting for the user's review.
- **Species set (7 × 3 variants = 21 models):** acacia, talisay, narra, fire tree, banaba, coconut palm, royal palm. Suggested placement: acacia/narra in the Plaza and parks, fire tree in open areas (its outer limbs dip to 6–8 studs), banaba along sidewalks and the commercial strip, talisay in the slums and the food park, coconut palms by the rivers and in the slums, royal palms on the Business District avenues.
- [x] Rough spots fixed (2026-12-15): main limbs start deeper inside the trunk (no collar ring, all broadleaf species) and the acacia's trunk tapers to match (`trunk_taper` 0.6); the talisay's top tier sits at the trunk tip (`end` 0.97) with a thin leader top (`trunk_taper` 0.2).
- [x] **Uploaded and on the map (2026-12-15, place version 15 on the dev account).** The game moved to the dev account directly, so the 21 models were uploaded there (no group); all approved. IDs in `tools/worldkit/TreeAssets.luau`.
  - `tools/worldkit/TreeLibrary.luau`:
    - `build()` loads them into `ServerStorage.TreeModels` (`acacia_A` …). It also repairs each import: leaf cards get an alpha-cutout `SurfaceAppearance` (the import showed them as solid squares); variants B/C reuse variant A's images; the palms' plain colours are set (coconuts, crownshaft; the importer left them grey). Each model gets an invisible base `Collider` cylinder, the only solid part; trunk and canopies don't collide. Pivot = trunk base. Tag `MeshTree`, `LevelOfDetail = SLIM`.
    - `replaceMap()` swaps every part-built `Tree`/`Palm` under `workspace.Map` (141) and parks the old ones in `ServerStorage.OldMap.PartTrees` (each new tree has a `ReplacedTree` ObjectValue). `restoreMap()` undoes it.
      - **Species by zone:** Plaza acacia/narra/fire tree; banaba in planters, garden beds, Commercial, Area A and Business; talisay in the Food Park and at the TODA terminal; narra as the Food Park centrepiece; coconut palms everywhere except royal palms in Business.
      - **Size:** about 1.35× the old tree's height (palms 1.5×), at most 22 studs wide in planters. Each crown is tested against buildings, lamps and tents, nudged up to 8 studs and shrunk to 0.5× if needed. Result: 51 shrunk, 40 moved, 24 still touch something (mostly lamp poles, the perimeter wall or tents behind them).
  - `src/client/TreeSway.client.luau`: canopies within 80 studs of the camera sway (30 Hz, one `BulkMoveTo`); off below graphics level 4.
  - Playtest: 60 fps, worst frame 22 ms in the Plaza. The console showed "Asset content representation is being generated" for the new meshes; that's Roblox processing fresh uploads and is transient.
- [ ] Phone fps check (Device Emulator / a real phone) with the new trees and stalls.
- [x] **Food stalls (2026-12-15, place version 17):** Blender stall kit `tools/blender/assets/stall_kit.py` (new texture helpers in `tools/blender/surfaces.py`: planks, painted plywood, corrugated roofing, brushed steel, a prop colour palette). It's one model, asset `86712239363068`, about 8k tris in all; a stall uses 6–7k.
  - **Pieces:** a wooden post-and-rafter frame, a rusty corrugated roof (two overlapping sheets), a painted plywood back wall with side panels, a plank counter with a stainless top, counter goods (trays, jars, sauces), a back shelf (pots, plates, water drum, stool stack), and a charcoal grill (ihaw) or a fishball fryer cart with an LPG tank.
  - `tools/worldkit/StallKit.luau`:
    - `build()` loads the kit into `ServerStorage.StallKit`. The GLB arrives turned half a turn, which it corrects; it also switches TextureID to SurfaceAppearance so tinting works.
    - `convert(stall)` swaps a part-built 11×8 `Shops.stall` for the meshes, tinting Roof/Wall/Counter with the stall's old colours (`SurfaceAppearance.Color`). It keeps the pad, Sign, CeilingLight, VendorSpot, the grill glow and smoke, and the Counter body: invisible now, but it still holds ShopId, ShopCounter and the prompt.
    - `convertMap()` did all 45 (Food Park 37, Plaza 8; 28 plain, 9 ihaw, 8 fishball).
  - `Shops.stall` now converts by itself whenever `ServerStorage.StallKit` exists, so rebuilds keep the meshes.
  - Playtest: all 28 shop counters keep their prompt, and all 45 stalls have their vendor.
- [x] **Fiesta tents and vendor carts (2026-12-15, place version 19):** Blender kit `tools/blender/assets/fiesta_kit.py`, asset `131758052171986`. The shared mesh helpers moved to `tools/blender/meshkit.py`, and `surfaces.py` gained `canvas_stripes` and `gingham`.
  - **Tent:** a white steel frame with sandbags on the feet; a sagging, pitched, striped canvas canopy with scalloped valances, tinted with the tent colour; a draped gingham tablecloth, tinted lighter; bilao trays of kakanin, jars and cups; a cooler and a monobloc chair behind.
  - **Cart:** a painted body tinted with the cart colour, a spoked-wheel chassis, a push handle, and a two-colour umbrella (UmbrellaA/B tinted from the old discs). Its top matches the trade: sorbetes canisters, a corn steamer pot (Mais), taho buckets, or a cotton candy machine. The Lobo cart keeps its balloons.
  - `tools/worldkit/FiestaKit.luau` has `build()`, `convertTent`, `convertCart` and `convertMap()`; it did 17 tents and 7 carts (5 Plaza, 2 Commercial Paseo). `TownPlaza.tent()`/`cart()` convert by themselves when `ServerStorage.FiestaKit` exists. The tent's Counter body stays, invisible, as the table collider and ShopCounter.
  - **Fixed during the pass:** the first cart conversion deleted the invisible `VendorSpot` markers. They were recreated in place, and the converter now keeps transparent or tagged parts. Playtest: all 24 have their vendor.
  - Still part-built: the Tindahan (slums) and other one-off stalls built by other kits.
- [x] **Barangay compound in Blender (2026-12-15, place version 22):** Hall, Tanod Outpost, Health Station, covered walkways and every room inside them. Blender script `tools/blender/assets/barangay_kit.py` (modelled in Roblox-local coordinates through `R()`) builds two GLBs: `barangay_arch` (asset `96461246427346`) and `barangay_props` (asset `76011065001400`), about 33k triangles in total. `surfaces.py` gained `plaster` and `longspan`, and the palette gained 16 swatches.
  - **Outside:**
    - long-span rib roofs with fascia, box gutters, downspouts, ridge cap, soffits and gable walls with a round louvre vent; the shed roofs get a front parapet;
    - moulded plinth, floor band, cornice and corner pilasters, tinted navy or green;
    - aluminium sliding windows with iron diamond grilles and moulded surrounds and sills; jalousie-style CR windows;
    - open glass double doors, with wooden panel doors inside;
    - Tuscan columns, a moulded balcony edge and a concrete balustrade on the portico;
    - walkway roofs with steel frames and round posts.
  - **Inside:** office desks with monitors and papers, swivel chairs, steel gang waiting chairs (over invisible `Bench` seats), filing cabinets, lockers, a water dispenser, toilets, pedestal sinks and mirrors, tube-light fixtures (the Neon `CeilingLight` stays inside them), ceiling fans, a trophy display cabinet, reception counters (tinted), the session table with gooseneck mics, flag stands, gold portrait frames, a safe, a radio, an exam bed, a privacy curtain, a glass medicine cabinet, a scale, a wall clock and potted plants.
  - `tools/worldkit/BarangayKit.luau`:
    - `build()` loads both kits into `ServerStorage.BarangayKit`;
    - `place()`; `opening()` (set as `B.openingHook`, a new hook in `BuildKit.openingDetail`, only while the three buildings are built);
    - `dressShell()` swaps pilasters, bands, plinth and roof for the kit, keeping the roof sheets and gable wedges as invisible colliders;
    - `finish()` gives walls plain Plaster (the `PaintedWall` variant read muddy) and floors beige tiles.
  - `TownAreas` uses the kit whenever `ServerStorage.BarangayKit` exists, and falls back to the part props otherwise. Area A was rebuilt with `rebuildAreaA()`, then `TreeLibrary.replaceMap()` (10 trees).
  - New client script `CeilingFans.client.luau` spins blades tagged `CeilingFanBlades` within 70 studs.
  - **Fixed:** the upper floor of the hall was unreachable for NPC pathfinding: the 4-stud landing corridor was too tight with the stairwell rail collider. `rail()` now takes `trimStart`, and the stairwell rail collider stops 1.5 studs short at the stair top.
  - **Playtest:**
    - all 13 `NPCIndoorSpot`s are reachable (both upper ones included);
    - 5/5 tanods are on their spots;
    - the Hall of Fame boards fill;
    - the 3 `Poso` sinks, 15 benches and the Sari-Sari counter are intact;
    - 60 fps inside the hall; only the known 203785492 warning.
  - Each Area A rebuild parks its new part trees in `ServerStorage.OldMap.PartTrees`; about 30 parked trees from the earlier Area A swaps no longer have a mesh tree pointing at them. They are harmless, and can be deleted with the OldMap cleanup.
- [x] **Sari-Sari, bins, markers and banderitas in Blender (2026-12-15, place version 23):** `tools/blender/assets/sari_kit.py` imports `barangay_kit`'s helpers (its build is now under `if __name__ == "__main__"`) and exports `sari_kit.glb` (asset `121790440191871`, about 18k triangles). `BarangayKit.build()` loads it as a third kit.
  - Sari-Sari: roof, mouldings and parapet, framed display window with a grille, door frame, scalloped awning. Inside: wall shelf and gondolas full of goods, a wooden counter with a glass candy display and jars, an iron grille with a serving hatch and snack strips, a "No credit today" sign, a drinks fridge, a chest freezer, a kit ceiling fan and light fixtures. Outside: a water-gallon rack with an LPG tank, and ribboned mystery boxes (`BK.placeScaled`).
  - Area A trash cans are twin swinging bins (the `TrashCan` part stays as the invisible scavenging spot; `Plaza.trashCan` now also returns the lid and label). The two stone markers are monuments with gold sign frames and planters. Banderitas hang post to post under the covered walkways' gutters.
  - The counter body stays the invisible `ShopCounter`. Playtest: the counter and all 4 bin prompts work, 5/5 store NPC spots are reachable, 59 fps inside the store.
  - Gotcha: `Builder.finish()` welds coincident vertices, so two-sided faces need a small offset (the flags vanished at first).
- [x] **Map and begging review fixes (2026-12-15, place version 26):**
  - Barangay Hall 2nd floor too bright: ceiling lights were shadowless PointLights, so the ground-floor ones (0.4 studs under the slab) lit the floor above. `B.ceilingLight` now makes a downward SpotLight (Angle 150); all 102 existing CeilingLights on the map were converted in place.
  - Trees flickering dark: canopies no longer cast shadows (all 669 updated; trunks still do). That alone didn't fix it. Measured on locked-camera video (canopy brightness per frame): swaying canopies at Transparency 0 (the opaque-cutout alpha path) jumped up to ~10 levels most frames, static ones were steady, and SLIM and the update rate made no difference. Canopy Transparency 0.02 (blended alpha path) is steady (0 jumps in 179 frames) with no fps cost measured. Set in `TreeLibrary` and on every existing canopy (place version 27).
  - Trees seen through glass had no leaves: the Glass material hides transparent parts behind it. Every transparent pane is now transparent SmoothPlastic (1,186 parts on the map; the builders in `tools/worldkit` and `CarModels` changed too; place version 29).
  - Begging sit: new seamless loop (asset `93999897360192`, `tools/animations/make_beg_sit.py` -> `to_rbxmx.py`). The generated clip nested arms under Spine/Chest/Clavicle bones R15 lacks (the right shoulder sat high, hands asymmetric) and its end pose didn't match its start. Now standard R15 nesting, arms solved on the rig (hands level at mid chest, mirrored), breathing and head sway as sine waves that divide the 6 s length.
  - Deleted the 50 orphaned parked trees from the Area A rebuilds in `ServerStorage.OldMap.PartTrees` (user OK); the 141 linked ones stay for `restoreMap()`.
- [ ] Optional: hand-fix the 24 trees that still touch something; re-run `replaceMap()` after future district rebuilds (restore first).

#### Blender asset checklist (user goal, 2026-12-15: every visible asset made in Blender)
Scope: everything players see that is still built from Roblox parts. Not in scope: invisible gameplay parts (colliders, markers, zones, prompts, seats), flat ground and road surfaces (a materials pass, not meshes), and avatars (player and NPC bodies stay Roblox avatars; NPC outfits use catalog accessories). Pattern that works: a Blender kit modelled in the builder's own local frame, tinted with `SurfaceAppearance.Color`, functional parts kept as invisible parts under the mesh, and the builder converting by itself when the kit is loaded (see `StallKit`, `FiestaKit`, `BarangayKit`). Counts are from the map on 2026-12-15 (place version 29).

**Done**
- [x] Trees: acacia, talisay, narra, fire tree, banaba, coconut palm and royal palm, 3 variants each (21 models); all 141 map trees replaced, with wind sway.
- [x] Food stalls: all 45 (`StallKit`).
- [x] Fiesta tents (17) and vendor carts (7): sorbetes, mais, taho, cotton candy, lobo (`FiestaKit`).
- [x] Barangay Hall, Tanod Outpost and Health Station: shells, roofs, windows, doors, portico and every room's furniture; covered walkways (`BarangayKit`).
- [x] Sari-Sari store (Area A): shell, awning and full interior.
- [x] Area A extras: twin trash bins (4), stone markers (2), walkway banderitas.

**1. Shared street furniture: done 2026-12-15, place version 31 (`StreetKit`, asset 86879129724133)**
Built from `tools/blender/assets/street_kit.py` (26 meshes, about 8.1k triangles). Palette rule (user, 2026-12-15): modern and cohesive, no out-of-context bright colours. Mostly neutrals (graphite powder-coat metal, warm concrete, teak) with a few muted earth accents (sage, sand, clay, terracotta, teal, dusty blue, mustard). `StreetKit.mute` / `muteChair` / `muteCanvas` map the builders' old bright colours onto that family. Every builder converts by itself when `ServerStorage.StreetKit` is loaded; `StreetKit.convertMap()` converts a whole map.
- [x] Street lamps (122): slim graphite pole and LED head. The `Bulb` part is now the lens (still a night light; all 122 glow at night).
- [x] Park benches (84, plus 5 `City.bench`, scaled to 6 studs), monobloc chairs (176) and café tables (54, 33 with ecru umbrellas). Seats stay invisible parts with the `Bench` tag.
- [x] Trash cans (41 outside Area A): teak-clad `StreetBin`, with the `TrashCan` part invisible (45/45 Dig prompts work). The Area A TwinBins (4) were restyled in sage and sand.
- [x] Bushes (52): opaque, smooth leafy meshes (no alpha, so no flicker). Round tree planters (27) have a concrete ledge and a teak seat cap; planter boxes (4) are graphite steel with muted flowers.
- [x] Banderitas (32 strings): pennant meshes in the muted cycle. String lights (29): socket caps on the warm bulbs. The Area A walkway bunting (11) uses the curated palette.
- [x] Rooftop water tanks (16): ribbed body (slate, charcoal or stone) on a graphite stand. No power poles or AC units are on the map (nothing to convert).
- [x] Bollards (6), poso (3, hand pump on a concrete pad, prompts work) and stoplights (2: pole, arm and housings; Traffic still adds the lamps).
- [x] Zone arches (9): concrete pillars with graphite caps, and beams and boards in the muted accent.
- Left as parts on purpose: the 0.06 wires of banderitas and string lights, the 24 string-light posts (`LightPost`), garden bed kerbs (3; ground work) and the picnic-table benches (checklist #4, Food Park). Signposts move to #2 with the shop signs (same sign-box mesh).

**2. Commercial zone: the shop rows: done 2026-12-15, place version 33 (`ShopKit`, asset 128101914120587)**
Built from `tools/blender/assets/shop_kit.py` (144 meshes, about 42.5k triangles, shared palette in `tools/blender/modern.py`, which extends the StreetKit atlas). `ShopKit.convertShop` dresses a built shop in place: it reads the footprint from `SafeZone`, the floors from `FloorSlab` and each opening from its `Glass` / `Door` part, so Shops.build itself is unchanged. `TownCommercial.build` calls `ShopKit.convertZone()` at the end when `ServerStorage.ShopKit` is loaded, and `rebuildBackLot` converts the new lot.
- [x] Shop dress kit: parapet, graphite trim (piers, coping, floor bands) and base for all 16 shell sizes; aluminium storefronts (9 widths), upper and side windows with grilles, a glass shop door frame (the `Door` part stays, so Bukas Pinto still fades it), awnings (8 widths, solid muted canvas), counters, single shelves and two-sided gondolas, teller frames, and props per interior: waiting bench, stanchions, clothes rack, washers and folding table, PC desks, repair bench, barber stations and chairs, bakery case, paint cans, doormat, the OPEN sign box, menu frame. Plants, AC units, ceiling fans and light fixtures reuse the `BarangayKit` pieces.
- [x] All 21 shops (12 in Row A including JellyBig, 9 in Row B). Walls are muted plaster (warm white, greige, clay, sand, sage, dusty blue, mauve, mocha); JellyBig keeps its brand red and gold. Floors are warm ceramic tile.
- [x] Shop signs: modelled sign boxes with gooseneck lamps (13 sizes); the text stays SurfaceGui (Gotham, softened colours; JellyBig keeps its own font). Board colours mapped to deep muted tones.
- [x] JellyBig: rooftop sign frame, the face medallion, and the Jelly mascot on a pedestal (both the roof statue and the terrace one).
- [x] Back lot: attendant booths (2, `BoothSpot` kept), wheel stops (48), P signs on posts (2), paseo light poles (8).
- Checked in play: ShopCounter 4/4 with prompts (only the shops with a ShopId carry the tag), GuardSpot 8, NPCIndoorSpot 116, ShopShelf 25 (the tag and `Value` attribute move to the shelf mesh), 21 doors, 7 spinning fans, 138 night lights in the zone; console clean apart from the known 203785492 warning.
- Left as parts on purpose: walls, floors, ceilings and floor slabs (plain boxes, recoloured), window and teller glass, barber mirrors, PC screens (Neon, softened colour), sign boards (they hold the text). The goods on the shelves are now baked into the shelf meshes. The interior corner piers show as thin dark lines inside some shops: minor, revisit if it bothers anyone.

**3. Plaza landmarks: done 2026-12-15, place version 36 (`PlazaKit`, assets 77381007971271 church and 135579809366943 plaza kit)**
Built from `tools/blender/assets/plaza_church.py` (8 meshes, about 32.6k triangles) and `tools/blender/assets/plaza_kit.py` (15 meshes, about 34.1k triangles). The shared helpers and palette are in `tools/blender/plaza.py`: ashlar, clay tile and softened stained-glass textures, arch walls, lathe and profile sweeps. `PlazaKit.convertPlaza()` dresses each landmark in place, taking its frame from an anchor part the builder made. Functional parts stay as invisible parts and text boards stay visible. `TownPlaza.build` calls it at the end when `ServerStorage.PlazaKit` is loaded.
- [x] Parish church (Simbahan): ashlar walls, twin bell towers with domes, rose window and stained glass, clay roof, facade saints. Interior: beamed ceiling, pews (Bench seats kept), retablo with crucifix, altar, candle chandeliers, side statues. The floor, carpet and ceiling parts are kept.
- [x] Grand fountain: tiered stone basin and translucent water.
- [x] Rene's memorial (Bantayog): granite pedestal, statue in the Pilipinas #2 jersey, flowers and candles (Neon flames). The plaque text and `PayRespect` prompt are kept.
- [x] Event stage: aluminium truss, deck, speakers. The backdrop board and its sign are kept; the festoon bulbs are recoloured to warm tones (they were rainbow).
- [x] 3v3 court: hoops and backboards, bleachers (Bench seats kept), floor recoloured to muted blue, sage and clay. The `Hoop` (2), `CourtSpawn` (6) and `BasketballCourt` tags are kept.
- [x] Playground (Palaruan: swings, seesaw, slide tower) and gazebo (Kiosko: octagonal, teal roof, balustrade, benches).
- [x] Public restroom: shell, tile wainscot, sink (`Wash up` prompt kept), and the Women/Men doors as parts recoloured dusty rose and dusty blue.
- [x] Banderitas canopy poles: 19 bamboo poles (12 and 15 stud).
- Checked in play: Pay Respect, Poso and Sink prompts, 117 Bench seats, 2 Hoops, 6 CourtSpawns, the EventStage tag, 47 night lights and 30 vendor spots in the plaza. The console is clean apart from the known 203785492 warning.

**4. Highway zone and the footbridge: done 2026-12-15, place version 38 (`HighwayKit`, asset 81874082485574, revision 2)**
Built from `tools/blender/assets/highway_kit.py` (20 meshes, about 10.2k triangles, `plaza.py` palette). `HighwayKit.convertHighway()` converts everything in place from builder anchor parts. `TownAreas.build` calls it at the end, and `Town.overpass` calls `convertOverpass` (when `ServerStorage.HighwayKit` is loaded). It reuses ShopKit's wheel stops, sign post and parking booth, and BarangayKit's potted plants. Text boards get a slim graphite `SignFrame_<w>x<h>`, a muted board colour and softened text. The arches, stalls, planter boxes, bollards and café sets were already done in #1.
- [x] Footbridge over the highway (user, 2026-12-15: "make it better, path a bit wider"). The walkway is now 12 studs (was 9). The east landing moved 1 stud so its stair clears the sidewalk, and the roof posts are evenly spaced (`Town.L.Footbridge`, `Town.rebuildOverpass()`). New look: concrete deck with white fascia and graphite girders, round piers with crossheads, graphite railings with aluminium rails, an arched slate barrel roof, and solid concrete stairs with handrails. Walked up, across and down in a playtest.
- [x] Food Park: picnic tables (6, Bench seats kept), light posts for the string lights (24), Hugasan handwash station (tiled backsplash, trough, faucets), tree-hub planter (concrete ring, teak seat boards, soil), potted plants.
- [x] TODA terminal: dispatcher booth (white box, slate corner columns, mono-pitch roof, open doorway, the glass kept), waiting shed (graphite posts, slate roof with teak soffit, concrete pad), menu board frame and post.
- [x] Jeepney stop shelter with a glass back panel (`JeepneyShed25_Glass`), LOADING sign post.
- [x] Barangay yard: parking lot (ShopKit `convertLot`), vehicle bay wheel stops and sign post, generator (sage housing; the invisible part keeps its GENERATOR label).
- Checked: gameplay tags identical to before; prompts present in play (158 seats, 26 food counters, wash-up sinks and poso, 12 trash cans); console clean apart from the known 203785492 warning.
- Left as parts: ground pads, lane and loading-zone paint, the food park river wall (checklist #8). (The TODA tricycles and parked cars are done, in #5.)

**5. Vehicles (runtime, `src/server/CarModels.luau` and `City`)** — *done, place version 40.* `tools/blender/assets/vehicle_kit.py` → asset 116651768457271 (25 meshes, 18,174 tris); `tools/worldkit/VehicleKit.luau` loads it into `ServerStorage.VehicleKit` and converts the map in place (called from the end of `TownAreas.build()` and `TownSlums.build()`).
- [x] Traffic cars: sedan (Taxi uses it plus its TAXI sign part), AUV, pickup, jeepney. Each kind is split into `<Kind>_Body` (untextured; `Color` = paint), `_Trim`, `_Glass`, `_Head` and `_Tail` (Neon). `CarModels.Build` uses the meshes when the kit is loaded and keeps its own Root, Windshield (wipe prompt), Grime and Driver parts, so 8–11 parts per car instead of ~20, which helps the client's per-frame BulkMoveTo. The paint palette is muted (deep red, pearl, navy, graphite, silver; jeepneys in dusty blue, terracotta, mustard, sage). Falls back to the old part cars without the kit.
- [x] Parked cars, the barangay patrol car and the ambulance: converted in place (body colour kept; decals, stripes and light bars kept and refitted to the mesh roof; Collider kept).
- [x] TODA tricycles (22 plus the Ronda tricycle): meshes, colours muted (`VehicleKit.mute`), the TODA number panel kept, two invisible colliders.
- [x] Bangkas (3): hull and outriggers, muted colours; the hull part stays as an invisible collider.
- Not on the current map, so not built: bus, garbage truck, karitons, police car (the City builders are only used by the old map). Add them to the kit when a zone needs them.
- Checked: traffic playtest (16 cars, all mesh, wipe prompts present, moving with the stoplights), console clean apart from the known 203785492 warning.

**6. Slums**
- [ ] Shacks (10) and the 16 home plots, with the Homes house tiers; build them as a modular kit (tin, plywood and tarp walls; scrap roofs).
- [ ] Tindahan (slum store), videoke shed, basketball court, nipa kubos.
- [ ] Garbage heaps (2) and the tambakan junk (tires, sacks, boxes); laundry lines, water drums and chickens.

**7. Business district**
- [ ] Towers: Bank Tower, Corporate Center, Grand Hotel, Skyline Tower, Sunrise Tower, The Residences (modular facade kit, low triangle budget: they are big but simple).
- [ ] Barako Coffee, Bida Burger, the Business Gate, the Golden Street stage, luxury parking.

**8. Infrastructure (meshes for the 3D parts; ground stays a materials pass)**
- [ ] The road bridge and the river walk footbridge over the east river, tunnel portals. (The highway footbridge is done, in #4.)
- [ ] Perimeter wall, river walls and railings, curbs.

**9. Runtime gameplay props (`src/server/Services`)**
- [ ] Paint bucket drum and strap (`Drums`).
- [ ] Windshield wiper (`Wiping`).
- [ ] Begging sign board and paper cup (`Begging`; the sign keeps its text SurfaceGui and RarityGlow).
- [ ] Coin pickups (`Coins`), respect candles (`Memorials`), guard barrier (`Guards`), diner food plates (`NPCs`).
- [ ] Inventory item looks (signs, drums and wipers by rarity), once the base meshes exist.

**Also still open in this track**
- [ ] Christmas lights on the trees (see above; parked).
- [ ] Phone fps check (Device Emulator or a real phone) after each big batch.

### 0. Robux store follow-ups
- [x] Products created and wired (v87). Tested with `DebugCommand:Invoke("receipt", key, purchaseId)`, which runs a fake receipt through the real `ProcessReceipt` handler (grant + save + duplicate check): 1 Tambol, 10 Karatula and the Kalye Pass were granted and saved, and a repeated purchase id was not granted twice. Live prices load in the UI (`GetProductInfoAsync`).
- [ ] Not checked: clicking Buy in Roblox's own purchase dialog (Studio screen captures don't show it). Do one real test purchase in Studio (free there) or with a tester after publishing.
- [ ] Test a restricted region in Studio's Player Emulator (Robux box buttons should disappear).
- [ ] Optional: custom icons for the pass and products.

### 1. Friends playtest (needs the user)
- [ ] Publish the latest place (File > Publish to Roblox; saving alone doesn't publish).
- [ ] Invite testers: File > Invite early testers (up to 10), or Creator Dashboard → Manage access.
- [ ] Watch: time to Lv 3, whether begging feels fun, drum payouts, **phone performance** (the decor added ~12,300 parts and 188 lights; if phones struggle, cut lamp lights or far-district trees).
- [x] **Content rating questionnaire** submitted 2026-12-13 (Publish settings → Content rating; answers under "Content rating answers" below). On 2026-12-13 the API still showed the rating as unspecified; Roblox says it can take a few days without age verification. Check that a rating appears and that invited testers can join. Background: until it's done the page shows "Maturity: Unknown" and invited friends see "Unavailable". Testers have Playtest access (acecreamyyy, solidtanofficial).
- [ ] With friends: test a real revive and a real steal (one faints, another holds "Feed (Revive)" or "Steal coins").
- [ ] Read the analytics dashboards afterwards (funnel drop-off, coin sources and sinks).

### 2. Phase 2 systems still to build (GDD order)
- [x] **Titles and Sad mood** (place v80): titles are Baguhan (neutral), Good Jaw (Honor 100+), Bad Jaw (Honor -100 or less) and Sad Jaw (Sad mood), shown in the HUD beside the mood (`Stats.Titles`). Sad Jaw can't drum: starting is refused and turning sad stops a drum session. The GDD's slower walk isn't applied (the user only asked for the drum block).
  - Still open: Honor has no other effect yet (no rewards or perks for Good Jaw, no penalties for Bad Jaw beyond the title).
- [x] **Revive** (place v79, in `Survival.luau`, config `Stats.Revive`):
  - A fainted (Gutom) player gets a "Feed (Revive)" hold prompt (2 s, 10 studs) that everyone else sees; their own client hides it.
  - The helper gives the cheapest food in their own bag. The fainted player wakes with at least that food's Hunger (minimum 15) and is told who fed them.
  - The helper gets +20 XP and +15 Honor. There's no Honor while the fainted player is on a Gutom streak, or for the same helper and player again within 10 minutes (tracked by UserId, so rejoining doesn't reset it).
  - The fainted screen now says "Anyone with food can revive you."
  - Tested in Studio with `DebugCommand:Invoke("revive")` (the player feeds themselves, test only). A real two-player revive still needs testing with friends.
- [x] **Pickpocket, steal and spit** (place v80), `Crime.luau` + `Crime.client.luau`, config `Jobs.Crime`. Stolen coins always go to the thief, never on the ground.
  - **Pickpocket** (Lv 5, `Leveling.Unlocks.Pickpocket`): hold F (gamepad Y) for 1 s on a roaming NPC. 65% success from behind, 35% from the front. Success: 2–8 coins (×2 from premium NPCs), -15 Honor. Caught: the NPC turns and shouts ("Magnanakaw! Thief!"), -20 Honor. Each NPC can be tried once per 3 minutes; 8 s between tries. Priests, guards, vendors and NPCs busy with a job have no prompt.
  - **Steal from a fainted player** (Lv 5): hold F for 3 s. Takes 20% of their carried coins (1–30, never the Bank), -25 Honor, and both players are told who did it. Once per faint, and not inside a `SafeZone` (homes, shops, the Plaza). The prompt sits above "Feed (Revive)".
  - **Spit:** V, gamepad R1, or the 💦 Spit button on the right rail. Costs 5 Hygiene; the nearest NPC in front reacts ("Kadiri! Gross!") and it costs 10 Honor (once per NPC per 20 s). Spitting at players does nothing yet.
  - The client hides the pickpocket/steal prompts below Lv 5 and the steal prompt on your own body.
  - Tested in Studio with `DebugCommand` `pickpocket`, `steal` (yourself while fainted, the coins come back) and `spit`. Stealing from another real player still needs testing with friends.
- [x] **Security guards** (place v78), `Guards.luau` + `Guards.client.luau`, `Jobs.Guards`:
  - A guard stands outside the door of each `GuardSpot` building: Bangko, Botika, Pawnshop, SukiMart, KwikMart, the Mall and Padala. They're spawned with `NPCs.SpawnAt(..., "Guard")`, so they're never borrowed by jobs or drum crowds.
  - The uniform has 3 variants (`Guard`, `Guard2`, `Guard3`): a light-blue polo with badge, name plate and SECURITY patches, navy trousers and a navy peaked cap. It's drawn by `make_clothing.py` (`shirt_guard`, `pants_guard`), the images are uploaded, and the bodies are built with `NPCOutfits.buildOnly({...})` in `ServerStorage.NPCAvatars`.
  - Players below `Stats.Hygiene.GuardBlockBelow` (40) can't get in:
    - an invisible `GuardBarrier` in the doorway is solid on their own client;
    - within 6 studs of the door, the guard turns to them, says why in a speech bubble (Filipino lines) and a notification appears;
    - anyone that low found inside is walked back out.
  - NPC customers are never blocked.
  - Tested: a player at hygiene 26–29 bumps into the Botika door and gets warned, and is walked out of the Bangko; at hygiene 80 they walk in and stay. 59–60 fps.
  - Studio screen captures don't draw BillboardGuis, so the speech bubble was checked by finding the instance, not on screen.
- [x] **Police** (place v82), `Police.luau`, config `Jobs.Police` and `Jobs.Crime.Wanted`:
  - **Officers:** 4 patrol the Plaza, Commercial, Main Avenue, Business, Palengke and Terminal walks (`Jobs.Police.Areas`) at walking speed. They're spawned with `NPCs.SpawnAt(..., "Police")`, so jobs and drum crowds never borrow them.
  - **Uniform:** 3 variants (`Police`, `Police2`, `Police3`): a dark navy shirt with a star badge and POLICE patches, navy trousers with a blue side stripe, and a peaked cap with a checkered band. Drawn by `make_clothing.py` (`shirt_police`, `pants_police`) and built with `NPCOutfits.buildOnly`.
  - **Wanted** (`Crime.MakeWanted`): what makes you Wanted, and for how long:

    | Crime | Wanted for |
    |---|---|
    | Getting caught pickpocketing | 60 s |
    | A successful pickpocket an officer sees (within 35 studs, line of sight) | 60 s |
    | Stealing from a fainted player | 90 s |
    | Spitting at an officer (also -30 Honor) | 45 s |

    While Wanted you get a red WANTED tag over your head (others see it) and a countdown banner on your own screen.
  - **The chase:** the nearest free officer within 70 studs runs after you at 19 speed. You walk at 16 and sprint at 24, so sprinting gets away. They straight-line when they can see you and pathfind otherwise. They give up beyond 110 studs, after 45 s, or when you step into a `SafeZone`; you stay Wanted until the timer ends, and they chase again if they spot you.
  - **If caught:** the coins stolen while Wanted are taken back (up to what you carry; removed from the game, not returned to the victim), and you're held in place for 10 s (`Detained` and `Busy` attributes).
  - Tested in Studio: caught 1.5 s after becoming Wanted next to an officer (10 coins taken, released after 10 s); escaped into Bida Burger mid-chase; Wanted ran out after its time; spitting at an officer gave -30 Honor and an arrest. Server 59 fps.
  - Debug: `DebugCommand:Invoke("wanted", seconds, stolenCoins)`.
  - Defaults the user can change: what a catch does (confiscate + 10 s hold), the chase speed, the number of officers.
- [x] **Car wiper job** (Kotse, Lv 10), place v77:
  - **Traffic** (`Traffic.luau`, `Jobs.Traffic`): 12 cars (sedans, taxis, FX vans, pickups, jeepneys from `src/server/CarModels.luau`, built at runtime) loop along both Main Avenue lanes. They stop and queue at the 3 stoplights, which all run one cycle (20 s green, 3 s yellow, 30 s red), and fade in and out at the avenue ends.
    - The server plans each car's motion as segments in model attributes, and `Traffic.client.luau` animates them. The lights are computed from `workspace.Traffic`'s `Epoch` attribute (`src/shared/TrafficMath.luau`), so nothing is sent per frame.
    - Lamp heads on the `Stoplight` parts, stop lines and zebras at x = ±110 are added at runtime. The graybox `CarStopPoint` pads are hidden.
  - **Wiping** (`Wiping.luau`, `Jobs.Wiping`):
    - Select the Wiper slot (needs Lv 10 and an equipped wiper) and a squeegee appears in your hand.
    - Hold "Wipe Windshield" on a car waiting at a red light (3 s with a Common wiper, down to 1.2 s with a Mythic one). The grime wipes off as you hold.
    - Each wipe gives 30 XP. There's a 70% chance of a 3–8 coin tip, times the wiper's rarity multiplier and the hygiene payout; otherwise "The driver waved you off".
    - Each car can be wiped once per stop. The server checks level, tool, distance, whether the car is still stopped, and the hold time.
  - Tested in Studio: Lv 4 gets "unlocks at Lv 10"; at Lv 10, three wipes (two wave-offs, one 2-coin tip at hygiene 30). Server and client held 60 fps. (The test account was set back to Lv 4 / 274 XP / 48 coins afterwards.)
  - Not done: no honking or engine sounds (no audio asset picked); NPC pedestrians walk through the cars; no wiping animation (the AI animation tool could make one); car "Grime" visuals are simple.
  - Debug: `DebugCommand:Invoke("level", n)` sets the level (resets XP to 0).
- [x] **Robux store** (place v85, products live in v87): all on sale, created over Open Cloud 2026-12-13, ids in `src/shared/Config.luau`:

    | Item | Type | Id | Price |
    |---|---|---|---|
    | VIP | game pass | 2121622286 | 299 |
    | Tambol Box / x10 | dev product | 3744233195 / 3744233207 | 49 / 449 |
    | Kotse Box / x10 | dev product | 3744233215 / 3744233338 | 49 / 449 |
    | Karatula Box / x10 | dev product | 3744233346 / 3744233357 | 49 / 449 |
    | Kalye Pass | dev product | 3744233366 | 399 |

  - They use Roblox's default icon for now (no custom images uploaded).
  - As the creator, the user's account owns the VIP pass automatically, so it always plays as VIP.
  - **Temporary prices** (from the GDD, user OK'd 2026-12-13; change them on the Creator Dashboard, no code change): VIP 299 R$, Tambol/Kotse/Karatula box 49 R$ (10 for 449 R$), Kalye Pass 399 R$ per season. The UI shows the live dashboard price (`src/client/Store.luau`), `Config.FallbackPrices` only until it loads.
  - **Store window** (right rail "Store", crown icon; `Shop.client.luau`): VIP card, Kalye Pass card, Robux boxes card (hidden for restricted players).
  - **Purchases start on the server** (`Remotes.BuyProduct` → `Monetization.luau`), which refuses: VIP already owned, pass already bought this season, and paid boxes for players where PolicyService says `ArePaidRandomItemsRestricted` (also assumed if PolicyService fails). Receipts are saved before `PurchaseGranted`, as before.
- [x] **Paid boxes:** Tambol (drums), Kotse (wipers), Karatula (signs) are now open: 600 coins or a Gacha Ticket at the sari-sari store, or 1 / 10 for Robux from the Bag's Boxes tab anywhere. Robux boxes go into the Bag unopened.
  - **Odds (Roblox policy):** the Odds button sits next to every buy button. It shows every item's % for *your next pull*: when pity guarantees Epic/Legendary the odds are rescaled and it says so (`Boxes.EffectiveOdds`, the same function the server rolls with). Rounding disclaimer included.
  - Restricted players (`PaidRandomRestricted` attribute) don't see Robux buttons; they still get the boxes with coins, tickets and the pass free track.
  - Before launch: test in Studio's **Player Emulator** with a restricted region, and declare paid random items in the **Maturity & Compliance questionnaire**.
  - Not done: the GDD's Fiesta (limited) box and coin packs.
- [x] **VIP** (game pass): the existing 1.25x coins / 1.25x XP / 15-slot food bag / half shower cooldown, plus a gold **VIP tag over the head**, "VIP" in the HUD, and **a free Basura Box every UTC day** (`VIPDailyDay`).
- [x] **Kalye Pass** (the GDD's Battlepass; `GameData/Pass.luau`, `KalyePass.luau`, `Pass.client.luau`, right rail "Pass" button or P):
  - **Season:** 30 days, starting 2026-12-01 UTC (`Pass.SeasonEpoch`). Season 1 is "Pasko". A new season resets points, claims and premium.
  - **50 tiers**, 100 points each. Points only come from quests: 3 daily quests (+50 each, new at 00:00 UTC) and 3 weekly quests (+200 each, new on Monday 00:00 UTC), picked at random from pools that respect level unlocks. About three weeks of regular play finishes the pass.
  - **Quests** count from `KalyePass.Track`: every `Coins.Pay` source (begging drops, drum payouts, trash coins, door tips, pay respect; "earn coins from jobs" excludes pickpocket/steal), plus Eat, Shower, Wipe, Revive (same anti-farm rule as its Honor) and OpenBox.
  - **Free track:** 25 coins on odd tiers, a Gacha Ticket every 5 tiers, a Kalye Box every 10. **Premium track:** 60 coins most tiers, tickets, Kalye Boxes, **2x XP for 30 min** at tiers 5/15/25/35/45, and the season exclusives: **Parol sign (tier 10), Tinsel wiper (30), Belen drum (50)**, all Legendary, `Exclusive = "Pass1"` in `Items.luau`, never in boxes (Source `battlepass`). Coins go straight to the Coin Bank.
  - A red dot on the Pass button means something can be claimed (`PassClaimable`).
  - Not done: the GDD's coin holder skin (there's no skin system yet), season 2+ exclusives (later seasons get boxes in their place until added to `Pass.Seasons`).
- [x] Tested in Studio (v85): quests complete and add points; free claims, double-claim and tier-not-reached refusals; premium refused without the pass, then the Parol sign and 2x XP after `premium` (XP 10 → 26 with VIP and boost); VIP tag, daily box once per day; buy refusals while ids are 0; odds panel; no errors. Test account restored afterwards.
- [x] Fixed: Spit and the Bag both used gamepad D-pad up. Spit is now **R1**.

### 3. Backlog and polish
- [ ] Separate drum music per rarity (`DrumSongs.ByRarity`; every rarity uses the one loop for now).
- [ ] Real item models and auras to replace the placeholder cylinder drum, cardboard sign and rarity glow.
- [ ] Drumming animation timed to the beat (the AI animation doesn't match the 152.5 BPM loop).
- [ ] Shard Shop (shards are collected but there's nothing to spend them on).
- [ ] Food shelf at home (deferred in step 3).
- [ ] Botika and Bangko stock (medicine, banking), noted in `Shops.luau`.
- [ ] Cosmetic rewards at milestone levels (`Leveling.luau`).
- [ ] Check whether the drum music gets a copyright claim. If Roblox removes the audio, the drums keep working but go silent; replace it with licensed or original music.

### Phase 3 and nice to have (from the GDD)
- [ ] Trading (after item data and policy checks are proven); later a trade board in the Plaza.
- [ ] **Parking attendant job** (user idea, 2026-12-12): players wave NPC cars into free stalls and guide them back out, for tips. Parking lots are built with this in mind: use the `ParkingStall` / `ParkingBooth` markers from `BuildKit.parking`. Needs NPC cars first.
- [ ] Jeepney Sobre job (Lv 25, post-launch; the job itself is still undefined).
- [ ] Party system (share a begging spot or drum together for a crowd bonus).
- [ ] Pet system (a stray fed 5 times follows you home and boosts Honor).
- [ ] Home decoration (furniture as a late-game coin sink).
- [ ] Stats: profile card and leaderboards.

---

## Open questions (user to decide)
- **Police catches:** currently confiscate the stolen coins + a 10 s hold (my default). Keep it, or add a fine / jail?
- **Honor effects:** should Good Jaw / Bad Jaw change anything besides the title?
- **Pets:** should fed strays become pets, tied to Honor?
- **Jeepney Sobre:** what does the job involve?

---

## Design rulings that override the GDD
- **Full coin holder:** overflow coins are discarded, not dropped (dropping them is farmable). Ground drops are only for events that move a player's existing coins.
- **Bukas Pinto is first-come**, not one player per door. Customers go in and out on a timer even with nobody around. The prompt window stretches up to +6 s while a Lv 3+ player is within 40 studs.
- **Begging is tuned above the GDD:** 45% notice chance, 2–6 coins, 25 XP per drop, 16 Plaza NPCs, so Lv 3 takes about 4 minutes. No fixed seats; each beggar rolls independently (begging together is never punished).
- **Street drums are playable anywhere** (GDD: only Plaza, Palengke and Business District).
- **Lighting:** ~~fixed golden hour (about 5:30 PM), no day/night cycle.~~ Changed 2026-12-14: a 24-minute day-night cycle (16 min of day, 8 min of night), built in the map rework.
- **Map:** compact layout v3 from the level-based sketch: Slums (Lv 1), Highway & TODA (Lv 5), Church & Plaza (Lv 10), Commercial (Lv 15), Business District (Lv 20). Levels are labels only, with no gates. Plaza begging stays Lv 1. 16 player plots: houses spawn when their owner joins and disappear when they leave. Police don't patrol or chase in the slums. Guarded stores have no Bukas Pinto.
- **Language:** English UI with Filipino flavor. Anything explaining what's happening is English ("STARVING!", "Coin Bank", door markers). Filipino stays where context explains it ("Salamat!", "X's Bahay", "Pa-limos po", stall names).
- **Theft:** stolen and pickpocketed coins go to the thief, never onto the ground.
- **Titles:** Baguhan, Good Jaw, Bad Jaw, Sad Jaw (two words, to stay clear of the name moderation hit on "Badjao"). Sad Jaw blocks drums; no slower walk.
- **Sprint:** 24 speed, hunger drains 3× while sprinting, blocked under 15 hunger.

---

## Content rating answers (questionnaire, 2026-12-13)
If a change makes any of these untrue, the questionnaire must be retaken (Publish settings → Content rating).
- Violence, blood, gore, fear, sexuality, language, controlled substances: **No** (police only stop you; fainting is hunger; no alcohol/tobacco anywhere).
- **Gambling themes: No.** Keep it that way: no lotto, casino, betting or card-game props (the Commercial Lotto outlet was replaced by "Litrato" for this).
- **Crude humor: Yes, mildest level** (spitting).
- **Digital purchases: Yes; paid random items: Yes** (Robux boxes). Cash-convertible rewards No, NFTs No.
- **Player trading with real money or bought currency: No** (the Trade button is a "Coming soon" placeholder; coins can't be bought). **Retake this question if trading ships or coin packs are added.**
- Misc: chat/block/report/moderation Yes; friends-only interactions No (no private servers; **retake if private servers are turned on**); realistic crime techniques No (**retake if a feature ever shows a real-world crime method**); location sharing, Nazi symbols, Korean national identity, terrorism: No.
- Roblox questions (social hangout, free-form creation, sensitive issues, cross-experience, AI interaction, media sharing, autoplay feed): all **No**.

## Known issues and gotchas
- Console warning `rbxassetid://203785492 ... Asset type does not match` appears every run. It's old and harmless, but worth finding and removing.
- `execute_luau` from the Assistant runs in a separate Lua VM, so `require` on game modules gives a fresh copy, not the running one. Use the `DebugCommand` bindable to act on live server state.
- NPC errand areas are defined in `Jobs.NPC.Areas`. Keep new decor out of the narrow ones (sidewalks, shop fronts, palengke rows); DecorKit's `NoTreeAreas` mirrors them.
