# Cat Belly Groomer

An incremental Roblox game. You stand on a giant cat sleeping belly-up and pet it
to groom it. Every pat can drop something: hair (common), dust bunnies (uncommon),
dandruff (rare), burdock (epic) or, very rarely, a golden whisker (legendary).
Carry it down the pet steps to the Fluff Market, sell it for coins, then
spend them on:

- **Upgrades** (from the **Upgrades ⬆** button, anywhere): faster pats, a
  bigger pouch, better luck
- **Tools** (at the Paw Shop): bare hand → rubber glove → fine comb →
  slicker brush → vacuum
- **Helper cats** (at the Paw Shop): player-sized cats that pet the belly
  for you

Players meet in a **lobby**, form a party of up to 6 friends, and play together
in a private server.

Built with [Rojo](https://rojo.space), strict Luau, Selene, StyLua and Wally.

## Setup

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then install the pinned
   toolchain (`rokit.toml`):

   ```bash
   rokit install
   ```

2. Install the Rojo plugin in Roblox Studio (`rojo plugin install`, or from the
   Creator Store).
3. Serve the game place and connect from Studio with the Rojo plugin:

   ```bash
   rojo serve
   ```

4. Press Play. The server builds the world when the place doesn't have one:
   the cat, its pet steps, the Fluff Market, the Paw Shop, a farm, grass
   hills, trees and a pond.

To work on the lobby place, open a second Studio window and serve it on
another port:

```bash
rojo serve lobby.project.json --port 34873
```

To look at only the cat model (no game, no world), serve the preview place
and press **Run** (F8) in Studio:

```bash
rojo serve cat-preview.project.json --port 34874
```

Wally has no packages yet. When you add one, run `wally install` and map the
`Packages/` folder into `ReplicatedStorage` in both project files.

## How to play

- You spawn on the cat's belly. Hold click (or touch) on the cat to pet it.
  Pets only count while you stand on the cat.
- The cat sheds: every half second a batch of things lands all over the
  belly, and each pat shakes more loose around you. Click, tap or hold on
  them to pick them up. How fast, how many at once and how far away
  depends on the tool in your hand (see **Tools**). Epic and better finds
  sparkle. Only you see your own drops. At most 150 lie on the
  belly at once, and one player can get a billion, all time. Tune it all in
  `Config.luau` (`AUTO_DROP_*`, `MAX_LOOSE_DROPS`, `LIFETIME_DROP_LIMIT`).
- When your pouch is full, a golden line points to the Fluff Market. The
  **Sell 🧭** button shows the line any time.
- Walk down the pet steps (the dome is too steep to climb anywhere else).
  The Fluff Market is on your left at the foot of the steps; press
  **E** at its counter. Players walk 60% faster than Roblox's default
  (`CharacterWalkSpeed` 25.6 in `default.project.json`).
- Buy upgrades with the **Upgrades ⬆** button.
- For tools and helper cats, go to the **Paw Shop**, on your right at
  the foot of the steps, and press **E** at its counter. The shop has a **Tools** tab
  and a **Helpers** tab. It closes when you walk away.
- Tools you buy go in your hotbar and into your hand. Press a number key
  (or tap the slot) to switch tools; the one in your hand is the one you
  pet with. An empty hand is the bare hand.
- Climb back up the steps.

## World

`src/server/World` builds everything from plain parts and terrain, so the
project needs no uploaded assets. `WorldSystem` builds each piece only when
Workspace has nothing with that name, so you can replace any of them with a
hand-made model in Studio:

| Name      | What                                   | Must contain                   |
| --------- | -------------------------------------- | ------------------------------ |
| `Cat`     | the cat (and its `PetSteps`)           | a `BasePart` named `Belly`     |
| `Market`  | the Fluff Market stall                 | a `ProximityPrompt` to sell    |
| `PawShop` | the shop for tools and helper cats     | a `ProximityPrompt` in an `Attachment` |
| `Farm`    | barn, silo, field, hay, chickens       | nothing                        |
| `Scenery` | terrain, lighting, trees, pond, paths  | nothing                        |

The market also needs an `Attachment` named `GuideTarget` for the guide line.

## Places

The experience has two places that share `src/shared`:

| Place | Project file           | Server              | Client              |
| ----- | ---------------------- | ------------------- | ------------------- |
| Lobby | `lobby.project.json`   | `src/lobby/server`  | `src/lobby/client`  |
| Game  | `default.project.json` | `src/server`        | `src/client`        |

To publish:

1. Publish the lobby place as the experience's start place.
2. Add the game place to the same experience (Asset Manager → Places) and
   publish it there.
3. Put both place ids in `Config.PLACES` (`src/shared/Config.luau`).
4. In the game place's settings, set **Max Players** to 6 (matches
   `Config.MAX_PARTY_SIZE`).
