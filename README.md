# SPTS Hub

Utility hub for **Super Power Training Simulator** built on Rayfield UI with mobile-friendly controls.

## Loadstring (Stable)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/chistophercarls/spts-hub/main/spts.lua"))()
```

## Features

- **Auto Training**: BT, FS, PP, MS, JP with automatic zone selection, BT chains, leg weights, and fist weights.
- **SmartAuto Multiplier Upgrades**: Reads remaining balance on partially-paid tiers (`v1.41+`), compares base tier + remaining price, and supports opt-in **Partial-Pay Upgrades** with configurable minimum token batch (`!upgpartial`, `!upgmin`).
- **Combat & Monster Farm**: Ground Monster Farm with HP retreat safety, Ranged Energy Sphere farming (T7/T8 & T9/T10), and `FrostWraithSkill` one-shot safety skip.
- **Quests & Shards**: Auto Main Quest, Auto Daily / Weekly Quests (with hard-quest skip), shard pack crafting until target item, and auto-claim.
- **Travel & ESP**: Quick Travel, Threat/Distance ESP with compact/detailed styles, and leaderboard board tags (`PG Time`, `F2P`, `BT`, `FS`, `PP`, `Hero`, `Villain`).
- **Dashboard & Discord Webhook**: Live stat tracking with exact multipliers (e.g. `x32,768`, `x49,152 (+50%)`), Guardian status display, and remote webhook controls.
