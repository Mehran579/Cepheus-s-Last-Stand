# ✨ CEPHEUS'S LAST STAND

> You are Cepheus, king of the constellations. A coup has begun. Draw the stars to fight back.

**Cepheus's Last Stand** is a top-down **arena survival game** built in **Godot 4** for **Micro Jam 072: Constellations**. You play as **Cepheus, the constellation king**, and your power is *commanding the stars*: you are dealt cards showing constellations, and you **cast spells by drawing those constellations** anywhere in the arena. Meanwhile, the lesser stars have risen against you, and they use constellations too: they take positions as stars in a formation, a warning line traces its shape, and then **lasers fire along it**. You must not falter.

🎮 **Play it in your browser:** https://mehran13579.itch.io/cepheuss-last-stand

<!-- Add a screenshot or GIF here, e.g.
![Gameplay](docs/gameplay.gif)
-->

---

## ✨ Features

- **Spellcasting by drawing**: copy a card's constellation with the mouse (or your finger), release, and the spell fires. No menus, no hotkeys
- **42 player constellations** in 7 difficulty levels, from two-star lines like Vulpecula to sprawling shapes like Draco
- **Three spells** that unlock over the first three waves: **Beam**, **Burst**, and **Charge**
- **Enemy formations**: around 80 constellation patterns that enemies arrange themselves into, then fire as laser shapes
- **Three enemy types**: basic, inflater, and shooter
- **Live drawing guide**: faint star markers appear while you draw, showing where the closest card's next stars would be
- **Score and combos**: chain kills inside a one-second window to multiply your points
- **Mobile support**: twin virtual sticks and touch drawing
- **Pixel art** characters, a hand-drawn gothic UI, and a starfield with shooting stars

---

## 🎮 Controls

| Action | Desktop | Mobile |
| --- | --- | --- |
| Move | `W` `A` `S` `D` (arrow keys also work) | **Blue joystick** (left) |
| Draw a constellation | Hold **left mouse button** and drag | Touch and drag anywhere in the arena |
| Aim the Beam | Mouse cursor | **Purple joystick** (right) |
| Restart | `R` | **Restart** button (top of the screen) |

The game switches between desktop and touch controls automatically.

---

## 🌌 How to Play

1. You start each wave with **cards** at the bottom right of the screen. Each card shows a constellation.
2. **Hold the left mouse button and copy a card's star pattern** anywhere inside the arena. Size, position, and direction do not matter. Only the shape does.
3. **Release to cast.** The game finds the card your drawing matches best, and that card's spell goes off.
4. Used cards drop away. When you have used them all, a fresh hand is dealt.
5. **Dodge the enemy warning lines.** Survive for as long as you can, and score as high as you can.

### The three spells

Each card slot is tied to a spell. The slots unlock over the first three waves.

| Slot | Spell | Unlocks | What it does |
| --- | --- | --- | --- |
| 2nd card | **BURST** | Wave 1 | An instant shockwave around you that destroys every enemy within **125 px** |
| 1st card | **BEAM** | Wave 2 | A laser, **aimed with your cursor** (or the purple stick), that lasts about **2.5 seconds**. It hits the **first enemy in its path** every 0.2 s, so it can drill through several enemies one at a time |
| 3rd card | **CHARGE** | Wave 3 | For **2.2 seconds** you become **invulnerable**, move at **400 speed** (up from 220), grow a larger hitbox, and **destroy any enemy you touch** |

---

## 👾 The Enemies

Every enemy has **2 HP**. They drop in from the edges of the screen with a short arc and a shadow, and cannot be hurt until they land. Touching one hurts you.

| Enemy | Points | Appears | Behaviour |
| --- | --- | --- | --- |
| **Basic** | 30 | Wave 1 | Walks to a star in the formation and waits there |
| **Inflater** | 60 | Wave 2+ (every 3rd enemy) | Every 1.8 to 3.1 seconds it swells to double size, then **splashes** a 46 px area for half a second. It telegraphs with a glowing ring first |
| **Shooter** | 70 | Wave 3+ (every 6th enemy) | Fires a slow bolt at you every 5.5 to 8 seconds (first shot after 3.5 to 5 s) |

### Formations (the real threat)
The enemies don't just chase you. They **gather into constellations**:

1. **Gather:** each enemy takes a star position. Extra enemies orbit the occupied stars.
2. **Warning:** once every star is occupied, a glowing line traces the constellation's shape. The warning lasts **0.85 s** and gets shorter every wave (minimum 0.55 s).
3. **Fire:** lasers fire along every edge of the shape for **2.5 seconds**. Standing within about 15 px of a line costs 1 heart.
4. **Next formation:** the enemies re-form into a new, usually bigger, constellation.

**Kill an enemy that is holding a star and the formation breaks.** That is your best defence. Formations unlock as the waves progress, from simple triangles up to the 8-level monsters like Orion and Ursa Major.

---

## 🌊 Waves & Difficulty

- Each wave spawns a quota of enemies in bursts. Bursts come faster as waves go up, and the arena can hold more enemies at once.
- Enemies move faster every wave, starting at 72 and capping at 150.
- The wave advances once everything has spawned and too few enemies remain to complete a formation.
- Your **hand gets harder too.** Early hands are mostly easy shapes (levels 1 to 2). From wave 3 onward, two-star lines are rarely dealt, and hands shift steadily toward 6 and 7-star monsters.

