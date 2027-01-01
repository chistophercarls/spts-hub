# SPTS Hub

Utility hub for **Super Power Training Simulator** built on **Rayfield UI** with mobile-friendly controls, live telemetry, and Discord webhook integration.

## Loadstring (Stable)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/chistophercarls/spts-hub/main/spts.lua"))()
```

> Press **RightShift** (or tap the **Show SPTS** pill) to toggle the window.

## Features (by Tab)

### Dashboard
- **Live Overview**: Real-time stat summary, exact comma-formatted multipliers (e.g. `x32,768`, `x49,152 (+50%)`), **Next Rank ETA** (TP + Stay Alive), active event indicator, and **Guardian** status with one-click **Dismiss / Stop Guardian**.
- **One-Click Safety**: **Stop All Automation** cleanly halts training, farming, flights, and tools.

### Training
- **AutoChain BT**: Server-confirmed chain tracking, thin-pool ground landing, respawn tool-replication hold, adaptive drain/rest with optional side-training, and clean stat-switch cleanup (zero stuck rests).
- **FS / PP / MS / JP**: Safe-sky FS Weight training, open-sky positioning for `PP[13]–PP[18]`, and automatic leg-weight probing (`1..24`).
- **SmartAuto v2 Multiplier Upgrades**: Supports `v1.41+` partial-pay tiers, `ActiveStat` mode, MS/JP multiplier cap, `%` + cooldown partial-pay cadence, full-tier **Token Reserve**, and live ETA telemetry.

### Combat
- **Ground Monster Farm**: BT-first stat safety check, automatic retreat/recovery, and `FrostWraithSkill` one-shot skip.
- **Ranged Energy Sphere**: Stand-off hover farming for **T7/T8** and **T9/T10** with simultaneous FS Weight, MS, and JP side-training.

### Quests & Shards
- **Auto Main Quest**: Trains missing stat deficits in parallel and covers starter progression through flight unlock.
- **Auto Daily & Weekly Quests**: Hard-quest skip filter, fastest-kill monster quests, and auto-claim (completed special/event quests auto-hide).
- **Shards & Gear**: Live shard pack odds, batch crafting with **Stop When Item Obtained**, Shard Shop browser, and auto-equip best gear.

### Travel & ESP
- **Quick Travel**: Training zones, NPCs, monster camps, secluded safe zone, and pinned positions (automatically hides absent event-only NPCs/bosses).
- **Player ESP**: `Compact` (3-tier LOD) and `Detailed` styles, ghost outlines for invisible players, live **1–1,000 leaderboard rank → exact stat** resolution (`TP`, `BT`, `FS`, `PP`, `F2P`), **Refresh ESP Leaderboards** button, and opt-in **Threat Safety Action** (`Off` / `Alert Only` / `Auto-Hop on MOD` / `Auto-Hop on MOD + LETHAL`).

### Settings & Resilience
- **Future-Proof Discovery**: Automatically detects and loads new training zones, BT chains, FS weights, monsters, and ranks when the game updates.
- **Post-Event Awareness**: Auto-detects active event multipliers and falls back cleanly from retired event-only targets.
- **Persistence**: Anti-AFK, low-graphics mode, server hop / rejoin controls, and teleport re-exec caching.

## Discord Remote Commands

Set your webhook URL in **Settings** and enable **Remote Commands** to control the hub from Discord:

| Command | Action |
|---|---|
| `!status` / `!diag` | Post live snapshot or recent diagnostics |
| `!bt` `!fs` `!pp` `!ms` `!jp` | Toggle stat training (`on`/`off`) |
| `!monsters` / `!rsphere [t7/t8/t9/t10]` | Toggle Ground Monster Farm or Ranged Sphere |
| `!quests` `!daily` `!weekly` | Toggle Main / Daily / Weekly quest automation |
| `!upgpartial` `!upgpct` `!upgcd` `!upgmobcap` `!upgreserve` | Configure SmartAuto v2 partial-pay & reserve |
| `!crafttarget <item>` / `!espstyle` | Set shard craft target or toggle ESP density |
| `!hop` / `!stop` | Hop servers or stop all automation |
