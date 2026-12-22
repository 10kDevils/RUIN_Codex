# RUIN Codex changelog

Versioning: the third number counts the meaningful changes made since the second number last went up.

## 0.9.8

- **Drops and kills count once per group on WoW Forever.** Codex picks one RUIN member per group to report for those without RUIN; it compared "Asterion" with "Asterion Sumarr" and could count a drop or a boss kill more than once.
- Spell ranks are read on clients with the classic spell book, for the rank-up check.

## 0.9.7

- Version matched to the rest of the suite.

## 0.9.6

- Version matched to the rest of the suite.

## 0.9.5

- **Raid loot wishlists.** At level 60, your Best in Slot picks (best through 5th) that drop in an open raid become your wishlist, shared with the org, along with the raid pieces you already wear. Any item's tooltip says who in RUIN wants it, how high it ranks for them, and who has it.

## 0.9.3

- **Only gear you can get now.** Best in Slot, its 2nd to 5th picks and the level previews leave out raids that aren't open on WoW Forever, and quests that need their drops. Onyxia's Lair, Barrow Deeps and Hyjal Summit join on 9 December; the other raids stay out until they open.
- **BiS through 5th BiS at level 60.** When you look at level 60, a setting over your character picks BiS, 2nd BiS, 3rd BiS, 4th BiS or 5th BiS, and every slot and your character's look switch to that pick. Rings and trinkets are dealt in turn so the pair never repeats, and a one-hander gets an off hand. A piece you wear that's within your pick is marked gold with its rank, like "3rd best in slot at 60"; the gear rating still measures against the best.

## 0.9.2

- Version matched to the rest of the RUIN suite; no changes.

## 0.9.1

- Version matched to the rest of the RUIN suite; no changes.

## 0.9.0

- **Best in Slot for RUIN Exchange.** Exchange's *Add my Best in Slot* takes the pieces from your Best in Slot list that can be traded (not ones you wear, not ones that bind when picked up) for its watch list.

- **The best quest reward for you.** When a quest offers a choice of rewards, Codex weighs each against what you wear (or uses Ruinous Forever Planner's verdict when it's loaded), marks the best upgrade you can use with its gain ("+18%", or "NEW" for an empty slot) and names it in chat. When none is an upgrade it marks the one that sells for the most. It never picks for you.

- **Best in Slot status line fits**: the line under your name is shorter ("Best now, by Codex's stat weights.") so it isn't cut off before the level slider, and while items load it shows *Loading N items...* in its place.
- **Excavation Site's journal name fits**: the dungeon list shows it as *Exc. Site: Wetlands*, so the zone is no longer cut off.

## 0.8.10

- Version matched to the rest of the RUIN suite; no changes.

## 0.8.9

- **Preview your best gear at a higher level.** A slider at the top of the Best in Slot tab: all the way left is your level now; slide right to see the best you could wear at a higher level, with a notch at every fifth level above yours up to 60 (5, 10, 15 ... 55, 60). It snaps to the notches (the mouse wheel steps between them), the label says which level you're previewing, and the slots, the character and the gear score follow it. Each level is worked out in the background, with the same rules as your own (armour as if you were that level: mail and plate from 40). At 60 there's no slider. The knob sits right on your level at the left end, on each notch, and on 60 at the right (the game keeps a slider's knob inside its frame, so the track and notches are inset by half a knob to match).
- **Gold for gear that's best at level 60.** Best in Slot also works out your best pieces at level 60 (after your own level's, in the background; at 60 they're the same). A piece you wear that's the best at 60 gets a gold check instead of the green one, a gold frame, a slowly breathing gold glow, and "Best in slot at 60" under its name, in both the Best in Slot and Your gear views.
- **Best in Slot no longer stutters the game.** It used to work through every candidate again (thousands of quest rewards and drops) each time a batch of items arrived from the server, every 3 seconds while any were loading, reading 60 item tooltips a frame. Now it remembers each item's verdict and the candidate list until your gear, level, spec or a handed-in quest changes them, so later passes only look at items still loading; it works within 4 ms a frame; it reads what you wear once a repaint instead of for every slot; and once everything's loaded it stops looking.
- **Quest rewards checked against ForeverDB's complete lists** (all 4,433 WoW Forever quests and 23,805 items, Nov 21). Every quest and dungeon drop RUIN knows was already there; Best in Slot gains the rewards it was missing: Glimmering Mithril Insignia (trinket) from Did You Lose This?, the four Kolkar rewards from Khan Hratha (WoW Forever's new Desolace quest; the older quests that gave them are kept), and the Silver Star from Scramble. Seven rewards the game's item list doesn't have are dropped, so the tab never suggests them: Old Blanchy's Blanket, Old Leather Belt, Old Leather Jacket, the Restless Souls reward and the three Scarlet Savant rewards (Cap of the Scarlet Savant, Leggings of Arcana, Breastplate of Bloodthirst).
## 0.8.2

