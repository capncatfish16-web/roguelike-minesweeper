#!/usr/bin/env python3
"""Builds all 3 Delvesweeper interactive studio review boards:
1. Design Board       (`docs/design_board.html` -> `<Artifact Dir>/delvesweeper_design_board.html`)
2. Art Direction Board (`docs/art_board.html`    -> `<Artifact Dir>/art_board.html`)
3. Sound Design Board  (`docs/sound_board.html`  -> `<Artifact Dir>/sound_board.html`)

Re-run this script anytime new sprites, concept art, anime keyframes, journal
illustrations, BGM tracks, or SFX files are added to refresh all boards cleanly.
- `docs/*.html` (GitHub Pages) use clean relative `../assets/...` and `./concept_art/...` paths.
- `<Artifact Dir>/*.html` (Antigravity sandboxed Preview) are 100% self-contained with
  all images (lossless PNG pixel art + 720px Q75 JPEG concept art) and all 70 audio tracks
  (compact 56 kbps universal MP3 via PyAV/ffmpeg) embedded inline as base64 data URIs.
"""

from __future__ import annotations

import argparse
import base64
import html
import io
import json
import os
import re
import shutil
import subprocess
import wave
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

try:
    from PIL import Image
except ImportError:
    Image = None

try:
    import av
except ImportError:
    av = None

DEFAULT_ARTIFACT_DIR = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/0504b3ec-9976-4ae4-8ede-db009fec6bec"
)

IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}

# ---------------------------------------------------------------------------
# Curated Game Metadata (enriched dynamically by scanning assets & scripts/)
# ---------------------------------------------------------------------------

BOSS_CREATURE_CONCEPT_META: dict[str, dict[str, str]] = {
    "concept_vaelkor_colossus.jpg": {
        "title": "Vaelkor, the Chained Colossus — Full Concept Art",
        "tag": "FLOOR 4 BOSS 1 • FULL CONCEPT ART",
        "accent": "#c78cff",
        "desc": "2×2 amethyst geode wyrm bound by dwarven mooring chains to 3 Anchor Pylons inside the Shattered Vault of Chains — blazing crystal jaws poised for 3-lane Amethyst Breath.",
    },
    "concept_kragmora_maw.jpg": {
        "title": "Kragmora, the Pyrite Maw & Shardlings — Full Concept Art",
        "tag": "FLOOR 8 BOSS 2 • FULL CONCEPT ART",
        "accent": "#f5c542",
        "desc": "Colossal subterranean pyrite-armored quarry horror surrounded by flag-lockable Pyrite Shardlings inside its 5×5 Harmonic Crystal Shatter zone.",
    },
    "concept_mega_automaton.jpg": {
        "title": "M.E.G.A. & Proto-M.E.G.A. Automatons — Full Concept Art",
        "tag": "FLOORS 9–12 • ADAPTIVE AUTOMATONS",
        "accent": "#ff9e42",
        "desc": "Obsidian-and-gold armored siege constructs: Floors 9–11 Proto-M.E.G.A. scout units alongside Floor 12's towering Twin M.E.G.A. juggernauts with Adaptive Override & Kinetic Leaps.",
    },
    "concept_marshal_echoes.jpg": {
        "title": "Eclipse Marshal & Corrupted Vanguard Echoes — Full Concept Art",
        "tag": "FLOOR 12 • FINAL CRUCIBLE ENEMIES",
        "accent": "#b892ff",
        "desc": "The Hollow Sovereign's violet-armored Eclipse Marshal wave captain flanked by corrupted spectral echoes of Bren Ironbeard, Archmage Mira, and Captain Veyra.",
    },
    "prop_flag_enemies_concept.jpg": {
        "title": "v2.1 Proposal P1 — Pyrite Leech (F1) & Resonance Hound (F2)",
        "tag": "v2.1 PROPOSAL • FLOORS 5–7 FLAG ENEMIES",
        "accent": "#38b6ff",
        "desc": "Wing-2 tactical enemies built to teach cleared-tile cyan flagging before Kragmora: F1 Pyrite Leech (4-flag orthogonal Pin) & F2 Resonance Hound (2-flag 3×3 Mini Harmonic Shatter).",
    },
    "prop_marshal_rewards_concept.jpg": {
        "title": "v2.1 Proposal P2 — Eclipse Marshal Kill Reward Rework (M1 / M2 / M3)",
        "tag": "v2.1 PROPOSAL • FLOOR 12 REWARD REWORK",
        "accent": "#a675f5",
        "desc": "3-panel concept replacing dead-weight final-stage gold: M1 Eclipse Breaker + Relic Overcharge, M2 Burned Flags Quiver Reforge, and M3 Ward-Shatter Dispel + Barrier.",
    },
    "prop_relic_builds_concept.jpg": {
        "title": "v2.1 Proposal P3 — 12 New Relics Across 4 Playstyle Archetypes (R1–R4)",
        "tag": "v2.1 PROPOSAL • RELIC BUILDCRAFT",
        "accent": "#50d890",
        "desc": "Four distinct roguelike build metas inspired by Balatro, Slay the Spire, DemonCrawl & Hades: Flagsmith (R1), Berserker Glass Cannon (R2), Oracle Pure Logic (R3), and Gilded Tycoon (R4).",
    },
}

CONCEPT_ART_META: dict[str, dict[str, str]] = {
    "cutscene_march.jpg": {
        "title": "Intro Shot 01 — The Ironclad Vanguard Descent",
        "tag": "CUTSCENE • ACT 1",
        "accent": "#a675f5",
        "desc": "Sir Aldric, Mira, Bren, and Captain Veyra descending the Amethyst Steps toward Vaelkor's lair.",
    },
    "storyboard_boss_fight.jpg": {
        "title": "Intro Shot 02 — Vaelkor the Crystal Wyrm Clash",
        "tag": "STORYBOARD • ACT 2",
        "accent": "#f5c542",
        "desc": "Triumphant peak right before the twist — shattered crystal scales and Sir Aldric's raised greatsword.",
    },
    "storyboard_ambush_shadow.jpg": {
        "title": "Intro Shot 03 — The Hollow Sovereign's Ambush",
        "tag": "STORYBOARD • ACT 3",
        "accent": "#fe5f55",
        "desc": "First-person fallen POV as violet lightning tears the cathedral roof and twin pale eyes appear.",
    },
    "cutscene_awakening.jpg": {
        "title": "Intro Shot 04 — Awakening Alone in the Crypt",
        "tag": "CUTSCENE • ACT 4",
        "accent": "#50d890",
        "desc": "Cold silent crypt awakening with chalk arrows, Veyra's red ribbon, and a mine-rigged floor.",
    },
    "slime_concepts.jpg": {
        "title": "Slime Roster Concept Sheet (6 Elemental Variants)",
        "tag": "ENEMY CONCEPT",
        "accent": "#3ec464",
        "desc": "Visual exploration of Emerald, Frost, Venom, Cinder, Armored Bone, and Gilded Mimic slimes.",
    },
    "goblin_concepts.jpg": {
        "title": "Goblin Tribe & Slime-Symbiosis Concept Sheet",
        "tag": "ENEMY CONCEPT",
        "accent": "#ff9e42",
        "desc": "Exiled Goblin, Pack Raiders, Symbiotic Slime-Tamers, Burrow Slinks, and Gilded Heralds.",
    },
    "dungeon_traces_mood.jpg": {
        "title": "Dungeon Traces & Field Journal Mood Painting",
        "tag": "ENVIRONMENT MOOD",
        "accent": "#7fd6ff",
        "desc": "Environmental storytelling props: chalk marks, bloodied ribbon, broken dawn lantern, obsidian shards.",
    },
    "boss_v1_colossus.jpg": {
        "title": "Boss Proposal V1 — Vaelkor: The Chained Colossus",
        "tag": "BOSS MOCKUP • FLOOR 4",
        "accent": "#a675f5",
        "desc": "2×2 Crystal Wyrm tethered to 3 Anchor Pylons; cornering an Anchor snaps its chain (+3×3 free reveal & stun) amid telegraphed lane breath.",
    },
    "boss_v2_shatter.jpg": {
        "title": "Boss Proposal V2 — Vaelkor: Harmonic Flag-Detonation",
        "tag": "BOSS MOCKUP • FLOOR 4",
        "accent": "#f5c542",
        "desc": "Plant 3 confirmed flags inside Vaelkor's 5×5 Crystal Zone to trigger a zero-retaliation Harmonic Shatter (-2 DMG + 4t stun) & 50% HP Shard Split.",
    },
    "boss_s1_eclipse.jpg": {
        "title": "Boss Proposal S1 — Hollow Sovereign: The Eclipse Architect",
        "tag": "BOSS MOCKUP • FLOOR 8",
        "accent": "#c084fc",
        "desc": "3-Phase Balatro Boss Blinds (33% / 66% / 90% Seals), Shroud Mist, Eclipsed Relic lock, Quiver Tithe & final mortal duel.",
    },
    "boss_s2_mirror.jpg": {
        "title": "Boss Proposal S2 — Hollow Sovereign: Rule-Bound Mirror Zones",
        "tag": "BOSS MOCKUP • FLOOR 8",
        "accent": "#7fd6ff",
        "desc": "Two luminous 4×4 Mirror Rings (+1 Phantom Echo / ODD-EVEN Parity); flag 2 mines inside a ring to shatter it for -2 DMG & honest digits.",
    },
    "boss_s3_echoes.jpg": {
        "title": "Boss Proposal S3 — Hollow Sovereign: Vanguard Echoes & Soul-Vaults",
        "tag": "BOSS MOCKUP • FLOOR 8",
        "accent": "#50d890",
        "desc": "Corner-kill corrupted Vanguard spirits (Bren, Mira, Veyra) to free their souls for heroic boons (+Aegis, +HP, +4 Flags) & unlock Soul-Vault Relics.",
    },
}

ANIME_SLOT_META: list[dict[str, Any]] = [
    {
        "id": "anime_01_vanguard",
        "prefixes": ("anime_01_vanguard", "anime_act1_vanguard", "anime_v2_01", "anime_v3_01"),
        "act": "SHOT 01 • ACT 1 DESCENT",
        "title": "Anime Keyframe 01 — The Ironclad Vanguard March",
        "accent": "#a675f5",
        "desc": "2D cel-shaded Japanese anime keyframe of helmeted Sir Aldric, Mira, Bren, and Captain Veyra descending torchlit amethyst steps.",
    },
    {
        "id": "anime_02_wyrm_clash",
        "prefixes": ("anime_02_wyrm", "anime_act2_wyrm_clash", "anime_v2_02", "anime_v3_02"),
        "act": "SHOT 02 • ACT 2 BOSS CLASH",
        "title": "Anime Keyframe 02 — Vaelkor the Crystal Wyrm Leap",
        "accent": "#f5c542",
        "desc": "Dynamic 2D cel-shaded sakuga leap by the helmeted knight against Vaelkor beneath the vaulted crypt dome.",
    },
    {
        "id": "anime_03_slash_impact",
        "prefixes": ("anime_03_wyrm_slash", "anime_act2b_slash_impact", "anime_v2_03", "anime_v3_03"),
        "act": "SHOT 03 • ACT 2B IMPACT FRAME",
        "title": "Anime Keyframe 03 — The Final Greatsword Impact",
        "accent": "#ff9e42",
        "desc": "Explosive Studio-Trigger/MAPPA sakuga impact frame with helmeted Sir Aldric shattering Vaelkor's amethyst crest.",
    },
    {
        "id": "anime_04_sovereign_ambush",
        "prefixes": ("anime_04_sovereign", "anime_act3_sovereign_ambush", "anime_v2_04", "anime_v3_04"),
        "act": "SHOT 04 • ACT 3 AMBUSH",
        "title": "Anime Keyframe 04 — The Hollow Sovereign Descends",
        "accent": "#fe5f55",
        "desc": "Chilling 2D cel-shaded eclipse descending through the torn cavern ceiling amid violet lightning.",
    },
    {
        "id": "anime_05_sovereign_eyes",
        "prefixes": ("anime_05_sovereign_eyes", "anime_act3b_sovereign_eyes", "anime_v2_05", "anime_v3_05"),
        "act": "SHOT 05 • ACT 3B POV CLOSE-UP",
        "title": "Anime Keyframe 05 — Overlord Sovereign & Twin Pale Eyes",
        "accent": "#d580ff",
        "desc": "Menacing close-up horror frame of the Overlord Hollow Sovereign's horned helm, twin glowing violet-white eyes, and eclipse slash.",
    },
    {
        "id": "anime_06_awakening",
        "prefixes": ("anime_06_crypt_awakening", "anime_act4_awakening", "anime_v2_06", "anime_v3_06"),
        "act": "SHOT 06 • ACT 4 AWAKENING",
        "title": "Anime Keyframe 06 — Awakening Alone in the Crypt",
        "accent": "#50d890",
        "desc": "Quiet Frieren/Castlevania-style 2D anime wide shot of helmeted Sir Aldric rising beside a lantern and crimson ribbon.",
    },
]

ANIME_OUTRO_SLOT_META: list[dict[str, Any]] = [
    {
        "id": "outro_01_execution_cleave",
        "prefixes": ("outro_01_execution", "anime_outro_01"),
        "act": "OUTRO 01 • ACT I EXECUTION",
        "title": "Anime Outro 01 — Shattering the Eclipse",
        "accent": "#ffd166",
        "desc": "Steel sang one final time — blinding golden Execution Finisher cleave splitting the Hollow Sovereign's horned helm.",
    },
    {
        "id": "outro_02_vanguard_freed",
        "prefixes": ("outro_02_vanguard", "anime_outro_02"),
        "act": "OUTRO 02 • ACT II VANGUARD AT REST",
        "title": "Anime Outro 02 — The Vanguard Freed",
        "accent": "#c78cff",
        "desc": "As violet chains dissolve into warm sunlight, Bren Ironbeard, Archmage Mira, and Captain Veyra bow in quiet farewell.",
    },
    {
        "id": "outro_03_dawn_return",
        "prefixes": ("outro_03_dawn", "anime_outro_03"),
        "act": "OUTRO 03 • EPILOGUE DAWN",
        "title": "Anime Outro 03 — Return to the Dawn",
        "accent": "#50d890",
        "desc": "Carrying Warden Kael's lantern and Veyra's crimson ribbon, the helmeted lone knight steps back into the morning sun.",
    },
]

BOSS_SPRITE_META: dict[str, dict[str, str]] = {
    "boss_vaelkor.png": {
        "name": "Vaelkor, the Chained Colossus",
        "variant": "FLOOR 4 • BOSS 1 (2×2)",
        "color": "#c78cff",
        "stats": "6 HP • 3 Chain Shields • 3-Lane Breath (2 DMG)",
        "ability": "2×2 amethyst geode wyrm bolted to 3 Anchor Pylons; invulnerable until all 3 chains snap!",
    },
    "boss_anchor.png": {
        "name": "Dwarven Anchor Pylon",
        "variant": "FLOOR 4 • BOSS TETHER",
        "color": "#a675f5",
        "stats": "3 Pylons • Corner to Snap Chain",
        "ability": "Surround orthogonally via Minesweeper logic to snap Vaelkor's chain & trigger a 3×3 safe reveal.",
    },
    "boss_kragmora.png": {
        "name": "Kragmora, the Pyrite Maw",
        "variant": "FLOOR 8 • BOSS 2",
        "color": "#f5c542",
        "stats": "8 HP • Unstoppable 9t Maw • Melee Immune",
        "ability": "Flag 3 true mines inside its 5×5 Harmonic Crystal Zone to trigger Harmonic Shatter (-2 HP).",
    },
    "enemy_shardling.png": {
        "name": "Pyrite Shardling",
        "variant": "FLOOR 8 • BOSS MINION",
        "color": "#ffd166",
        "stats": "2 HP • 4t Fast! • 1 DMG • Flag-Lockable",
        "ability": "Corner-immune; melee killing accelerates Kragmora (-3t). Surround with 4 flags to lock permanently!",
    },
    "boss_sovereign.png": {
        "name": "The Hollow Sovereign",
        "variant": "FLOOR 12 • FINAL BOSS",
        "color": "#b892ff",
        "stats": "12 HP • 3 Phases • Shrouds, Mirrors & Execution",
        "ability": "Collector of unfinished heroes — breaks across 3 crucibles before the final Execution Finisher!",
    },
    "enemy_marshal.png": {
        "name": "Eclipse Marshal",
        "variant": "FLOOR 12 • WAVE CAPTAIN",
        "color": "#9b5de5",
        "stats": "3 HP • 7t • 2 DMG • 10t Respawn",
        "ability": "Leads Phase 2 monster waves; slaying it wipes every wave minion (+20g/+2 Flags) but enrages Sovereign (-2t).",
    },
    "enemy_mega.png": {
        "name": "M.E.G.A. Automaton",
        "variant": "FLOOR 12 • TWIN JUGGERNAUT",
        "color": "#ff9e42",
        "stats": "5 HP • 9t • 3 DMG • 2 DMG Cap & 5×5 Leap",
        "ability": "3+ raw DMG triggers Adaptive Override (+1 Armor); every surviving hit launches a 5×5 Kinetic Leap!",
    },
    "enemy_mini_mega.png": {
        "name": "Proto-M.E.G.A. Scout",
        "variant": "FLOORS 9–11 • MINI-JUGGERNAUT (NEW v2.0.2)",
        "color": "#ffb74d",
        "stats": "3 HP • 8t • 2 DMG • 2 DMG Cap & 3×3 Leap",
        "ability": "Compact obsidian-and-gold scout automaton with Anti-One-Shot Adaptive Override (+1 Armor on 3+ raw DMG) and 3×3 Kinetic Leaps — trains knights before Floor 12's full M.E.G.A.s!",
    },
    "echo_bren.png": {
        "name": "Corrupted Echo: Bren",
        "variant": "FLOOR 12 • VANGUARD ECHO",
        "color": "#58c4ff",
        "stats": "2 HP • 8t • 1 DMG • Corner to FREE!",
        "ability": "Corner-freeing Bren Ironbeard grants +2 Barrier & refills your entire Flag Quiver (melee inflicts Guilt Curse).",
    },
    "echo_mira.png": {
        "name": "Corrupted Echo: Mira",
        "variant": "FLOOR 12 • VANGUARD ECHO",
        "color": "#c78cff",
        "stats": "2 HP • 8t • 1 DMG • Corner to FREE!",
        "ability": "Corner-freeing Archmage Mira dispels ALL Shrouds & Mirror Rings and unlocks ALL Sealed Relics!",
    },
    "echo_veyra.png": {
        "name": "Corrupted Echo: Veyra",
        "variant": "FLOOR 12 • VANGUARD ECHO",
        "color": "#fe5f55",
        "stats": "2 HP • 8t • 1 DMG • Corner to FREE!",
        "ability": "Corner-freeing Captain Veyra heals +2 HP and grants +1 permanent Sword DMG for the final crucible!",
    },
    "flag_cleared.png": {
        "name": "Cleared-Tile Tactical Flag",
        "variant": "v2.0 • BOSS LOCK MARKER",
        "color": "#38b6ff",
        "stats": "Right-Click Cleared Tile • Distinct Chime",
        "ability": "Tactical gold/cyan pennant placed on already-revealed tiles — essential for flag-locking Kragmora's Shardlings!",
    },
}

SLIME_SPRITE_META: dict[str, dict[str, str]] = {
    "slime_awake.png": {
        "name": "Emerald Ooze (Awake)",
        "variant": "1 / 6 • Classic",
        "color": "#3ec464",
        "stats": "2–3 HP • 10t • 1 DMG",
        "ability": "Baseline Sleeper — corner to slay safely.",
    },
    "slime_sleep.png": {
        "name": "Emerald Ooze (Sleeping)",
        "variant": "State Sprite",
        "color": "#3ec464",
        "stats": "Dormant State",
        "ability": "Naps until an adjacent tile is revealed or jarred.",
    },
    "slime_angry.png": {
        "name": "Emerald Ooze (Wind-Up / Angry)",
        "variant": "State Sprite",
        "color": "#fe5f55",
        "stats": "Timer <= 2t",
        "ability": "Telegraphs imminent strike on next turn.",
    },
    "slime_frost.png": {
        "name": "Frost Slime (Glacier)",
        "variant": "2 / 6 • Permafrost",
        "color": "#58c4ff",
        "stats": "2 HP • 12t • 1 DMG",
        "ability": "Permafrost Seal — refreezes 2 revealed tiles into icy stone.",
    },
    "slime_venom.png": {
        "name": "Venom Slime (Blight)",
        "variant": "3 / 6 • Spore Cloud",
        "color": "#c466ff",
        "stats": "2 HP • 9t • 1 DMG",
        "ability": "Spore Cloud — masks adjacent stone number with '?' while awake.",
    },
    "slime_cinder.png": {
        "name": "Cinder Slime (Pyro)",
        "variant": "4 / 6 • Volatile Core",
        "color": "#ff7b29",
        "stats": "2 HP • 8t Fast! • 2 DMG",
        "ability": "Volatile Core — explodes for 1 burn dmg on melee kill; corner it!",
    },
    "slime_bone_armored.png": {
        "name": "Bone Slime (Armored Visor)",
        "variant": "5 / 6 • Armored",
        "color": "#c8c2d6",
        "stats": "3 HP • 11t • 1 DMG",
        "ability": "Visor Shell — immune to corner-kill until cracked by 1 melee hit.",
    },
    "slime_bone_cracked.png": {
        "name": "Bone Slime (Cracked Shell)",
        "variant": "5 / 6 • Vulnerable",
        "color": "#a8a2b8",
        "stats": "Shell Shattered",
        "ability": "Exposed ooze core — now vulnerable to instant corner-kill!",
    },
    "slime_gilded.png": {
        "name": "Gilded Mimic Slime",
        "variant": "6 / 6 • Treasure Rush",
        "color": "#f5c542",
        "stats": "3 HP • 7t Flees! • 0 DMG",
        "ability": "Tunnels away at 0t! Slay or corner fast for 25g + 1 Key jackpot.",
    },
}

