# v1.54 Installer options

ARC-L6, Calima and Evander prefer their matching offhand weapons on dual loadouts. Empty clips request a native reload while the other gun continues firing when available.

Beyond 20 meters, shotgun-equipped Calima bots prefer their SMG and Salters bots prefer their pistol.

Harder Bots now uses longer bursts of jiggle strafing with shorter pauses, including in Free-For-All. Eligible combat dodges have a 75% slide chance and a shorter cooldown. Travel slides are unchanged.
Four-team Uplink has been removed. Standard Uplink remains in the regular rotation. Free-For-All is directly left of Offline Mode.

All seven options below are checked by default. Run the installer again to change them. Unchecking a persistence option leaves the corresponding native decal lifetime and quota unchanged.

- Camera Shake Effects controls recoil, damage and explosion camera motion.
- Infinite Bullet Holes keeps bullet impacts for the level.
- Infinite Blood Decals keeps environmental blood marks.
- Infinite Footprints keeps native footprints where the map produces them.
- Enhanced Explosion Blasts controls persistent scorch marks, rock fragments and blast smoke.
- Battle Fog Effect controls smoke from sustained gunfire independently of explosion smoke.
- Harder Bots controls grenade throws, jiggle strafing, jumps, crouches and crouch slides. Specialist abilities and player movement settings remain independent.

# v1.48 Lobby restoration

Removed the level editor, automatic activation, and editor input handling. Installing over an editor build backs up and removes its five runtime assets and the station location. Saved maps remain untouched.

# v1.43 Firefight smoke

Five rounds in three seconds within eight meters start smoke. Active smoke counts rounds within 25 meters over three seconds. Density increases every three additional rounds, up to 29 rounds. Particle texture alpha increased by 25 percent. Removed custom character wounds and robotic hit marks. World decals are unchanged.

# v1.42 Adaptive firefight smoke

The initial trigger stays at 10 rounds within eight meters in three seconds. Once active, each cloud counts shots within 25 meters on the same level over the last three seconds. Target texture opacity rises from approximately 1.2 times the previous peak at 10 rounds to three times at 40. Density builds smoothly and decays more slowly. VR visibility still needs in-game testing.

# v1.41 Area smoke

Each puff grows upward with equal width and height throughout its lifetime. Width, texture opacity and the ten-round trigger are unchanged.

# v1.40 Area smoke

Ten rounds within three seconds and eight meters now trigger area smoke. Follow-up fire renews the effect. Texture alpha increased by 75 percent. Check the report for Firefight smoke active and the triggering round count. In-game visibility requires VR testing.

# v1.39 Smoke and debris

Sustained fire starts 20 large curved puffs with dark, soft edges. Follow-up shots add four at a time up to 28 per area, then renew aging puffs. Two concurrent firefight areas are supported. The smoke rises slowly, fades near the headset, and dissipates as individual particles age. A shared mesh and opacity texture keep each area in one batch.

Blast smoke has no mod-imposed active count limit. Each detected blast gets its own emitter, with 10 seconds of smoke and two seconds of fade. The native particle system controls opacity support. Debris has no group cap. Each eligible ground blast launches 14 physics rocks, fading during seconds eight through ten. The ground check and duplicate event filtering remain. Frequent explosions can increase CPU and GPU load.

Check visibility and VR frame time during a crowded match. Automated tests use simulated engine objects.

# v1.38 Combat smoke and debris

Firefights use native smoke particles with up to 13 staggered emitters per area. One source sits at the center, four at 13.9 meters and eight at 30 meters. Floor traces skip unsuitable locations. Nearby bursts refresh the effect. Two clusters can run concurrently. Sources rise slowly and shrink as smoke clears. The mod favors soft cloud assets and requests opacity changes where supported. Actual softness, width and motion depend on the loaded particle system. Check the report for Firefight smoke native emitter.

Blast debris now uses 14 physics rocks per eligible blast, with 40 triangles per rock, simple collision spheres and the existing 30-second lifetime. The eight-group limit remains. Test frame time during sustained combat in VR.

# v1.37 Firefight haze

Removed experimental grenade destruction. Reinstall to replace the previous script. Blast decals, debris, and explosion smoke remain.

The standard match movement pass now checks nearby gunfire between roster updates. Ammo comparisons tolerate gaps up to 2.75 seconds for the same gun and pawn, include sidearms and empty clips, and use an additional ammo API. Haze retains the 12-round threshold within three seconds and eight meters. The rising wisps have a stronger peak opacity and still fade near the headset.

Verify during Team Deathmatch with a sustained burst. Check the report after phase=InProgress for Firefight haze mesh active and Haze animation updated. Actual rendering requires VR verification.

# v1.35 Firefight haze

Seven rising wisps replace five, with two-sided rendering and a brighter alpha range. A faint starting level builds over 1.6 seconds and fades over four seconds after a short hold. An actor lookup backs up the component lookup. The UE4SS log distinguishes mesh creation, recovery, and animation updates. A logged update confirms a mesh submission only. Verify visibility in VR by firing a sustained burst in the lobby, then stepping back to watch the smoke settle.

# v1.34 Rising smoke and character impacts

Firefights now use five staggered, ground-traced wisps per zone with a 1.6 second buildup, four second fade after a short hold, reduced texture alpha, and close-view suppression. The blast effect is unchanged. Ground height falls back to an estimate if tracing fails. This is a low-cost approximation of smoke, so check intersections near walls and stairs in VR.

Character marks now use a separate textured patch attached to a bone where possible. The mod queries the collision surface and falls back to the hit position or estimated torso contact. Collision and rendered skins can differ. Look for Character surface mark or Character surface fallback in UE4SS.log. The prior projected decal method remains a fallback. Marks are removed on death or replacement.

# v1.33 Combat effects

- Native footprints on all maps, including Excavation and Hazard Pay, use a growing decal pool, suppressed overlap replacement and a lifetime longer than a match. Memory use can grow with every print. Check MI_HumanFootSteps for keep=true.
- Twelve shots within three seconds and eight meters generate a localized haze mesh lasting five seconds after the last qualifying burst. Up to four areas are active. Look for Firefight haze in the report. Blast smoke remains separate.
- Larger, deeper character marks use the game's bullet-on-fabric material for organic characters. If precise contact is unavailable, lost health can trigger a torso approximation. Some untyped damage may be misclassified. Check Character damage, Character decal and Character layer messages.
- Rock fragments use a single outward shell with no reverse triangles.

Test in VR on sand, around a sustained firefight and against a moving human and robot. Rendering, performance and engine-level limits still need in-game verification.

# v1.32 Character hit decals

Human Specialists and Vod receive a small native blood decal surrounding a bullet impact when both materials are available. ARC-L6, Guardian and other unlisted models use only the impact material. The mod samples the latest directional damage during roster updates, rejects known non-shot sources, and attaches marks to the hit or nearest bone where possible. It falls back to the mesh root. Up to 12 recent hits are retained per character until death or replacement.

Verify on a moving target and after respawn. Look for "Character decal 5" (organic layer) and "Character decal 6" (impact) in the report. Rendering depends on mesh materials accepting decals. Rapid shots between polls can merge, and damage without source metadata may be misclassified.

# v1.31 Combat smoke

Detected blast zones emit dark smoke for 10 seconds. Nearby blasts refresh a shared plume. Twelve rounds spent within three seconds in an eight-meter radius trigger lighter gun smoke. It clears four seconds after the last qualifying burst. Limits are six blast plumes and four firefight zones. The system uses loaded particle assets and requests color and opacity where supported. Look for Smoke templates and Smoke active in the report.

# v1.30 Textured rock fragments

Twice the v1.29 fragment dimensions and collision radius. Prioritizes stone materials with exposed color textures, checks additional Rock.png paths and replaces black color multipliers on private fragment materials. Look for Rock texture applied in reports.

# v1.29 Rock debris

Double-size fragments, 50% higher upward and outward launch speeds. Dark gray, brown and tan stone texture with per-fragment tint fallback. Seven fragments per blast, 30 second lifetime.

# v1.28 Salters grenade marks and dark rock chips