- **Every boss's loot in WoW Forever's new dungeons, with item IDs.** 190 drops across Hall of Thanes, Ruins of Lordaeron, Excavation Site, City of Dalaran, The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and Shaper's Terrace, read from QuestieDB's WoW Forever database (November 19) and checked against the Gear, Boss & Loot Watch. The Journal links each drop, and Best in Slot now weighs all of them. New: Highland Horror's drops, the Lordaeron Captain's plans and patterns, Linken's Boots of Iron from any Drowned City boss; Phantom Armor is no longer listed for the Lordaeron Captain (it's an old Shadowfang Keep drop).
- **More drops from ForeverDB and QuestieDB's newer data.** Ruins of Lordaeron's trash: Rotmender's Garb, Gloves and Sash, Sword of the Fallen and Death Bindings. City of Dalaran's trash: the Violet Sorcerer's Sandals, Leggings and Wraps, Arcane Remnant Leggings, Roused Nature Footwraps, Construct's Grips, Guardian's Emblem and City Guard's Tarnished Blade. Cinder in Shaper's Terrace drops Cinderedge Crescent. All of them count for Best in Slot. Excavation Site's Unearthed Barrier, Thicket Bindings, Abandoned Leggings and Excavated Dagger move from Highland Horror to the dungeon's drops (ForeverDB has the Horror dropping only a lockbox, so which boss drops them is unconfirmed).
- **Quest rewards in Best in Slot.** The BIS tab now weighs weapons and armour from quests you can still do: about 2,060 rewards from 1,200 WoW Forever quests (QuestieDB 1.1.3, plus reward lists from the Nov 19 full catalog). A reward counts when its quest is for your side and class, you haven't done it, you can pick it up now, and it's no more than 8 levels below you. Rewards your class can't use are skipped before Codex asks the game for them, so the tab doesn't wait on hundreds of items. A winning reward shows as "Quest reward: <quest>, <zone>" under the slot and in its tooltip. The data sits in QuestData with its GPL licence and notice, like Pathfinder's.
- **From the Nov 19 catalog.** Krol'dok Stronghold's trash: Krol'dok Warplate Legplates and Outrider's Gloves, plus the Warplate Gauntlets and Pauldrons (source unconfirmed). The Drowned City's Risen Sentries drop Risen Sentry's Links (mail legs). All of them count for Best in Slot. Tattered Kirin Tor Cloak and Blackmaw Bindings are left out: no source knows where they drop, and the game currently hides the cloak. Hall of Thanes: Durgen Dirgehammer's head is for Old Ironforge Incursion (the Journal said An Ancient Grudge, which is Faldrim's spirit), and the map you need first is for Old Ironforge Incursion. New tactics for Deathless Marrow (its adds make it take more damage) and Overlord Mugg (jumps and slams: spread out).
- **Bosses for the newer dungeons.** The Drowned City (six bosses), Krol'dok Stronghold (six), Alcaz Prison (seven), Blackmaw Hold (seven, with tactics for each: kill the ritualists before Bonesnout, Fear Ward for Withermaw, Clawbert before the Behemoth, interrupt Varrox) and Shaper's Terrace (Vitrix, Snowtalon, Cinder), with their quests and notes.
- **December raids.** Barrow Deeps and Hyjal Summit are listed (opening December 9, bosses not published yet), and Onyxia's Lair notes her return with the Drakefire Amulet attunement.
- Quest items in loot lists stay out of gear advice.