GOBLIN_SPRITE_META: dict[str, dict[str, str]] = {
    "goblin_exile.png": {
        "name": "Exiled Goblin",
        "variant": "Floor 2 Solo Intro",
        "color": "#9ee06e",
        "stats": "2 HP • 9t • 4g+10% → 10g+20%",
        "ability": "Escalating heist loner; pilfers a Relic on Raid 3.",
    },
    "goblin_raider.png": {
        "name": "Goblin Raider Pack",
        "variant": "Floors 3–11 Packs",
        "color": "#f5c542",
        "stats": "2 HP • 9t • 5g+12% → 13g+24%",
        "ability": "Wakes packmates together; Pack Ambush (-5g, -1 HP) on melee until lone.",
    },
    "goblin_tamer.png": {
        "name": "Goblin Slime-Tamer",
        "variant": "Symbiosis • Floors 5/7/10/11",
        "color": "#4be89c",
        "stats": "2 HP • 9t • Emerald Tether",
        "ability": "Bonded Slime shields Tamer from melee; cornering Tamer stuns Slime (+4t).",
    },
    "goblin_burrower.png": {
        "name": "Burrow Slink",
        "variant": "Special • B2 Tunnel Escape",
        "color": "#ff9e42",
        "stats": "2 HP • 8t Fast! • 6g+15% → 16g+29%",
        "ability": "Pilfers Relic on Raid 2; burrows away FOREVER on Raid 3 leaving a Trap!",
    },
    "goblin_briber.png": {
        "name": "Gilded Herald",
        "variant": "Special • B3 Greed Bribe",
        "color": "#d580ff",
        "stats": "2 HP • 9t • 4g+10% → 10g+20%",
        "ability": "Every raid blows its brass horn, waking 1 sleeper & slashing Slimes -2t!",
    },
}

WORLD_SPRITE_META: dict[str, tuple[str, str, str]] = {
    # filename: (Display Name, Sub-group, Short Role)
    "mine.png": ("Black-Iron Mine", "Hazards & Overlays", "1 HP blast hazard • hidden under stone"),
    "trap.png": ("Alarm Spike Trap", "Hazards & Overlays", "Enrages all monsters (-4t) or deals 1 DMG"),
    "vault.png": ("Gilded Dungeon Vault", "Hazards & Overlays", "Requires 1 Key • awards a free Relic"),
    "flag.png": ("Iron Marker Flag", "Hazards & Overlays", "Finite quiver tactical danger marker (tap to unflag & reveal!)"),
    "overlay_frost.png": ("Permafrost Ice Overlay", "Hazards & Overlays", "Frost Slime refrozen flagstone glaze"),
    "overlay_spore.png": ("Venom Spore Mist", "Hazards & Overlays", "Venom Slime toxic '?' number mask"),
    "tile_stone_0.png": ("Covered Stone Variant 0", "Dungeon Tiles", "Unrevealed dungeon flagstone (base)"),
    "tile_stone_1.png": ("Covered Stone Variant 1", "Dungeon Tiles", "Unrevealed flagstone (weathered crack)"),
    "tile_stone_2.png": ("Covered Stone Variant 2", "Dungeon Tiles", "Unrevealed flagstone (chiseled corner)"),
    "tile_stone_3.png": ("Covered Stone Variant 3", "Dungeon Tiles", "Unrevealed flagstone (mossy edge)"),
    "tile_floor_0.png": ("Revealed Floor Variant 0", "Dungeon Tiles", "Cleared dungeon slab (base)"),
    "tile_floor_1.png": ("Revealed Floor Variant 1", "Dungeon Tiles", "Cleared dungeon slab (chipped)"),
    "tile_floor_2.png": ("Revealed Floor Variant 2", "Dungeon Tiles", "Cleared dungeon slab (runed)"),
    "tile_floor_3.png": ("Revealed Floor Variant 3", "Dungeon Tiles", "Cleared dungeon slab (pebbled)"),
    "trace_company.png": ("Ironclad Company Trace", "Lore Trace Tokens", "Red ribbon / Vanguard faction marker"),
    "trace_search.png": ("Search Party Trace", "Lore Trace Tokens", "Amber lantern / Rescue squad marker"),
    "trace_ancient.png": ("Long-Lost Delver Trace", "Lore Trace Tokens", "Emerald seal / Old Crown sapper marker"),
    "trace_shadow.png": ("Hollow Sovereign Trace", "Lore Trace Tokens", "Violet eclipse shard / Sovereign marker"),
    "heart_full.png": ("Heart Full", "HUD & UI Icons", "Active player vitality heart"),
    "heart_empty.png": ("Heart Empty", "HUD & UI Icons", "Lost vitality heart socket"),
    "icon_gold.png": ("Gold Coin Icon", "HUD & UI Icons", "Purse & bounty currency indicator"),
    "icon_key.png": ("Iron Key Icon", "HUD & UI Icons", "Vault key inventory counter"),
    "icon_mine.png": ("Mine Counter Icon", "HUD & UI Icons", "HUD remaining mine & flag indicator"),
    "icon_stairs.png": ("Descent Stairs Icon", "HUD & UI Icons", "Floor progression depth indicator"),
}

FLOOR_BIOMES: list[dict[str, Any]] = [
    {
        "floor": 1,
        "name": "Amethyst Crypt",
        "grid": "9×9",
        "palette": ["#25163d", "#432261", "#0c0714"],
        "accent": "#a675f5",
        "mood": "Mysterious crystal-veined stone crypt; cool royal violets over deep obsidian shadow.",
        "enemies": "1 Emerald Ooze",
        "ost": "D Dorian • 104 BPM (Mysterious Temple)",
    },
    {
        "floor": 2,
        "name": "Mossy Catacomb",
        "grid": "10×10",
        "palette": ["#122c29", "#225243", "#081211"],
        "accent": "#50d890",
        "mood": "Overgrown sunken masonry bathed in damp emerald moss and teal lantern light.",
        "enemies": "1 Slime + 1 Exiled Goblin (Solo Intro)",
        "ost": "A Aeolian • 114 BPM (Playful Lost Woods)",
    },
    {
        "floor": 3,
        "name": "Flooded Vaults",
        "grid": "11×11",
        "palette": ["#12223d", "#1f466e", "#070e1a"],
        "accent": "#58c4ff",
        "mood": "Glacial subterranean cisterns; deep sapphire water shimmer and frosted flagstones.",
        "enemies": "Frost Slime + Goblin Raider Pack",
        "ost": "E Dorian • 90 BPM (Shimmering Water Temple)",
    },
    {
        "floor": 4,
        "name": "Shattered Vault of Chains (BOSS 1)",
        "grid": "13×13",
        "palette": ["#381030", "#6e1c4a", "#110514"],
        "accent": "#c78cff",
        "mood": "Wing 1 Boss Arena — broken amethyst vault lit by imperial magenta crystal ribs and taut dwarven mooring chains.",
        "enemies": "BOSS 1: Vaelkor, the Chained Colossus + 3 Dwarven Anchors",
        "ost": "D Minor / Phrygian • 132 BPM (Boss 1: Vaelkor OST)",
    },
    {
        "floor": 5,
        "name": "Fungal Warren",
        "grid": "11×11",
        "palette": ["#1e2c1a", "#4c2f59", "#09100a"],
        "accent": "#c466ff",
        "mood": "Bioluminescent mushroom tunnels blending toxic amethyst spores with dark forest humus.",
        "enemies": "Venom Slime + Symbiotic Tamer + Burrow Slink",
        "ost": "E Phrygian / Warren • 120 BPM (Spore Bounce)",
    },
    {
        "floor": 6,
        "name": "Cinder Forge",
        "grid": "12×12",
        "palette": ["#3b161b", "#69271e", "#140709"],
        "accent": "#ff7b29",
        "mood": "Molten dwarven foundry halls; crimson embers, slag iron, and furnace-hot crimson.",
        "enemies": "Cinder & Gilded Mimic Slimes + Raiders + Gilded Herald",
        "ost": "E Phrygian • 122 BPM (Fierce Fire Temple)",
    },
    {
        "floor": 7,
        "name": "Sunken Ossuary",
        "grid": "13×13",
        "palette": ["#26232e", "#474038", "#0b0a0e"],
        "accent": "#c8c2d6",
        "mood": "Bleached-bone crypts of fallen knights; cold slate ash, aged bronze, and weathered iron.",
        "enemies": "Bone & Frost Slimes + Symbiotic Pair + Burrow Slink",
        "ost": "B Harmonic Minor • 96 BPM (Gothic Shadow Temple)",
    },
    {
        "floor": 8,
        "name": "The Harmonic Quarry (BOSS 2)",
        "grid": "14×14",
        "palette": ["#3b2410", "#784414", "#140a05"],
        "accent": "#f5c542",
        "mood": "Wing 2 Boss Arena — golden pyrite veins pulsing in 9-turn seismic resonance inside a subterranean quarry pit.",
        "enemies": "BOSS 2: Kragmora, the Pyrite Maw + Flag-Lockable Shardlings",
        "ost": "E Phrygian Dom • 126 BPM (Boss 2: Kragmora OST)",
    },
    {
        "floor": 9,
        "name": "Eclipse Gallery",
        "grid": "13×13",
        "palette": ["#201038", "#5c1f7a", "#090412"],
        "accent": "#e066ff",
        "mood": "Otherworldly twilit trophy hall lined with vanished vanguard banners and ultraviolet haze.",
        "enemies": "Cinder, Venom & Gilded Slimes + Raiders + Gilded Herald + Proto-M.E.G.A.",
        "ost": "G Minor 3/4 • 108 BPM (Celestial Harp Waltz)",
    },
    {
        "floor": 10,
        "name": "Shattered Bastion",
        "grid": "14×14",
        "palette": ["#2b182e", "#572638", "#0e0712"],
        "accent": "#fe5f55",
        "mood": "Broken war-fortress steeped in burgundy twilight, fractured battlements, and distant march drums.",
        "enemies": "Bone, Cinder & Frost Slimes + Symbiotic Pair + Special Goblins + Proto-M.E.G.A.",
        "ost": "B Minor • 116 BPM (Martial Bastion March)",
    },
    {
        "floor": 11,
        "name": "Threshold of the Hollow",
        "grid": "14×14",
        "palette": ["#171130", "#3d1b5c", "#06040f"],
        "accent": "#b892ff",
        "mood": "Hushed obsidian antechamber trembling with cathedral bells and whispered choir right before the throne.",
        "enemies": "Bone, Cinder & Venom Slimes + 2 Symbiotic Pairs + Special Goblins + Proto-M.E.G.A.",
        "ost": "F# Phrygian • 98 BPM (Cathedral Dread)",
    },
    {
        "floor": 12,
        "name": "The Hollow Sanctum (FINAL BOSS)",
        "grid": "15×15",
        "palette": ["#2a0b24", "#611430", "#08030c"],
        "accent": "#ffd166",
        "mood": "Climax abyssal cathedral drenched in crimson-violet eclipse fire and sovereign gold — the final crucible.",
        "enemies": "FINAL BOSS: 3-Phase Hollow Sovereign + Marshal + Twin M.E.G.A.s + Vanguard Echoes",
        "ost": "C# Minor • 138 BPM (Final Boss: Sovereign OST)",
    },
]

EXTRA_PALETTES: list[dict[str, Any]] = [
    {
        "name": "Peddler's Camp Shop",
        "subtitle": "Inter-Floor Respite & Merchant Anvil",
        "palette": ["#3a2214", "#633818", "#140b07"],
        "accent": "#f4a261",
        "mood": "Warm hearth-fire mahogany, brass lanterns, and cozy tavern amber contrasting the cold crypts.",
    },
    {
        "name": "Core UI & Semantic Tokens",
        "subtitle": "HUD Surfaces & Signal Accents (scripts/main.gd)",
        "palette": ["#1a1426", "#251e34", "#a675f5", "#f5c542", "#fe5f55", "#50d890", "#38b6ff", "#f3edf9", "#a59bb8"],
        "accent": "#a675f5",
        "mood": "Panel BG, Card BG, Arcane Accent, Gold, Ruby Danger, Emerald Safe, Cyan Active, Primary & Muted Ink.",
    },
]

BGM_META: dict[str, dict[str, str]] = {
    "bgm_boss_vaelkor.ogg": {
        "title": "Boss 1 (Floor 4) — Vaelkor, the Chained Colossus",
        "tag": "BOSS 1 • D MINOR / PHRYGIAN • 132 BPM",
        "color": "#c78cff",
        "desc": "Heroic Zelda/Castlevania dragon-slayer duel: urgent low-string ostinato, war-timpani, soaring brass, amethyst harp arpeggios & iron chain accents.",
    },
    "bgm_boss_kragmora.ogg": {
        "title": "Boss 2 (Floor 8) — Kragmora, the Pyrite Maw",
        "tag": "BOSS 2 • E PHRYGIAN DOM • 126 BPM",
        "color": "#f5c542",
        "desc": "Relentless unstoppable ticking-clock quarry behemoth: rhythmic anvil pulse, clockwork clicks, brooding low brass & crystalline pyrite bells.",
    },
    "bgm_boss_sovereign.ogg": {
        "title": "Final Boss (Floor 12) — The Hollow Sovereign",
        "tag": "FINAL BOSS • C# MINOR • 138 BPM",
        "color": "#fe5f55",
        "desc": "Monumental cathedral climax: towering dark pipe-organ chords, haunted spectral choir, driving frantic string arpeggios & crushing war drums.",
    },
    "bgm_ending.ogg": {
        "title": "Game Ending Theme — Return to the Dawn",
        "tag": "ENDING • D MAJOR • 88 BPM",
        "color": "#50d890",
        "desc": "Emotional triumphant anime outro credits score: warm Celtic harp, soaring legato cello & violin resolution, French horn swells & sunlit shimmer.",
    },
    "bgm_floor_1.ogg": {
        "title": "Floor 1 — Amethyst Crypt",
        "tag": "FLOOR 1 • D DORIAN • 104 BPM",
        "color": "#a675f5",
        "desc": "Mysterious temple harp arpeggios, wooden flute lead, and light hand-drum pulse.",
    },
    "bgm_floor_2.ogg": {
        "title": "Floor 2 — Mossy Catacomb",
        "tag": "FLOOR 2 • A AEOLIAN • 114 BPM",
        "color": "#50d890",
        "desc": "Playful Lost Woods / Kokiri-inspired lilt as your first Exiled Goblin appears.",
    },
    "bgm_floor_3.ogg": {
        "title": "Floor 3 — Flooded Vaults",
        "tag": "FLOOR 3 • E DORIAN • 90 BPM",
        "color": "#58c4ff",
        "desc": "Shimmering water-temple harp cascades and crystal bell harmonics with lush reverb.",
    },
    "bgm_floor_4.ogg": {
        "title": "Floor 4 (Standard) — Fungal Warren Theme",
        "tag": "FLOOR 4/5 • F# LYDIAN-QUIRK • 120 BPM",
        "color": "#c466ff",
        "desc": "Bouncy eccentric warren rhythm echoing Deku Palace intrigue and spore mischief.",
    },
    "bgm_floor_5.ogg": {
        "title": "Floor 5 — Cinder Forge / Warren Wing 2",
        "tag": "FLOOR 5 • E PHRYGIAN • 122 BPM",
        "color": "#ff7b29",
        "desc": "Fierce fire-temple drive with metallic anvil percussion and tense half-step motifs.",
    },
    "bgm_floor_6.ogg": {
        "title": "Floor 6 — Cinder & Ossuary Descent",
        "tag": "FLOOR 6 • B HARMONIC MINOR • 96 BPM",
        "color": "#c8c2d6",
        "desc": "Gothic shadow-temple atmosphere — haunting minor phrasing over hollow crypt acoustics.",
    },
    "bgm_floor_7.ogg": {
        "title": "Floor 7 — Sunken Ossuary / Twilight Approach",
        "tag": "FLOOR 7 • C# PHRYGIAN DOM • 126 BPM",
        "color": "#e066ff",
        "desc": "Otherworldly twilit palace tension as the deeper bosses close in.",
    },
    "bgm_floor_8.ogg": {
        "title": "Floor 8 (Standard) — Heroic Dorian Surge",
        "tag": "FLOOR 8 • D DORIAN CLIMAX • 132 BPM",
        "color": "#f5c542",
        "desc": "Driving heroic reprise returning to Floor 1's D Dorian root at full mid-campaign intensity.",
    },
    "bgm_floor_9.ogg": {
        "title": "Floor 9 — Eclipse Gallery",
        "tag": "FLOOR 9 • G MINOR 3/4 • 108 BPM",
        "color": "#e066ff",
        "desc": "Mysterious celestial harp & glassy celesta floating in 3/4 waltz over velvety G-minor strings.",
    },
    "bgm_floor_10.ogg": {
        "title": "Floor 10 — Shattered Bastion",
        "tag": "FLOOR 10 • B MINOR • 116 BPM",
        "color": "#fe5f55",
        "desc": "Martial somber lute, velvety low strings, distant bastion march drums & solemn horn lament.",
    },
    "bgm_floor_11.ogg": {
        "title": "Floor 11 — Threshold of the Hollow",
        "tag": "FLOOR 11 • F# PHRYGIAN • 98 BPM",
        "color": "#b892ff",
        "desc": "Ominous quiet tension, pulsing sub-strings, echoing cathedral bells & whispered choir before Floor 12.",
    },
    "bgm_shop.ogg": {
        "title": "Peddler's Camp Shop",
        "tag": "SHOP • G MAJOR WALTZ",
        "color": "#f4a261",
        "desc": "Cozy tavern waltz played while browsing relics, supplies, and the Merchant Anvil.",
    },
    "bgm_journal.ogg": {
        "title": "Field Journal & Bestiary Study",
        "tag": "CODEX • SOLO HARP & BELLS",
        "color": "#7fd6ff",
        "desc": "Quiet, introspective solo harp & soft chime underscore when opening [J] Journal or [B] Bestiary.",
    },
    "bgm_cutscene.ogg": {
        "title": "Intro Cutscene — Subjugation & Eclipse",
        "tag": "INTRO • ORCHESTRAL MODAL",
        "color": "#fe5f55",
        "desc": "Dramatic narrative score spanning the Vanguard march, Wyrm clash, ambush, and awakening.",
    },
}

SFX_GROUPS: list[tuple[str, str, str, list[tuple[str, str, str]]]] = [
    (
        "boss_fx",
        "Boss & Execution FX",
        "👑",
        [
            ("sfx_boss_alert.wav", "Boss Floor Entry Horn", "Dramatic brass war-horn & cathedral warning bell on entering Floors 4, 8, or 12"),
            ("sfx_boss_spell.wav", "Boss Dark Spell Cast", "Menacing eclipse chime for Sovereign Shrouds, Mirror Rings, and Quiver Tithe"),
            ("sfx_boss_defeat.wav", "Boss Slain Celebration", "Grand multi-layered triumphant Boss-Slain celebration & crystal shatter"),
            ("sfx_boss_execute.wav", "Execution Finisher!", "Sekiro / DOOM Eternal-inspired climactic greatsword execution cleave on the Sovereign"),
            ("sfx_mega_adapt.wav", "M.E.G.A. Adaptive Override", "Heavy metallic armored surge when a 3+ DMG blow triggers permanent armor adaptation"),
            ("sfx_mega_leap.wav", "M.E.G.A. Kinetic Leap", "Colossal armored jump whoosh & earth-shattering 5×5 tile-scramble slam"),
        ],
    ),
    (
        "tiles_flags",
        "Tiles & Flags",
        "🧱",
        [
            ("sfx_tile_reveal.wav", "Tile Reveal", "Crisp flagstone tap (pitch-escalates along D Dorian reveal streaks)"),
            ("sfx_cascade_pop.wav", "Cascade Flood Pop", "Staggered melodic pop played during 0-tile flood-fill openings"),
            ("sfx_flag_place.wav", "Flag Place (Covered Tile)", "Iron stake thud when placing a tactical danger marker on an unrevealed stone"),
            ("sfx_flag_remove.wav", "Flag Remove (Covered Tile)", "Quick metallic pull when reclaiming a flag (or tapping to unflag & reveal)"),
            ("sfx_flag_cleared_place.wav", "Cleared-Tile Flag Place", "Distinct crisp bright chime when placing a gold/cyan marker flag on an already-cleared tile (Shardling lock!)"),
            ("sfx_flag_cleared_remove.wav", "Cleared-Tile Flag Remove", "Distinct light metallic pluck when picking up a marker flag from a cleared tile"),
            ("sfx_flag_empty.wav", "Flag Quiver Empty", "Hollow clack warning when attempting to place with 0 flags left"),
            ("sfx_mine_boom.wav", "Black-Iron Mine Boom", "Heavy detonation blast when triggering an unflagged mine"),
            ("sfx_trap_alarm.wav", "Alarm Spike Trap", "Tritone clamor-bell chime that enrages every monster (-4t)"),
            ("sfx_scan.wav", "Scanner Orb Pulse", "Arcane sonar sweep when casting 3×3 Scanner Orb"),
            ("sfx_defuse.wav", "Defuser Kit Disarm", "Clean mechanical click-chirp when disarming or exposing a mine"),
            ("sfx_vault_open.wav", "Vault Unlock", "Heavy padlock clunk + gleaming chest opening for free relic"),
        ],
    ),
    (
        "combat_slimes",
        "Combat & Slimes",
        "⚔️",
        [
            ("sfx_slime_wake.wav", "Slime Wake", "Wet gelatinous squelch when an adjacent click wakes a sleeping slime"),
            ("sfx_slime_hit.wav", "Slime Melee Hit", "Sword slash + squishy impact on direct slime attack"),
            ("sfx_slime_die.wav", "Slime Defeated", "Satisfying pop + dissolve when corner-killing or slaying a slime"),
            ("sfx_frost_freeze.wav", "Frost Permafrost Seal", "Crystalline shatter-chime as Frost Slime refreezes revealed stones"),
            ("sfx_cinder_burst.wav", "Cinder Volatile Burst", "Explosive magma flare when Cinder Slime attacks or burns on melee kill"),
            ("sfx_venom_spore.wav", "Venom Spore Cloud", "Hissing toxic puff as Venom Slime obscures a nearby stone number"),
            ("sfx_bone_crack.wav", "Bone Visor Shatter", "Sharp metallic-bone crunch when cracking a Bone Slime's armored helm"),
            ("sfx_mimic_flee.wav", "Gilded Mimic Flee", "Scurrying coin-jingle burrow as Gilded Mimic escapes at 0 turns"),
            ("sfx_shield_block.wav", "Barrier / Shield Block", "Resonant Aegis / Bomb Suit deflection blocking incoming damage"),
            ("sfx_heal.wav", "Vitality Heal", "Warm consecrated chime on Bandage, Tonic, Herb, or Vampire Fang heal"),
        ],
    ),
    (
        "goblins_heists",
        "Goblins & Heists",
        "💰",
        [
            ("sfx_goblin_wake.wav", "Goblin Alert / Pack Wake", "Mischievous cackle-chirp when waking a goblin or entire pack"),
            ("sfx_goblin_steal.wav", "Goblin Gold Heist", "Snatched coin-pouch rattle as a goblin executes an escalating raid"),
            ("sfx_goblin_die.wav", "Goblin Slain & Bounty Drop (v2.0 Crisp)", "Refreshed non-farty crisp comic goblin 'yek!' + bouncing loot-sack coin spill returning 100% stolen gold"),
            ("sfx_goblin_burrow.wav", "Burrow Slink Tunnel Escape", "Earth-crumble dig-away as Burrow Slink permanently vanishes on Raid 3"),
            ("sfx_goblin_bribe.wav", "Gilded Herald Greed Horn", "Tarnished brass horn blast waking sleepers & slashing Slimes -2t"),
            ("sfx_relic_pilfer.wav", "Relic Pilfered!", "Alarming snatch sting when an ignored goblin steals an owned Relic"),
        ],
    ),
    (
        "shop_anvil",
        "Shop, Anvil & Legendaries",
        "🛒",
        [
            ("sfx_coin.wav", "Coin Pickup", "Bright single gold coin clink from revealed treasure tiles"),
            ("sfx_treasure.wav", "Treasure Chest Cache", "Rich cascading coins + chime on treasure cache discovery"),
            ("sfx_shop_buy.wav", "Shop Purchase", "Merchant register coin-clink when buying a Relic or Supply"),
            ("sfx_shop_sell.wav", "Shop Sell", "Reverse pouch clink when selling an owned Relic back to the Peddler"),
            ("sfx_reroll.wav", "Shop Reroll", "Crisp wooden dice/stock shuffle when refreshing shop shelves"),
            ("sfx_shop_nope.wav", "Insufficient Gold / Nope", "Soft low buzzer when clicking an item you cannot afford"),
            ("sfx_anvil_forge.wav", "Merchant Anvil Forge (+1)", "Ringing blacksmith hammer-on-anvil strike upgrading to Masterwork +1"),
            ("sfx_legendary_buy.wav", "Black Market Legendary Buy", "Mythic chord shimmer when claiming a Floor 5–12 Legendary Relic"),
            ("sfx_relic_pop.wav", "Relic Trigger Pop", "Snappy Balatro-style trigger pop (pitch-escalates on chained triggers)"),
        ],
    ),
    (
        "ui_cutscene",
        "UI, Cutscene & Fanfare",
        "✨",
        [
            ("sfx_ui_hover.wav", "UI Hover Tick", "Subtle soft tick when hovering buttons or shop cards"),
            ("sfx_ui_click.wav", "UI Click", "Tactile stone/parchment click on button activation"),
            ("sfx_trace_found.wav", "Lore Trace Discovered", "Atmospheric harp whisper when uncovering a dungeon journal fragment"),
            ("sfx_typewriter_tick.wav", "Cutscene Typewriter Tick", "Crisp narration character tick during intro & outro cutscene dialogue"),
            ("sfx_cutscene_ambush.wav", "Cutscene Eclipse Ambush", "Violent violet thunder crack & sub-bass drop in Intro Shot 03"),
            ("sfx_cutscene_heartbeat.wav", "Cutscene Slow Heartbeat", "Deep cinematic double-thump during fallen POV blackout"),
            ("sfx_floor_clear.wav", "Floor Cleared Fanfare", "Triumphant ascending modal flourish upon clearing every safe tile"),
            ("sfx_victory.wav", "Run Victory Fanfare", "Grand 12-floor conquest fanfare after executing the Hollow Sovereign"),
            ("sfx_gameover.wav", "Game Over Dirge", "Somber descending cadence when Sir Aldric falls in the crypt"),
        ],
    ),
]