Salters grenade detection includes reused sounds and a local throw fallback. A disappearing grenade can be mistaken for a detonation. Seven dark physics fragments launch from nearby ground per blast, up to eight active groups. They shrink over the final seven seconds and fade on opacity-enabled materials. Engine cleanup at 30 seconds leaves the cracked scorch intact. Look for Rock fountain active or Rock fountain unavailable in the report.

# v1.27 Cracked scorch decals

One flat decal per blast. Depth is painted into the shading and opacity of the black scorch with branching cracks. No rim geometry or camera-dependent inner layer. If the game material rejects texture changes the native scorch remains.

# v1.25 Crater decals

Adds an original textured rim, cracks and rubble to compatible blast materials. A smaller moving center provides simulated depth. If a material has no usable texture slot or import fails, the original decal is retained. Look for Crater texture applied or Crater fallback in the report. The included PNG is ready to install. Optional regeneration with crater.py requires numpy, scipy and Pillow.

# v1.24 Ledge momentum, footprints and blast craters

Sprint momentum transfers once when running off a ledge. The normal fall and jump steering settings apply until landing. Hazard Pay footprint groups use growing quotas when the map and material names are recognized. Nearby blast marks use up to six viewpoint-dependent inner decals to simulate crater depth. Floor geometry and collision are unchanged.

# v1.23 Healing feedback

Local health gains during a match trigger randomized 50 ms pulses across the front and back of a connected vest. This covers beam and area healing as well as other health gains. Damage takes priority. Bonus health draining to normal without a new damage event no longer counts as a hit for camera shake or vest feedback.

# v1.22 ARC-L6 mine effects

Mine blast sounds and tracked mine removals can trigger persistent ground marks and optional Camera Shake Effects. Removal is an estimate and can include despawns. Reports include deployable classes and mine removal events. Post-match screens and countdowns remain enabled.

# v1.21 Post-match scores and countdown

Restores the v1.19 results and countdown flow in every mode. Team Deathmatch no longer skips results. The underlying post-match crash remains unresolved.

# v1.19 Match stability and CPU workload

Player lists and controller lookups are reused only within one game-thread callback. Removed grenade function hooks as a crash precaution. Spatial blast audio checks run at most four times per game second and pause during slides. Short explosions may be missed. Grenade rolls no longer trigger blast marks. Persistent decals remain enabled.

# v1.18 Persistent impact marks

Recognized blood, splatter and blast decals persist with bullet holes until map unload. Detected explosions project a ground mark using the map’s scorch material or an enlarged impact decal. Airbursts may leave no mark if the ground is out of reach. Independent of Camera Shake Effects. Check report entries for Persistent decal groups and Blast decal placed.

# v1.17 Persistent bullet holes

Automatic in the lobby and matches. Identified bullet impact decal groups receive an extended lifetime, overlap protection and a growing quota for the current world. No marks are saved to disk. High decal counts may affect frame rate and memory. Check the report for Bullet holes persistent groups and material names to verify recognition.

# v1.16 Camera Shake Effects

Incoming hits and explosions including grenades use 1500% of the original amplitude. Weapon recoil remains at 600%. Damage scaling, distance falloff and duration are unchanged.

# v1.15 Camera Shake Effects at 600%

Six times v1.13 amplitude, with unchanged timing. Optional grenade detonation hooks and spatial explosion sounds cover lobby and match play. Nearby blasts during recoil wait for the pulse to finish. Check Camera Shake hook and Camera Shake blast in reports for detection.

# v1.14 Camera Shake Effects at 400%

Optional camera motion for shots, damage and nearby explosions is four times the v1.13 amplitude. Timing and weapon profiles are unchanged. Leave Camera Shake Effects unchecked to disable it.

# v1.13 Positional Camera Shake Effects

Select Camera Shake Effects during setup. This version replaces pitch with a brief backward and upward camera offset, configures the live shake instance and preserves shot history when vest checks report offline. The live position diagnostic reports engine values only. VR rendering still requires headset testing.

# v1.12 Camera Shake Effects

Check Camera Shake Effects in setup to enable brief pitch pulses for local weapon fire, hits and nearby explosions. Off by default. Weapon profiles set recoil strength. Spatial explosion sounds fade out over 16 meters. Some effects may be missed if cues are unrecognized or the headset overrides camera rotation. Rerun setup with the box clear to disable. No vest required.

# v1.11 Specialist sprint rules

Use Standard with Hold To Sprint. Bosun armor and Thal shield block sprint. Evander can sprint during full cloak. When full cloak ends, sprint stops. Click again to drop remaining cloak and sprint once it clears. Thal uses a provisional 610 cm/s cap based on observed sprint speed, reduced if the 60-second sprint curve sample is between 350 and 610 cm/s. Check the report for Loaded v1.11 and Thal sprint curve.

# v1.10 Thal shield sprint restriction

In Standard mode with Hold To Sprint enabled, raising Thal’s gun shield stops sprinting. Lower the shield and click again to sprint.

# v1.09 Armor and sprint footsteps

Standard Hold To Sprint checks armor before starting and during each run. Click again after armor drops. Ground travel triggers specialist footstep cues every 1.65 meters, independent of the arm animation.

# v1.08 Sprint and fire

With Hold To Sprint enabled in Standard mode, firing a weapon in either hand cancels sprint and clears pending sprint recovery. Pressing sprint during gunfire has no effect. Once shooting stops, release and click the sprint stick again. Firing takes priority, so your shot still goes through. The weapon check runs independently of bHaptics.

# v1.07 Sprint jump momentum and crouch exit

With Hold To Sprint and right-stick jumping enabled, takeoff adds the missing horizontal sprint velocity once in the current travel direction. Jump height and air steering are unchanged. Releasing and pressing the sprint stick while crouched requests standing. Hold the new press to sprint once upright. A continuous hold during a slide does not stand you up.

# v1.06 Sprint startup repair

Fixed a first-frame timing error when UE4SS returned a TrivialObject. Held sprint starts with a 1/120-second movement sample and uses elapsed game time afterward. If custom movement throws an error, the mod attempts to release its native sprint restriction and falls back to the sprint flag for that character.

# v1.05 Standard sprint start

Standard Hold To Sprint checks for a named native sprint restriction or an available Boolean disable flag before the stick press. It restores its restriction on switching to Immersive or losing the bridge. The report shows Tracked sprint native guard=none if unavailable. The target reaches 6.4 m/s at walking speeds of 2 m/s and above. Short native lockouts within 350 ms of an allowed sample no longer interrupt the boost. Jump and crouch checks remain separate. In-headset validation is required.

# v1.04 Standard sprint input

With Hold To Sprint enabled and the SteamVR bridge connected, the Valve Index movement click uses a private runtime mapping to avoid starting native sprint animation. Switching to Immersive restores the original mapping. Standard mode checks for new presses on the 10 ms timer and applies movement on the first eligible sample. Actual timing depends on SteamVR and game thread scheduling. Check the report for Index private=true native hold=false click=false.

# v1.03 Standard sprint with tracked hands

Enable Hold To Sprint in the installer and select Standard in the game. This experimental mode ends native sprint and adds swept horizontal travel to normal walking, up to a target of 6.4 m/s. Keep holding through a jump, drop or toggle crouch to resume when grounded and eligible. The report records Tracked sprint and measured addedCm. Native sprint-only effects may differ. Immersive sprint is unchanged.

# v1.02 Standard sprint and arm tracking

Standard sprint suppresses first-person arm sprint blends on the local animation instance. Immersive sprint remains unchanged. With Hold to Sprint enabled, keep holding the sprint button through a jump, drop or toggle crouch to resume when grounded, standing and eligible. Releasing the button cancels the pending restart. Check the report for Sprint arms and Hold sprint resumed entries. Headset testing is still needed.

# v1.01 Crouch slide tuning

Player and bot slides peak at 400% of entry speed and last up to one second. The initial burst keeps its timing and the coast lasts longer. The player peak is capped at 28 m/s.

# v1.00 Crouch slide boost

Player and bot crouch slides now peak at six times entry speed instead of three. The player speed limit during the burst doubles to 42 m/s. The slide still lasts up to 0.72 seconds with unchanged coast timing. Expect more distance on clear ground.