## 0.8.1

- **Best in Slot tab**: a banner with your name, level, race and spec, and how close your gear is to your best (a rating bar and how many of your best pieces you wear); your character in a beam of light in Codex's color, standing on a slowly turning arcane circle; framed slots with an upgrade badge (+12%, or NEW for an empty slot) on each piece better than yours, and a green check on each piece you wear that is already your best; and your character in the middle with every slot around it, each showing the best piece you can get and wear at your level and where it drops (boss and dungeon, trash, or a dungeon quest reward). It looks through the Journal's dungeon and raid loot and what you wear now, counts only what your class can use at your level, and scores pieces by Ruinous Forever Planner when it's installed, else Codex's weights for your spec. A two-hander is weighed against the best main hand and off hand together. Switch to Your gear to see what you wear in each slot, with the best piece for it beside. Drag the character to turn it, click a piece to link it. It's the first tab, where Codex opens. Also /codex bis.
- **New ranks onto your bars after training**: when you learn spells at a class trainer, a prompt shows how many action buttons hold a lower rank of a spell you now know, and one click puts the highest rank on each. Macros and items are left alone, it only ever moves a rank up, and in combat it waits until you're out. The prompt shows once you close the trainer window. /codex ranks checks your bars at any time.

## 0.8.0 — 2026-11-15

- **Quest route is greyed out for dungeons with no known quests** (WoW Forever's newest, like Krol'dok Stronghold), with a tip saying so, instead of answering with an error in chat.
- **Tooltips are compact and sit beside what you point at**: long lines break onto several short ones, and the tooltip opens to the side of the button with more room.
- **Scarlet Monastery is four dungeons**: Graveyard, Library, Armory and Cathedral each have their own entry, levels, bosses and loot (trash shows in each), with the other wings named at the top.
- **Bosses stand apart**: each boss gets its own band with a skull, its drop count and kills, its tip on the line under it, and rares tagged.
- **A loot filter** over the bosses and drops: an armor type, a weapon type, one-hand, two-hand or ranged, cloaks, jewelry, what your class can use, or upgrades for you.
- **A green arrow marks upgrades** beside an item's name (quest rewards too), from Ruinous Forever Planner when it's installed, else Codex's stat weights; only gear your class can use gets one.
- **The dungeon list sorts by level** (each shows its level range), or A-Z. Raids are grouped under 10-, 20- and 40-player headers.
- **Stat weights rechecked for every spec**, so "upgrade" means it:
  - Weapon damage per second now counts at its real worth (14 attack power per point; it was counted at well under half), for melee specs and hunters' ranged weapons, so a weapon with a few stats and less damage no longer reads as an upgrade.
  - Casters' Intellect counts for less against spell power at 60, and healers weigh healing above Intellect. Mana per 5 counts for shadow priests, mages and warlocks.
  - While leveling, Intellect, Spirit and mana per 5 count for more the lower your level (about twice as much at 25), since a caster's mana is what runs out.
  - Rogues weigh Strength like attack power (a point of each is a point of attack power).
- **The enchant on what you wear counts** when an item is compared (you lose it in a swap): "Spirit +4" and the like, plus plain stat lines the item API leaves out.

## 0.7.0 — 2026-11-12

