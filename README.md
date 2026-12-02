# Cat Belly Groomer

An incremental Roblox game. You stand on a giant cat sleeping belly-up and pet it
to groom it. Every pat can drop something: hair (common), dust bunnies (uncommon),
dandruff (rare), burdock (epic) or, very rarely, a golden whisker (legendary).
Sell what you collect for coins, then spend them on:

- **Upgrades**: faster pats, a bigger pouch, better luck
- **Tools**: bare hand → rubber glove → fine comb → slicker brush → vacuum
- **Helper cats**: player-sized cats that pet the belly for you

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

4. Press Play. With no `Cat` model in Workspace, the server builds a placeholder
   cat. Hold click (or touch) on it to pet.

To work on the lobby place, open a second Studio window and serve it on
another port:

```bash
rojo serve lobby.project.json --port 34873
```

Wally has no packages yet. When you add one, run `wally install` and map the
`Packages/` folder into `ReplicatedStorage` in both project files.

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
│   │   ├── WorldSystem        placeholder cat, belly part
│   │   ├── PettingSystem      validates pats, rolls drops
│   │   ├── ShopSystem         sell, upgrades, tools, helpers
│   │   └── HelperSystem       helper cats that pat on a timer
│   └── Util/RateLimiter
├── client/                    game place, StarterPlayerScripts.Client
│   └── Controllers/           StateController, PetController, HudController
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

## Next steps

- Replace the placeholder cat and helper models with real models (keep a part
  named `Belly` inside `Workspace.Cat`).
- Add sounds and particles for drops, rare-drop announcements, and a rebirth
  loop.
- Add Game Passes and Developer Products (handle `ProcessReceipt` idempotently).