# v0.99 Bot movement in combat and on the way to objectives

Running bots can slide along their path without seeing an enemy. Starts are staggered per spawn. The delay between opportunities is randomized from 2.41 to 3.30 seconds plus scheduling time. Turns, nearby obstacles, objective interactions, ongoing skills and combat can delay or interrupt a slide. In combat bots can slide sideways or diagonally away from a close attacker, jump or crouch.

ARC and Calima can use quick skills while running without an enemy. ARC keeps directional input held during PowerSlide and can steer diagonally across a close opponent’s aim. Calima taps once without added stick input. Her measured direction uses current velocity, then aim when still. Native activation and visual effects require game testing. Assisted movement may occur if activation does not produce a response.

Report guide
- AI slide end shows total displacement, added travel, route selection and stop reason.
- AI dash request shows input and selected direction. AI dash after sprint shows ARC’s readiness recheck.
- AI dash results distinguish observed skill state, movement state and assistance. Assisted movement is not proof of native activation.

# v0.98 PowerSlide and Calima dash inputs

Running bots can now crouch slide along their current path without a visible enemy. Route slides require at least 3 m/s, no visible enemy within 18 m and a 6–9 second cooldown. Each slide lasts up to 0.72 seconds. Logs separate added travel from total movement.

Calima taps the ability for about 0.04 seconds, released on the next eligible update. The mod leaves her aim and movement input untouched. Travel measurement and assisted fallback use horizontal velocity above 10 cm per second, otherwise aim yaw, facing or a target estimate.

ARC-L6 keeps the selected world direction through the sprint lead-in and quick skill release while PowerSlide remains active, with a 1.5 second limit after activation. Extra movement input uses the existing 10 ms timer and depends on game thread scheduling. The report includes directionSamples. Assisted attempts are labeled separately and cannot confirm native effects.

# v0.97 Bot quick skills

Calima and ARC-L6 prefer the same 0.65 second quick skill press and release as Salters. ARC tries sprinting before retrying state 8. If that state persists or a completed input produces no observed skill state or burst, the mod attempts collision-checked movement on navigable ground. Assisted travel targets up to 12 m for ARC and 8 m for Calima. It cannot reproduce native visual effects. The report separates assisted attempts from observed skill activity.

# v0.96 Direct bot skill activation

ARC-L6 and Calima now prefer ActivateSkill on the equipped quick skill when the game exposes compatible activation and release functions. The previous input route remains a fallback. The activity check passes false for bForUI. The dash planner considers targets from 3.5 m away and logs deferred attempts.

Check AI dash request for PowerSlideSkillBP_C or PlayerDashSkillBP_C and via=ActivateSkill. Match the bot ID to AI dash results. Active state and forward travel are separate observations. Normal walking also contributes to displacement. AI dash deferred describes a blocked attempt and is limited to one message per bot every five seconds. This build needs in-game validation.

# v0.95 Native bot skills

ARC-L6 and Calima now aim at a visible enemy and use the quick skill button with separate hold times of 0.48 and 0.10 seconds. ARC's PowerSlide is eligible. The generic combat routine leaves the quick skill button to the dash routine for both specialists. The game determines native travel and collision. Assisted movement is reserved for missing skill and input interfaces.

For an in-game check, watch both bots approach an enemy across open ground. Compare AI dash request with the following AI dash entry for the same bot. The report records forward displacement in cm, input method, observed skill activity, observed dash or slide state and movement assistance. A request alone does not prove activation. Short effects can occur between samples.

# v0.94 Bot mobility and Uplink pickup recovery

ARC-L6 and Calima check for a dash before evading or selecting weapons. Assisted movement targets 12 m and 8 m on clear ground. Bot slides use a stronger initial burst over a 0.72 s slide. Look for AI dash and AI slide end in the report for actual travel in centimeters.

In Uplink a lone unowned and unattached drone that stays still for 10 seconds with repeated nearby players can refresh its pickup overlaps. This experimental recovery does not force possession or award points.

# v0.93 Specialist dashes

ARC-L6 and Calima bots can dash toward visible enemies. Assisted movement targets 12 m and 8 m respectively, stopping 2 m short of the target. The AI waits nine seconds between attempts. Native abilities retain their own movement and cooldowns. Check AI dash in the log for distance in centimeters and whether assistance ran.

# v0.92 VOD punches and dual wielding

VOD can strike up to six meters away. The striking hand extends for 150 ms, holds through impact for 100 ms and returns over 110 ms. Check AI VOD arm in the log for detected animation fields.

Bots try to pair compact guns and fire both hands. They draw holstered compact weapons within 18 meters. Chi keeps his existing behavior.

# v0.91 Airborne sprint

Jumping cancels player sprint immediately. Other falls cancel sprint after 0.15 seconds continuously airborne. Landing restores normal sprint input. Bot sprinting and jump height are unchanged.

# v0.90 Bot grenades and VOD duels

When the pouch API is unavailable, bots launch a temporary actor of the equipped grenade class. This leaves inventory unchanged and uses a 16-second bot cooldown plus team spacing. The mod checks separation before priming. Look for AI grenade world actor, swept throw and review messages. VOD bots brake earlier against each other and circle between swings.

# v0.89 Bot grenade draw and throw

Bots now request pouch removal before the throw, verify detachment, then try native launch. Stationary detached grenades can use physics velocity or a collision-checked arc. The mod waits for forward separation of 5.5 meters before requesting priming. Unsupported pouch calls skip the throw. Check AI grenade draw and review messages in the report.

# v0.88 Bot grenade release

Bots request an unprimed throw. The mod never triggers a grenade by slot. It requests priming only after the inventory count drops and the same detached grenade travels forward at least 5.5 meters from both its launch point and the bot. Unconfirmed throws expire without priming. The game may reject unprimed throws. Check AI grenade review in the report.

# v0.87 Bot combat skills

Experimental bot inputs for two-handed overcharge, Infiltrator quick skill and primed grenade throws. Uses native energy eligibility and charges. No synthetic kill rewards. Unsupported input signatures and unconfirmed grips or charges skip the alternate shot. Grenade inventory is checked again after the request.

For headset testing, compare AI grenade review counts, AI dash request and review, AI alt energy, grip, charged right trigger and end messages. Requests alone do not establish that the game produced a visible effect.

# v0.86 VOD punch contact

When wrist tracking is unavailable, close-range damage accounts for capsule size. VOD versus VOD allows up to 155 cm, including the observed 140 cm standoff. Missing radius data uses the same 155 cm ceiling. Wrist checks, sight, dodge, damage and maximum swing range are unchanged.

# v0.85 VOD pursuit and punch contact

VOD pursues to 1.1 m and assists native ground movement toward 6.5 m/s with navigation and collision checks. Six meters remains the maximum swing range. Scripted damage requires the animated wrist within 55 cm of the torso aim point. If no supported wrist socket exists, fallback damage requires the characters within 1.15 m. The native animation controls visible arm stretch. Look for AI VOD pursuit, AI VOD wrist or AI VOD no wrist in the report.

# v0.84 Respawn skins, jump height and VOD punches

Bots retain the first confirmed Specialist skin and loadout for subsequent spawns. Native world gravity is restored and the gravity checkbox removed. Player and bot jumps target 25 cm less height than v0.83.

VOD bot punches reach up to 6 meters. The attacking controller extends toward the target torso, holds at contact and retracts. Damage is unchanged. Visual stretch depends on the native animation rig.

# v0.81 Jump height

Player and bot jumps target a peak 50 cm lower than v0.80. Gravity and air control are unchanged.

# v0.80 VOD pursuit

AI VOD starts sprinting on acquisition and retries interrupted sprints. Pursuit uses native pathfinding and temporarily raises low movement caps by up to 55 percent, capped at 650 cm/s. VOD brakes at the existing 8 m melee threshold with line of sight.

# v0.79 Higher jumps and bot movement

Bots can jump, crouch and slide against visible opponents. Movement selection uses a randomized cooldown. Slide assistance checks navigation and collision, and is independent of player control options. Check AI jump, AI slide, AI crouch and AI evasion error in the report.