- **A new look, with the rest of the suite.** Codex's pages take its violet through and through: the open tab's underline, check marks, the bar on a row under the mouse and the edge a button gets when you point at it. Its header carries a drawing of an arcane circle beside a page of script, the points of its star glowing in turn, and Codex has its own icon (an open book) on its tab, its header and in the AddOns list.
- Spell math works with more tooltips: it reads a macro's spell the way newer clients give it (the action's own spell), or by the spell name on the tooltip, and checks the tooltip itself for its line instead of counting lines. If another addon clears or rebuilds the tooltip after Codex, the line goes back on within a quarter second. `/codex spellmath` names the tooltip the line went on and whether it was still there a moment later.
- Spell math line actually visible on macro tooltips: the tooltip now grows to fit the line it adds (a macro's tooltip didn't resize on its own, so the line was added but cut off).
- Spell math also hooks the game's own tooltip calls (action buttons, the spellbook, spell links), in case the client doesn't send those tooltips through the tooltip-data calls; each tooltip still gets the line once. `/codex spellmath` says what happened with the last spell you hovered (line shown, no damage found, or the error).
- Spell math shows on spells inside macros too: an action bar macro's tooltip gets the mana per damage or healing and DPS or HPS line for the spell the macro casts (GetMacroSpell), once.
- **Security:** dungeon drop and kill reports from others are checked: the same report from the same player twice in a few seconds counts once, each player has a budget of reports every few minutes, and the catch-up totals another member sends can't make a count jump past twice yours. With loot sharing off (RUIN Core), Codex doesn't send your drops and kills.
- Auto reads WoW Forever's talents where they really are: the trait system (the active talent config's tree, its three tab groups, and the points spent in each). The old talent-tree functions don't exist on Forever, so Auto couldn't see any points before. `/codex spec` says where the points came from, and lists the talent functions the client has if it finds none.
- With Ruinous Forever Planner, the upgrade numbers follow your talents too. The planner picks its profile from the client's spec, and when the client gives none it falls back to the spec last picked in its own menu; Codex now sets it to the talent tree with the most points (at login and whenever your talents change).
- Auto counts talent points even when the trees don't report them: it adds up each talent's rank. `/codex spec` shows the points it reads per tree and what Auto picks.
- A one-hander against the two-hander you wield is weighed with your best off hand: the best-scoring shield (for classes that use them), held item, or off hand weapon (if you can wield two) in your bags or bank, and the pair is compared with the whole two-hander. The bank is remembered from the last time you opened it. With Ruinous Forever Planner running, Codex still shows its line for this case.
- The upgrade line's Auto spec reads your talents first: the tree with the most points. WoW Forever's client answers "which specialization" with the class's first spec whatever your talents are, so a Shadow priest was weighed as Discipline. The client's answer is used only when no talent points are spent. The Weights button shows what Auto picked, e.g. "Auto (Shadow)".
- The Journal's wording about where dungeon loot and quests come from now says "the quest database" everywhere, and tells you to install a quest database addon for a dungeon's full loot list.

## 0.6.0 — 2026-11-11

- Spell tooltips end with spell math: the mana (or rage, energy) each expected point of damage or healing costs on the left, and the expected damage or healing per second on the right. "Expected" counts your critical strike chance for the spell's school and that a critical does half again (on WoW Forever damage and healing over time and channeled ticks can crit too, so every part counts). It reads the amounts from the spell's description, so it works for cast, instant, channeled and periodic spells: per second of the cast (at least the global cooldown), of the channel, or of the damage or heal over time.

## 0.5.4 — 2026-11-08

- Item names and details come from C_Item when the old global item functions aren't there (the Retail 12 client WoW Forever runs on), so items stop showing as "Loading item...".
- Loot lists ask the game for item names through RUIN Core's queue, a few at a time, instead of all at once.

## 0.5.3 — 2026-11-06