---

## 🏆 Score, Health & Combos

- You have **5 hearts**. Any hit costs 1 and grants **1.2 seconds** of invulnerability. At 0 hearts you are sent back to the main menu.
- Each kill scores its points (±5) **multiplied by your combo**. Kill again within **1 second** to keep the combo growing.
- Kills have a small chance to **heal** you, and the lower your health, the better the chance (8% at 1 heart, 5% at 2, 2% at 3, 0.5% at 4).

---

## 🧠 How It Works

### Recognising your drawing (`constellations.gd`)
When you release the mouse, your stroke is compared to every card in your hand that is unlocked and unused:

1. The stroke and the template are **normalised**: centred and scaled to a unit box, so size and position don't matter.
2. Both are **resampled to 64 points**.
3. The score is the **average distance from each drawn point to the template, plus each template point to your drawing**. It works from either direction, so drawing a constellation backwards still counts.
4. Closed constellations (like Triangulum) must end near where they started, and drawings far longer than the template are penalised.
5. The best card wins if its score is **0.09 or lower**. Otherwise nothing happens.

Strokes shorter than 35 px or with fewer than 3 points are ignored.

### Live guide (`live_stroke_markers.gd`)
While you draw, the game quietly runs the same comparison against each card's possible starting stars and directions, and places small markers showing where the next stars of the best-fitting pattern should go.

### Dealing cards (`main.gd`)
Each hand draws 3 constellations from a bag, so you won't see repeats until you've seen them all. Patterns are weighted by tier, which shifts toward harder shapes as waves go up, and the game avoids dealing two cards that look alike.

### Enemy formations (`main.gd`, `enemy_constellations.gd`)
Each formation is a set of star positions and edges in a normalised box, stretched across the arena. A recursive trace builds the path of the warning line, and laser contact is a distance check from the player to every edge segment.

### Everything else
- **`player.gd`:** movement, hearts, invulnerability, the charge outline shader
- **`enemy.gd`:** the three enemy types, their entry animation, and their attack timers
- **`attack_effects.gd` / `beam_overlay.gd`:** particles, shatter effects, and the beam
- **`card_ui.gd`:** cards, hearts, and score on screen
- **`audio_manager.gd`:** an autoloaded singleton with looping music and 12 sound effect voices

---

## 🚀 Getting Started

### Requirements

- **Godot 4.x** (the project is set to the **GL Compatibility** renderer so it also runs in browsers and on mobile)

### Run it

```bash
git clone https://github.com/Mehran579/Cepheus-s-Last-Stand.git
```

1. Open **Godot** → **Import** → select `project.godot`.
2. Press **F5**. The game starts on the main menu, then the tutorial, then the arena.

### Export

`export_presets.cfg` is included, so you can export the **HTML5** build directly from Godot's **Project → Export** menu.

---

## 📁 Project Structure

```
Cepheus-s-Last-Stand/
├── project.godot            # Project settings (autoload: GameAudio)
├── scenes/                  # main_menu, tutorial, arena
├── scripts/                 # All game code
├── art/                     # Player, enemy and UI art, SpriteFrames resources, previews
├── music/                   # Background music and sound effects
├── FONTS/                   # UnifrakturMaguntia, Cormorant Garamond
├── tests/                   # loop_recognition.gd
└── export_presets.cfg
```

### Script cheat sheet

| Script | What it does |
| --- | --- |
| `main.gd` | The whole game: cards, drawing, casting, waves, formations, score, input |
| `constellations.gd` | Stroke normalising, resampling, and the matching score |
| `constellation_data.gd` | The 42 player constellations |
| `enemy_constellations.gd` | The ~80 enemy formation patterns |
| `live_stroke_markers.gd` | The live drawing guide |
| `player.gd` | Player movement, health, and visuals |
| `enemy.gd` | Basic, inflater, and shooter enemies |
| `card_ui.gd` | Card reveal, card drop, hearts, score text |
| `attack_effects.gd` / `beam_overlay.gd` | Spell and hit effects |
| `touch_overlay.gd` | Mobile joysticks |
| `audio_manager.gd` / `audio_bridge.gd` | Music and sound effects |
| `main_menu.gd` / `tutorial.gd` | Menu and tutorial screens |

---

## 🙏 Credits

- **Music and sound effects:** pixabay.com
- **Background art:** Space Background Generator by Deep-Fold
- **Structures:** Pixel Art Top Down - Basic by Cainos
- **Enemy characters:** Tiny Enemies Vol. 1 by Vryell
- **Fonts:** [UnifrakturMaguntia](https://fonts.google.com/specimen/UnifrakturMaguntia) and [Cormorant Garamond](https://fonts.google.com/specimen/Cormorant+Garamond) (Google Fonts, Open Font License)
- *No generative AI was used.*

---

## 📌 Status

**Released** on itch.io (HTML5), made for Micro Jam 072: Constellations. Ideas for new spells, boss formations, and a high score list are welcome. Open an issue or a pull request!