Right-stick jumps target a peak 100 cm higher than v0.78. Uses effective gravity where available and falls back to scaled standard gravity. No changes to horizontal momentum or air control.

# v0.78 Free-For-All scoreboard

One ranked list with Specialist portraits and individual score, kills, deaths and assists. Gold highlights the local player. Missing portraits use initials and unavailable stats show a dash. The compact display and kill-first ranking are unchanged.

# v0.77 Free-For-All scoring

Both displays prioritize individual kills. When unavailable or all zero, use the first active complete set of solo kill, round, match or personal score values. Personal points show a pts suffix on the full board. FFA scores in the diagnostic report identifies the source. Native victory conditions are unchanged.

# v0.76 Experimental Free-For-All

At Play, move left twice from Offline Mode. The separate playlist uses Deathmatch with one player per scoring slot. The mod substitutes eligible next-spawn kits for VOD and Chi, including local selections. It tries to space starts and corrects crowded spawns once on first detection. The 12 m target is best effort. Native scoring and placement need VR verification. Look for FFA in the Revival report.

# v0.75 Four-team Uplink

Restores VOD pursuit and melee across all four teams. Stationary bots get navigation retries after five seconds near spawn. Check FOUR spawn, FOUR departed and FOUR spawn retry lines. Match progress uses the compact top-two display.

Select the card left of Offline Mode. This changes the local game mode before team allocation. FOUR report lines track team capacity, roster, spawn pools, scores and yellow and green overhead markers. Native drone scoring and team hostility for teams 2 and 3 remain unverified. This does not replace the native scoreboard or uniforms. Run Collect-Revival.cmd after closing the game. Reinstall v0.72 to return to stable.

The experimental scoreboard displays four color panels with team scores, names and individual points. The weapon score panel uses two numbers on colored backgrounds. Ties use Blue, Red, Yellow, Green order. Both require verified native four-team data and compatible UMG widgets. Check FOUR widget, FOUR UI and FOUR marker lines for missing bindings.

## Historical notes

## v0.72 Deep crouch fade
The local player uses a very large fade range below full crouch. The change targets SubCrouchAlpha only. Physical head collision can still darken the view. Check the report for Deep crouch fade. Test a low squat away from walls, then a slide and a respawn.

## v0.71 Slide off a ledge
Leaving the ground continues the original 0.72-second slide curve without a launch. Air steering and braking match jumps until landing. Native gravity and ordinary movement continue after the slide ends. This supersedes the v0.69 momentum transfer.

## v0.70 Ramp and edge contacts
Short sweeps now check the surface normal even if the blocking flag is missing. A grounded slide can step over a low rim using collision checks up, forward and down. The step is limited to 15 cm or the movement component step height, whichever is lower. Check Slide contact, Slide step and Slide ledge in the report.

## v0.69 Sliding on ramps
Grounded slides follow walkable inclines. When a sweep meets a ramp, the mod redirects the remaining movement along its surface once. Walls, steep faces and obstructions stop the slide. At a ledge, the slide temporarily permits stepping off while crouched and transfers forward momentum once to native falling physics. The dive peaks at 300% of sprint speed and the slide lasts up to 0.72 seconds.

## v0.68 AI loadouts
The first bot drafted for each specialist randomly selects one of two weapon layouts. An opposing bot of the same specialist gets the other. The roster uses the game's weapon layout table, preferring starting entries and then a unique profession match or specialist-prefixed row. Missing or ambiguous alternatives retain the previous selection behavior. Check “AI layouts” for discovered options and “AI spawned” for actual equipment. Imperia remains player-only. This changes weapon layouts only. The slide keeps its 300% burst and 0.72-second duration.

## v0.64 Original specialist jump sounds
Supports the three-argument ClientPlaySound signature reported by the game. Takeoff looks for audio played during crouch onset, animation references and matching loaded cues. Try crouching once after switching characters. On touchdown the local character's LandingSoundCue takes priority over the walking footstep. Drops ending more than 65 cm below takeoff rely on native audio to avoid doubling. No synthetic sounds are included. The report records cue names, compatibility and playback requests. A missing cue remains silent.

## v0.59 Jump With Right Stick Up
A flick when crouched requests standing only. For a physical crouch, stand up before flicking again. Launch speed targets 1.5 times the previous height with unchanged gravity. Falling movement uses reduced steering and braking, with crouch tracking suspended when available until landing. Camera pose remains headset controlled. Check the Jump end and Jump error lines in the report.

Setup reads the SteamVRBindings JSON files in the game directory to identify the right joystick position action. It prefers Index bindings and records the result in RevivalJump.ini beside the game executable. No SteamVR files are changed. The mod also checks native Index axes and the Up key. If jumping fails, run Collect-Revival.cmd after exiting and look for Axis= and Jump input in the report.

The independent installer checkbox defaults to on. In the lobby or an offline match, center the right thumbstick, then flick it straight up past 74% travel. No click required. Center it before jumping again. Turning and downward movement are ignored. Jump requires ground contact and has a 0.45 second cooldown. Launch speed is approximately 441 cm/s vertically, preserving horizontal momentum. The shared RevivalStick.dll is installed if jumping or hold sprint is enabled. The bridge reads the SteamVR rightaxis action or a physical joystick. Original game bindings are unchanged by jumping. To remove jumping, close the game and rerun setup with Jump With Right Stick Up cleared. Tested with simulated input only.

## v0.56 Combat strafing
Ranged bots on both teams can take two to four alternating sidesteps with randomized timing, pace and pauses against a visible opponent. They use lateral movement input with short collision sweeps on navigable ground. VOD retains his melee approach. Objective interactions and active healing jobs take priority. This is included automatically with either sprint setting. Test movement in an offline match.

## Optional sprint slide

**Slide When Crouching During Sprint** is checked by default. In the Social Lobby or an active offline match, sprint while standing and moving on the ground, then physically crouch or use manual crouch. Either toggle or hold sprint works. Stand up between slides. The slide targets 300% of entry sprint speed for a brief dash (up to 21 m/s), returns to a glide by 0.22 seconds, ends at 0.72 seconds and has a 1.2 second cooldown. It uses the game crouch state and slope-following movement with collision sweeps that account for normal movement. No forced camera movement or custom animation. Clear the checkbox and rerun setup to remove the slide.

One shared timer services all slides. While sliding, it checks for movement updates every 10 ms. No per-slide timers are created. Actual cadence depends on the game. Each correction is limited to 8 cm during the glide and up to 17 cm during the dash and the log records step count and peak distance.

The slide tests use simulated movement. Verify tracking, distance and comfort in the headset. In the game log, look for Slide ready, Slide crouch, Slide start, Slide sweep (requested and measured centimeters), Slide stop or Slide error. Run slide-test.lua alongside the sprint tests.

**Hold To Sprint Replaces Toggle Sprint (Standard Option)** is checked by default on every run. Clear it for original controls. Setup then omits the hold logic and removes the previous RevivalStick.dll from the active mod folder. Rerun setup to switch modes.

Close the game and run Larcenauts-Revival-Mod-v0.72-Setup.exe over v0.71. No separate program is needed. Choose Standard sprint and keep the left thumbstick tilted forward while clicking, holding and releasing it. Sprint should end on release. The motion-based immersive option is excluded.

With the SteamVR bridge loaded, Standard mode temporarily moves the Valve Index movement click from LeftStickClick to SprintHold. The original click is removed only after SprintHold is present. Switching to immersive mode restores the click. The mod no longer forces sprint starts on this path. The release watchdog waits four up samples, but native input can stop sooner. Check Hold sprint Index native hold=true click=false and Hold sprint sample lines for horizontal speed in cm/s. If the native action is ignored, sprint may fail. Close the game and reinstall v0.48 to revert.

VOD bots now engage and can land assisted hits out to 8 m. Sprint braking begins at 9 m. Damage, punch timing and the human player's reach are unchanged.

If sprint still toggles, exit and run Collect-Revival.cmd before starting the game again. The updated report keeps startup diagnostics separately. Look for RevivalStick.dll present, Hold sprint bridge loaded, Hold sprint bridge state and paired Hold sprint down and up lines. An offline state or a missing loader means that direct SteamVR input was unavailable. A controller or custom binding that never reports a press may still toggle. Tests used simulated input and do not verify the live game.