5. Enable **Studio Access to API Services** to test saving in Studio. Without
   it, Studio sessions get a temporary profile that is never saved.

Teleports don't work in Studio. Test parties in a published build.

## Structure

```text
src/
├── shared/                    ReplicatedStorage.Shared (both places)
│   ├── Config.luau            items, tools, upgrades, helpers, prices
│   ├── Types.luau             profile and payload types
│   ├── Remotes.luau           every RemoteEvent, with payload docs
│   └── Util/                  Economy, Loot (pure), Format, Ui
├── server/                    game place, ServerScriptService.Server
│   ├── Systems/
│   │   ├── DataService        load/save with session lock, autosave
│   │   ├── WorldSystem        builds or finds the cat, market, shop, scenery
│   │   ├── PettingSystem      validates pats
│   │   ├── ToolSystem         owned tools as hotbar Tools, which one is held
│   │   ├── DropSystem         things on the belly, picking them up
│   │   ├── ShopSystem         selling, upgrades, tools and helpers (shop only)
│   │   └── HelperSystem       helper cats that pat on a timer
│   ├── World/                 Cat, Market, Shop, Farm, Nature, ToolModels, Build
│   └── Util/RateLimiter
├── client/                    game place, StarterPlayerScripts.Client
│   └── Controllers/           State, Pet, Drop, Sound, Hud, Shop, Guide
└── lobby/
    ├── server/Systems/PartySystem   parties, friends-only join, teleport
    └── client/Controllers/PartyController
```

Each entry script loads its `Systems` / `Controllers`, calls every `init()`,
then every `start()`.

### Rules the code follows

- The server is authoritative. Clients send intent only ("I patted", "buy
  this id"). The server checks cooldowns, position, ids and prices from
  `Config`.
- Every remote handler is rate limited and treats its arguments as `unknown`.
- Profiles have a session lock, so the same player can't be loaded on two
  servers at once. A load that fails kicks the player instead of overwriting
  their data.
- Balance lives in `Config.luau`. Formulas live in `Util/Economy.luau` and are
  shared by the server (to decide) and the client (to display).

## Checks

CI (`.github/workflows/ci.yml`) runs all of these on every push and pull request:

```bash
stylua --check src
```

```bash
selene src
```

```bash
rojo sourcemap default.project.json -o sourcemap.json
```

```bash
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json src/shared src/server src/client
```

Format locally with `stylua src`. `globalTypes.d.luau` comes from the luau-lsp
release that matches the pinned version (see the CI file).

## Tools

Tools are for picking things up. They don't change pats (one every 0.6 s,
faster with the Pat Speed upgrade) or luck (only the Luck upgrade).

| Tool          | Pick-ups     | At once | Radius   | Reach    |
| ------------- | ------------ | ------- | -------- | -------- |
| Bare hand     | 1 every 2 s  | 1       | none     | 8 studs  |
| Rubber glove  | 1 per second | 1       | none     | 10 studs |
| Fine comb     | 1 per second | up to 2 | 3 studs  | 12 studs |
| Slicker brush | 1 per second | up to 3 | 5 studs  | 14 studs |
| Vacuum        | 1 per second | up to 5 | 8 studs  | 18 studs |

"At once" takes the thing you click plus its nearest neighbours within the
radius. Change these in `Config.TOOLS` (`pickRate`, `pickCount`,
`pickRadius`, `range`).

## Sounds

`Config.SOUNDS` lists every sound: a pat, a pop when things land, a
pick-up blip (higher for rarer things, with a chime for Rare and up), and
a purr that loops while you pet. They use sounds built into the Roblox
client, so nothing needs uploading. The purr is off until you set its id.
To change a sound, find one in the Creator Store (Toolbox → Audio), copy
its id, and put `"rbxassetid://<id>"` in its entry.

## Next steps

- Replace the primitive models with meshes (see **World** for the names to keep).
- Add a real purr and meow (see **Sounds**), rare-drop announcements, and a
  rebirth loop.
- Add Game Passes and Developer Products (handle `ProcessReceipt` idempotently).