# ---------------------------------------------------------------------------
# Dynamic Parsers for GDScript Metadata & Media Inspection
# ---------------------------------------------------------------------------

def parse_relics_gd(repo_dir: Path) -> tuple[dict[str, dict[str, Any]], dict[str, dict[str, Any]]]:
    """Parses DEFS and SUPPLIES from scripts/relics.gd so new relics auto-populate."""
    path = repo_dir / "scripts" / "relics.gd"
    relics: dict[str, dict[str, Any]] = {}
    supplies: dict[str, dict[str, Any]] = {}
    if not path.exists():
        return relics, supplies

    text = path.read_text(encoding="utf-8")

    def extract_section(const_name: str) -> str:
        m = re.search(rf"const\s+{const_name}\s*:=\s*\{{(.*?)^\}}", text, re.S | re.M)
        return m.group(1) if m else ""

    def parse_entries(block: str) -> dict[str, dict[str, Any]]:
        out: dict[str, dict[str, Any]] = {}
        pattern = re.compile(r'"([a-z0-9_]+)"\s*:\s*\{(.*?)\n\t\},', re.S)
        for m in pattern.finditer(block):
            key, body = m.group(1), m.group(2)
            entry: dict[str, Any] = {"id": key}
            for field in ("name", "color", "rarity", "desc", "up_desc"):
                fm = re.search(rf'"{field}"\s*:\s*"([^"]*)"', body)
                if fm:
                    entry[field] = fm.group(1)
            for field in ("cost", "charges"):
                fm = re.search(rf'"{field}"\s*:\s*(\d+)', body)
                if fm:
                    entry[field] = int(fm.group(1))
            for field in ("active", "self_cast", "consumable", "legendary"):
                fm = re.search(rf'"{field}"\s*:\s*(true|false)', body)
                if fm:
                    entry[field] = fm.group(1) == "true"
            out[key] = entry
        return out

    relics = parse_entries(extract_section("DEFS"))
    supplies = parse_entries(extract_section("SUPPLIES"))
    return relics, supplies


def parse_lore_gd(repo_dir: Path) -> tuple[dict[str, dict[str, str]], dict[str, list[dict[str, str]]]]:
    """Parses FACTIONS and TRACES grouped by art filename from scripts/lore.gd."""
    path = repo_dir / "scripts" / "lore.gd"
    factions: dict[str, dict[str, str]] = {}
    by_art: dict[str, list[dict[str, str]]] = {}
    if not path.exists():
        return factions, by_art

    text = path.read_text(encoding="utf-8")

    fm_sec = re.search(r"const\s+FACTIONS\s*:=\s*\{(.*?)^\}", text, re.S | re.M)
    if fm_sec:
        for m in re.finditer(r'"([a-z0-9_]+)"\s*:\s*\{([^}]+)\}', fm_sec.group(1)):
            fid, body = m.group(1), m.group(2)
            lbl = re.search(r'"label"\s*:\s*"([^"]*)"', body)
            col = re.search(r'"color"\s*:\s*"([^"]*)"', body)
            factions[fid] = {
                "label": lbl.group(1) if lbl else fid.upper(),
                "color": "#" + (col.group(1) if col else "a675f5"),
            }

    tr_sec = re.search(r"const\s+TRACES\s*:=\s*\{(.*?)^\}", text, re.S | re.M)
    if tr_sec:
        pattern = re.compile(r'"([a-z0-9_]+)"\s*:\s*\{(.*?)\n\t\},', re.S)
        for m in pattern.finditer(tr_sec.group(2) if False else tr_sec.group(1)):
            tid, body = m.group(1), m.group(2)
            info: dict[str, str] = {"id": tid}
            for field in ("faction", "art", "title", "author", "teaser"):
                fm = re.search(rf'"{field}"\s*:\s*"([^"]*)"', body)
                if fm:
                    info[field] = fm.group(1)
            art_file = info.get("art", "")
            if art_file:
                by_art.setdefault(art_file, []).append(info)
    return factions, by_art


def get_image_size(path: Path) -> str:
    if Image is not None:
        try:
            with Image.open(path) as im:
                return f"{im.width}×{im.height}"
        except Exception:
            pass
    return "—"


def get_audio_duration(path: Path) -> float:
    suffix = path.suffix.lower()
    if suffix == ".wav":
        try:
            with wave.open(str(path), "rb") as w:
                return w.getnframes() / float(w.getframerate())
        except Exception:
            return 0.0
    if av is not None:
        try:
            with av.open(str(path)) as container:
                if container.duration is not None and container.duration > 0:
                    return float(container.duration) / float(av.time_base)
                stream = container.streams.audio[0]
                if stream.duration and stream.time_base:
                    return float(stream.duration * stream.time_base)
        except Exception:
            pass
    if suffix == ".ogg":
        try:
            res = subprocess.run(
                ["ogginfo", str(path)],
                capture_output=True,
                text=True,
                timeout=5,
                check=False,
            )
            m = re.search(r"Playback length:\s*(\d+)m:([\d.]+)s", res.stdout + res.stderr)
            if m:
                return int(m.group(1)) * 60.0 + float(m.group(2))
        except Exception:
            pass
    return 0.0


# In-memory cache per script run so repeated assets (e.g. storyboard beats) encode once
_DATA_URI_CACHE: dict[tuple[str, str], str] = {}


def encode_png_data_uri(path: Path) -> str:
    """Lossless exact PNG base64 data URI (ideal for crisp pixel-art sprites & journal art)."""
    key = ("png", str(path.resolve()))
    if key in _DATA_URI_CACHE:
        return _DATA_URI_CACHE[key]
    raw = path.read_bytes()
    uri = "data:image/png;base64," + base64.b64encode(raw).decode("ascii")
    _DATA_URI_CACHE[key] = uri
    return uri


def encode_jpeg_data_uri(path: Path, max_width: int = 720, quality: int = 75) -> str:
    """Resized max-width JPEG base64 data URI via Pillow for compact self-contained concept art."""
    key = (f"jpg:{max_width}:{quality}", str(path.resolve()))
    if key in _DATA_URI_CACHE:
        return _DATA_URI_CACHE[key]
    if Image is not None:
        with Image.open(path) as im:
            rgb = im.convert("RGB")
            if rgb.width > max_width:
                new_h = max(1, round(rgb.height * (max_width / rgb.width)))
                rgb = rgb.resize((max_width, new_h), Image.Resampling.LANCZOS)
            buf = io.BytesIO()
            rgb.save(buf, format="JPEG", quality=quality, optimize=True)
            raw = buf.getvalue()
    else:
        raw = path.read_bytes()
    uri = "data:image/jpeg;base64," + base64.b64encode(raw).decode("ascii")
    _DATA_URI_CACHE[key] = uri
    return uri


def encode_audio_mp3_data_uri(path: Path, kind: str) -> str:
    """Transcodes audio in memory to universal MP3 (audio/mpeg) for self-contained artifact playback.

    NEVER modifies source files in assets/audio/.
    - BGM: 56 kbps stereo 44.1 kHz MP3
    - SFX: 80 kbps original channel layout 44.1 kHz MP3
    """
    key = (f"mp3:{kind}", str(path.resolve()))
    if key in _DATA_URI_CACHE:
        return _DATA_URI_CACHE[key]

    bitrate = 56000 if kind == "bgm" else 80000
    rate = 44100

    if av is not None:
        out_buf = io.BytesIO()
        with av.open(str(path)) as inp:
            in_stream = inp.streams.audio[0]
            layout = "stereo" if kind == "bgm" else (in_stream.layout.name if in_stream.layout else "mono")
            if layout not in ("mono", "stereo"):
                layout = "stereo" if in_stream.channels >= 2 else "mono"
            resampler = av.AudioResampler(format="fltp", layout=layout, rate=rate)
            with av.open(out_buf, mode="w", format="mp3") as out:
                out_stream = out.add_stream("libmp3lame", rate=rate)
                out_stream.layout = layout
                out_stream.bit_rate = bitrate
                for frame in inp.decode(in_stream):
                    for rf in resampler.resample(frame):
                        for pkt in out_stream.encode(rf):
                            out.mux(pkt)
                for rf in resampler.resample(None):
                    for pkt in out_stream.encode(rf):
                        out.mux(pkt)
                for pkt in out_stream.encode(None):
                    out.mux(pkt)
        raw = out_buf.getvalue()
        uri = "data:audio/mpeg;base64," + base64.b64encode(raw).decode("ascii")
        _DATA_URI_CACHE[key] = uri
        return uri

    # Fallback: ffmpeg CLI if present
    if shutil.which("ffmpeg"):
        channels = "2" if kind == "bgm" else "1"
        br = "56k" if kind == "bgm" else "80k"
        res = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", str(path), "-vn", "-ar", str(rate), "-ac", channels, "-b:a", br, "-f", "mp3", "pipe:1"],
            capture_output=True,
            check=True,
        )
        uri = "data:audio/mpeg;base64," + base64.b64encode(res.stdout).decode("ascii")
        _DATA_URI_CACHE[key] = uri
        return uri

    # Last-resort raw embed
    mime = "audio/wav" if path.suffix.lower() == ".wav" else "audio/ogg"
    uri = f"data:{mime};base64," + base64.b64encode(path.read_bytes()).decode("ascii")
    _DATA_URI_CACHE[key] = uri
    return uri


def build_design_board_artifact(repo_dir: Path, artifact_dir: Path) -> Path:
    """Builds <Artifact Dir>/delvesweeper_design_board.html from docs/design_board.html
    by inlining every ./concept_art/<file> reference as a compressed 720px Q75 JPEG data URI."""
    src_html_path = repo_dir / "docs" / "design_board.html"
    if not src_html_path.exists():
        raise FileNotFoundError(f"Missing {src_html_path}")
    html_text = src_html_path.read_text(encoding="utf-8")
    concept_dir = repo_dir / "docs" / "concept_art"

    inlined_files: set[str] = set()

    def repl(match: re.Match[str]) -> str:
        rel_name = match.group(1)
        img_path = concept_dir / rel_name
        if not img_path.exists():
            raise FileNotFoundError(f"design_board.html references missing image: {img_path}")
        inlined_files.add(rel_name)
        return encode_jpeg_data_uri(img_path, max_width=720, quality=75)

    out_html = re.sub(r"\./concept_art/([A-Za-z0-9_.\-]+)", repl, html_text)
    out_path = artifact_dir / "delvesweeper_design_board.html"
    out_path.write_text(out_html, encoding="utf-8")
    print(f"  {out_path} : inlined {len(inlined_files)} unique concept images ({len(out_html)/1024:.1f} KB)")
    return out_path