### Source and build

The root Build.cmd packages the included DLL with the mod. To rebuild the input reader first, run native/Build.cmd from a Visual Studio x64 Native Tools Command Prompt. It builds Stick.c with the exports in Stick.def. The DLL has no external OpenVR SDK dependency. Use the five-argument wrappers shown in main.lua. Jump uses rising, up, neutral, other, offline. Its result convention returns a suffix of the five supplied strings. For the simulated bridge test on Linux, run gcc -O2 -fPIC -shared native/mock.c -o mock.so and lua5.4 native/mock.lua from the source root.

Earlier notes below document previous builds.

## v0.46 standard sprint input

Close the game and run Larcenauts-Revival-Mod-v0.46-Setup.exe over v0.44 or v0.45. This includes the 10 m VOD bot reach from v0.45 and keeps Imperia out of the bot draft.

Use Standard sprint. While moving forward, click and hold the left thumbstick, then let the click go while keeping the stick tilted forward. Sprint should end without a second click. Repeat after a respawn.

The mod looks up Unreal action mappings, adds SprintHold for the identified stick input and checks that the binding exists before removing a matching unmodified Sprint or SprintToggle action. The default is the Valve Index left stick. Keyboard shortcuts and other stick actions are left alone. Changes are made in memory. The mod does not call SaveKeyMappings or edit SteamVR settings.

The input check uses both button state and time held, and can read the engine's mapped key directly. After release it watches for a delayed toggle for four samples. Immersive sprint skips the input check. To disable the feature, close the game, change local enabled=true to false inside the holdSprint block in Firestorm/Binaries/Win64/ue4ss/Mods/CanalProbe/scripts/main.lua and restart.

The included tests simulate Unreal input. SteamVR may deliver a different action or the game may ignore the native hold mapping. If it still toggles, exit and run Collect-Revival.cmd before starting the game again. The report now preserves the latest 100 sprint and version messages separately from the general log. Check Hold sprint binding, native, ready, down, up and native start without sampled click. A mapped result confirms registration only. Verify that a press and release appear for each click.

## v0.45 VOD bot range

Close Larcenauts and run Larcenauts-Revival-Mod-v0.45-Setup.exe over v0.44.

VOD bots on both teams can start and land a punch from up to 10 meters away, measured between pawn positions in three dimensions. They stop sprinting at 11 meters, brake within attack range and try to step back inside 2.4 meters when navigation permits. The mod checks sight and range again at contact. A sidestep more than 1.2 meters off the original strike line avoids the assisted hit.

The existing damage fallback supplies the extra reach. VOD's visible arms keep their usual length, so a distant hit can look like an air punch. Damage, punch timing and human VOD controls are unchanged. The limit in main.lua is vodReach in centimeters.

The simulated tests cover starting a strike at 10 meters, withholding a strike outside that range, moving to 10.01 meters during windup, dodging sideways and breaking line of sight. For a live check, look for AI VOD intercept and AI fist contact in the report. The cm value records distance at each event. Older release notes below describe earlier builds.

## v0.44 faster VOD reactions, bot roster and hold to sprint

With Larcenauts closed, run Larcenauts-Revival-Mod-v0.44-Setup.exe over v0.43. Older notes describe their respective releases.

### Standard sprint

Select standard sprint in the game. Move forward and hold the left thumbstick clicked down. Release the click while still pushing forward to stop sprinting. Touch alone does not count. The mod reads the local controller about every 50 ms, checks whether sprint is allowed and ends the sprint on release. It skips immersive sprint. SteamVR bindings and saved settings are unchanged.

The default assumes movement on the left stick. For swapped controls, close the game and change local side="Left" to local side="Right" in the holdSprint block in Firestorm/Binaries/Win64/ue4ss/Mods/CanalProbe/scripts/main.lua. To restore native toggle behavior set local enabled=false in that same block.

### Bots

Imperia remains playable. The bot draft excludes her on both teams. A bot scheduled to respawn as Imperia gets another supported loadout when the game exposes the next-spawn fields. The mod does not replace a live pawn mid-match. Older bow code remains for compatibility with native overrides.

VOD can scan for visible opponents within 15 m between normal tactics passes. The new scan interval is 120 ms, typically about 150 ms on the 50 ms polling loop. He can redirect his pursuit after 550 ms and start a punch as soon as focus is confirmed within 2.2 m. The minimum interval between punches is now 380 ms, down from 490 ms. Punch power and damage settings are unchanged from v0.43. The game still controls skill availability and can delay a strike.

### Live check

Select Imperia yourself and check the scoreboard for AI picks. Approach an enemy VOD from outside melee range. Check how quickly he closes in and starts swinging. Try holding and releasing the left stick several times while continuing to move. If sprint stays on, exit and run Collect-Revival.cmd before relaunching. Look for Hold sprint down, Hold sprint up, AI VOD intercept and AI draft. Missing stick messages may indicate that SteamVR maps your click to a different input key.

Lua tests use simulated game objects. They cover roster selection, local hold and release, blocked sprinting, immersive sprint exclusion, VOD reaction and interruption. They cannot confirm physical controller mappings or in-game response times.

## v0.43 experimental combat and movement

Close Larcenauts and run Larcenauts-Revival-Mod-v0.43-Setup.exe over v0.42. Earlier notes below describe their respective releases.

### VOD

VOD brakes near an opponent, tries to back away if closer than 1.4 m, and moves his tracked hand through an extension and return over 0.44 seconds. The melee actor now uses 90% of maximum power or its damage threshold, capped at maximum power. If no native hit is detected, the fallback requests 52 points instead of 28. The game can reduce this value. Check AI fist contact for the returned value and recorded vitality. Late native hits could still overlap a fallback.

### Imperia

A failed MoveToLocation now starts a short independent movement attempt. The mod checks navigation ahead, supplies movement input and can take small collision-swept steps if the bot remains slow. A missing walkable projection or blocked navigation ray cancels that step. The mod also tries up to one 85% bonus charge per draw when both current and bonus charge remain zero. The existing delayed damage check remains. This does not guarantee an arrow appears. Look for AI walk and movedCm, AI draw assist, AI bow release, AI arrow and burst counter changes. A successful hit alone cannot confirm a visible projectile.

### Chi

When the equipped healing gun conflicts with an earlier fire command, Chi waits for it to clear and retries. With a focused, visible, injured teammate and a sustained beam command, Chi checks the target's health. If there is no observed increase above 0.25 HP after 0.65 seconds, the mod requests up to 12 HP through HealAmount, then waits at least half a second before another request. The request is capped at missing health. Incoming damage can mask native healing, so the assist can supplement a working beam under fire. Look for AI Chi assist and the before and after HP. The visual beam and the fallback are separate.

### Live check

Watch an exchange without shooting for a few seconds. Check VOD's spacing and arm motion, whether Imperia leaves spawn and fires visible arrows, and whether Chi can restore a stationary teammate's health. The movement fallback can look uneven if the game resists the inputs. Simulated tests cannot verify actual collision, animation, damage balance or healing. After exiting, run Collect-Revival.cmd in Firestorm/Binaries/Win64 before launching again to preserve the report.

## v0.42 experimental VOD and Imperia update

Close Larcenauts and run Larcenauts-Revival-Mod-v0.42-Setup.exe over v0.41. Older release notes below are historical. The vest settings from v0.40 are unchanged.

### VOD

The mod updates the bot's tracked hands relative to its head, separates the fists below face level, and extends one hand at a time. It attempts to drive the melee actor's punch direction, power and animation callback. The strike uses 72% of the actor's maximum power or its damage threshold, whichever is higher, capped at maximum power. The shortest interval between punches is about half a second. A melee actor alone no longer counts as contact.

When chasing a live opponent more than 4.25 m away, VOD requests the sprint state if CanSprint permits it. The mod clears sprint it initiated on approach, a combat job, loss of pursuit, objective work or round transition. It does not force movement speed. The guard and sprint changes are restricted to AI-controlled VOD.

### Imperia