- Macros: the spec picker opens a list (it stepped through specs one click at a time); so do the class and tag pickers, the Journal's weights and the raid size (needs RUIN Core 0.5.3).
- With Ruinous Forever Planner loaded, the planner compares your gear: Codex's tooltip upgrade line steps aside (the planner's lines show instead; Codex's "drops in" line stays), the Journal's Weights and tooltip switch give way to a note, and Codex's verdicts for the rest of RUIN (the party dungeon signal, Exchange's bag sweep) come from the planner, so RUIN gives one answer.
- Weapons compare as a set: a two-hander against your main hand plus off hand (it was compared with the main hand alone, so a two-hander looked far better than your sword and shield); a one-hander against the two-hander you wield (it used to count as an upgrade for the empty off hand); an off hand while you wield a two-hander says so instead of calling itself an upgrade; and the off hand slot counts for one-handers only for classes that can wield two weapons.
- Journal hover: an item shows its tooltip only with the mouse over its name, not anywhere along the row; lines with nothing to show no longer react at all.
- Journal scrolling: the wheel glides, a faint weave behind the text moves with it, and the top and bottom edges fade while there's more to scroll. The dungeon list glides too.
- Journal sections stand apart and fold: Quests, About this dungeon (quest XP, attunement, set, notes), Bosses and loot, Trash, General and Also looted each have a header band; click it to fold or open the section. Quests start folded; whatever you fold stays folded for every dungeon.
- *Post in Muster* wears Muster's orange and *Quest route* Pathfinder's green, like the quest list's route line.
- The Journal is Codex's first tab, before Macros, and Codex (and plain `/codex`) opens on it.
- Journal tooltips (items, quests) follow the cursor instead of sitting off to the right of the row.
- Every dungeon's full loot list, read from the quest database while you play, the way RUIN Pathfinder reads quests (nothing of it is copied into RUIN). Codex finds the NPCs that stand in each dungeon and the items they drop, once, in the background over a few seconds after login, saves the result, and reads it again only when the database changes. Each boss lists its drops with real item IDs (click for the full tooltip), gear first by item level, then recipes, then quest items; rares and bosses the Journal didn't list yet (Cookie, the Ring of Law fighters, Gyth...) get their own lists; *Trash* lists the gear and recipes from the dungeon's other mobs, leaving out potions, trade goods and world drops (items mostly dropped outside the dungeon). The WoW Forever launch lists are merged in (their drops the database lacks stay on the list, by name), and the Classic sample is used only without the quest database. Raid lists are partial: the database doesn't carry full raid loot tables. The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and Shaper's Terrace have no zone in the database yet and keep their launch lists.
- Bosses added to the Journal: Kresh, Skum and Verdan the Everliving (Wailing Caverns), Cookie (the Deadmines), Fenrus the Devourer and Wolf Master Nandos (Shadowfang Keep).

- Every classic dungeon in the Journal: The Stockade, Blackfathom Deeps, Gnomeregan, Razorfen Kraul, Scarlet Monastery, Razorfen Downs, Uldaman, Zul'Farrak, Maraudon, Sunken Temple, Blackrock Depths, Dire Maul, Blackrock Spire, Scholomance and Stratholme, plus the raids Blackwing Lair, Temple of Ahn'Qiraj and Naxxramas. Each has its level range, entrance and bosses with a one-line tip, the dungeon's quests and Quest route, and RUIN's kill, drop and General tracking. Loot lists come when the data does.

- Dungeon quests in the Journal: every quest the dungeon has for your race and class, in level order, each with its level and required level, whether you've done it, have it, are ready to hand it in, need more levels or must do the quests before it first; where it starts and is handed in (marked "inside" when that's in the dungeon); the quests that unlock it, in order, with the ones you've done; and its rewards (from Ruinous Forever Planner's dungeon lists, when installed; click a reward for its tooltip). Click a quest to mark where it starts (or, once you have it, where to go next) on your map. Read from the quest database through RUIN Pathfinder; without them the Journal shows the launch data's quest names and says what to install.
- *Quest route* (beside *Post in Muster*, and a line at the top of the quest list) starts RUIN Pathfinder's route through all of the dungeon's quests and the ones that unlock them.

- Journal items open their full tooltip on click, the way an item link in chat does; shift-click links the item in chat and ctrl-click tries it on. Hovering shows the tooltip too. Before, items RUIN had looted but the game hadn't loaded showed no tooltip; any item with a known ID now has one. A listed drop the game hasn't sent yet says so on hover.
- Boss kill tracker, for reference beside the launch loot list (still the main source): each boss shows how often RUIN killed it, and each listed drop shows "3/12 kills · 25%". Kills come from the encounter events (ENCOUNTER_END, BOSS_KILL) and, on WoW Forever, a boss dying in the combat log; the first RUIN member of the group reports each kill once.
- General: the greens and blues that drop from the dungeon's mobs, from the loot windows RUIN members open inside. Each item shows how often it dropped and an estimated chance per mob looted ("x4 · about 3% per mob"); the heading says how many mobs RUIN has looted there. A corpse counts once however often it's opened; boss corpses, chests and white or grey items don't count. Counts are sent to the org in batches (every 30 seconds, and on leaving), and members who were offline catch up with the drops.