def fmt_duration(sec: float) -> str:
    if sec <= 0:
        return "0:00"
    if sec < 10.0:
        return f"{sec:.2f}s"
    mins = int(sec // 60)
    rem = int(round(sec % 60))
    if rem == 60:
        mins += 1
        rem = 0
    return f"{mins}:{rem:02d}"


def pretty_name(filename: str, strip_prefix: str = "") -> str:
    stem = Path(filename).stem
    if strip_prefix and stem.startswith(strip_prefix):
        stem = stem[len(strip_prefix):]
    return stem.replace("_", " ").title()


def infer_sfx_group(filename: str) -> str:
    low = filename.lower()
    if any(k in low for k in ("boss", "mega", "execute")):
        return "boss_fx"
    if any(k in low for k in ("tile", "cascade", "flag", "mine", "trap", "scan", "defuse", "vault")):
        return "tiles_flags"
    if any(k in low for k in ("slime", "frost", "cinder", "venom", "bone", "mimic", "shield", "heal")):
        return "combat_slimes"
    if any(k in low for k in ("goblin", "pilfer", "heist", "bribe", "burrow")):
        return "goblins_heists"
    if any(k in low for k in ("shop", "coin", "treasure", "anvil", "legendary", "relic", "reroll")):
        return "shop_anvil"
    return "ui_cutscene"


# ---------------------------------------------------------------------------
# Shared HTML / CSS Helpers (Matching design_board.html + Modern Web Guidance)
# ---------------------------------------------------------------------------

SHARED_CSS = """
    /* Dark-fantasy fallback tokens ONLY if host viewer didn't inject them */
    .tab-list {
      display: flex;
      gap: 0.5rem;
      overflow-x: auto;
      padding-bottom: 0.35rem;
      scroll-snap-type: inline proximity;
      scrollbar-width: thin;
    }
    .tab-btn {
      position: relative;
      flex: none;
      scroll-snap-align: start;
      transition: background-color 0.15s ease, color 0.15s ease, border-color 0.15s ease;
    }
    .tab-btn[aria-selected="true"] {
      background: var(--primary);
      color: var(--primary-foreground);
      border-color: var(--primary);
    }
    /* Non-color shape indicator (WCAG 1.4.1 / Forced Colors safe) */
    .tab-btn[aria-selected="true"]::after {
      content: "";
      position: absolute;
      inset: auto 0.6rem -1px 0.6rem;
      border-block-end: 3px solid currentColor;
      border-radius: 999px;
    }
    .pixel-art {
      image-rendering: pixelated;
      image-rendering: crisp-edges;
    }
    .sprite-stage {
      background-image:
        linear-gradient(45deg, rgba(255,255,255,0.035) 25%, transparent 25%),
        linear-gradient(-45deg, rgba(255,255,255,0.035) 25%, transparent 25%),
        linear-gradient(45deg, transparent 75%, rgba(255,255,255,0.035) 75%),
        linear-gradient(-45deg, transparent 75%, rgba(255,255,255,0.035) 75%);
      background-size: 16px 16px;
      background-position: 0 0, 0 8px, 8px -8px, -8px 0;
    }
    .art-card {
      transition: transform 0.2s ease, border-color 0.2s ease;
    }
    .art-card:hover {
      transform: translateY(-2px);
    }
    /* Native modal dialog light-dismiss + scroll containment */
    dialog:modal {
      overscroll-behavior: contain;
      max-width: min(94vw, 1080px);
      max-height: 92vh;
      margin: auto;
      padding: 0;
      border-radius: 1rem;
      border: 1px solid var(--border);
      background: var(--card);
      color: var(--foreground);
    }
    dialog::backdrop {
      overflow: hidden;
      overscroll-behavior: contain;
      background: rgba(6, 4, 14, 0.84);
      backdrop-filter: blur(4px);
    }
    /* Rating pills */
    .rate-pill[data-selected="true"][data-rating="keep"] {
      border-color: var(--success);
      color: var(--success);
      background: color-mix(in srgb, var(--success) 16%, transparent);
    }
    .rate-pill[data-selected="true"][data-rating="tweak"] {
      border-color: var(--warning);
      color: var(--warning);
      background: color-mix(in srgb, var(--warning) 16%, transparent);
    }
    .rate-pill[data-selected="true"][data-rating="redo"] {
      border-color: var(--error);
      color: var(--error);
      background: color-mix(in srgb, var(--error) 16%, transparent);
    }
    /* Playing state equalizer bars */
    @keyframes eqBounce {
      0%, 100% { transform: scaleY(0.28); }
      50% { transform: scaleY(1); }
    }
    .eq-bar {
      display: inline-block;
      width: 3px;
      height: 12px;
      border-radius: 2px;
      background: var(--primary);
      transform-origin: bottom;
    }
    .is-playing .eq-bar:nth-child(1) { animation: eqBounce 0.55s ease-in-out infinite; }
    .is-playing .eq-bar:nth-child(2) { animation: eqBounce 0.42s ease-in-out 0.12s infinite; }
    .is-playing .eq-bar:nth-child(3) { animation: eqBounce 0.62s ease-in-out 0.24s infinite; }
    .track-card[data-playing="true"] {
      border-color: var(--primary);
      box-shadow: 0 0 0 1px color-mix(in srgb, var(--primary) 45%, transparent);
    }
    input[type="range"] {
      accent-color: var(--primary);
    }
"""

THEME_FALLBACK_SCRIPT = """
  <script>
    // Apply Delvesweeper dark-fantasy defaults only if opened standalone without host CSS tokens
    (function () {
      const root = document.documentElement;
      const cs = getComputedStyle(root);
      if (!cs.getPropertyValue('--background').trim()) {
        const defaults = {
          '--background': '#0e0a18',
          '--card': '#191326',
          '--border': '#322847',
          '--primary': '#a675f5',
          '--primary-foreground': '#0c0714',
          '--foreground': '#f3edf9',
          '--muted-foreground': '#a59bb8',
          '--success': '#50d890',
          '--warning': '#f5c542',
          '--error': '#fe5f55',
        };
        for (const [k, v] of Object.entries(defaults)) root.style.setProperty(k, v);
      }
    })();
  </script>
"""


# ---------------------------------------------------------------------------
# Data Collectors
# ---------------------------------------------------------------------------

def collect_art_data(
    repo_dir: Path,
    artifact_dir: Path | None,
    mode: str,
) -> dict[str, Any]:
    """Collects all art assets and builds src paths (relative for `repo`, inline data URIs for `artifact`)."""
    relic_defs, supply_defs = parse_relics_gd(repo_dir)
    factions, lore_by_art = parse_lore_gd(repo_dir)

    inline = (mode == "artifact")
    sprite_prefix = "../assets/sprites/"
    journal_prefix = "../assets/journal/"
    concept_prefix = "./concept_art/"

    def concept_src(p: Path) -> str:
        if inline:
            return encode_jpeg_data_uri(p, max_width=720, quality=75)
        assert p.exists(), f"Missing concept art: {p}"
        return concept_prefix + p.name

    def sprite_src(p: Path) -> str:
        if inline:
            return encode_png_data_uri(p)
        assert p.exists(), f"Missing sprite: {p}"
        return sprite_prefix + p.name

    def journal_src(p: Path) -> str:
        if inline:
            return encode_png_data_uri(p)
        assert p.exists(), f"Missing journal art: {p}"
        return journal_prefix + p.name

    # 1a. Concept Art (docs/concept_art/ only — never scans raw artifact_dir copies for concept_*/prop_*)
    concept_dir = repo_dir / "docs" / "concept_art"
    all_concept_files = sorted(
        f for f in concept_dir.iterdir()
        if f.is_file()
        and f.suffix.lower() in IMAGE_EXTS
        and not f.name.startswith("anime_")
        and not f.name.startswith("outro_")
    )
    boss_concept_order = list(BOSS_CREATURE_CONCEPT_META.keys())
    core_concept_order = list(CONCEPT_ART_META.keys())

    boss_concept_files = [f for f in all_concept_files if f.name in BOSS_CREATURE_CONCEPT_META]
    boss_concept_files.sort(key=lambda p: (boss_concept_order.index(p.name), p.name))

    core_concept_files = [f for f in all_concept_files if f.name not in BOSS_CREATURE_CONCEPT_META]
    core_concept_files.sort(key=lambda p: (core_concept_order.index(p.name) if p.name in core_concept_order else 999, p.name))

    boss_concepts: list[dict[str, Any]] = []
    for f in boss_concept_files:
        meta = BOSS_CREATURE_CONCEPT_META[f.name]
        boss_concepts.append({
            "id": f"boss_concept:{f.name}",
            "filename": f.name,
            "src": concept_src(f),
            "title": meta["title"],
            "tag": meta["tag"],
            "accent": meta["accent"],
            "desc": meta["desc"],
            "size": get_image_size(f),
            "kb": round(f.stat().st_size / 1024),
            "exists": True,
        })

    concepts: list[dict[str, Any]] = []
    for f in core_concept_files:
        meta = CONCEPT_ART_META.get(f.name, {})
        concepts.append({
            "id": f"concept:{f.name}",
            "filename": f.name,
            "src": concept_src(f),
            "title": meta.get("title", pretty_name(f.name)),
            "tag": meta.get("tag", "CONCEPT ART"),
            "accent": meta.get("accent", "#a675f5"),
            "desc": meta.get("desc", "Studio concept illustration."),
            "size": get_image_size(f),
            "kb": round(f.stat().st_size / 1024),
            "exists": True,
        })

    # 1b. Anime Intro Keyframes (prefer repo docs/concept_art/, fallback to artifact_dir in artifact mode; ignore raw anime_outro_*)
    repo_anime: dict[str, Path] = {}
    art_anime: dict[str, Path] = {}
    if concept_dir.exists():
        for p in sorted(concept_dir.iterdir()):
            if (
                p.is_file()
                and p.suffix.lower() in IMAGE_EXTS
                and p.name.startswith("anime_")
                and not p.name.startswith("anime_outro_")
            ):
                repo_anime[p.name] = p
    if mode == "artifact" and artifact_dir and artifact_dir.exists():
        for p in sorted(artifact_dir.iterdir()):
            if (
                p.is_file()
                and p.suffix.lower() in IMAGE_EXTS
                and p.name.startswith("anime_")
                and not p.name.startswith("anime_outro_")
            ):
                art_anime[p.name] = p

    all_found_anime: dict[str, Path] = {**art_anime, **repo_anime}

    anime_frames: list[dict[str, Any]] = []
    used_anime_files: set[str] = set()
    for slot in ANIME_SLOT_META:
        prefixes: tuple[str, ...] = slot["prefixes"]
        repo_matches = [p for name, p in sorted(repo_anime.items()) if any(name.startswith(px) for px in prefixes)]
        art_matches = [p for name, p in sorted(art_anime.items()) if any(name.startswith(px) for px in prefixes)]
        chosen = repo_matches[-1] if repo_matches else (art_matches[-1] if art_matches else None)
        # Mark all aliases for this slot as used so artifact timestamped copies never duplicate repo frames
        for p in repo_matches + art_matches:
            used_anime_files.add(p.name)

        if chosen is not None:
            anime_frames.append({
                "id": f"anime:{slot['id']}",
                "filename": chosen.name,
                "src": concept_src(chosen),
                "title": slot["title"],
                "tag": slot["act"],
                "accent": slot["accent"],
                "desc": slot["desc"],
                "size": get_image_size(chosen),
                "kb": round(chosen.stat().st_size / 1024),
                "exists": True,
            })
        else:
            # Clean auto-hook placeholder when not yet present
            anime_frames.append({
                "id": f"anime:{slot['id']}",
                "filename": f"{prefixes[0]}*.jpg / .png",
                "src": "",
                "title": slot["title"],
                "tag": slot["act"],
                "accent": slot["accent"],
                "desc": slot["desc"],
                "size": "Hook Ready",
                "kb": 0,
                "exists": False,
            })

    # Any extra anime_* files beyond the known 6 slots (excluding raw anime_outro_*)
    for name, p in sorted(all_found_anime.items()):
        if name not in used_anime_files:
            anime_frames.append({
                "id": f"anime:{p.stem}",
                "filename": name,
                "src": concept_src(p),
                "title": pretty_name(name),
                "tag": "ANIME KEYFRAME",
                "accent": "#a675f5",
                "desc": "Auto-discovered anime cutscene keyframe.",
                "size": get_image_size(p),
                "kb": round(p.stat().st_size / 1024),
                "exists": True,
            })

    # 1c. Anime Outro Cutscene Keyframes (3 / 3 Active — sourced cleanly from docs/concept_art/outro_*.jpg)
    repo_outro: dict[str, Path] = {}
    if concept_dir.exists():
        for p in sorted(concept_dir.iterdir()):
            if p.is_file() and p.suffix.lower() in IMAGE_EXTS and p.name.startswith("outro_"):
                repo_outro[p.name] = p

    outro_frames: list[dict[str, Any]] = []
    for slot in ANIME_OUTRO_SLOT_META:
        prefixes = slot["prefixes"]
        repo_matches = [p for name, p in sorted(repo_outro.items()) if any(name.startswith(px) for px in prefixes)]
        chosen = repo_matches[-1] if repo_matches else None
        if chosen is not None:
            outro_frames.append({
                "id": f"outro:{slot['id']}",
                "filename": chosen.name,
                "src": concept_src(chosen),
                "title": slot["title"],
                "tag": slot["act"],
                "accent": slot["accent"],
                "desc": slot["desc"],
                "size": get_image_size(chosen),
                "kb": round(chosen.stat().st_size / 1024),
                "exists": True,
            })
        else:
            outro_frames.append({
                "id": f"outro:{slot['id']}",
                "filename": f"{prefixes[0]}*.jpg",
                "src": "",
                "title": slot["title"],
                "tag": slot["act"],
                "accent": slot["accent"],
                "desc": slot["desc"],
                "size": "Hook Ready",
                "kb": 0,
                "exists": False,
            })

    # 2. Sprites (assets/sprites/*.png)
    sprites_dir = repo_dir / "assets" / "sprites"
    all_sprites = sorted(f for f in sprites_dir.iterdir() if f.is_file() and f.suffix.lower() == ".png")

    boss_order = list(BOSS_SPRITE_META.keys())
    slime_order = list(SLIME_SPRITE_META.keys())
    goblin_order = list(GOBLIN_SPRITE_META.keys())
    world_order = list(WORLD_SPRITE_META.keys())

    bosses: list[dict[str, Any]] = []
    slimes: list[dict[str, Any]] = []
    goblins: list[dict[str, Any]] = []
    world_sprites: list[dict[str, Any]] = []
    relics: list[dict[str, Any]] = []
    supplies: list[dict[str, Any]] = []

    for f in all_sprites:
        name = f.name
        size = get_image_size(f)
        src = sprite_src(f)
        if name in BOSS_SPRITE_META or name.startswith(("boss_", "enemy_", "echo_")):
            m = BOSS_SPRITE_META.get(name, {})
            bosses.append({
                "id": f"sprite:{name}",
                "filename": name,
                "src": src,
                "name": m.get("name", pretty_name(name)),
                "variant": m.get("variant", "Boss / Crucible Sprite"),
                "color": m.get("color", "#c78cff"),
                "stats": m.get("stats", "Boss Expansion Sprite"),
                "ability": m.get("ability", "v2.0 Boss Expansion pixel-art sprite."),
                "size": size,
            })
        elif name.startswith("slime_"):
            m = SLIME_SPRITE_META.get(name, {})
            slimes.append({
                "id": f"sprite:{name}",
                "filename": name,
                "src": src,
                "name": m.get("name", pretty_name(name)),
                "variant": m.get("variant", "Slime Variant"),
                "color": m.get("color", "#3ec464"),
                "stats": m.get("stats", "Slime Sprite"),
                "ability": m.get("ability", "Dungeon slime sprite."),
                "size": size,
            })
        elif name.startswith("goblin_"):
            m = GOBLIN_SPRITE_META.get(name, {})
            goblins.append({
                "id": f"sprite:{name}",
                "filename": name,
                "src": src,
                "name": m.get("name", pretty_name(name)),
                "variant": m.get("variant", "Goblin Archetype"),
                "color": m.get("color", "#f5c542"),
                "stats": m.get("stats", "Goblin Sprite"),
                "ability": m.get("ability", "Dungeon goblin sprite."),
                "size": size,
            })
        elif name.startswith("relic_"):
            rid = Path(name).stem[len("relic_"):]
            d = relic_defs.get(rid, {})
            rarity = d.get("rarity", "Standard")
            is_leg = bool(d.get("legendary", False))
            is_cons = bool(d.get("consumable", False))
            group = "legendary" if is_leg else ("instant" if is_cons else "standard")
            relic_name = "Aegis Greatshield" if name == "relic_aegis_buckler.png" else d.get("name", pretty_name(name, "relic_"))
            relics.append({
                "id": f"relic:{name}",
                "filename": name,
                "src": src,
                "name": relic_name,
                "rarity": rarity,
                "group": group,
                "cost": d.get("cost", 30),
                "active": bool(d.get("active", False)),
                "color": "#" + d.get("color", "a675f5"),
                "desc": d.get("desc", "Dungeon relic."),
                "up_desc": d.get("up_desc", ""),
                "size": size,
            })
        elif name.startswith("supply_"):
            sid = Path(name).stem[len("supply_"):]
            d = supply_defs.get(sid, {})
            supplies.append({
                "id": f"supply:{name}",
                "filename": name,
                "src": src,
                "name": d.get("name", pretty_name(name, "supply_")),
                "rarity": "Supply",
                "group": "supply",
                "cost": d.get("cost", 16),
                "active": False,
                "color": "#" + d.get("color", "7fd6ff"),
                "desc": d.get("desc", "Peddler shop supply."),
                "up_desc": "",
                "size": size,
            })
        else:
            disp, subg, role = WORLD_SPRITE_META.get(name, (pretty_name(name), "Misc Sprites", "Dungeon sprite asset"))
            world_sprites.append({
                "id": f"sprite:{name}",
                "filename": name,
                "src": src,
                "name": disp,
                "subgroup": subg,
                "role": role,
                "size": size,
            })

    bosses.sort(key=lambda x: (boss_order.index(x["filename"]) if x["filename"] in boss_order else 999, x["filename"]))
    slimes.sort(key=lambda x: (slime_order.index(x["filename"]) if x["filename"] in slime_order else 999, x["filename"]))
    goblins.sort(key=lambda x: (goblin_order.index(x["filename"]) if x["filename"] in goblin_order else 999, x["filename"]))
    world_sprites.sort(key=lambda x: (world_order.index(x["filename"]) if x["filename"] in world_order else 999, x["filename"]))
    rarity_rank = {"Legendary": 0, "Rare": 1, "Uncommon": 2, "Common": 3, "Instant": 4}
    relics.sort(key=lambda x: (rarity_rank.get(x["rarity"], 5), x["name"]))
    supplies.sort(key=lambda x: x["cost"])

    # 3. Journal Illustrations (assets/journal/art_*.png)
    journal_dir = repo_dir / "assets" / "journal"
    journal_files = sorted(f for f in journal_dir.iterdir() if f.is_file() and f.suffix.lower() == ".png")
    journal_items: list[dict[str, Any]] = []
    for f in journal_files:
        linked = lore_by_art.get(f.name, [])
        primary = linked[0] if linked else {}
        f_id = primary.get("faction", "ancient")
        f_meta = factions.get(f_id, {"label": "DUNGEON ARCHIVE", "color": "#a675f5"})
        journal_items.append({
            "id": f"journal:{f.name}",
            "filename": f.name,
            "src": journal_src(f),
            "title": primary.get("title", pretty_name(f.name, "art_")),
            "author": primary.get("author", "Field Journal Sketch"),
            "teaser": primary.get("teaser", "Parchment-and-ink worldbuilding illustration."),
            "faction": f_meta["label"],
            "color": f_meta["color"],
            "trace_count": len(linked),
            "all_titles": [t.get("title", "") for t in linked],
            "size": get_image_size(f),
        })

    return {
        "mode": mode,
        "boss_concepts": boss_concepts,
        "concepts": concepts,
        "anime_frames": anime_frames,
        "outro_frames": outro_frames,
        "bosses": bosses,
        "slimes": slimes,
        "goblins": goblins,
        "world_sprites": world_sprites,
        "relics": relics,
        "supplies": supplies,
        "journal": journal_items,
        "biomes": FLOOR_BIOMES,
        "extra_palettes": EXTRA_PALETTES,
        "counts": {
            "boss_concepts": len(boss_concepts),
            "concepts": len(concepts),
            "anime_live": sum(1 for a in anime_frames if a["exists"]),
            "anime_total": len(anime_frames),
            "outro_live": sum(1 for a in outro_frames if a["exists"]),
            "outro_total": len(outro_frames),
            "bosses": len(bosses),
            "slimes": len(slimes),
            "goblins": len(goblins),
            "world_sprites": len(world_sprites),
            "relics": len(relics),
            "supplies": len(supplies),
            "sprites_total": len(all_sprites),
            "journal": len(journal_items),
            "biomes": len(FLOOR_BIOMES),
        },
    }


def collect_audio_data(repo_dir: Path, mode: str) -> dict[str, Any]:
    """Auto-scans all OGG BGM and WAV SFX files in assets/audio/.
    - `repo` mode: relative `../assets/audio/<name>` paths (verified on disk)
    - `artifact` mode: inline universal MP3 (`data:audio/mpeg;base64,...`) via PyAV
    """
    audio_dir = repo_dir / "assets" / "audio"
    inline = (mode == "artifact")
    audio_prefix = "../assets/audio/"

    def audio_src(p: Path, kind: str) -> str:
        if inline:
            return encode_audio_mp3_data_uri(p, kind)
        assert p.exists(), f"Missing audio asset: {p}"
        return audio_prefix + p.name

    ogg_files = sorted(f for f in audio_dir.iterdir() if f.is_file() and f.suffix.lower() == ".ogg")
    wav_files = sorted(f for f in audio_dir.iterdir() if f.is_file() and f.suffix.lower() == ".wav")

    bgm_order = list(BGM_META.keys())
    ogg_files.sort(key=lambda p: (bgm_order.index(p.name) if p.name in bgm_order else 999, p.name))

    bgm_tracks: list[dict[str, Any]] = []
    for f in ogg_files:
        m = BGM_META.get(f.name, {})
        dur = get_audio_duration(f)
        bgm_tracks.append({
            "id": f"bgm:{f.name}",
            "kind": "bgm",
            "group": "bgm",
            "group_label": "BGM Soundtrack",
            "filename": f.name,
            "src": audio_src(f, "bgm"),
            "title": m.get("title", pretty_name(f.name, "bgm_")),
            "tag": m.get("tag", "OST • OGG LOOP"),
            "color": m.get("color", "#a675f5"),
            "desc": m.get("desc", "Background music track."),
            "duration": round(dur, 2),
            "duration_label": fmt_duration(dur),
            "kb": round(f.stat().st_size / 1024, 1),
            "default_loop": True,
        })

    # Map known SFX
    known_sfx: dict[str, tuple[str, str, str]] = {}
    group_info: dict[str, tuple[str, str]] = {}
    group_order: list[str] = []
    for gid, glabel, gicon, items in SFX_GROUPS:
        group_order.append(gid)
        group_info[gid] = (glabel, gicon)
        for idx, (fname, title, desc) in enumerate(items):
            known_sfx[fname] = (gid, title, desc)

    sfx_by_group: dict[str, list[dict[str, Any]]] = {gid: [] for gid in group_order}
    known_order_map: dict[str, int] = {}
    for gid, _, _, items in SFX_GROUPS:
        for idx, (fname, _, _) in enumerate(items):
            known_order_map[fname] = idx

    for f in wav_files:
        dur = get_audio_duration(f)
        if f.name in known_sfx:
            gid, title, desc = known_sfx[f.name]
        else:
            gid = infer_sfx_group(f.name)
            title = pretty_name(f.name, "sfx_")
            desc = "Auto-discovered sound effect."
        glabel, _ = group_info[gid]
        sfx_by_group[gid].append({
            "id": f"sfx:{f.name}",
            "kind": "sfx",
            "group": gid,
            "group_label": glabel,
            "filename": f.name,
            "src": audio_src(f, "sfx"),
            "title": title,
            "tag": glabel.upper(),
            "color": "#7fd6ff",
            "desc": desc,
            "duration": round(dur, 2),
            "duration_label": fmt_duration(dur),
            "kb": round(f.stat().st_size / 1024, 1),
            "default_loop": False,
        })

    for gid in group_order:
        sfx_by_group[gid].sort(key=lambda x: (known_order_map.get(x["filename"], 999), x["filename"]))

    sfx_groups_out = [
        {
            "id": gid,
            "label": group_info[gid][0],
            "icon": group_info[gid][1],
            "tracks": sfx_by_group[gid],
        }
        for gid in group_order
    ]

    return {
        "mode": mode,
        "bgm": bgm_tracks,
        "sfx_groups": sfx_groups_out,
        "counts": {
            "bgm": len(bgm_tracks),
            "sfx": len(wav_files),
            "total": len(bgm_tracks) + len(wav_files),
            "by_group": {g["label"]: len(g["tracks"]) for g in sfx_groups_out},
        },
    }


# ---------------------------------------------------------------------------
# HTML Generators
# ---------------------------------------------------------------------------

def render_art_board(data: dict[str, Any]) -> str:
    c = data["counts"]
    built_at = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    data_json = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")

    total_wired = c["boss_concepts"] + c["concepts"] + c["anime_live"] + c["outro_live"] + c["sprites_total"] + c["journal"]
    anime_badge = (
        f'{c["anime_live"]} Intro + {c["outro_live"]} Outro Keyframes'
        if c["anime_live"] > 0
        else f'{c["anime_total"]} Anime Hooks Ready'
    )

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Delvesweeper — Studio Art Direction Board</title>
  <link rel="icon" href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><rect width='32' height='32' rx='6' fill='%23191326'/><path d='M16 5l9 11-9 11-9-11z' fill='%23a675f5'/></svg>" />
  <script src="https://www.gstatic.com/antigravity/web/dev/tailwindcss.min.js"></script>
  {THEME_FALLBACK_SCRIPT}
  <style>
{SHARED_CSS}
  </style>
</head>
<body class="bg-[var(--background)] text-[var(--foreground)] antialiased min-h-screen">
  <div class="max-w-6xl mx-auto px-4 py-6 space-y-6">
    <!-- Header -->
    <header class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
      <div class="space-y-1.5">
        <div class="flex flex-wrap items-center gap-2">
          <span class="px-2.5 py-0.5 rounded-full text-xs font-semibold border border-[var(--border)] text-[var(--muted-foreground)]">DELVESWEEPER • ART DIRECTION WALL • v2.0.2</span>
          <span class="px-2.5 py-0.5 rounded-full text-xs font-semibold border border-[var(--warning)] text-[var(--warning)]">{c["boss_concepts"]} NEW BOSS &amp; v2.1 CONCEPTS</span>
          <span class="px-2.5 py-0.5 rounded-full text-xs font-semibold border border-[var(--primary)] text-[var(--primary)]">{html.escape(anime_badge)}</span>
          <span class="px-2.5 py-0.5 rounded-full text-xs font-semibold border border-[var(--success)] text-[var(--success)]">{total_wired} ASSETS WIRED</span>
        </div>
        <h1 class="text-2xl font-bold tracking-tight">Delvesweeper — Studio Art Board &amp; Asset Gallery</h1>
        <p class="text-sm text-[var(--muted-foreground)]">
          {c["boss_concepts"]} full-bleed Boss/M.E.G.A./v2.1 creature concept plates, 6 helmeted/Overlord anime intro keyframes + 3-shot anime victory outro, {c["bosses"]} Boss/Proto-M.E.G.A./Echo pixel sprites, Slimes, Goblins, tiles, all {c["relics"]} relics + {c["supplies"]} supplies, {c["journal"]} journal illustrations, and 12-floor biome palettes. Click any image to inspect full-size.
        </p>
      </div>
      <div class="flex flex-wrap items-center gap-2 shrink-0 text-xs">
        <div class="px-3 py-2 rounded-lg bg-[var(--background)] border border-[var(--border)] text-center">
          <div class="font-bold text-base text-[var(--primary)]" id="art-review-count">0</div>
          <div class="text-[var(--muted-foreground)]">Notes / Flags</div>
        </div>
        <div class="flex items-center gap-1 px-2 py-1.5 rounded-lg bg-[var(--background)] border border-[var(--border)]" title="Pixel sprite display scale">
          <span class="text-[var(--muted-foreground)] px-1">Zoom:</span>
          <button type="button" class="zoom-btn px-2 py-1 rounded text-xs font-semibold cursor-pointer border border-transparent" data-scale="2">2×</button>
          <button type="button" class="zoom-btn px-2 py-1 rounded text-xs font-semibold cursor-pointer border border-[var(--primary)] text-[var(--primary)]" data-scale="3">3×</button>
          <button type="button" class="zoom-btn px-2 py-1 rounded text-xs font-semibold cursor-pointer border border-transparent" data-scale="4">4×</button>
        </div>
        <button id="copy-art-notes-btn" type="button" class="px-3.5 py-2.5 rounded-lg bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold text-xs cursor-pointer shrink-0">
          📋 Copy Art Notes for Chat
        </button>
      </div>
    </header>
    {("""
    <!-- Studio Wall Cross-Links -->
    <div class="flex flex-wrap items-center gap-2 text-xs">
      <span class="text-[var(--muted-foreground)] font-semibold uppercase tracking-wider">Studio Boards:</span>
      <a href="./design_board.html" class="px-3 py-1 rounded-full border border-[var(--border)] bg-[var(--card)] hover:border-[var(--primary)] transition">📐 Design Board →</a>
      <span class="px-3 py-1 rounded-full border border-[var(--primary)] bg-[var(--card)] font-bold text-[var(--primary)]">🎨 Art Direction Board (Current)</span>
      <a href="./sound_board.html" class="px-3 py-1 rounded-full border border-[var(--border)] bg-[var(--card)] hover:border-[var(--primary)] transition">🎵 Sound Design Board (70 Tracks) →</a>
    </div>""" if data["mode"] == "repo" else "")}

    <!-- Copy Toast & Fallback Drawer -->
    <div id="art-copy-toast" class="hidden rounded-xl border border-[var(--success)] bg-[var(--card)] p-3.5 text-xs space-y-2" role="status" aria-live="polite">
      <div class="flex items-center justify-between gap-2">
        <span id="art-copy-msg" class="font-semibold text-[var(--success)]"></span>
        <button type="button" id="art-copy-close" class="px-2 py-0.5 rounded border border-[var(--border)] text-[var(--muted-foreground)] cursor-pointer">Dismiss</button>
      </div>
      <textarea id="art-copy-preview" readonly rows="4" class="hidden w-full rounded-lg bg-[var(--background)] border border-[var(--border)] p-2 font-mono text-[11px] text-[var(--foreground)]"></textarea>
    </div>

    <!-- Accessible Single-Row Tablist -->
    <div class="tab-list" role="tablist" focusgroup="tablist nomemory" aria-label="Art board sections">
      <button type="button" role="tab" id="tab-concepts" aria-selected="true" focusgroupstart
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="concepts">🎨 1. Concept Art &amp; Keyframes ({c["boss_concepts"] + c["concepts"] + c["anime_live"] + c["outro_live"]})</button>
      <button type="button" role="tab" id="tab-enemies" aria-selected="false"
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="enemies">👾 2. Bosses, Enemies &amp; Tiles ({c["bosses"] + c["slimes"] + c["goblins"] + c["world_sprites"]})</button>
      <button type="button" role="tab" id="tab-relics" aria-selected="false"
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="relics">🗡️ 3. Relics &amp; Supplies ({c["relics"] + c["supplies"]})</button>
      <button type="button" role="tab" id="tab-journal" aria-selected="false"
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="journal">📜 4. Field Journal ({c["journal"]})</button>
      <button type="button" role="tab" id="tab-biomes" aria-selected="false"
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="biomes">🌈 5. 12-Floor Biomes &amp; Palettes ({c["biomes"]})</button>
    </div>

    <!-- PANEL 1: CONCEPT ART & KEYFRAMES -->
    <section id="panel-concepts" role="tabpanel" aria-labelledby="tab-concepts">
      <div class="space-y-6">
        <!-- NEW: Bosses, M.E.G.A. & New Creatures — Full Concept Art -->
        <div class="bg-[var(--card)] border border-[var(--warning)]/70 rounded-xl p-5 space-y-4">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div>
              <span class="text-xs font-bold uppercase tracking-wider text-[var(--warning)]">FULL ILLUSTRATED CONCEPT PLATES • v2.0.2 BOSSES &amp; v2.1 PROPOSALS</span>
              <h2 class="text-lg font-bold mt-0.5">🐉 Bosses, M.E.G.A. &amp; New Creatures — Full Concept Art ({c["boss_concepts"]})</h2>
              <p class="text-sm text-[var(--muted-foreground)]">
                Full-bleed illustrated concept art (clearly separated from Tab 2's pixel sprites!) showing how Vaelkor, Kragmora &amp; Shardlings, M.E.G.A. &amp; Proto-M.E.G.A., Eclipse Marshal &amp; Vanguard Echoes, plus our v2.1 Flag Enemies, Marshal Rework &amp; Relic Archetypes are imagined in full detail.
              </p>
            </div>
            <span class="px-2.5 py-1 rounded-full text-xs font-semibold border border-[var(--success)] text-[var(--success)] shrink-0">NEW IN v2.0.2 / v2.1</span>
          </div>
          <div id="boss-concept-grid" class="grid grid-cols-1 md:grid-cols-2 gap-4"></div>
        </div>

        <!-- Anime Intro Keyframes -->
        <div class="bg-[var(--card)] border border-[var(--primary)]/50 rounded-xl p-5 space-y-4">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div>
              <span class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">ANIME INTRO CUTSCENE • HELMETED KNIGHT &amp; OVERLORD SOVEREIGN</span>
              <h2 class="text-lg font-bold mt-0.5">Anime Intro Keyframes (Act 1 – Act 4)</h2>
              <p class="text-sm text-[var(--muted-foreground)]">
                Auto-discovered by <code>tools/build_boards.py</code>. Click any keyframe for full-screen Lightbox inspection and leave shot-specific art direction notes below.
              </p>
            </div>
            <span class="px-2.5 py-1 rounded-full text-xs font-semibold border border-[var(--primary)] text-[var(--primary)] shrink-0">{c["anime_live"]} / {c["anime_total"]} Active</span>
          </div>
          <div id="anime-grid" class="grid grid-cols-1 md:grid-cols-2 gap-4"></div>
        </div>

        <!-- Anime Outro Cutscene Keyframes -->
        <div class="bg-[var(--card)] border border-[var(--warning)]/50 rounded-xl p-5 space-y-4">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div>
              <span class="text-xs font-bold uppercase tracking-wider text-[var(--warning)]">ANIME VICTORY OUTRO CUTSCENE • v2.0 FINALE SEQUENCE</span>
              <h2 class="text-lg font-bold mt-0.5">Anime Outro Cutscene Keyframes (Execution → Vanguard Freed → Dawn)</h2>
              <p class="text-sm text-[var(--muted-foreground)]">
                Climactic 3-shot cel-shaded victory sequence played after executing the Hollow Sovereign on Floor 12, scored by <code>bgm_ending.ogg</code>.
              </p>
            </div>
            <span class="px-2.5 py-1 rounded-full text-xs font-semibold border border-[var(--warning)] text-[var(--warning)] shrink-0">{c["outro_live"]} / {c["outro_total"]} Active</span>
          </div>
          <div id="outro-grid" class="grid grid-cols-1 md:grid-cols-3 gap-4"></div>
        </div>

        <!-- Core Concept Art & Storyboards -->
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div>
              <span class="text-xs font-bold uppercase tracking-wider text-[var(--muted-foreground)]">PRE-PRODUCTION &amp; VISUAL DEVELOPMENT</span>
              <h2 class="text-lg font-bold mt-0.5">Core Concept Art &amp; Storyboards ({c["concepts"]})</h2>
              <p class="text-sm text-[var(--muted-foreground)]">
                Foundational concept paintings defining the Ironclad Vanguard, Vaelkor, the Hollow Sovereign, Slime &amp; Goblin rosters, Dungeon Trace mood, and Boss Gameplay Mockups.
              </p>
            </div>
          </div>
          <div id="concept-grid" class="grid grid-cols-1 md:grid-cols-2 gap-4"></div>
        </div>

        <div id="section-note-concepts"></div>
      </div>
    </section>

    <!-- PANEL 2: BOSSES, ENEMIES & TILES SHOWCASE -->
    <section id="panel-enemies" role="tabpanel" aria-labelledby="tab-enemies" hidden="until-found">
      <div class="space-y-6">
        <div class="bg-[var(--card)] border border-[var(--primary)]/60 rounded-xl p-5 space-y-4">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div>
              <span class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">v2.0.2 BOSS EXPANSION • {c["bosses"]} PIXEL-ART SPRITES</span>
              <h2 class="text-lg font-bold mt-0.5">👑 Bosses, M.E.G.A. &amp; Vanguard Echoes ({c["bosses"]})</h2>
              <p class="text-sm text-[var(--muted-foreground)]">
                Floors 4, 8, 9–11 &amp; 12 Boss spritesheets: Vaelkor (64×64) &amp; Anchor Pylons, Kragmora (48×48) &amp; Shardlings, Hollow Sovereign (48×48), Eclipse Marshal, M.E.G.A. Automaton (48×48), Proto-M.E.G.A. Scout (36×36, NEW v2.0.2!), Corrupted Vanguard Echoes (Bren, Mira, Veyra), and the Cleared-Tile Tactical Flag!
              </p>
            </div>
            <span class="px-2.5 py-1 rounded-full text-xs font-semibold border border-[var(--success)] text-[var(--success)] shrink-0">UPDATED IN v2.0.2</span>
          </div>
          <div id="boss-sprite-grid" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4"></div>
        </div>

        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div>
              <span class="text-xs font-bold uppercase tracking-wider text-[var(--success)]">6 VARIANTS • {c["slimes"]} SPRITE STATES</span>
              <h2 class="text-lg font-bold mt-0.5">Slime Roster Spritesheet</h2>
              <p class="text-sm text-[var(--muted-foreground)]">
                Rendered with crisp <code>image-rendering: pixelated</code>. Includes Emerald sleep/awake/angry states, Frost, Venom, Cinder, Armored &amp; Cracked Bone, and Gilded Mimic.
              </p>
            </div>
          </div>
          <div id="slime-sprite-grid" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4"></div>
        </div>

        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div>
            <span class="text-xs font-bold uppercase tracking-wider text-[var(--warning)]">5 ARCHETYPES • PACKS, SYMBIOSIS &amp; SPECIALISTS</span>
            <h2 class="text-lg font-bold mt-0.5">Goblin Tribe Spritesheet ({c["goblins"]})</h2>
            <p class="text-sm text-[var(--muted-foreground)]">
              Exiled Goblin, Pack Raider, Slime-Tamer, Burrow Slink, and Gilded Herald — crisp 32×32 pixel silhouettes designed for instant readability at 16×14 board scale.
            </p>
          </div>
          <div id="goblin-sprite-grid" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4"></div>
        </div>

        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div>
            <span class="text-xs font-bold uppercase tracking-wider text-[var(--muted-foreground)]">BOARD READABILITY KIT • {c["world_sprites"]} SPRITES</span>
            <h2 class="text-lg font-bold mt-0.5">Hazards, Overlays, Flagstones, Lore Traces &amp; HUD Icons</h2>
            <p class="text-sm text-[var(--muted-foreground)]">
              Mines, Alarm Traps, Gilded Vaults, Flags, Permafrost &amp; Spore overlays, 8 stone/floor tile variants, 4 faction trace tokens, and HUD icons.
            </p>
          </div>
          <div id="world-sprite-sections" class="space-y-5"></div>
        </div>

        <div id="section-note-enemies"></div>
      </div>
    </section>

    <!-- PANEL 3: ITEMS & RELICS GALLERY -->
    <section id="panel-relics" role="tabpanel" aria-labelledby="tab-relics" hidden="until-found">
      <div class="space-y-5">
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div class="flex flex-col md:flex-row md:items-center md:justify-between gap-3">
            <div>
              <span class="text-xs font-bold uppercase tracking-wider text-[var(--warning)]">{c["relics"]} RELICS + {c["supplies"]} SUPPLIES</span>
              <h2 class="text-lg font-bold mt-0.5">Items, Relics &amp; Shop Supplies Gallery</h2>
              <p class="text-sm text-[var(--muted-foreground)]">
                All 22 Standard Relics, 3 Black Market Legendaries, 2 Instant Reward Fallbacks, and 6 Peddler Shop Supplies with Masterwork +1 Anvil upgrade previews.
              </p>
            </div>
            <input id="relic-search" type="search" placeholder="Filter relics or supplies..."
                   class="px-3 py-2 rounded-lg text-xs bg-[var(--background)] border border-[var(--border)] text-[var(--foreground)] w-full md:w-60" />
          </div>
          <div class="flex flex-wrap gap-2 text-xs" id="relic-filters">
            <button type="button" class="relic-filter px-3 py-1.5 rounded-full border border-[var(--primary)] text-[var(--primary)] font-semibold cursor-pointer" data-filter="all">All ({c["relics"] + c["supplies"]})</button>
            <button type="button" class="relic-filter px-3 py-1.5 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-filter="standard">Standard Relics (22)</button>
            <button type="button" class="relic-filter px-3 py-1.5 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-filter="legendary">★ Legendaries (3)</button>
            <button type="button" class="relic-filter px-3 py-1.5 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-filter="instant">Instant Rewards (2)</button>
            <button type="button" class="relic-filter px-3 py-1.5 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-filter="supply">Shop Supplies ({c["supplies"]})</button>
          </div>
          <div id="relic-grid" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4"></div>
        </div>

        <div id="section-note-relics"></div>
      </div>
    </section>

    <!-- PANEL 4: FIELD JOURNAL ILLUSTRATIONS -->
    <section id="panel-journal" role="tabpanel" aria-labelledby="tab-journal" hidden="until-found">
      <div class="space-y-5">
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div>
            <span class="text-xs font-bold uppercase tracking-wider text-[var(--warning)]">PARCHMENT &amp; INK CODEX • {c["journal"]} ILLUSTRATIONS</span>
            <h2 class="text-lg font-bold mt-0.5">Field Journal Illustrations (160×104 Pixel Inkwork)</h2>
            <p class="text-sm text-[var(--muted-foreground)]">
              Illustrated ink sketches displayed inside the <code>[J]</code> Field Journal across all 4 lore factions (Ironclad Company, Search Party, Long-Lost Delvers, Hollow Sovereign Victims).
            </p>
          </div>
          <div id="journal-grid" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4"></div>
        </div>

        <div id="section-note-journal"></div>
      </div>
    </section>

    <!-- PANEL 5: 12-FLOOR BIOME PALETTES -->
    <section id="panel-biomes" role="tabpanel" aria-labelledby="tab-biomes" hidden="until-found">
      <div class="space-y-5">
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div>
            <span class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">SWIRL SHADER &amp; ATMOSPHERIC PROGRESSION • 3 WINGS + 3 BOSS ARENAS</span>
            <h2 class="text-lg font-bold mt-0.5">12-Floor Biome Palettes &amp; Visual Direction</h2>
            <p class="text-sm text-[var(--muted-foreground)]">
              Exact 3-stop shader palettes from <code>scripts/main.gd</code> (Primary Swirl, Secondary Glow, Deep Void) across all 12 campaign floors. Click any color chip to copy its <code>#HEX</code> code!
            </p>
          </div>
          <div id="biome-grid" class="grid grid-cols-1 md:grid-cols-2 gap-4"></div>
        </div>

        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
          <div>
            <span class="text-xs font-bold uppercase tracking-wider text-[var(--muted-foreground)]">CAMP &amp; INTERFACE SYSTEM</span>
            <h2 class="text-lg font-bold mt-0.5">Shop Hearth &amp; Core UI Semantic Swatches</h2>
          </div>
          <div id="extra-palette-grid" class="grid grid-cols-1 md:grid-cols-2 gap-4"></div>
        </div>

        <div id="section-note-biomes"></div>
      </div>
    </section>

    <footer class="text-center text-xs text-[var(--muted-foreground)] py-3 border-t border-[var(--border)]">
      Delvesweeper Studio Art Board • Auto-generated by <code>tools/build_boards.py</code> ({built_at}) • Notes persist locally in browser storage
    </footer>
  </div>

  <!-- Native Modal Lightbox Dialog -->
  <dialog id="art-lightbox" closedby="any" aria-labelledby="lb-title" class="w-full overflow-hidden shadow-2xl">
    <div class="flex flex-col max-h-[90vh]">
      <div class="flex items-center justify-between gap-3 px-5 py-3.5 border-b border-[var(--border)] bg-[var(--card)]">
        <div class="min-w-0">
          <div id="lb-tag" class="text-[11px] font-bold uppercase tracking-wider text-[var(--primary)]"></div>
          <h1 id="lb-title" class="text-base font-bold truncate">Asset Preview</h1>
        </div>
        <form method="dialog">
          <button type="submit" autofocus class="px-3 py-1.5 rounded-lg text-xs font-semibold border border-[var(--border)] bg-[var(--background)] hover:border-[var(--primary)] cursor-pointer">✕ Close (Esc)</button>
        </form>
      </div>
      <div id="lb-stage" class="p-6 flex items-center justify-center bg-[var(--background)] overflow-auto min-h-[280px]">
        <img id="lb-img" src="" alt="" class="max-h-[62vh] max-w-full rounded-lg border border-[var(--border)]" />
      </div>
      <div class="px-5 py-3.5 border-t border-[var(--border)] bg-[var(--card)] flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2 text-xs">
        <p id="lb-desc" class="text-[var(--muted-foreground)]"></p>
        <code id="lb-meta" class="px-2 py-1 rounded bg-[var(--background)] border border-[var(--border)] shrink-0"></code>
      </div>
    </div>
  </dialog>

  <script>
    const ART_DATA = {data_json};
    const STORAGE_KEY = 'delvesweeper_art_board_v1';

    let state = {{ ratings: {{}}, notes: {{}}, sectionNotes: {{}} }};
    try {{
      const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || 'null');
      if (saved && typeof saved === 'object') {{
        state.ratings = saved.ratings || {{}};
        state.notes = saved.notes || {{}};
        state.sectionNotes = saved.sectionNotes || {{}};
      }}
    }} catch (e) {{}}

    function saveState() {{
      try {{ localStorage.setItem(STORAGE_KEY, JSON.stringify(state)); }} catch (e) {{}}
      updateReviewCounter();
    }}

    function esc(s) {{
      return String(s ?? '').replace(/[&<>"']/g, c => ({{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}}[c]));
    }}

    function updateReviewCounter() {{
      const rCount = Object.values(state.ratings).filter(Boolean).length;
      const nCount = Object.values(state.notes).filter(v => v && v.trim()).length;
      const sCount = Object.values(state.sectionNotes).filter(v => v && v.trim()).length;
      document.getElementById('art-review-count').textContent = String(rCount + nCount + sCount);
    }}

    // Accessible Tabs with keyboard navigation + hidden="until-found" find-in-page sync
    const tabBtns = Array.from(document.querySelectorAll('[role="tab"]'));
    const tabPanels = Array.from(document.querySelectorAll('[role="tabpanel"]'));

    function activateTab(tabId, focusTab = false) {{
      tabBtns.forEach(btn => {{
        const active = btn.dataset.tab === tabId;
        btn.setAttribute('aria-selected', active ? 'true' : 'false');
        btn.toggleAttribute('focusgroupstart', active);
        if (active) {{
          btn.scrollIntoView({{ block: 'nearest', inline: 'nearest' }});
          if (focusTab) btn.focus();
        }}
      }});
      tabPanels.forEach(panel => {{
        const active = panel.id === 'panel-' + tabId;
        if (active) panel.removeAttribute('hidden');
        else panel.setAttribute('hidden', 'until-found');
      }});
    }}

    tabBtns.forEach((btn, idx) => {{
      btn.addEventListener('click', () => activateTab(btn.dataset.tab));
      btn.addEventListener('keydown', (e) => {{
        let next = null;
        if (e.key === 'ArrowRight') next = (idx + 1) % tabBtns.length;
        else if (e.key === 'ArrowLeft') next = (idx - 1 + tabBtns.length) % tabBtns.length;
        else if (e.key === 'Home') next = 0;
        else if (e.key === 'End') next = tabBtns.length - 1;
        if (next !== null) {{
          e.preventDefault();
          activateTab(tabBtns[next].dataset.tab, true);
        }}
      }});
    }});

    tabPanels.forEach(panel => {{
      panel.addEventListener('beforematch', () => {{
        activateTab(panel.id.replace('panel-', ''));
      }});
    }});

    // Lightbox Dialog + Safari closedBy fallback
    const lightbox = document.getElementById('art-lightbox');
    if (!('closedBy' in HTMLDialogElement.prototype)) {{
      lightbox.addEventListener('click', (event) => {{
        if (event.target !== lightbox) return;
        const rect = lightbox.getBoundingClientRect();
        const inside = rect.top <= event.clientY && event.clientY <= rect.bottom &&
                       rect.left <= event.clientX && event.clientX <= rect.right;
        if (!inside) lightbox.close();
      }});
    }}

    function openLightbox({{ src, title, tag, desc, meta, pixelated }}) {{
      if (!src) return;
      const img = document.getElementById('lb-img');
      const stage = document.getElementById('lb-stage');
      img.src = src;
      img.alt = title;
      img.className = pixelated
        ? 'pixel-art rounded-lg border border-[var(--border)] bg-[var(--card)] p-4'
        : 'max-h-[62vh] max-w-full rounded-lg border border-[var(--border)]';
      img.style.width = pixelated ? '220px' : '';
      img.style.height = pixelated ? 'auto' : '';
      stage.classList.toggle('sprite-stage', Boolean(pixelated));
      document.getElementById('lb-tag').textContent = tag || 'ASSET PREVIEW';
      document.getElementById('lb-title').textContent = title || '';
      document.getElementById('lb-desc').textContent = desc || '';
      document.getElementById('lb-meta').textContent = meta || '';
      lightbox.showModal();
    }}

    // Pixel Zoom Scale
    let pixelScale = 3;
    function applyPixelScale() {{
      document.querySelectorAll('[data-pixel-base]').forEach(img => {{
        const base = Number(img.dataset.pixelBase || 32);
        const px = Math.min(128, base * pixelScale);
        img.style.width = px + 'px';
        img.style.height = px + 'px';
      }});
      document.querySelectorAll('.zoom-btn').forEach(b => {{
        const active = Number(b.dataset.scale) === pixelScale;
        b.classList.toggle('border-[var(--primary)]', active);
        b.classList.toggle('text-[var(--primary)]', active);
        b.classList.toggle('border-transparent', !active);
      }});
    }}
    document.querySelectorAll('.zoom-btn').forEach(btn => {{
      btn.addEventListener('click', () => {{
        pixelScale = Number(btn.dataset.scale);
        applyPixelScale();
      }});
    }});

    // Feedback widget builder (reused on every card)
    function feedbackBarHtml(id, label) {{
      const curRate = state.ratings[id] || '';
      const curNote = state.notes[id] || '';
      return `
        <div class="pt-2.5 mt-auto border-t border-[var(--border)]/70 space-y-2" data-fb-id="${{esc(id)}}" data-fb-label="${{esc(label)}}">
          <div class="flex items-center gap-1.5 text-[11px]">
            <button type="button" class="rate-pill px-2 py-0.5 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer"
                    data-rating="keep" data-selected="${{curRate === 'keep'}}">✓ Keep</button>
            <button type="button" class="rate-pill px-2 py-0.5 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer"
                    data-rating="tweak" data-selected="${{curRate === 'tweak'}}">🔧 Tweak</button>
            <button type="button" class="rate-pill px-2 py-0.5 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer"
                    data-rating="redo" data-selected="${{curRate === 'redo'}}">🔁 Redo</button>
          </div>
          <input type="text" class="art-note-input w-full px-2.5 py-1.5 rounded-lg text-xs bg-[var(--card)] border border-[var(--border)] text-[var(--foreground)] placeholder:text-[var(--muted-foreground)]/70"
                 placeholder="Art note (silhouette, palette, detail...)" value="${{esc(curNote)}}" aria-label="Art note for ${{esc(label)}}" />
        </div>
      `;
    }}

    function wireFeedback(root) {{
      root.querySelectorAll('[data-fb-id]').forEach(box => {{
        const id = box.dataset.fbId;
        box.querySelectorAll('.rate-pill').forEach(pill => {{
          pill.addEventListener('click', () => {{
            const val = pill.dataset.rating;
            state.ratings[id] = (state.ratings[id] === val) ? '' : val;
            box.querySelectorAll('.rate-pill').forEach(p => {{
              p.dataset.selected = String(state.ratings[id] === p.dataset.rating);
            }});
            saveState();
          }});
        }});
        const input = box.querySelector('.art-note-input');
        input.addEventListener('input', () => {{
          state.notes[id] = input.value;
          saveState();
        }});
      }});
    }}

    function renderSectionNote(containerId, sectionKey, title) {{
      const el = document.getElementById(containerId);
      const val = state.sectionNotes[sectionKey] || '';
      el.innerHTML = `
        <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-4 space-y-2">
          <div class="flex items-center justify-between gap-2">
            <label for="sec-note-${{sectionKey}}" class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">💬 Overall Notes — ${{esc(title)}}</label>
            <span class="text-[11px] text-[var(--muted-foreground)]">Included in "Copy Art Notes for Chat"</span>
          </div>
          <textarea id="sec-note-${{sectionKey}}" rows="2"
                    class="w-full rounded-lg bg-[var(--background)] border border-[var(--border)] p-2.5 text-xs text-[var(--foreground)] placeholder:text-[var(--muted-foreground)]/70"
                    placeholder="Overall visual direction feedback for ${{esc(title)}}...">${{esc(val)}}</textarea>
        </div>
      `;
      el.querySelector('textarea').addEventListener('input', (e) => {{
        state.sectionNotes[sectionKey] = e.target.value;
        saveState();
      }});
    }}

    // 1. Render Anime Keyframes & Concept Art
    function renderConceptCard(item) {{
      const card = document.createElement('article');
      card.className = 'art-card rounded-xl overflow-hidden border border-[var(--border)] bg-[var(--background)] flex flex-col';
      const mediaHtml = item.exists
        ? `<button type="button" class="lb-trigger block w-full aspect-video overflow-hidden bg-black/40 cursor-zoom-in relative group">
             <img src="${{esc(item.src)}}" alt="${{esc(item.title)}}" class="w-full h-full object-cover transition duration-300 group-hover:scale-[1.03]" />
             <span class="absolute bottom-2 right-2 px-2 py-0.5 rounded bg-black/75 text-white text-[11px] font-mono opacity-85">${{esc(item.size)}} • ${{item.kb}} KB</span>
           </button>`
        : `<div class="w-full aspect-video bg-[var(--card)]/70 border-b border-dashed border-[var(--border)] flex flex-col items-center justify-center p-5 text-center space-y-2">
             <span class="px-2.5 py-1 rounded-full text-[11px] font-bold border border-[var(--primary)] text-[var(--primary)]">AUTO-HOOK READY</span>
             <p class="text-xs text-[var(--muted-foreground)] max-w-xs">Drop <code>${{esc(item.filename)}}</code> into <code>docs/concept_art/</code> and re-run <code>python3 tools/build_boards.py</code> to display automatically.</p>
           </div>`;
      card.innerHTML = `
        ${{mediaHtml}}
        <div class="p-4 flex flex-col flex-1 space-y-2">
          <div class="flex items-center justify-between gap-2 text-xs">
            <span class="font-bold uppercase tracking-wider" style="color:${{esc(item.accent)}}">${{esc(item.tag)}}</span>
            <code class="text-[11px] text-[var(--muted-foreground)] truncate max-w-[55%]">${{esc(item.filename)}}</code>
          </div>
          <h3 class="font-bold text-sm">${{esc(item.title)}}</h3>
          <p class="text-xs text-[var(--muted-foreground)] leading-relaxed">${{esc(item.desc)}}</p>
          ${{feedbackBarHtml(item.id, item.title + ' (' + item.filename + ')')}}
        </div>
      `;
      const trig = card.querySelector('.lb-trigger');
      if (trig) {{
        trig.addEventListener('click', () => openLightbox({{
          src: item.src, title: item.title, tag: item.tag,
          desc: item.desc, meta: `${{item.filename}} • ${{item.size}} • ${{item.kb}} KB`, pixelated: false
        }}));
      }}
      wireFeedback(card);
      return card;
    }}

    const bossConceptGrid = document.getElementById('boss-concept-grid');
    if (bossConceptGrid && Array.isArray(ART_DATA.boss_concepts)) {{
      ART_DATA.boss_concepts.forEach(item => bossConceptGrid.appendChild(renderConceptCard(item)));
    }}
    const animeGrid = document.getElementById('anime-grid');
    ART_DATA.anime_frames.forEach(item => animeGrid.appendChild(renderConceptCard(item)));
    const outroGrid = document.getElementById('outro-grid');
    if (outroGrid && Array.isArray(ART_DATA.outro_frames)) {{
      ART_DATA.outro_frames.forEach(item => outroGrid.appendChild(renderConceptCard(item)));
    }}
    const conceptGrid = document.getElementById('concept-grid');
    ART_DATA.concepts.forEach(item => conceptGrid.appendChild(renderConceptCard(item)));
    renderSectionNote('section-note-concepts', 'concepts', 'Boss Concept Art, Core Concepts, Intro & Outro Keyframes');

    // 2. Render Boss, Enemy & World Sprites
    function renderEnemyCard(item) {{
      const card = document.createElement('article');
      card.className = 'art-card rounded-xl border border-[var(--border)] bg-[var(--background)] p-4 flex flex-col space-y-3';
      card.style.borderTopColor = item.color;
      card.style.borderTopWidth = '3px';
      const isLarge = item.size && (item.size.startsWith('64') || item.size.startsWith('48'));
      const pxBase = item.size && item.size.startsWith('64') ? 42 : (item.size && item.size.startsWith('48') ? 36 : 32);
      card.innerHTML = `
        <div class="flex items-start gap-3.5">
          <button type="button" class="lb-trigger sprite-stage rounded-xl border border-[var(--border)] p-3 flex items-center justify-center shrink-0 cursor-zoom-in" style="min-width:${{isLarge ? 112 : 104}}px;min-height:${{isLarge ? 112 : 104}}px;">
            <img src="${{esc(item.src)}}" alt="${{esc(item.name)}}" data-pixel-base="${{pxBase}}" class="pixel-art" style="width:${{isLarge ? 104 : 96}}px;height:${{isLarge ? 104 : 96}}px;" />
          </button>
          <div class="min-w-0 space-y-1">
            <span class="inline-block text-[10px] font-bold uppercase tracking-wider px-2 py-0.5 rounded-full border" style="border-color:${{esc(item.color)}};color:${{esc(item.color)}}">${{esc(item.variant)}}</span>
            <h3 class="font-bold text-sm leading-tight">${{esc(item.name)}}</h3>
            <div class="text-[11px] font-mono text-[var(--muted-foreground)]">${{esc(item.filename)}} • ${{esc(item.size)}}</div>
            <div class="text-[11px] font-semibold text-[var(--foreground)]/90 pt-0.5">${{esc(item.stats)}}</div>
          </div>
        </div>
        <p class="text-xs text-[var(--muted-foreground)] leading-relaxed">${{esc(item.ability)}}</p>
        ${{feedbackBarHtml(item.id, item.name + ' (' + item.filename + ')')}}
      `;
      card.querySelector('.lb-trigger').addEventListener('click', () => openLightbox({{
        src: item.src, title: item.name, tag: item.variant,
        desc: item.ability, meta: `${{item.filename}} • ${{item.size}} • ${{item.stats}}`, pixelated: true
      }}));
      wireFeedback(card);
      return card;
    }}

    const bossGrid = document.getElementById('boss-sprite-grid');
    if (bossGrid && Array.isArray(ART_DATA.bosses)) {{
      ART_DATA.bosses.forEach(b => bossGrid.appendChild(renderEnemyCard(b)));
    }}
    const slimeGrid = document.getElementById('slime-sprite-grid');
    ART_DATA.slimes.forEach(s => slimeGrid.appendChild(renderEnemyCard(s)));
    const goblinGrid = document.getElementById('goblin-sprite-grid');
    ART_DATA.goblins.forEach(g => goblinGrid.appendChild(renderEnemyCard(g)));

    const worldWrap = document.getElementById('world-sprite-sections');
    const worldGroups = {{}};
    ART_DATA.world_sprites.forEach(sp => {{
      (worldGroups[sp.subgroup] = worldGroups[sp.subgroup] || []).push(sp);
    }});
    Object.entries(worldGroups).forEach(([subName, items]) => {{
      const block = document.createElement('div');
      block.className = 'space-y-2.5';
      block.innerHTML = `<h3 class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">${{esc(subName)}} (${{items.length}})</h3><div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3"></div>`;
      const grid = block.querySelector('div');
      items.forEach(sp => {{
        const base = sp.size.startsWith('24') ? 24 : 32;
        const card = document.createElement('article');
        card.className = 'art-card rounded-xl border border-[var(--border)] bg-[var(--background)] p-3 flex flex-col space-y-2';
        card.innerHTML = `
          <div class="flex items-center gap-3">
            <button type="button" class="lb-trigger sprite-stage rounded-lg border border-[var(--border)] p-2 flex items-center justify-center shrink-0 cursor-zoom-in" style="min-width:68px;min-height:68px;">
              <img src="${{esc(sp.src)}}" alt="${{esc(sp.name)}}" data-pixel-base="${{base}}" class="pixel-art" />
            </button>
            <div class="min-w-0">
              <h4 class="font-bold text-xs truncate">${{esc(sp.name)}}</h4>
              <code class="text-[10px] text-[var(--muted-foreground)] block truncate">${{esc(sp.filename)}}</code>
              <span class="text-[10px] text-[var(--muted-foreground)]">${{esc(sp.size)}}</span>
            </div>
          </div>
          <p class="text-[11px] text-[var(--muted-foreground)] leading-snug">${{esc(sp.role)}}</p>
          ${{feedbackBarHtml(sp.id, sp.name + ' (' + sp.filename + ')')}}
        `;
        card.querySelector('.lb-trigger').addEventListener('click', () => openLightbox({{
          src: sp.src, title: sp.name, tag: sp.subgroup,
          desc: sp.role, meta: `${{sp.filename}} • ${{sp.size}}`, pixelated: true
        }}));
        wireFeedback(card);
        grid.appendChild(card);
      }});
      worldWrap.appendChild(block);
    }});
    renderSectionNote('section-note-enemies', 'enemies', 'Enemy Spritesheets, Hazards & Tiles');

    // 3. Render Relics & Supplies Gallery with Filter + Search
    const allItems = [...ART_DATA.relics, ...ART_DATA.supplies];
    let activeRelicFilter = 'all';
    let relicQuery = '';

    function renderRelics() {{
      const grid = document.getElementById('relic-grid');
      grid.innerHTML = '';
      const q = relicQuery.trim().toLowerCase();
      const filtered = allItems.filter(it => {{
        if (activeRelicFilter !== 'all' && it.group !== activeRelicFilter) return false;
        if (q && !(it.name.toLowerCase().includes(q) || it.filename.toLowerCase().includes(q) || it.desc.toLowerCase().includes(q) || it.rarity.toLowerCase().includes(q))) return false;
        return true;
      }});
      if (!filtered.length) {{
        grid.innerHTML = '<div class="col-span-full text-center text-xs text-[var(--muted-foreground)] py-8">No items match your filter.</div>';
        return;
      }}
      filtered.forEach(it => {{
        const card = document.createElement('article');
        const isLeg = it.group === 'legendary';
        card.className = `art-card rounded-xl border ${{isLeg ? 'border-[var(--warning)]' : 'border-[var(--border)]'}} bg-[var(--background)] p-4 flex flex-col space-y-2.5`;
        card.innerHTML = `
          <div class="flex items-start gap-3">
            <button type="button" class="lb-trigger sprite-stage rounded-xl border border-[var(--border)] p-2.5 flex items-center justify-center shrink-0 cursor-zoom-in" style="min-width:84px;min-height:84px;border-color:${{esc(it.color)}}55;">
              <img src="${{esc(it.src)}}" alt="${{esc(it.name)}}" data-pixel-base="32" class="pixel-art" />
            </button>
            <div class="min-w-0 flex-1 space-y-1">
              <div class="flex flex-wrap items-center gap-1.5">
                <span class="px-2 py-0.5 rounded-full text-[10px] font-bold uppercase border" style="border-color:${{esc(it.color)}};color:${{esc(it.color)}}">${{esc(it.rarity)}}</span>
                ${{it.active ? '<span class="px-1.5 py-0.5 rounded text-[10px] font-bold bg-[var(--card)] border border-[var(--border)] text-[var(--primary)]">ACTIVE</span>' : ''}}
                ${{it.cost > 0 ? `<span class="text-[11px] font-bold text-[var(--warning)] ml-auto">${{it.cost}}g</span>` : ''}}
              </div>
              <h3 class="font-bold text-sm leading-tight">${{esc(it.name)}}</h3>
              <code class="text-[10px] text-[var(--muted-foreground)] block truncate">${{esc(it.filename)}} • ${{esc(it.size)}}</code>
            </div>
          </div>
          <p class="text-xs text-[var(--muted-foreground)] leading-relaxed">${{esc(it.desc)}}</p>
          ${{it.up_desc ? `<p class="text-[11px] text-[var(--warning)]/90 bg-[var(--card)] border border-[var(--border)] rounded-lg px-2.5 py-1.5">⚒️ ${{esc(it.up_desc)}}</p>` : ''}}
          ${{feedbackBarHtml(it.id, it.name + ' (' + it.filename + ')')}}
        `;
        card.querySelector('.lb-trigger').addEventListener('click', () => openLightbox({{
          src: it.src, title: it.name, tag: `${{it.rarity}} • ${{it.cost}}g`,
          desc: it.desc + (it.up_desc ? ' | Masterwork: ' + it.up_desc : ''),
          meta: `${{it.filename}} • ${{it.size}}`, pixelated: true
        }}));
        wireFeedback(card);
        grid.appendChild(card);
      }});
      applyPixelScale();
    }}

    document.querySelectorAll('.relic-filter').forEach(btn => {{
      btn.addEventListener('click', () => {{
        activeRelicFilter = btn.dataset.filter;
        document.querySelectorAll('.relic-filter').forEach(b => {{
          const active = b.dataset.filter === activeRelicFilter;
          b.classList.toggle('border-[var(--primary)]', active);
          b.classList.toggle('text-[var(--primary)]', active);
          b.classList.toggle('border-[var(--border)]', !active);
          b.classList.toggle('text-[var(--muted-foreground)]', !active);
        }});
        renderRelics();
      }});
    }});
    document.getElementById('relic-search').addEventListener('input', (e) => {{
      relicQuery = e.target.value;
      renderRelics();
    }});
    renderRelics();
    renderSectionNote('section-note-relics', 'relics', 'Items, Relics & Shop Supplies');

    // 4. Render Field Journal Illustrations
    const journalGrid = document.getElementById('journal-grid');
    ART_DATA.journal.forEach(item => {{
      const card = document.createElement('article');
      card.className = 'art-card rounded-xl overflow-hidden border border-[var(--border)] bg-[var(--background)] flex flex-col';
      card.innerHTML = `
        <button type="button" class="lb-trigger block w-full p-3 bg-[#1d1624] border-b border-[var(--border)] cursor-zoom-in group">
          <img src="${{esc(item.src)}}" alt="${{esc(item.title)}}" class="pixel-art w-full rounded border border-[#f5c542]/25 transition duration-200 group-hover:scale-[1.02]" style="aspect-ratio:160/104;object-fit:contain;" />
        </button>
        <div class="p-4 flex flex-col flex-1 space-y-2">
          <div class="flex items-center justify-between gap-2 text-[10px]">
            <span class="font-bold uppercase tracking-wider" style="color:${{esc(item.color)}}">${{esc(item.faction)}}</span>
            <code class="text-[var(--muted-foreground)]">${{esc(item.filename)}}</code>
          </div>
          <h3 class="font-bold text-sm leading-snug">${{esc(item.title)}}</h3>
          <div class="text-[11px] text-[var(--muted-foreground)]">${{esc(item.author)}} ${{item.trace_count > 1 ? `• Shared across ${{item.trace_count}} traces` : ''}}</div>
          <p class="text-xs italic text-[var(--muted-foreground)] leading-relaxed">"${{esc(item.teaser)}}"</p>
          ${{feedbackBarHtml(item.id, item.title + ' (' + item.filename + ')')}}
        </div>
      `;
      card.querySelector('.lb-trigger').addEventListener('click', () => openLightbox({{
        src: item.src, title: item.title, tag: `${{item.faction}} • FIELD JOURNAL`,
        desc: item.teaser + (item.all_titles.length > 1 ? ' | Used in: ' + item.all_titles.join(', ') : ''),
        meta: `${{item.filename}} • ${{item.size}}`, pixelated: true
      }}));
      wireFeedback(card);
      journalGrid.appendChild(card);
    }});
    renderSectionNote('section-note-journal', 'journal', 'Field Journal Illustrations');

    // 5. Render 8-Floor Biome Palettes
    const biomeGrid = document.getElementById('biome-grid');
    ART_DATA.biomes.forEach(b => {{
      const [c1, c2, c3] = b.palette;
      const card = document.createElement('article');
      card.className = 'art-card rounded-xl overflow-hidden border border-[var(--border)] bg-[var(--background)] flex flex-col';
      card.innerHTML = `
        <div class="h-24 relative p-4 flex items-end justify-between" style="background: radial-gradient(circle at 20% 30%, ${{c2}} 0%, ${{c1}} 52%, ${{c3}} 100%);">
          <div>
            <span class="px-2 py-0.5 rounded-full text-[10px] font-bold bg-black/55 text-white border border-white/15">FLOOR ${{b.floor}} • ${{esc(b.grid)}}</span>
            <h3 class="text-base font-bold text-white drop-shadow mt-1">${{esc(b.name)}}</h3>
          </div>
          <span class="w-4 h-4 rounded-full border-2 border-white/70 shrink-0" style="background:${{esc(b.accent)}}" title="Accent ${{esc(b.accent)}}"></span>
        </div>
        <div class="p-4 flex flex-col flex-1 space-y-3">
          <div class="grid grid-cols-4 gap-2 text-[10px]">
            ${{[
              ['Swirl Primary', c1],
              ['Swirl Glow', c2],
              ['Deep Void', c3],
              ['UI Accent', b.accent],
            ].map(([lbl, hex]) => `
              <button type="button" class="swatch-btn text-left rounded-lg border border-[var(--border)] overflow-hidden bg-[var(--card)] cursor-pointer hover:border-[var(--primary)]" data-hex="${{hex}}" title="Click to copy ${{hex}}">
                <div class="h-8 w-full" style="background:${{hex}}"></div>
                <div class="px-1.5 py-1">
                  <div class="font-mono font-bold text-[10px]">${{hex.toUpperCase()}}</div>
                  <div class="text-[9px] text-[var(--muted-foreground)] truncate">${{lbl}}</div>
                </div>
              </button>
            `).join('')}}
          </div>
          <p class="text-xs text-[var(--muted-foreground)] leading-relaxed">${{esc(b.mood)}}</p>
          <div class="flex flex-wrap gap-1.5 text-[11px]">
            <span class="px-2 py-0.5 rounded bg-[var(--card)] border border-[var(--border)]">👾 ${{esc(b.enemies)}}</span>
            <span class="px-2 py-0.5 rounded bg-[var(--card)] border border-[var(--border)]">🎵 ${{esc(b.ost)}}</span>
          </div>
          ${{feedbackBarHtml('biome:floor_' + b.floor, `Floor ${{b.floor}} — ${{b.name}}`)}}
        </div>
      `;
      wireFeedback(card);
      biomeGrid.appendChild(card);
    }});

    const extraGrid = document.getElementById('extra-palette-grid');
    ART_DATA.extra_palettes.forEach((p, idx) => {{
      const card = document.createElement('article');
      card.className = 'rounded-xl border border-[var(--border)] bg-[var(--background)] p-4 space-y-3';
      card.innerHTML = `
        <div>
          <h3 class="font-bold text-sm">${{esc(p.name)}}</h3>
          <p class="text-xs text-[var(--muted-foreground)]">${{esc(p.subtitle)}}</p>
        </div>
        <div class="flex flex-wrap gap-2">
          ${{p.palette.map(hex => `
            <button type="button" class="swatch-btn flex items-center gap-1.5 px-2 py-1 rounded-lg border border-[var(--border)] bg-[var(--card)] text-[11px] font-mono cursor-pointer hover:border-[var(--primary)]" data-hex="${{hex}}" title="Click to copy ${{hex}}">
              <span class="w-4 h-4 rounded border border-white/20" style="background:${{hex}}"></span>
              <span>${{hex.toUpperCase()}}</span>
            </button>
          `).join('')}}
        </div>
        <p class="text-xs text-[var(--muted-foreground)]">${{esc(p.mood)}}</p>
      `;
      extraGrid.appendChild(card);
    }});

    document.querySelectorAll('.swatch-btn').forEach(btn => {{
      btn.addEventListener('click', () => {{
        const hex = btn.dataset.hex;
        if (navigator.clipboard && navigator.clipboard.writeText) {{
          navigator.clipboard.writeText(hex).catch(() => {{}});
        }}
        showToast(`Copied color swatch ${{hex.toUpperCase()}} to clipboard!`, '');
      }});
    }});
    renderSectionNote('section-note-biomes', 'biomes', '12-Floor Biome Palettes & Visual Direction');

    // Copy Art Notes for Chat
    const toast = document.getElementById('art-copy-toast');
    const toastMsg = document.getElementById('art-copy-msg');
    const toastPreview = document.getElementById('art-copy-preview');
    document.getElementById('art-copy-close').addEventListener('click', () => toast.classList.add('hidden'));

    function showToast(msg, previewText) {{
      toastMsg.textContent = msg;
      if (previewText) {{
        toastPreview.value = previewText;
        toastPreview.classList.remove('hidden');
      }} else {{
        toastPreview.classList.add('hidden');
      }}
      toast.classList.remove('hidden');
    }}

    function buildArtSummary() {{
      const ratingBadge = {{ keep: '✓ KEEP', tweak: '🔧 TWEAK', redo: '🔁 REDO' }};
      const lines = ['### 🎨 Delvesweeper Art Direction Notes'];
      const allLabels = {{}};
      document.querySelectorAll('[data-fb-id]').forEach(el => {{
        allLabels[el.dataset.fbId] = el.dataset.fbLabel;
      }});
      const itemLines = [];
      const allIds = new Set([...Object.keys(state.ratings), ...Object.keys(state.notes)]);
      for (const id of allIds) {{
        const r = state.ratings[id] || '';
        const n = (state.notes[id] || '').trim();
        if (!r && !n) continue;
        const label = allLabels[id] || id;
        const tag = r ? `[${{ratingBadge[r]}}]` : '[NOTE]';
        itemLines.push(`- ${{tag}} **${{label}}**${{n ? ': ' + n : ''}}`);
      }}
      const secNames = {{
        concepts: 'Concept Art, Intro & Outro Keyframes',
        enemies: 'Bosses, Enemies, Hazards & Tiles',
        relics: 'Items, Relics & Supplies',
        journal: 'Field Journal Illustrations',
        biomes: '12-Floor Biome Palettes',
      }};
      const secLines = [];
      for (const [k, v] of Object.entries(state.sectionNotes)) {{
        if (v && v.trim()) secLines.push(`- **${{secNames[k] || k}}**: ${{v.trim()}}`);
      }}
      if (!itemLines.length && !secLines.length) {{
        return 'No art ratings or notes added yet — click ✓ Keep / 🔧 Tweak / 🔁 Redo or type a comment on any asset first!';
      }}
      if (itemLines.length) {{
        lines.push('', '**Per-Asset Feedback:**', ...itemLines);
      }}
      if (secLines.length) {{
        lines.push('', '**Section Direction Notes:**', ...secLines);
      }}
      return lines.join('\\n');
    }}

    document.getElementById('copy-art-notes-btn').addEventListener('click', () => {{
      const summary = buildArtSummary();
      showToast('Copy your formatted Art Notes from the box below:', summary);
      if (navigator.clipboard && navigator.clipboard.writeText) {{
        navigator.clipboard.writeText(summary).then(() => {{
          showToast('Copied Art Notes to clipboard — ready to paste into chat!', summary);
        }}).catch(() => {{}});
      }}
    }});

    applyPixelScale();
    updateReviewCounter();
  </script>
</body>
</html>
"""


def render_sound_board(data: dict[str, Any]) -> str:
    c = data["counts"]
    built_at = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    data_json = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")

    sfx_tab_buttons = "\n".join(
        f'''      <button type="button" role="tab" id="tab-{g["id"]}" aria-selected="false"
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="{g["id"]}">{g["icon"]} {html.escape(g["label"])} ({len(g["tracks"])})</button>'''
        for g in data["sfx_groups"]
    )

    sfx_panels = "\n".join(
        f'''    <section id="panel-{g["id"]}" role="tabpanel" aria-labelledby="tab-{g["id"]}" hidden="until-found">
      <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
        <div>
          <span class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">SFX CATEGORY • {len(g["tracks"])} WAV TRACKS</span>
          <h2 class="text-lg font-bold mt-0.5">{g["icon"]} {html.escape(g["label"])}</h2>
        </div>
        <div id="grid-{g["id"]}" class="grid grid-cols-1 md:grid-cols-2 gap-3.5"></div>
      </div>
    </section>'''
        for g in data["sfx_groups"]
    )

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Delvesweeper — Studio Sound Design Board</title>
  <link rel="icon" href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><rect width='32' height='32' rx='6' fill='%23191326'/><path d='M16 5l9 11-9 11-9-11z' fill='%23a675f5'/></svg>" />
  <script src="https://www.gstatic.com/antigravity/web/dev/tailwindcss.min.js"></script>
  {THEME_FALLBACK_SCRIPT}
  <style>
{SHARED_CSS}
  </style>
</head>
<body class="bg-[var(--background)] text-[var(--foreground)] antialiased min-h-screen">
  <div class="max-w-6xl mx-auto px-4 py-6 space-y-5">
    <!-- Header -->
    <header class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
      <div class="space-y-1.5">
        <div class="flex flex-wrap items-center gap-2">
          <span class="px-2.5 py-0.5 rounded-full text-xs font-semibold border border-[var(--border)] text-[var(--muted-foreground)]">DELVESWEEPER • SOUND DESIGN STUDIO</span>
          <span class="px-2.5 py-0.5 rounded-full text-xs font-semibold border border-[var(--primary)] text-[var(--primary)]">{c["bgm"]} BGM • {c["sfx"]} SFX</span>
          <span class="px-2.5 py-0.5 rounded-full text-xs font-semibold border border-[var(--success)] text-[var(--success)]">{c["total"]} PLAYABLE TRACKS</span>
        </div>
        <h1 class="text-2xl font-bold tracking-tight">Delvesweeper — Interactive Audio Review Board</h1>
        <p class="text-sm text-[var(--muted-foreground)]">
          Audition every Zelda-inspired BGM loop &amp; game SFX directly in browser via Web Audio API. Loop a Floor BGM while firing SFX on top to test the live mix, rate each track, and export notes straight to chat!
        </p>
      </div>
      <div class="flex flex-wrap items-center gap-2 shrink-0 text-xs">
        <div class="px-2.5 py-1.5 rounded-lg bg-[var(--background)] border border-[var(--border)] text-center">
          <div class="font-bold text-sm text-[var(--success)]" id="cnt-keep">0</div>
          <div class="text-[10px] text-[var(--muted-foreground)]">🔥 Keep</div>
        </div>
        <div class="px-2.5 py-1.5 rounded-lg bg-[var(--background)] border border-[var(--border)] text-center">
          <div class="font-bold text-sm text-[var(--warning)]" id="cnt-tweak">0</div>
          <div class="text-[10px] text-[var(--muted-foreground)]">🔧 Tweak</div>
        </div>
        <div class="px-2.5 py-1.5 rounded-lg bg-[var(--background)] border border-[var(--border)] text-center">
          <div class="font-bold text-sm text-[var(--error)]" id="cnt-redo">0</div>
          <div class="text-[10px] text-[var(--muted-foreground)]">🔁 Redo</div>
        </div>
        <button id="copy-sound-btn" type="button" class="px-3.5 py-2.5 rounded-lg bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold text-xs cursor-pointer shrink-0">
          📋 Copy Sound Feedback for Chat
        </button>
      </div>
    </header>
    {("""
    <!-- Studio Wall Cross-Links -->
    <div class="flex flex-wrap items-center gap-2 text-xs">
      <span class="text-[var(--muted-foreground)] font-semibold uppercase tracking-wider">Studio Boards:</span>
      <a href="./design_board.html" class="px-3 py-1 rounded-full border border-[var(--border)] bg-[var(--card)] hover:border-[var(--primary)] transition">📐 Design Board →</a>
      <a href="./art_board.html" class="px-3 py-1 rounded-full border border-[var(--border)] bg-[var(--card)] hover:border-[var(--primary)] transition">🎨 Art Direction Board →</a>
      <span class="px-3 py-1 rounded-full border border-[var(--primary)] bg-[var(--card)] font-bold text-[var(--primary)]">🎵 Sound Design Board (Current)</span>
    </div>""" if data["mode"] == "repo" else "")}

    <!-- Copy Toast & Fallback Preview -->
    <div id="sound-copy-toast" class="hidden rounded-xl border border-[var(--success)] bg-[var(--card)] p-3.5 text-xs space-y-2" role="status" aria-live="polite">
      <div class="flex items-center justify-between gap-2">
        <span id="sound-copy-msg" class="font-semibold text-[var(--success)]"></span>
        <button type="button" id="sound-copy-close" class="px-2 py-0.5 rounded border border-[var(--border)] text-[var(--muted-foreground)] cursor-pointer">Dismiss</button>
      </div>
      <textarea id="sound-copy-preview" readonly rows="5" class="hidden w-full rounded-lg bg-[var(--background)] border border-[var(--border)] p-2 font-mono text-[11px] text-[var(--foreground)]"></textarea>
    </div>

    <!-- Search & Rating Filter Bar -->
    <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-3.5 flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs">
      <div class="flex flex-wrap items-center gap-1.5" id="rating-filters">
        <button type="button" class="rfilter-btn px-2.5 py-1 rounded-full border border-[var(--primary)] text-[var(--primary)] font-semibold cursor-pointer" data-rfilter="all">All ({c["total"]})</button>
        <button type="button" class="rfilter-btn px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-rfilter="unrated">Unrated</button>
        <button type="button" class="rfilter-btn px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-rfilter="keep">🔥 Keep</button>
        <button type="button" class="rfilter-btn px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-rfilter="tweak">🔧 Tweak</button>
        <button type="button" class="rfilter-btn px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-rfilter="redo">🔁 Redo</button>
        <button type="button" class="rfilter-btn px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer" data-rfilter="commented">💬 Commented</button>
      </div>
      <input id="audio-search" type="search" placeholder="Search track name or filename..."
             class="px-3 py-1.5 rounded-lg bg-[var(--background)] border border-[var(--border)] text-[var(--foreground)] w-full sm:w-64" />
    </div>

    <!-- Accessible Single-Row Tablist -->
    <div class="tab-list" role="tablist" focusgroup="tablist nomemory" aria-label="Audio categories">
      <button type="button" role="tab" id="tab-bgm" aria-selected="true" focusgroupstart
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="bgm">🎵 BGM Soundtrack ({c["bgm"]})</button>
      <button type="button" role="tab" id="tab-all-sfx" aria-selected="false"
              class="tab-btn px-4 py-2 rounded-lg text-sm font-medium border border-[var(--border)] bg-[var(--card)] cursor-pointer"
              data-tab="all-sfx">🔊 All SFX Grouped ({c["sfx"]})</button>
{sfx_tab_buttons}
    </div>

    <!-- TAB: BGM SOUNDTRACK -->
    <section id="panel-bgm" role="tabpanel" aria-labelledby="tab-bgm">
      <div class="bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
          <div>
            <span class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">OST • {c["bgm"]} SEAMLESS BGM LOOPS</span>
            <h2 class="text-lg font-bold mt-0.5">🎵 Background Music Soundtrack</h2>
            <p class="text-sm text-[var(--muted-foreground)]">
              3 bespoke Boss OSTs (Vaelkor F4, Kragmora F8, Hollow Sovereign F12), emotional Game Ending Theme, 11 per-floor dungeon themes (Floors 1–11), Peddler's Shop waltz, peaceful Journal/Bestiary solo harp, and Intro Cutscene score. Loop is ON by default for BGM.
            </p>
          </div>
        </div>
        <div id="grid-bgm" class="grid grid-cols-1 md:grid-cols-2 gap-3.5"></div>
      </div>
    </section>

    <!-- TAB: ALL SFX GROUPED -->
    <section id="panel-all-sfx" role="tabpanel" aria-labelledby="tab-all-sfx" hidden="until-found">
      <div id="all-sfx-container" class="space-y-5"></div>
    </section>

    <!-- INDIVIDUAL SFX CATEGORY TABS -->
{sfx_panels}

    <footer class="text-center text-xs text-[var(--muted-foreground)] py-3 border-t border-[var(--border)]">
      Delvesweeper Sound Design Board • Auto-generated by <code>tools/build_boards.py</code> ({built_at}) • Ratings &amp; comments persist locally in browser storage
    </footer>

    <!-- Bottom Sticky Studio Transport & Master Mixer Bar -->
    <div id="transport-bar" class="sticky bottom-3 z-30 bg-[var(--card)]/95 backdrop-blur border border-[var(--primary)]/50 rounded-xl p-3.5 shadow-2xl space-y-2">
      <div id="player-error" role="alert" class="hidden px-3 py-2 rounded-lg border border-[var(--error)] bg-[var(--background)] text-[var(--error)] text-xs font-medium"></div>
      <div class="flex flex-col md:flex-row md:items-center justify-between gap-3">
        <div class="flex items-center gap-3 min-w-0 flex-1">
          <div id="transport-eq" class="w-9 h-9 rounded-lg bg-[var(--background)] border border-[var(--border)] flex items-end justify-center gap-0.5 pb-2 shrink-0" aria-hidden="true">
            <span class="eq-bar"></span><span class="eq-bar"></span><span class="eq-bar"></span>
          </div>
          <div class="min-w-0 flex-1">
            <div class="flex items-center gap-2 min-w-0">
              <span class="px-1.5 py-0.5 rounded bg-[var(--background)] border border-[var(--border)] text-[10px] font-bold uppercase tracking-wider text-[var(--primary)] shrink-0" id="now-kind">READY</span>
              <span class="text-xs font-bold truncate" id="now-status">Click ▶ Play on any BGM or SFX track above</span>
            </div>
            <div class="flex items-center gap-2 mt-1">
              <input id="transport-seek" type="range" min="0" max="100" value="0" step="0.05" disabled
                     aria-label="Playback position" class="w-full h-1.5 cursor-pointer" />
              <span id="now-time" class="text-[11px] font-mono text-[var(--muted-foreground)] shrink-0 w-24 text-right">0:00 / 0:00</span>
            </div>
          </div>
        </div>

        <div class="flex flex-wrap items-center gap-2.5 shrink-0 text-xs">
          <label class="flex items-center gap-2 px-2.5 py-1.5 rounded-lg bg-[var(--background)] border border-[var(--border)]">
            <button type="button" id="mute-btn" class="cursor-pointer font-semibold" title="Mute / Unmute">🔊</button>
            <input id="master-volume" type="range" min="0" max="100" value="80" aria-label="Master Volume" class="w-24 h-1.5 cursor-pointer" />
            <span id="vol-label" class="font-mono w-8 text-right text-[var(--muted-foreground)]">80%</span>
          </label>
          <button type="button" id="stop-all-btn" class="px-3 py-1.5 rounded-lg border border-[var(--error)] text-[var(--error)] font-semibold cursor-pointer hover:bg-[var(--error)]/10">
            ⏹ Stop All
          </button>
        </div>
      </div>
    </div>
  </div>

  <script>
    const AUDIO_DATA = {data_json};
    const STORAGE_KEY = 'delvesweeper_sound_board_v1';

    let state = {{ ratings: {{}}, comments: {{}}, volume: 0.80, muted: false }};
    try {{
      const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || 'null');
      if (saved && typeof saved === 'object') {{
        state.ratings = saved.ratings || {{}};
        state.comments = saved.comments || {{}};
        if (typeof saved.volume === 'number') state.volume = Math.max(0, Math.min(1, saved.volume));
        state.muted = Boolean(saved.muted);
      }}
    }} catch (e) {{}}

    function saveState() {{
      try {{ localStorage.setItem(STORAGE_KEY, JSON.stringify(state)); }} catch (e) {{}}
      updateCounts();
    }}

    function esc(s) {{
      return String(s ?? '').replace(/[&<>"']/g, c => ({{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}}[c]));
    }}

    function fmtClock(sec) {{
      if (!isFinite(sec) || sec <= 0) return '0:00';
      if (sec < 10) return sec.toFixed(2) + 's';
      const m = Math.floor(sec / 60);
      const s = Math.floor(sec % 60);
      return `${{m}}:${{String(s).padStart(2, '0')}}`;
    }}

    // Accessible Tabs + keyboard navigation + hidden="until-found" find-in-page sync
    const tabBtns = Array.from(document.querySelectorAll('[role="tab"]'));
    const tabPanels = Array.from(document.querySelectorAll('[role="tabpanel"]'));

    function activateTab(tabId, focusTab = false) {{
      tabBtns.forEach(btn => {{
        const active = btn.dataset.tab === tabId;
        btn.setAttribute('aria-selected', active ? 'true' : 'false');
        btn.toggleAttribute('focusgroupstart', active);
        if (active) {{
          btn.scrollIntoView({{ block: 'nearest', inline: 'nearest' }});
          if (focusTab) btn.focus();
        }}
      }});
      tabPanels.forEach(panel => {{
        const active = panel.id === 'panel-' + tabId;
        if (active) panel.removeAttribute('hidden');
        else panel.setAttribute('hidden', 'until-found');
      }});
    }}

    tabBtns.forEach((btn, idx) => {{
      btn.addEventListener('click', () => activateTab(btn.dataset.tab));
      btn.addEventListener('keydown', (e) => {{
        let next = null;
        if (e.key === 'ArrowRight') next = (idx + 1) % tabBtns.length;
        else if (e.key === 'ArrowLeft') next = (idx - 1 + tabBtns.length) % tabBtns.length;
        else if (e.key === 'Home') next = 0;
        else if (e.key === 'End') next = tabBtns.length - 1;
        if (next !== null) {{
          e.preventDefault();
          activateTab(tabBtns[next].dataset.tab, true);
        }}
      }});
    }});

    tabPanels.forEach(panel => {{
      panel.addEventListener('beforematch', () => activateTab(panel.id.replace('panel-', '')));
    }});

    // -----------------------------------------------------------------------
    // Rock-Solid Web Audio API Playback Engine (Primary) + <audio> Fallback
    // -----------------------------------------------------------------------
    const allTracks = [...AUDIO_DATA.bgm, ...AUDIO_DATA.sfx_groups.flatMap(g => g.tracks)];
    const trackMap = new Map();
    const loopMap = new Map();
    const bufferCache = new Map();   // id -> AudioBuffer
    const decodePending = new Map(); // id -> Promise<AudioBuffer>
    const playState = new Map();     // id -> {{ playing, loading, startedAt, pausedAt, duration, source, fallbackAudio, token }}
    let focusedTrackId = null;
    let audioCtx = null;
    let masterGain = null;
    let rafId = null;

    const volSlider = document.getElementById('master-volume');
    const volLabel = document.getElementById('vol-label');
    const muteBtn = document.getElementById('mute-btn');
    const transportSeek = document.getElementById('transport-seek');
    const nowKind = document.getElementById('now-kind');
    const nowStatus = document.getElementById('now-status');
    const nowTime = document.getElementById('now-time');
    const transportEq = document.getElementById('transport-eq');
    const playerErrorEl = document.getElementById('player-error');

    function showPlayerError(msg) {{
      if (!playerErrorEl) return;
      playerErrorEl.textContent = '⚠ Audio Error: ' + msg;
      playerErrorEl.classList.remove('hidden');
    }}

    function clearPlayerError() {{
      if (!playerErrorEl) return;
      playerErrorEl.textContent = '';
      playerErrorEl.classList.add('hidden');
    }}

    function ensureAudioCtx() {{
      if (audioCtx) return audioCtx;
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return null;
      audioCtx = new Ctx();
      masterGain = audioCtx.createGain();
      masterGain.gain.value = state.muted ? 0 : state.volume;
      masterGain.connect(audioCtx.destination);
      return audioCtx;
    }}

    function dataUriToArrayBuffer(dataUri) {{
      const commaIdx = dataUri.indexOf(',');
      if (commaIdx < 0) throw new Error('Malformed data URI');
      const b64 = dataUri.slice(commaIdx + 1);
      const binStr = atob(b64);
      const len = binStr.length;
      const bytes = new Uint8Array(len);
      for (let i = 0; i < len; i++) {{
        bytes[i] = binStr.charCodeAt(i);
      }}
      return bytes.buffer;
    }}

    function decodeAudioDataSafe(ctx, arrayBuf) {{
      return new Promise((resolve, reject) => {{
        const p = ctx.decodeAudioData(arrayBuf.slice(0), resolve, reject);
        if (p && typeof p.then === 'function') {{
          p.then(resolve, reject);
        }}
      }});
    }}

    async function decodeTrack(id) {{
      if (bufferCache.has(id)) return bufferCache.get(id);
      if (decodePending.has(id)) return decodePending.get(id);

      const t = trackMap.get(id);
      if (!t) throw new Error('Unknown track: ' + id);
      const ctx = ensureAudioCtx();
      if (!ctx) throw new Error('Web Audio API unavailable in this browser');

      const promise = (async () => {{
        let arrayBuf;
        if (t.src.startsWith('data:')) {{
          arrayBuf = dataUriToArrayBuffer(t.src);
        }} else {{
          const resp = await fetch(t.src);
          if (!resp.ok) throw new Error(`HTTP ${{resp.status}} loading ${{t.filename}}`);
          arrayBuf = await resp.arrayBuffer();
        }}
        const audioBuf = await decodeAudioDataSafe(ctx, arrayBuf);
        if (!audioBuf || !(audioBuf.duration > 0)) {{
          throw new Error(`Decoded empty buffer for ${{t.filename}}`);
        }}
        bufferCache.set(id, audioBuf);
        t.duration = audioBuf.duration;
        t.duration_label = fmtClock(audioBuf.duration);
        const st = playState.get(id);
        if (st) st.duration = audioBuf.duration;
        syncCardsFor(id);
        return audioBuf;
      }})();

      decodePending.set(id, promise);
      try {{
        return await promise;
      }} finally {{
        decodePending.delete(id);
      }}
    }}

    allTracks.forEach(t => {{
      trackMap.set(t.id, t);
      loopMap.set(t.id, Boolean(t.default_loop));
      playState.set(t.id, {{
        playing: false,
        loading: false,
        startedAt: 0,
        pausedAt: 0,
        duration: t.duration || 0,
        source: null,
        fallbackAudio: null,
        token: 0,
      }});
    }});

    function getTrackTime(id) {{
      const st = playState.get(id);
      if (!st) return 0;
      if (st.fallbackAudio) {{
        return st.fallbackAudio.currentTime || 0;
      }}
      if (st.playing && audioCtx) {{
        const elapsed = Math.max(0, audioCtx.currentTime - st.startedAt);
        if (st.duration > 0) {{
          return loopMap.get(id) ? (elapsed % st.duration) : Math.min(st.duration, elapsed);
        }}
        return elapsed;
      }}
      return st.pausedAt || 0;
    }}

    function getTrackDuration(id) {{
      const st = playState.get(id);
      const t = trackMap.get(id);
      if (st && st.fallbackAudio && isFinite(st.fallbackAudio.duration) && st.fallbackAudio.duration > 0) {{
        return st.fallbackAudio.duration;
      }}
      if (st && st.duration > 0) return st.duration;
      return (t && t.duration) || 0;
    }}

    function applyVolume() {{
      const eff = state.muted ? 0 : state.volume;
      if (masterGain && audioCtx) {{
        try {{ masterGain.gain.setValueAtTime(eff, audioCtx.currentTime); }} catch (e) {{ masterGain.gain.value = eff; }}
      }}
      playState.forEach(st => {{
        if (st.fallbackAudio) st.fallbackAudio.volume = eff;
      }});
      volSlider.value = String(Math.round(state.volume * 100));
      volLabel.textContent = state.muted ? 'MUTE' : `${{Math.round(state.volume * 100)}}%`;
      muteBtn.textContent = state.muted || state.volume === 0 ? '🔇' : (state.volume < 0.45 ? '🔉' : '🔊');
    }}

    function stopNodeOnly(st) {{
      if (st.source) {{
        const s = st.source;
        st.source = null;
        s.onended = null;
        try {{ s.stop(); }} catch (e) {{}}
        try {{ s.disconnect(); }} catch (e) {{}}
      }}
      if (st.fallbackAudio) {{
        const a = st.fallbackAudio;
        st.fallbackAudio = null;
        try {{ a.pause(); a.currentTime = 0; }} catch (e) {{}}
      }}
    }}

    function stopTrack(id) {{
      const st = playState.get(id);
      if (!st) return;
      st.token++;
      stopNodeOnly(st);
      st.playing = false;
      st.loading = false;
      st.pausedAt = 0;
      syncCardsFor(id);
      syncProgressFor(id);
      updateTransport();
    }}

    function pauseTrack(id) {{
      const st = playState.get(id);
      if (!st || !st.playing) return;
      st.pausedAt = getTrackTime(id);
      st.token++;
      stopNodeOnly(st);
      st.playing = false;
      st.loading = false;
      syncCardsFor(id);
      syncProgressFor(id);
      updateTransport();
    }}

    function startBufferPlayback(id, audioBuf, offsetSec) {{
      const ctx = ensureAudioCtx();
      const st = playState.get(id);
      const t = trackMap.get(id);
      if (!ctx || !st || !t) return;
      stopNodeOnly(st);
      const dur = audioBuf.duration;
      const offset = (dur > 0 && offsetSec > 0) ? (offsetSec % dur) : 0;
      const srcNode = ctx.createBufferSource();
      srcNode.buffer = audioBuf;
      srcNode.loop = Boolean(loopMap.get(id));
      srcNode.connect(masterGain);
      st.source = srcNode;
      st.duration = dur;
      st.playing = true;
      st.loading = false;
      st.startedAt = ctx.currentTime - offset;
      st.pausedAt = offset;
      focusedTrackId = id;

      srcNode.onended = () => {{
        if (st.source !== srcNode) return;
        st.source = null;
        st.playing = false;
        st.pausedAt = 0;
        syncCardsFor(id);
        syncProgressFor(id);
        updateTransport();
      }};

      srcNode.start(0, offset);
      syncCardsFor(id);
      syncProgressFor(id);
      updateTransport();
      ensureRafLoop();
    }}

    async function fallbackPlayHtmlAudio(id, t, st, myToken) {{
      const a = new Audio(t.src);
      a.loop = Boolean(loopMap.get(id));
      a.volume = state.muted ? 0 : state.volume;
      if (st.pausedAt > 0 && t.kind !== 'sfx') {{
        try {{ a.currentTime = st.pausedAt; }} catch (e) {{}}
      }}
      st.fallbackAudio = a;
      a.addEventListener('ended', () => {{
        if (st.fallbackAudio !== a) return;
        st.fallbackAudio = null;
        st.playing = false;
        st.pausedAt = 0;
        syncCardsFor(id);
        syncProgressFor(id);
        updateTransport();
      }});
      await a.play();
      if (st.token !== myToken) {{
        try {{ a.pause(); }} catch (e) {{}}
        return;
      }}
      st.playing = true;
      st.loading = false;
      if (isFinite(a.duration) && a.duration > 0) st.duration = a.duration;
      focusedTrackId = id;
      syncCardsFor(id);
      updateTransport();
      ensureRafLoop();
    }}

    function playOrPauseTrack(id) {{
      const t = trackMap.get(id);
      const st = playState.get(id);
      if (!t || !st) return;

      clearPlayerError();

      // Synchronously create & resume AudioContext inside user gesture handler!
      const ctx = ensureAudioCtx();
      if (ctx && ctx.state === 'suspended') {{
        ctx.resume().catch(() => {{}});
      }}

      if (st.playing && t.kind === 'bgm') {{
        pauseTrack(id);
        return;
      }}

      // BGM tracks are mutually exclusive so two loops never clash; SFX can overlap BGM to test live mix!
      if (t.kind === 'bgm') {{
        AUDIO_DATA.bgm.forEach(other => {{
          if (other.id !== id) stopTrack(other.id);
        }});
      }} else {{
        st.pausedAt = 0;
      }}

      const myToken = ++st.token;
      focusedTrackId = id;

      // Fast path: already decoded in memory -> zero-latency playback!
      if (bufferCache.has(id) && ctx) {{
        startBufferPlayback(id, bufferCache.get(id), st.pausedAt);
        return;
      }}

      st.loading = true;
      syncCardsFor(id);
      updateTransport();

      decodeTrack(id)
        .then(audioBuf => {{
          if (st.token !== myToken) return;
          startBufferPlayback(id, audioBuf, st.pausedAt);
        }})
        .catch(async (webAudioErr) => {{
          if (st.token !== myToken) return;
          try {{
            await fallbackPlayHtmlAudio(id, t, st, myToken);
          }} catch (fallbackErr) {{
            if (st.token !== myToken) return;
            st.playing = false;
            st.loading = false;
            syncCardsFor(id);
            updateTransport();
            const reason = (webAudioErr && webAudioErr.message) || (fallbackErr && fallbackErr.message) || 'Playback failed';
            showPlayerError(`Failed to play ${{t.filename}} — ${{reason}}`);
          }}
        }});
    }}

    function toggleLoopTrack(id) {{
      const next = !loopMap.get(id);
      loopMap.set(id, next);
      const st = playState.get(id);
      if (st) {{
        if (st.source) st.source.loop = next;
        if (st.fallbackAudio) st.fallbackAudio.loop = next;
      }}
      syncCardsFor(id);
    }}

    function stopAll() {{
      clearPlayerError();
      playState.forEach((_, id) => stopTrack(id));
      updateTransport();
    }}

    function anyPlaying() {{
      for (const st of playState.values()) {{
        if (st.playing) return true;
      }}
      return false;
    }}

    function ensureRafLoop() {{
      if (rafId !== null) return;
      const tick = () => {{
        if (!anyPlaying()) {{
          rafId = null;
          return;
        }}
        playState.forEach((st, id) => {{
          if (st.playing) syncProgressFor(id);
        }});
        updateTransport();
        rafId = requestAnimationFrame(tick);
      }};
      rafId = requestAnimationFrame(tick);
    }}

    function updateTransport() {{
      const playingAny = anyPlaying();
      transportEq.classList.toggle('is-playing', playingAny);
      if (!focusedTrackId) {{
        nowKind.textContent = 'READY';
        nowStatus.textContent = 'Click ▶ Play on any BGM or SFX track above';
        nowTime.textContent = '0:00 / 0:00';
        transportSeek.disabled = true;
        transportSeek.value = '0';
        return;
      }}
      const t = trackMap.get(focusedTrackId);
      const st = playState.get(focusedTrackId);
      if (!t || !st) return;
      const cur = getTrackTime(focusedTrackId);
      const dur = getTrackDuration(focusedTrackId);
      const timeStr = `${{fmtClock(cur)}} / ${{fmtClock(dur)}}`;
      if (st.loading) {{
        nowKind.textContent = '⏳ LOADING';
        nowStatus.textContent = `Decoding: ${{t.title}}...`;
      }} else if (st.playing) {{
        nowKind.textContent = '▶ PLAYING • ' + t.kind.toUpperCase();
        nowStatus.textContent = `Playing: ${{t.title}} • ${{timeStr}}`;
      }} else {{
        nowKind.textContent = (cur > 0 ? '⏸ PAUSED • ' : '⏹ STOPPED • ') + t.kind.toUpperCase();
        nowStatus.textContent = `${{cur > 0 ? 'Paused' : 'Ready'}}: ${{t.title}} • ${{timeStr}}`;
      }}
      nowTime.textContent = timeStr;
      transportSeek.disabled = !(dur > 0);
      transportSeek.max = String(dur || 100);
      transportSeek.value = String(cur || 0);
    }}

    transportSeek.addEventListener('input', () => {{
      if (!focusedTrackId) return;
      const st = playState.get(focusedTrackId);
      const dur = getTrackDuration(focusedTrackId);
      if (!st || !(dur > 0)) return;
      const targetSec = Math.max(0, Math.min(dur, Number(transportSeek.value)));
      if (st.fallbackAudio) {{
        st.fallbackAudio.currentTime = targetSec;
      }} else if (st.playing && bufferCache.has(focusedTrackId)) {{
        startBufferPlayback(focusedTrackId, bufferCache.get(focusedTrackId), targetSec);
      }} else {{
        st.pausedAt = targetSec;
      }}
      syncProgressFor(focusedTrackId);
      updateTransport();
    }});

    volSlider.addEventListener('input', () => {{
      state.volume = Number(volSlider.value) / 100;
      if (state.volume > 0 && state.muted) state.muted = false;
      applyVolume();
      saveState();
    }});
    muteBtn.addEventListener('click', () => {{
      state.muted = !state.muted;
      applyVolume();
      saveState();
    }});
    document.getElementById('stop-all-btn').addEventListener('click', stopAll);

    function syncCardsFor(id) {{
      const st = playState.get(id);
      const t = trackMap.get(id);
      if (!st || !t) return;
      const playing = Boolean(st.playing);
      const loading = Boolean(st.loading);
      const looping = Boolean(loopMap.get(id));
      document.querySelectorAll(`.track-card[data-track-id="${{CSS.escape(id)}}"]`).forEach(card => {{
        card.dataset.playing = String(playing);
        card.classList.toggle('is-playing', playing);
        const playBtn = card.querySelector('.play-btn');
        if (playBtn) {{
          playBtn.textContent = loading ? '⏳ Decoding...' : (playing ? (t.kind === 'bgm' ? '⏸ Pause' : '▶ Replay') : '▶ Play');
        }}
        const loopBtn = card.querySelector('.loop-btn');
        if (loopBtn) {{
          loopBtn.dataset.loop = String(looping);
          loopBtn.classList.toggle('border-[var(--primary)]', looping);
          loopBtn.classList.toggle('text-[var(--primary)]', looping);
          loopBtn.classList.toggle('border-[var(--border)]', !looping);
          loopBtn.classList.toggle('text-[var(--muted-foreground)]', !looping);
        }}
        const durEl = card.querySelector('.dur-label');
        if (durEl) durEl.textContent = t.duration_label;
      }});
    }}

    function syncProgressFor(id) {{
      const dur = getTrackDuration(id);
      const cur = getTrackTime(id);
      const pct = dur > 0 ? Math.min(100, (cur / dur) * 100) : 0;
      document.querySelectorAll(`.track-card[data-track-id="${{CSS.escape(id)}}"] .track-progress`).forEach(bar => {{
        bar.style.width = pct.toFixed(1) + '%';
      }});
    }}

    function syncFeedbackInputs(id) {{
      const curRate = state.ratings[id] || '';
      const curComment = state.comments[id] || '';
      document.querySelectorAll(`.track-card[data-track-id="${{CSS.escape(id)}}"]`).forEach(card => {{
        card.querySelectorAll('.rate-pill').forEach(p => {{
          p.dataset.selected = String(p.dataset.rating === curRate);
        }});
        const inp = card.querySelector('.comment-input');
        if (inp && inp !== document.activeElement && inp.value !== curComment) {{
          inp.value = curComment;
        }}
      }});
    }}

    function createTrackCard(t) {{
      const curRate = state.ratings[t.id] || '';
      const curComment = state.comments[t.id] || '';
      const looping = Boolean(loopMap.get(t.id));
      const card = document.createElement('article');
      card.className = 'track-card rounded-xl border border-[var(--border)] bg-[var(--background)] p-4 flex flex-col gap-3 transition';
      card.dataset.trackId = t.id;
      card.dataset.playing = 'false';
      card.innerHTML = `
        <div class="flex items-start justify-between gap-2">
          <div class="min-w-0 space-y-0.5">
            <div class="flex flex-wrap items-center gap-1.5">
              <span class="text-[10px] font-bold uppercase tracking-wider" style="color:${{esc(t.color)}}">${{esc(t.tag)}}</span>
              <span class="dur-label px-1.5 py-0.5 rounded bg-[var(--card)] border border-[var(--border)] text-[10px] font-mono text-[var(--muted-foreground)]">${{esc(t.duration_label)}}</span>
              <span class="text-[10px] font-mono text-[var(--muted-foreground)]">${{t.kb}} KB</span>
            </div>
            <h3 class="font-bold text-sm truncate">${{esc(t.title)}}</h3>
            <code class="text-[11px] text-[var(--muted-foreground)] block truncate">${{esc(t.filename)}}</code>
          </div>
          <div class="flex items-end gap-0.5 h-5 pt-1 opacity-60 shrink-0" aria-hidden="true">
            <span class="eq-bar"></span><span class="eq-bar"></span><span class="eq-bar"></span>
          </div>
        </div>

        <p class="text-xs text-[var(--muted-foreground)] leading-relaxed">${{esc(t.desc)}}</p>

        <!-- Transport Controls & Progress -->
        <div class="space-y-2">
          <div class="flex items-center gap-1.5 text-xs">
            <button type="button" class="play-btn px-3 py-1.5 rounded-lg bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold cursor-pointer">▶ Play</button>
            <button type="button" class="stop-btn px-2.5 py-1.5 rounded-lg border border-[var(--border)] bg-[var(--card)] text-[var(--foreground)] font-semibold cursor-pointer hover:border-[var(--error)]">⏹ Stop</button>
            <button type="button" class="loop-btn px-2.5 py-1.5 rounded-lg border ${{looping ? 'border-[var(--primary)] text-[var(--primary)]' : 'border-[var(--border)] text-[var(--muted-foreground)]'}} bg-[var(--card)] font-semibold cursor-pointer" data-loop="${{looping}}">🔁 Loop</button>
          </div>
          <div class="h-1.5 w-full rounded-full bg-[var(--card)] overflow-hidden border border-[var(--border)]/60">
            <div class="track-progress h-full bg-[var(--primary)] transition-all duration-100" style="width:0%"></div>
          </div>
        </div>

        <!-- Rating Pills & Comment -->
        <div class="pt-2.5 mt-auto border-t border-[var(--border)]/70 space-y-2">
          <div class="flex items-center gap-1.5 text-[11px]">
            <button type="button" class="rate-pill px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer"
                    data-rating="keep" data-selected="${{curRate === 'keep'}}">🔥 Keep</button>
            <button type="button" class="rate-pill px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer"
                    data-rating="tweak" data-selected="${{curRate === 'tweak'}}">🔧 Tweak</button>
            <button type="button" class="rate-pill px-2.5 py-1 rounded-full border border-[var(--border)] text-[var(--muted-foreground)] font-semibold cursor-pointer"
                    data-rating="redo" data-selected="${{curRate === 'redo'}}">🔁 Redo</button>
          </div>
          <input type="text" class="comment-input w-full px-2.5 py-1.5 rounded-lg text-xs bg-[var(--card)] border border-[var(--border)] text-[var(--foreground)] placeholder:text-[var(--muted-foreground)]/70"
                 placeholder="Sound feedback (volume, punch, pitch, loop seam...)" value="${{esc(curComment)}}" aria-label="Feedback for ${{esc(t.title)}}" />
        </div>
      `;

      card.querySelector('.play-btn').addEventListener('click', () => playOrPauseTrack(t.id));
      card.querySelector('.stop-btn').addEventListener('click', () => stopTrack(t.id));
      card.querySelector('.loop-btn').addEventListener('click', () => toggleLoopTrack(t.id));
      card.querySelectorAll('.rate-pill').forEach(pill => {{
        pill.addEventListener('click', () => {{
          const val = pill.dataset.rating;
          state.ratings[t.id] = (state.ratings[t.id] === val) ? '' : val;
          syncFeedbackInputs(t.id);
          saveState();
          applyFilters();
        }});
      }});
      const inp = card.querySelector('.comment-input');
      inp.addEventListener('input', () => {{
        state.comments[t.id] = inp.value;
        syncFeedbackInputs(t.id);
        saveState();
      }});
      return card;
    }}

    // Render BGM Grid
    const bgmGrid = document.getElementById('grid-bgm');
    AUDIO_DATA.bgm.forEach(t => bgmGrid.appendChild(createTrackCard(t)));

    // Render All SFX Grouped + Individual Category Grids
    const allSfxContainer = document.getElementById('all-sfx-container');
    AUDIO_DATA.sfx_groups.forEach(g => {{
      const sec = document.createElement('div');
      sec.className = 'bg-[var(--card)] border border-[var(--border)] rounded-xl p-5 space-y-4';
      sec.innerHTML = `
        <div class="flex items-center justify-between gap-2">
          <div>
            <span class="text-xs font-bold uppercase tracking-wider text-[var(--primary)]">SFX GROUP • ${{g.tracks.length}} TRACKS</span>
            <h2 class="text-base font-bold mt-0.5">${{g.icon}} ${{esc(g.label)}}</h2>
          </div>
        </div>
        <div class="grid grid-cols-1 md:grid-cols-2 gap-3.5"></div>
      `;
      const groupedGrid = sec.querySelector('div.grid');
      const catGrid = document.getElementById('grid-' + g.id);
      g.tracks.forEach(t => {{
        groupedGrid.appendChild(createTrackCard(t));
        if (catGrid) catGrid.appendChild(createTrackCard(t));
      }});
      allSfxContainer.appendChild(sec);
    }});

    // Filters & Search
    let activeRFilter = 'all';
    let searchQuery = '';

    function matchesFilter(t) {{
      const r = state.ratings[t.id] || '';
      const c = (state.comments[t.id] || '').trim();
      if (activeRFilter === 'unrated' && (r || c)) return false;
      if ((activeRFilter === 'keep' || activeRFilter === 'tweak' || activeRFilter === 'redo') && r !== activeRFilter) return false;
      if (activeRFilter === 'commented' && !c) return false;
      if (searchQuery) {{
        const q = searchQuery.toLowerCase();
        if (!(t.title.toLowerCase().includes(q) || t.filename.toLowerCase().includes(q) || t.desc.toLowerCase().includes(q) || t.group_label.toLowerCase().includes(q))) {{
          return false;
        }}
      }}
      return true;
    }}

    function applyFilters() {{
      document.querySelectorAll('.track-card').forEach(card => {{
        const t = trackMap.get(card.dataset.trackId);
        card.classList.toggle('hidden', !t || !matchesFilter(t));
      }});
    }}

    document.querySelectorAll('.rfilter-btn').forEach(btn => {{
      btn.addEventListener('click', () => {{
        activeRFilter = btn.dataset.rfilter;
        document.querySelectorAll('.rfilter-btn').forEach(b => {{
          const active = b.dataset.rfilter === activeRFilter;
          b.classList.toggle('border-[var(--primary)]', active);
          b.classList.toggle('text-[var(--primary)]', active);
          b.classList.toggle('border-[var(--border)]', !active);
          b.classList.toggle('text-[var(--muted-foreground)]', !active);
        }});
        applyFilters();
      }});
    }});

    document.getElementById('audio-search').addEventListener('input', (e) => {{
      searchQuery = e.target.value.trim();
      applyFilters();
    }});

    function updateCounts() {{
      let keep = 0, tweak = 0, redo = 0;
      for (const r of Object.values(state.ratings)) {{
        if (r === 'keep') keep++;
        else if (r === 'tweak') tweak++;
        else if (r === 'redo') redo++;
      }}
      document.getElementById('cnt-keep').textContent = String(keep);
      document.getElementById('cnt-tweak').textContent = String(tweak);
      document.getElementById('cnt-redo').textContent = String(redo);
    }}

    // 1-Click Copy Sound Feedback for Chat
    const toast = document.getElementById('sound-copy-toast');
    const toastMsg = document.getElementById('sound-copy-msg');
    const toastPreview = document.getElementById('sound-copy-preview');
    document.getElementById('sound-copy-close').addEventListener('click', () => toast.classList.add('hidden'));

    function buildSoundSummary() {{
      const badge = {{ keep: '🔥 Keep', tweak: '🔧 Tweak', redo: '🔁 Redo' }};
      const lines = ['### 🎵 Delvesweeper Sound Design Feedback'];
      const groups = [
        ['BGM Soundtrack', AUDIO_DATA.bgm],
        ...AUDIO_DATA.sfx_groups.map(g => [g.label, g.tracks]),
      ];
      let total = 0;
      for (const [label, tracks] of groups) {{
        const sub = [];
        for (const t of tracks) {{
          const r = state.ratings[t.id] || '';
          const c = (state.comments[t.id] || '').trim();
          if (!r && !c) continue;
          total++;
          const tag = r ? `[${{badge[r]}}]` : '[💬 Note]';
          sub.push(`- ${{tag}} \\`${{t.filename}}\\` (${{t.title}})${{c ? ' — ' + c : ''}}`);
        }}
        if (sub.length) {{
          lines.push('', `**${{label}}:**`, ...sub);
        }}
      }}
      if (total === 0) {{
        return 'No tracks rated or commented yet — click 🔥 Keep / 🔧 Tweak / 🔁 Redo or type a comment on any track first!';
      }}
      return lines.join('\\n');
    }}

    document.getElementById('copy-sound-btn').addEventListener('click', () => {{
      const summary = buildSoundSummary();
      const show = (msg) => {{
        toastMsg.textContent = msg;
        toastPreview.value = summary;
        toastPreview.classList.remove('hidden');
        toast.classList.remove('hidden');
      }};
      show('Copy your formatted Sound Feedback from the box below:');
      if (navigator.clipboard && navigator.clipboard.writeText) {{
        navigator.clipboard.writeText(summary).then(() => {{
          show('Copied Sound Feedback to clipboard — ready to paste into chat!');
        }}).catch(() => {{}});
      }}
    }});

    // Programmatic verification helper
    window.__soundBoard = {{
      trackCount: () => allTracks.length,
      decodeTrack,
      decodeAll: async () => {{
        const results = [];
        for (const t of allTracks) {{
          try {{
            const buf = await decodeTrack(t.id);
            results.push({{ id: t.id, filename: t.filename, ok: true, duration: buf.duration }});
          }} catch (err) {{
            results.push({{ id: t.id, filename: t.filename, ok: false, error: String(err) }});
          }}
        }}
        return results;
      }},
      getStatus: () => ({{
        focusedTrackId,
        anyPlaying: anyPlaying(),
        nowKind: nowKind.textContent,
        nowStatus: nowStatus.textContent,
        error: playerErrorEl ? playerErrorEl.textContent : '',
      }}),
    }};

    applyVolume();
    updateCounts();
    updateTransport();
  </script>
</body>
</html>
"""


# ---------------------------------------------------------------------------
# Main Build Entrypoint
# ---------------------------------------------------------------------------

def main() -> None:
    parser = argparse.ArgumentParser(description="Build all 3 Delvesweeper Studio Boards (repo + self-contained artifacts).")
    parser.add_argument(
        "--repo-dir",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Path to roguelike-minesweeper repository root.",
    )
    parser.add_argument(
        "--artifact-dir",
        type=Path,
        default=DEFAULT_ARTIFACT_DIR,
        help="Path to artifact directory for standalone self-contained HTML copies.",
    )
    parser.add_argument(
        "--no-artifact",
        action="store_true",
        help="Only generate docs/art_board.html and docs/sound_board.html.",
    )
    args = parser.parse_args()

    repo_dir: Path = args.repo_dir.resolve()
    artifact_dir: Path | None = None if args.no_artifact else args.artifact_dir

    # 1. Build Repo Boards (docs/art_board.html & docs/sound_board.html) with relative paths
    repo_art = collect_art_data(repo_dir, artifact_dir=None, mode="repo")
    repo_audio = collect_audio_data(repo_dir, mode="repo")

    docs_dir = repo_dir / "docs"
    docs_dir.mkdir(parents=True, exist_ok=True)
    art_repo_path = docs_dir / "art_board.html"
    sound_repo_path = docs_dir / "sound_board.html"
    art_repo_path.write_text(render_art_board(repo_art), encoding="utf-8")
    sound_repo_path.write_text(render_sound_board(repo_audio), encoding="utf-8")

    print("=== REPO BOARDS GENERATED ===")
    print(f"  docs/design_board.html : {(docs_dir / 'design_board.html').stat().st_size / 1024:.1f} KB (relative links)")
    print(f"  docs/art_board.html    : {art_repo_path.stat().st_size / 1024:.1f} KB — {repo_art['counts']}")
    print(f"  docs/sound_board.html  : {sound_repo_path.stat().st_size / 1024:.1f} KB — {repo_audio['counts']}")

    # 2. Build 100% Self-Contained Standalone Artifact Boards (all media inlined as base64 data URIs)
    if artifact_dir and artifact_dir.exists():
        print("=== ARTIFACT BOARDS GENERATED (SELF-CONTAINED) ===")
        build_design_board_artifact(repo_dir, artifact_dir)

        art_art = collect_art_data(repo_dir, artifact_dir=artifact_dir, mode="artifact")
        art_out = artifact_dir / "art_board.html"
        art_out.write_text(render_art_board(art_art), encoding="utf-8")
        print(f"  {art_out} : {art_out.stat().st_size / 1024:.1f} KB — {art_art['counts']}")

        art_audio = collect_audio_data(repo_dir, mode="artifact")
        sound_out = artifact_dir / "sound_board.html"
        sound_out.write_text(render_sound_board(art_audio), encoding="utf-8")
        print(f"  {sound_out} : {sound_out.stat().st_size / 1024:.1f} KB — {art_audio['counts']}")

        # Clean up obsolete external board_assets/ directory now that artifacts are 100% self-contained
        obsolete_assets = artifact_dir / "board_assets"
        if obsolete_assets.exists() and obsolete_assets.is_dir():
            shutil.rmtree(obsolete_assets)
            print(f"  [cleanup] Removed obsolete {obsolete_assets}")
    elif not args.no_artifact:
        print(f"[info] Artifact dir not found ({artifact_dir}); skipped artifact generation.")


if __name__ == "__main__":
    main()