Imperia now checks the bow's PrimaryAction for charge, trigger and burst data. The bot starts with the hands close together, extends the left arm, draws the other hand toward the face and releases. A change in the burst counter or falling ammo suppresses the fallback. If Imperia stalls, the mod now supports the 15-input MoveToLocation function found in the supplied Windows executable.

### Gameplay and limitations

The attack fallback now calls ApplyDamage on the target actor with a directionless damage event. It still requests 28 points for melee and 34 for arrows. The game determines actual damage. The mod checks enemy identity, sight, range, observed vitality and latest damage time. The bow fallback checks an estimated intercept after a flight delay. A late native hit could still overlap and fallback damage may lack directional feedback, weapon attribution or a visible projectile. To disable fallback damage, set enableContactFallback=false in the installed ue4ss/Mods/CanalProbe/scripts/main.lua with the game closed.

This build targets alternating punches and a standard bow shot. It does not specifically script simultaneous two-fist attacks or alternate bow volleys. Mocked tests cover the new control paths. They cannot confirm what the game renders, whether the engine accepts the inputs or whether game animation overwrites tracked pose data.

### Live check

Watch VOD from the side as he closes the gap. Check that his hands separate, he sprints, slows down and alternates punches. Watch Imperia from behind and check that she moves away from spawn and releases visible arrows. Check for health loss or duplicate hits when the player is not firing. Exit the game and run Collect-Revival.cmd in Firestorm/Binaries/Win64 before another launch. Useful lines include AI VOD guard, AI sprint, AI VOD swing, AI fist contact, AI route status, AI nock, AI bow release, AI arrow and AI weapon error. A changed punch index alone does not confirm a visible strike.

## v0.41 experimental specialist combat

Close the game and run Larcenauts-Revival-Mod-v0.41-Setup.exe over v0.40. Earlier version notes below describe older behavior. The v0.40 vest settings still apply.

Both bots can pursue an opponent for navigation when no enemy is visible. They still require line of sight to attack. If they move less than 90 cm between route checks, Imperia and out-of-sight VOD try a new reachable waypoint using the AI controller directly. Look for AI seek, AI route status and AI reroute in the report.

VOD starts a combo within 2.2 m. If the game activates the hand skill but exposes no melee actor, the mod tries the corresponding boolean punch animation input when available. It checks the target again after windup. A still-active punch with no observed native contact can request 28 damage.

Imperia uses the native AI bow input when the single loaded arrow has no readable trigger object. She keeps the charge input on bows that expose it. When the ammo stays at one and neither trigger nor burst data confirms a shot, the mod waits for estimated travel time and checks whether the target is still within 85 cm of the predicted point. It can request 34 damage. This approximation uses line of sight and target position, without a second physical projectile or a full collision sweep.

These are trial damage values. Both fallbacks call Unreal ApplyDamage, skip changed health plus armor, and require an opposing live target, correct pawn and clear sight. A late native hit could still overlap. The game may ignore generic damage or fail to show a punch, projectile or kill credit. To disable both damage fallbacks set enableContactFallback=false in the installed ue4ss/Mods/CanalProbe/scripts/main.lua while the game is closed.

### Live check

Watch VOD approach an opponent in the open, then check for alternating punches and a health drop. Watch Imperia leave cover and shoot at a stationary enemy, then sidestep during the draw. Check for unexpected damage behind cover or double hits. Exit and run Collect-Revival.cmd in Firestorm/Binaries/Win64 before launching again. Search the report for AI fist contact, AI bow draw, AI arrow contact and AI arrow miss. An engine result is the returned damage value, not proof of animation.

The included Lua tests use mocked engine objects. The new tests exercise movement recovery and seven cases per attack including native hit suppression, dodges, team changes, transition cancellation and sight loss. Real gameplay remains unverified.

## v0.40 directional impacts and Zero Kelvin AI

Run the setup EXE with the game closed. This build includes the v0.39 bot changes below and can be installed over v0.38.

Connect the vest in bHaptics Player. After the startup heartbeat, press F7 in the lobby to feel front, right, back and left in order. F8 reverses the front panel left/right and F10 reverses the rear panel left/right for this session. Repeat F7 after changing either panel. F9 still retries the connection.

Incoming damage takes priority over both shooting channels. Recoil runs at 68% of the old strength. Each hit cancels the mod's active shot pulses and blocks recoil for 270 to 365 ms. The strongest nearby motors receive 90 to 100% intensity for 165 to 260 ms. The code uses two separate 20-motor panels. Change impact.power in the impact table in main.lua to reduce hit strength, for example from 1.0 to 0.7.

Direction is relative to the local character's yaw, falling back to camera yaw, without a physical torso tracker. The mod uses the attacker position, then the incoming vector or contact point when available. Unknown direction produces a broad pulse. Damage is sampled about every 50 ms during active play, so simultaneous hits can merge and fatal hits can be missed. Game-native haptics stay enabled. The mod never cancels all vest effects.

Run impact-test.lua from this folder using Lua 5.4 for the simulated motor and priority checks. In-game verification still needs a connected vest. Test while firing continuously and taking damage from different sides. After exiting, run Collect-Revival.cmd and check bHaptics impact entries. Zero degrees is forward, 90 right, 180 behind and 270 left. A successful submission records a software call and does not verify motor output.

## v0.39 Zero Kelvin combat update

Close Larcenauts and run Setup over v0.38. The mod now updates live bots even if it fails to generate any team spawn markers. This applies to all offline maps. The mod only attempts marker-based respawns when markers exist. Thunderhead keeps its native restart logic. Zero Kelvin now checks the roster at Thunderhead's interval. Idle VOD and Imperia bots can both advance or regroup when no enemy is visible.

Run team-weapons-test.lua with Lua 5.4 in this folder. The simulated Zero Kelvin match starts with twelve characters and zero generated markers. It checks melee activation and bow input across both halves. Separate tests cover movement orders when enemies are hidden. These tests do not confirm animation, damage, projectile creation or actual navigation.

For a live check, look for AI update enabled Zero Kelvin / Heist generated=0 when no markers were created. AI punch and AI melee end describe VOD. AI bow draw, AI bow release and AI arrow describe Imperia. If a bot still stalls, exit and run Collect-Revival.cmd in Firestorm/Binaries/Win64 before relaunching.

## v0.38 Heist halftime test build

Close the game and run the installer over v0.37. Both Zero Kelvin and Thunderhead now check the local camera before waiting for the full bot roster. If the between-round timer expires, the mod can resend the local fade completion acknowledgement up to three times. The game controls the round clock.

Once play resumes, the mod checks for a controlled live specialist, repairs a stale view and clears the camera fade. This also covers UE4SS builds where the fade flag is a wrapped value. When no pawn is assigned after 1.5 seconds, the mod can request a native restart if the game allows it, all three pawn references are vacant and there is no positive respawn timer. It leaves spawn placement to the game. Recovery stops on travel, match end, a subsequent death after control is confirmed, or timeout.

Run halftime-test.lua with Lua 5.4 from this directory to exercise the simulated cases. For a live test on each Heist map, time the gap from the end of the halftime countdown to the first visible frame with control. Verify the new side and check one ordinary respawn. If the screen stays dark, exit and run Collect-Revival.cmd in Firestorm/Binaries/Win64 before relaunching. Look for Heist halftime, Heist intermission, Heist local, Heist view restored and Heist fade reset.

## v0.37 melee and archery test build

Close Larcenauts and run the EXE from any folder. It can update v0.36. These notes supersede earlier combat notes below.

- VOD approaches visible opponents and starts a short combo inside 3 m. The mod alternates MeleeRHSkill and MeleeLHSkill, checks native readiness and retraction, and releases an active punch on interruption. It skips gun selection and controller fire even when neither hand is available. Damage and collision remain under game control.
- Imperia checks for visible targets out to 75 m, tries movement toward the center when idle and uses the bow trigger with charge feedback. When the maximum charge time isn't exposed, she uses a 1.05 s draw. For moving targets, lead is capped at 0.55 s. The fallback speed estimate is 45 m/s with no gravity correction unless the weapon provides a gravity scale. The game creates the actual projectile.
- These are simulated tests. In a match, look for left and right arm extension at close range and arrows leaving the bow against a crossing target. After exiting, run Collect-Revival.cmd in Firestorm/Binaries/Win64 before starting another session. AI punch and AI melee end show the hand, activation or blocking reason. AI bow draw, AI bow release and AI arrow show charge, aim adjustment and firing evidence. Health loss and animation still need live confirmation.
- Grenade dispatch recognizes the logged InitialLocation and InitialVelocity arguments and the observed Soul, HE, Chain and Marking item names. VOD favors punches within 3 m. Check the in-game count and trajectory to confirm that the engine accepts a throw.

