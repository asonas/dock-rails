# DockRail

English | [日本語](README.ja.md)

DockRail is an idle railway game that lives in the empty space on both sides of the macOS Dock. The Dock is a mountain. Haul cargo with mine carts, save up for a tunnel, and send your train through to the other side.

![A train leaves its station at the left edge of the screen, enters a tunnel beside the Dock, comes out on the other side, runs off the right edge, and later returns. A mine cart shuttles in and out of the tunnel the whole time.](docs/images/railway.gif)

*Drawn by the game itself, at 4x speed with the waits shortened. This is not a screen recording: the plain background and the Dock in the middle are stand-ins added for this image. On your Mac, your own Dock sits there.*

## How to play

The railway earns money by itself, so you can leave it alone while you work. Look down once in a while and decide what to build next.

1. At first the train only gets as far as the foot of the mountain. Mine carts carry the cargo from there, so the income is small.
2. Press `設計図` (Blueprints) in the panel at the bottom left. The skill tree opens above it. Click a station to see its price and how much it would raise your income, then press `買う` (Buy). The `設計図` button lights up when you can afford a station you have not looked at yet.
3. Work your way up to `貫通工事` (Tunnel). Digging takes 60 minutes, and the carts keep earning in the meantime.
4. Once the tunnel is open, the train passes behind the Dock and runs off the right edge of the screen. It comes back a little later with the money for its cargo.
5. The tunnel also lifts the clouds above the skill tree, which branches into cargo, trains and trade. Once you own them, you can switch contracts, destinations and engine types for free, so look for the mix that pays best.

<img src="docs/images/skill-tree.gif" width="420" alt="Buying stations on the skill tree one after another. The track grows upward, and the clouds lift when the tunnel is finished.">

*The time spent earning the money is skipped.*

Time keeps passing while the game is closed, for up to 60 days, and that includes the digging. The next time you start it, a line beside the panel shows for eight seconds what the railway earned in the meantime, and whether the tunnel was finished.

What you buy shows up in the scenery: a second cart, longer trains, a mail car, a harbor.

The scenery lets clicks through to whatever is behind it. Only the panel at the bottom left and the open skill tree take them. To quit, press `...` in the panel and choose `終了` (Quit). The text in the game is Japanese only.

## Requirements

- macOS 13 or later on Apple silicon. The exported app also contains an Intel build, but it has not been tested for this guide.
- A Dock at the bottom of the screen that stays visible. If the Dock hides itself or sits on the left or right, only the left half of the railway appears.
- [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), the standard version. To build the app, also install its export templates from **Editor > Manage Export Templates**.
- Xcode Command Line Tools (`xcode-select --install`). They compile a small helper that finds the edges of the Dock. Without them the game still runs, but it guesses where the Dock is.

There is no ready-made download. Build the game from source as described below.

## Build and run

These commands assume that Godot is in `/Applications`.

```sh
git clone https://github.com/asonas/dock-rails.git
cd dock-rails
GODOT=/Applications/Godot.app/Contents/MacOS/Godot

# Once after cloning. This also compiles the Dock helper and takes about a minute.
"$GODOT" --headless --path . --import

# Run the game
"$GODOT" --path .
```

To make an app that starts without Godot:

```sh
mkdir -p build
"$GODOT" --headless --path . --export-release macOS build/DockRail.app
open build/DockRail.app
```

DockRail does not show an icon in the Dock when it runs as an app.

## Save data

Everything is in `~/Library/Application Support/DockRailMountain/`, and nothing is sent anywhere.

- `mountain.json` is your progress. To start over, quit the game and delete this file.
- `mountain.broken-<number>.json` appears only if the game could not read your progress. It keeps a copy of that file before starting over.
- `visits.log` records when you started the game, opened the skill tree, bought something, or switched a contract, destination or engine.

## Tests

Run the import step above first. The tests start the real game code, so give them a separate `HOME` to keep them away from your own save.

```sh
mkdir -p .godot/test-home
for name in mountain mountain_ui economy ui; do
  HOME="$PWD/.godot/test-home" "$GODOT" --headless --path . --script "Tests/${name}_test.gd" || break
done
```

`mountain` covers the rules, and `mountain_ui` covers the windows and the skill tree. `economy` and `ui` cover the earlier version of the game, whose drawing code DockRail still builds on.

## License

DockRail is released under the [MIT License](LICENSE).
