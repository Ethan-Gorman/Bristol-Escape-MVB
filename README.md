# Bristol: Escape MVB

A Roblox game set around the University of Bristol's **Merchant Venturers Building (MVB)** on Woodland Road. Explore a true-scale rebuild of the MVB, take the lift to obby stages and boss fights, grow a parody AI startup in the Startup Quarter, and spec your character through a "Degree Planner" skill tree.

## Features

- **The MVB, rebuilt at true scale** (about 4 studs per metre, roughly 517 × 190 studs)
  - **Outside:** traced from the campus floor plans and street photos. It has the brick podium with orange-framed windows, the railed terrace, the glass barrel-vault atrium roof, the white entrance bay with balconies, the slate-capped tower and the rounded corner tower.
  - **Ground floor (entrance by Source Café):**
    - the reception, with an information counter and a swing door
    - the open-plan Source Café (bar, display cases, coffee machines, bench seating)
    - the lift and stairs, plus a balcony over the lower floor
    - lab 2.11, behind glass walls with three key-card doors
    - office 2.19 / 2.19B with a glass partition into 2.19A
    - the atrium walkway, the seating bay with long tables and oak booths, and the toilet corridor
  - **Lower ground floor:**
    - the open atrium under the walkway: a gentle staircase with a landing, couches, a booth under the stairs, and a raised ping-pong platform with a mural
    - computer lab 1.15 (group tables with TVs, a lecturer's desk, a presentation screen)
    - two more labs
- **Stages:** take the lift and pick a level from the menu. Obby levels have checkpoints, hazards and "troll" platforms, and the boss fight is against J-bomb, the Webmaster. Each stage unlocks once you've cleared the previous one and learned enough skills.
- **Degree Planner (K):** a skill tree with three branches (Degenerate, Locked In and Sporty Social), hybrid skills between them, and one ultimate "major" (Q).
- **Startup Quarter:** eight racing AI-startup tycoon towers (parody names), 49 purchases, an IPO, and rebirth by raising the next round. There's a live valuation leaderboard.
- **Queen's Building:** loot chests that give weapons and utility items, plus student NPCs who explain the systems.
- **Movement:** sprint with stamina, crawl, slide and flip.
- **Saves:** your progress is saved with DataStoreService. Studio sessions without API access run on default data and never save.

## Repo layout

| Path | What it is |
|---|---|
| `BristolEscapeMVB.rbxm` | Model export of `Workspace.MVB` (the building) plus `ServerScriptService`, `ReplicatedStorage` and `StarterPlayer`. To use it, right-click in the Studio Explorer and choose **Insert from File…** |
| `src/` | Every script, extracted in Rojo naming (`.server.lua`, `.client.lua`, `.lua`) |
| `src/ServerScriptService/Services/` | Server services: Data, Stage (lift, checkpoints, hazards), Skill, Boss, Item, Chest, Startup tycoon, Movement and Notify |
| `src/ReplicatedStorage/Shared/Config/` | Tunable game data: stages, skills, bosses, items, chests, NPCs, tycoon, startups |
| `src/StarterPlayer/StarterPlayerScripts/` | Client: HUD, LiftMenu (the level picker), Movement, SkillTree, StartupFX, NPCDialogue |
| `src/Workspace/MVB/` | Door scripts inside the building (key-card doors, glass doors, swing door) |
| `tools/mvb2.py` | Generator that traced the MVB footprint and the first ground-floor section from the floor plans into Roblox parts (plan pixels → world studs) |
| `tools/overlay2.py` | Draws the traced outlines over the floor plans to check them. It reads its images from `plans/`, which isn't committed. |
| `tools/export_scripts.py` | Extracts every script from a `.rbxl` or `.rbxm` file into `src/` |

## Updating `src/` from Studio

1. In the Studio Explorer, select `Workspace > MVB`, `ServerScriptService`, `ReplicatedStorage` and `StarterPlayer`.
2. Right-click → **Save to File…**, then overwrite `BristolEscapeMVB.rbxm`.
3. Run:

```bash
pip install -r tools/requirements.txt
python tools/export_scripts.py BristolEscapeMVB.rbxm src
```

## Adding a stage

1. Build `Workspace.Stages.<Area>` with a `Start` part.
2. Add an entry to `ReplicatedStorage/Shared/Config/Stages`.

The single lift in the MVB foyer lists every stage in its level menu.

---

The campus floor plans, photos and videos used as reference aren't included. Startup names are parodies, and the students and bosses are fictional.