## Build on Windows

1. Extract the entire ZIP to a writable directory.
2. Install [NSIS](https://nsis.sourceforge.io/Download) with the amd64-unicode target, System and nsExec plug-ins. The original build used Debian NSIS 3.11-1.
3. Double-click **Build.cmd**. Alternatively, run `makensis revival.nsi` from this directory.

The output is **Larcenauts-Revival-Mod-v0.72-Setup.exe** beside the build script. Building does not run the installer. No Visual Studio project is required.

## Project files

- **revival.nsi** defines the Windows installer, extracts the files to a temporary directory and launches Windows PowerShell.
- **run.ps1** starts the installation and reports the outcome to NSIS.
- **setup.ps1** finds Steam libraries, checks prerequisites, backs up existing files, updates Engine.ini and installs the mod. The rollback covers game and configuration files. It does not uninstall a Microsoft runtime.
- **payload/ue4ss/Mods/CanalProbe/scripts/main.lua** contains the Revival Mod. Keep the CanalProbe directory name for compatibility with existing installations.
- **payload/Collect-Revival.cmd** collects diagnostics.
- **payload/ue4ss/Mods/mods.txt** enables the mod on clean installs. Existing installations keep their other mod entries.

The entire payload directory is embedded recursively. Keep unrelated files outside it.

## Test the installer logic

From a disposable copy of this folder, run `pwsh -NoProfile -File ./test.ps1` with PowerShell 7 and Larcenauts closed. The test uses temporary game directories, stubs the Visual C++ runtime check and writes engine.new and mods.new in the current directory. It tests library detection, conflict handling, clean installs, repeated installs, UTF-16 configuration, backups and rollback. It does not exercise the Windows UI, runtime download or gameplay.

## Dependencies

The ZIP includes the compiled loader and support files from [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0), with a customized mods.txt. See payload/ue4ss/LICENSE for its MIT license. [Upstream loader source](https://github.com/UE4SS-RE/RE-UE4SS/tree/v4.0.0) is maintained separately.

Setup uses Windows PowerShell and requires write access to the game folder. If required runtime DLLs are missing, setup downloads the Microsoft Visual C++ x64 redistributable from Microsoft and checks the publisher signature. That step requires internet access and may request elevation.

## Thunderhead test

With the game closed, install v0.35. To request Thunderhead on the first Offline Mode join, change the first line of the installed ue4ss/Mods/CanalProbe/scripts/main.lua to local thunderFirst=true. Restore false after testing.

Check initial enemy positions, kill several opponents, switch sides and respawn twice. Confirm the doors open for your team. Exit and run Collect-Revival.cmd in Firestorm/Binaries/Win64 before relaunching. Look for Thunderhead native, map starts and nearestEnemy. Version 0.35 leaves Thunderhead spawn selection and pool management to the game. Other maps retain the original generation logic.

## Startup test

Run `lua startup-test.lua` with Lua 5.4 from this folder to simulate a loading interruption and playlist change. The test does not launch the game.

The first 80 polling intervals (about 20 seconds after Lua loads) schedule no game-thread callbacks from Revival. The script then waits for a consistent Social Lobby across nine samples and rechecks the playlist before binding. UE4SS itself and other mods still start normally. Wait for Offline Mode to appear before choosing Start Game.

To test on Windows, fully exit between five launches. If startup fails, run Collect-Revival.cmd in Win64 before opening the game again. Compare the startup messages with the latest crash timestamp.

## bHaptics startup heartbeat

Launch bHaptics Player and connect the vest before starting the game. After the initial lobby settles, feel for two tactile pulses on the upper front of the vest. The game submits a stronger first pulse followed by a softer pulse on the next quarter-second poll. The game checks for a late connection throughout the local lobby and during active offline play. The check cannot confirm individual gameplay events.

If silent, close the game and run Collect-Revival.cmd before restarting. Look for bHaptics messages in the desktop report. A submission message only confirms that the Lua call returned. Run lua heartbeat-test.lua in this folder for simulated startup cases.

## Vest recoil in v0.35

Recoil works through the native bHaptics request library in the Social Lobby and active offline matches. The mod checks the local player's hand slots and selected weapon every 50 ms while play is active. It checks vest availability every two seconds. It does not change the game's own haptics settings or control trigger input.

Profiles are selected from weapon class and name, reflected weapon type where available, and clip size or fire interval as fallback hints. Unrecognized weapons get a light standard kick. Recoil uses clip decreases, burst changes and available firing flags. Very rapid shots may blend, and weapons that expose none of those signals may remain silent. Holstering, switching or respawning resets the sample baseline. The first observed ammo value does not generate a shot.

| Profile | Intended feel |
| --- | --- |
| Pistol | Short localized tap |
| Hand cannon | Heavier snap and short decay |
| SMG | Fast light taps |
| Assault rifle | Firm shoulder and upper chest |
| Machine gun | Lower, wider sustained impacts |
| Shotgun | Broad double impact across the chest |
| Sniper | Strong focused impulse and long decay |
| Launcher | Deep spreading impact and tail |
| Bow | Small inward snap |
| Crossbow | Firmer mechanical release |
| Beam | Soft repeating pulse |
| Energy gun | Rounded pulse with light tail |

In the installed ue4ss/Mods/CanalProbe/scripts/main.lua, set recoilScale to 0 to disable weapon feedback, or 0.5 for half strength. Set mirrorRecoil to true if the firing side is reversed on your vest. Restart the game after editing.

To check a weapon, fire a few rounds, swap weapons and repeat. After quitting, run Collect-Revival.cmd before relaunching. Look for bHaptics equipped, profile, and recoil signal messages. Report the Specialist, weapon and firing mode if a gun feels incorrect. The log cannot confirm physical output.

Run lua recoil-test.lua with Lua 5.4 from the project directory to simulate classification, per-hand patterns, swaps and shot detection. The synthetic cases do not represent verified in-game loadouts.

## v0.35 experimental offline bots

During the initial countdown the mod samples a lineup for each team without replacement from Guardian, Infiltrator, Hunter, Bones (Chi), Salters, ARCL6, Bosun, VOD and Vampire (Imperia). Your selection is reserved if known at that moment. The mod keeps existing bot choices where they match the draw and stages the remaining choices for the next spawn. It skips incomplete rosters and never changes the human player's selection. Late selection changes and native game overrides can affect the actual lineup. The mod reads starting weapon layouts and skins from loaded game tables. It keeps native selections when the required data is missing.

During combat bots can request quick and deploy skills. The mod checks for an enemy in range, sight or focus, skill availability and current activity. It gives priority to quick skills when hurt or under close pressure and staggers requests per team. It does not refill skill energy or change cooldowns. Some abilities may require aiming or controller input that the AI cannot provide.

To troubleshoot, exit after a match and run Collect-Revival.cmd in Win64 before restarting. Look for AI draft, AI roster requested versus actual, AI combat, AI skill requested and AI skill follow-up. A request is not confirmation that the effect occurred. To disable either change independently, set shuffleBots or assistSkills to false in ue4ss/Mods/CanalProbe/scripts/main.lua while the game is closed.

Run lua bot-test.lua from the source root with Lua 5.4 for simulated roster and skill tests. The test does not load game assets or run a match.

## v0.35 Social Lobby and vest recovery

Recoil starts after the startup hold and lobby stabilization. Equipped weapons use the same per-hand profiles as matches. Lobby guns with unchanged ammunition can also use their simulated firing state. The mod stops monitoring while leaving the lobby and during automatic travel.

The vest is polled once per second while unavailable and approximately every two seconds while connected. After sustained unavailability the mod requests that the game enable haptic output. It checks again, discards stale weapon readings and plays a heartbeat on recovery. Short interruptions may recover without an additional heartbeat.

Press **F9** with the game focused in the lobby or an active offline match to re-enable feedback and retry the heartbeat. Wait at least two seconds between presses. If silent, check that bHaptics Player shows the vest connected, reconnect the vest there, then press F9 again. The mod cannot restart the game's underlying native SDK or pair hardware. A stalled plugin may still require restarting the game. Run Collect-Revival.cmd before restarting to save diagnostics.

Run lua lobby-test.lua in this directory with Lua 5.4 to simulate the new lobby behavior, including delayed vest availability, loss and recovery, F9, gunfire and exit. This does not exercise real hardware.

## v0.35 weapon polling hotfix

The crash dump showed a one-argument function called without arguments near GetSelectedWeapon. Both weapon paths now supply a slot. The recoil code checks both hands first, skips the selection fallback when either hand holds a weapon and waits through brief empty-hand periods. Match weapon checks resume after the same living pawn stays under local control for at least 0.7 seconds. Ordinary magazine weapons use ammunition changes in matches, which can miss shots that consume no ammo. The lobby still monitors simulated fire. Bot selection and skill settings are unchanged.

Run lua weapon-transition-test.lua in the source root with Lua 5.4. This simulates a shotgun to SMG to shotgun swap over 750 samples, checks the one-argument signature, and checks the respawn delay. To test in VR, play Thunderhead past the first minute, switch between the SMG and shotgun, fire each and check recoil. If the game crashes, run Collect-Revival.cmd before restarting and retain the new crash files.

## v0.35 — Bot weapon selection and Chi support

Both teams use the same decisions. Bots can switch when their current gun is empty or a different weapon suits the engagement distance. The human player keeps manual control.

Chi checks for wounded teammates, including the player, below 90% health within roughly 18 meters. He prioritizes critical injuries and considers distance and visibility. He verifies the healing gun is equipped before firing. Healing attempts end on recovery, lost sight, or timeout. The game handles healing. The mod never writes health directly.

### In-game check

Start a match with Chi on your team. Take damage, move into his view and watch your health. Move behind cover to check that he stops. Repeat with a wounded bot and observe the other team's Chi. Watch other specialists during reloads and close engagements. After exiting, run Collect-Revival.cmd in Firestorm/Binaries/Win64 before starting another session. Check for AI Chi support scan, AI inventory, AI weapon API, AI weapon fire and AI weapon end. Health changes during a beam attempt can also come from other sources.

The team-weapons-test.lua simulation covers both teams and denied swaps. Simulated health changes exercise decision logic only. The actual weapon signatures, inventory access and healing behavior still need live verification.

## Testing v0.35

The late countdown draft prioritizes VOD, Bones and Vampire across both teams where matching equipment is available. Bots can draw a different skin each match. Set randomBotSkins to false to use starting skins for new picks and preserve existing skins for unchanged picks. Vampires are excluded from assisted combat swaps. The game can still override a pick. Check AI kit, AI spawned and gallery entries for weapon layout, skin, animation and mesh. The mod does not forcibly reset a live animation.

Quick and deploy skills alternate when both are available. Individual specialist abilities that require special input may still go unused. The vest is re-enabled at match entry and recoil can also use firing flags with a constant clip. F9 manually retries the vest.

Finish a match without input and let the countdown expire. A lobby handoff can briefly appear before travel resumes. Check for rotation and Game poll lines in the report. Run lua rotation-test.lua from the source folder for simulated travel and callback tests. All simulated tests use synthetic game objects.

## v0.35 mid-match stability and specialist attacks

Game updates and recoil now use one 50 ms timer, with a full update every fifth cycle. A delayed callback blocks further scheduling until it returns or the watchdog replaces it. The shooter uses the slower update to check respawn state. Reload magazines and loose ammunition are excluded from weapon sampling. These are precautions for a crash in UE4SS. The dump did not identify a single Lua statement.

Chi can fire his hand cannon without changing weapons. After a healing attempt he gets a short opportunity to engage a visible threat. Imperia holds her attack for about 0.9 seconds before release and avoids assisted secondary swaps. VOD pursues visible opponents within 24 meters and attempts a close attack within 3 meters through an attached weapon or a supported controller fire function. The game handles movement, hit detection, healing and damage. There is no artificial damage fallback.

For a live test, play through several shotgun reloads and respawns. Check both teams during the opening engagement because the game can reassign bots on respawn. Exit and run Collect-Revival.cmd before relaunching. Look for AI no attack weapon, AI weapon API, AI weapon fire and AI weapon end. A fire entry confirms an input request only. Run team-weapons-test.lua and weapon-transition-test.lua under Lua 5.4 for simulated attack and reload checks.

## v0.35 specialist retention and portraits

During an offline match, a confirmed VOD, Chi or Imperia bot keeps its original specialist, weapon layout and skin as the intended next spawn. The mod checks the bot controller, player state and team before correcting changed selections. It does not replace live pawns. Native changes immediately before spawning can still override the choice.

The portrait update looks for visible scoreboard and team rows and uses the active specialist's loaded icon. It requires a matching player state or a unique player name and a supported image field. Rows without a reliable match are left alone. Run lua identity-test.lua for mock respawns and portrait matching.

For a live test, open the scoreboard before a specialist dies and after two respawns. Compare the icon with the bot on the field. Look for AI respawn expected and active values, AI kit portrait availability, and AI portrait entries in the diagnostic report. A portrait entry records the brush update and cannot confirm how long the UI retained it.

## v0.36 combat test build

Close the game and run the setup EXE from any folder. Earlier version notes describe historical behavior. This version returns temporary swaps to the original hand after the burst when both items still match. It reserves sidearms for empty clips and allows a close shotgun swap. Chi checks again for wounded allies without a six-second attack window. The bow and beam prefer a held trigger if exposed. VOD pursues visible targets and requests controller fire within 3 m using EnterCQC (fallback 8 from the game's enum order). Imperia tries to regroup with a distant ally if stationary without a visible enemy.

### Grenade policy

The bot inspects slot 6 and the available item's title or class. Unknown items and incompatible throw signatures are skipped. Only the game's existing inventory is used. There are no free refills or direct changes to health. The following links are the official specialist profiles.

| Specialist | Equipped grenade | Intended aim |
| --- | --- | --- |
| [Thal](https://www.larcenauts.com/thal) | Halemar | Wounded ally or self under 85%, also damages nearby enemies |
| [Chi](https://www.larcenauts.com/chi) | Leech | Enemy while Chi needs health. The Transfuser and Ghilani Field heal allies |
| [Calima](https://www.larcenauts.com/calima) | Smoke | Between the bot and an enemy to screen sightlines |
| [Bosun](https://www.larcenauts.com/bosun) | Vulnerability | Enemy group to make them more vulnerable |
| [VOD](https://www.larcenauts.com/vod) | Fungal | Enemies at range to slow them |
| [Imperia](https://www.larcenauts.com/imperia) | Animax | Clustered enemies for area damage |
| [Salters](https://www.larcenauts.com/salters) | Phonon | Enemies for explosive damage |
| [Evander](https://www.larcenauts.com/evander) | Target | Enemies to mark them |
| [ARC-L6](https://www.larcenauts.com/arc-l6) | Plasma | Groups for chain damage |

Explicitly identified team buffs target allies or self near opponents. Offensive throws require sight, 7–19 m range and a clear 5.5 m area around the intended impact free of allies. Flight assumes standard gravity. Obstacles and moving targets can alter the result.

### Verification

Run team-weapons-test.lua with Lua 5.4 from this directory. The mock objects check bot decisions on both teams, including a human patient. Live grenade item names, throw parameters, ammo consumption, punch animations, arrows and healing still need an in-game test. A requested action is not proof of a hit. After exiting, run Collect-Revival.cmd in Firestorm/Binaries/Win64 before reopening the game. Look for AI grenade, AI weapon API, AI bow regroup, AI weapon fire and AI weapon end. Check the grenade count and patient health alongside the video.