- The ranged slot is scored properly. A ranged weapon's damage per second now counts with its own weight (RDPS) instead of the melee one: casters weigh their wand (Mage, Warlock and Shadow priest 0.9, healing priests lower), hunters weigh their bow, gun or crossbow far above their melee weapon (melee DPS 0.4-0.6, ranged 2.6-3.0), and warriors and rogues weigh it low since it only pulls. Before, a wand with no stats had nothing a caster's spec weighed, so it got no upgrade line, and a hunter's bow counted the same as a melee weapon.
- A weapon's "(12.5 damage per second)" tooltip line is read when the item API leaves the damage out.
- On Retail, which has no ranged slot, bows, guns and wands are compared with the main hand.
- WoW Forever's nine new dungeons from the launch databases (2026-11-05, build 1.60.1.70790): Hall of Thanes, Ruins of Lordaeron, Excavation Site: Wetlands, City of Dalaran, The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and Shaper's Terrace, with level ranges, entrances, bosses in kill order with tips from their mechanics, dungeon quests, City of Dalaran's attunement for both factions, the Rotmender's Raiment and Violet Sorcerer's Vestments set bonuses, and quest XP. The Journal marks them "WoW Forever launch data" and says how complete the public record is; dungeons with no published boss list say so.
- Boss loot for the four documented dungeons (70 drops, LootForever.lua), by name and slot until the game knows the item. Loot lists can now hold named items without an item ID ({ name = "...", info = "Neck" }); once a RUIN member loots one, the Journal shows the real item with its link and how often RUIN looted it, and it isn't listed again as an extra drop.
- 19 new class macros (132 in all): every heal and every damage-over-time spell now has a mouseover macro. Heals go to your mouseover, then your target, then yourself; DoTs go to your mouseover enemy, else your target. New: Holy Shock (heals a friend or hurts an enemy), Heal, Lesser Heal, Holy Fire, Devouring Plague, Vampiric Embrace, Swiftmend, Moonfire, Insect Swarm, Rake, Rip, Curse of Agony, Curse of Doom, Viper Sting, Scorpid Sting, Wyvern Sting, Rupture, Garrote (from stealth) and Rend.

## 0.5.2 — 2026-11-05

- Spell damage and healing bonuses are read in every wording Codex has seen: "Increases healing done by magical spells and effects by up to 33", "Increases spell damage by up to 11", "+7 Damage and Healing Spells", "Healing Spells +55", "Spell Damage and Healing +30", enchant lines ("Enchanted: ..."), party auras ("... of all party members within 30 yards by up to 33"), and other server wordings ("Increases the damage and healing of your spells by up to 9"). One spell's modifiers ("... your Lesser Healing Wave spell by 20") and Use: effects are not counted.
- The item API's long stat names (ITEM_MOD_SPELL_HEALING_DONE and friends, without _SHORT) count the same as the short ones.
- `Compare` also takes an item id; new `IsUpgrade(item)` returns true, false or nil (can't tell yet). RUIN Core's party dungeon signal uses it.

## 0.5.1 — 2026-11-04

- `DungeonShort(name)`, `DungeonWhere(name)` and `FindDungeon(name)` on the Codex module, so RUIN Core's party dungeon signal shows Codex's own short names (DM, HOT ...) and the entrance in its tooltip. Names match ignoring case, punctuation and a leading "The".

## 0.5.0 — 2026-11-02

RUIN 0.5.0: every addon in the suite moves to 0.5.0 together. No changes to Codex since 0.4.2.

## 0.4.2 — 2026-11-01

1 change since 0.4.1:

1. **Drops reach the whole org more reliably.**
   - A groupmate who doesn't run RUIN still counts: one RUIN member of the group (the first by name) reports their loot, so each drop is counted once however many RUIN members are there.
   - Only real loot lines count ("receives loot"); items from quests or crafting and the roll system's "won" and "selected" lines no longer do.
   - Members who were offline catch up: when RUIN connects, Codex asks, and a member who knows more drops sends theirs.
   - On Retail, boss loot is also read from the encounter loot event, which still works where loot lines are hidden.

## 0.4.1 — 2026-10-28

Security update (works best with RUIN Core 0.4.5). 1 change since 0.4.0:

1. Learned drops shared by other members are checked (a real item ID and a short instance name) before they're kept.

## 0.4.0 — 2026-10-23 · Beta 1

The RUIN Gaming Companion App enters beta: every addon is now 0.4.0. Nothing changed since 0.3.12 apart from the version number. Report what you find under Settings → Feedback.

## 0.3.12 — 2026-10-23

1 change since 0.3.11:

1. The Journal's text and Codex's lists show a scroll bar only when there is something to scroll.

## 0.3.11 — 2026-10-22

1 change since 0.3.10 (needs RUIN Core 0.3.16):

1. Items in the Journal always show their name, never "item #1234": the game is asked for each item, names seen before are remembered, and loot data files can give names (`{ 5187, name = "Rhahk'Zor's Hammer" }`; the Deadmines sample now does) that show until the game sends the item.

## 0.3.10 — 2026-10-21

4 changes since 0.3.9 (needs RUIN Core 0.3.15):

1. **Gear Path and Best-in-slot are gone.** RUIN will track gear with a dedicated gear addon (and may work with it later). Codex keeps the upgrade line on item tooltips; its settings (the line on or off, and which spec's weights it uses) moved to the bottom of the Journal's list. `/codex path` and `/codex bis` now say where they went. The tooltip line also reads "Equip:" lines the item API misses, such as *Increases damage and healing done by magical spells and effects by up to 12*, school damage, spell crit and hit, attack power, mana per 5 and defense, and healers' weights now count healing over spell damage.
2. **Macro commands.** The Macros tab has *Class macros* and *Commands*. Commands is a reference of 47 less-known macro commands and conditions (targeting, casting, conditions, items and gear, pet, group and raid, utility), each with a working example you can copy into the game's macro window or add in one click. `/codex commands` opens it.
3. **Boss loot in the Journal.** Each boss lists the items it drops, with a drop chance when the list has one and a note when RUIN members have looted it; other drops and anything RUIN looted that isn't listed follow. Loot lists come from data files (`Loot.lua` explains the format; `LootSample.lua` is the template, with the Deadmines from WoW Classic marked *Not checked on Forever*), from a data addon that fills `RUIN_CodexLoot`, or from another addon calling `RUIN_API:GetModule("Codex"):AddLoot(...)`. Hall of Thanes now names its two bosses.
4. Planning a run in the Journal uses the same day list and hour / minute / AM-PM boxes as Muster.

## 0.3.9 — 2026-10-19

1 change since 0.3.8:

1. **One Journal for dungeons and raids.** Sub-tabs are now Gear Path, Best-in-slot, Macros and Journal (Raids merged into Journal). Inside the Journal, *Dungeons* and *Raids* switch the list. *Plan a joint RUIN run* and *Post in Muster* now work for dungeons too: a 5-player Dungeon event needing 1 tank, 1 healer and 3 DPS; raids keep the 10 / 20 / 40 size choice. `/codex raids`, `/codex dungeons` and `/codex <dungeon or raid name>` open the right list.

## 0.3.8 — 2026-10-19

1 change since 0.3.7 (needs RUIN Core 0.3.12):

1. **Tidier pages, in Codex's color.**
   - Journal and Raids: long boss tips no longer run into the next line; each line takes the room it needs.
   - Best-in-slot: everyone sees a clean read-only list. Officers press *Edit list* to get the item boxes, Import and Send to RUIN.
   - Class names read Warrior, Paladin... instead of WARRIOR, and the macro search box has its hint inside it.

## 0.3.7 — 2026-10-19

1 change since 0.3.6:

1. Back to the original name (Codex) in the RUIN window and addon list, after 0.3.6's short-lived rename. Its tab now sits in the order Guild, Finder, Muster, Pathfinder, Codex, Exchange, Options.

## 0.3.6 — 2026-10-19

1 change since 0.3.5:

1. **New display name** (Gear tab, Gear & Dungeons page), to match the RUIN Gaming Companion App brief and RUIN Core 0.3.10's new tab order. The addon list shows it as "Gear (Codex)". The tabs now read in the brief's plain language. Only what players see changed: the addon folder, repository, command and saved-data names stay the same, so nothing needs reinstalling or re-setting.

## 0.3.5 — 2026-10-19

Macros, phase 1.

1. **Macros page:** 113 ready-made macros for every class and spec plus shared ones for all classes (combat, utility, quality of life, leveling, raid, PvP), filtered by class, spec, tag and search. Each one shows its text, a short note and the spells it needs, and your class's spells you don't know yet are flagged.
2. **Add to your macros:** *Add to account* or *Add to character* creates it for you (outside combat; in combat it is queued until you leave it), keeps names unique, and shows how many of your 120 account and 30 character slots are used. Items such as food, drink and potions are filled in from your bags. Macros that say something in chat ask first. On a client without macro creation, *Copy text* gives you the text.
3. Every macro is checked before it can be added: 255 characters at most, no `/run`, `/script`, `/console` or other commands that could harm your game.

## 0.3.4 — 2026-10-18

4 changes since 0.3.0 (needs RUIN Core 0.3.7):

1. Gear Path, the new first page: every known upgrade for your class and spec ranked by progress per minute (gain × confidence × relevance ÷ minutes), with its slot, source, time and a Quick / Medium / Long tag. Solo and Group switches, a priority choice (time efficient, biggest upgrade, quickest), "show only upgrades", how many of your bracket's best-in-slot items you have, and the next upgrade. Confidence and estimated times are shown, never hidden.
2. Officers can note where a best-in-slot item comes from and how long it takes: shift-click the item, then type e.g. "quest 15 Duskwood" before pressing Set. The note travels with the list to RUIN and in exported strings.
3. The Journal says plainly that its level ranges and boss tips are a WoW Classic sample until RUIN records WoW Forever's; drops RUIN members loot stay real.
4. New RUIN look (the Codex tab, part of the RUIN Gaming Companion App), and Retail's interface number in the TOC. /codex path, /codex journal.

## 0.3.0 — 2026-10-18

- Suite release: every RUIN addon moves to 0.3.0 together, bringing everything from the 0.2.x entries below. No further code changes.
- Needs RUIN Core 0.3.0.
- From now on a RUIN addon's 0.3.x number counts its own changes since this release.

## 0.2.6 — 2026-10-18

6 changes since 0.2.0:

Needs RUIN Core 0.2.6 or later.

1. Per-spec stat weights for every class, covering Forever's Haste and Expertise and its single Hit and Crit stats. The spec is detected from your talents, with an override (`/codex spec`). The tooltip names the weights it used.
2. Best-in-slot lists: officers curate one per class, spec and level bracket and send it to RUIN. Tooltips mark best-in-slot items, and lists export and import as strings.
3. Upgrades page: the best known upgrades you can use within 3 levels, from RUIN's loot and best-in-slot lists.
4. Raids page: boss tips and learned loot for each raid, and a planner that posts a joint 10, 20 or 40-player run to RUIN Muster with role needs.
5. Fixed: item names in the journal showed without their colour and link because the link was dropped.
6. The page is split into Journal, Upgrades, Best-in-slot and Raids, and loot rows show the item's tooltip on hover.

## 0.2.0 — 2026-10-18

- Suite milestone: every RUIN addon moves to 0.2.0 together. No code changes since the last 0.1 release.
- With RUIN Core 0.2.0, this module's page opens in the new RUIN window with its own themed header: a tome with pulsing runes.

## 0.1.2 — 2026-10-18

- Fixed: "Binding header RUIN was attempted to be loaded more than once". Each module now has its own section under Key Bindings, and all of its bindings load.
- Fixed: the tooltip said "slot empty" when the item was compared with an empty second slot (an off hand, a second ring or trinket). It now names the slot it compared against.
- With /ruin debug on, tooltips show the scores Codex compared.

## 0.1.0 — 2026-10-18

First proof of concept.
