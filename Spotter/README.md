# Spotter

A personal trainer for the gym, on iPhone. It plans today's session from your Hevy routines and
what you lifted last time, takes you through it set by set with a 3D demo of each movement, keeps
the rest timer on the Lock Screen and in the Dynamic Island, and saves the workout to Hevy (as a
private workout) and Apple Health.

## What it does

- **Today**: the next routine in your Hevy rotation (the one in the same folder you did longest
  ago), with Gym / No weights, how you feel and the time you have. Weights follow double
  progression: when every set hit the top reps last time, the weight goes up one step.
- **The workout**: 5 minutes on the bike, warm-up sets with the plates worked out, working sets
  you can adjust, rest timers, Swap (alternatives from your own history, or the no-weights
  version), a technique sheet (3D you can turn, slow motion, bar path, cues), cool-down stretches
  and a summary with personal records and what changes next time. The screen stays on, and a
  workout survives the app being closed.
- **Lock Screen**: the rest countdown with +30 s and Log as planned. The Action Button can run
  the "Log Set" shortcut.
- **Week** and **Library**: this week and your top set over time; every exercise in your Hevy
  with the demo it uses (exact, close match, or on the list to check).

Not yet (the design's step 3): the coach chat, logging by voice, readiness from Apple Health.

## Install on your iPhone

On your Mac, with Xcode and your iPhone connected and unlocked:

```bash
scripts/install-spotter.sh
```

Then paste your Hevy API key in Spotter (Hevy Pro: sign in at developers.hevy.com/api-key). It signs
with the same team as Lex. With a free Apple account the install lasts 7 days; run it again to
renew, or let the Mac do it:

```bash
scripts/install-spotter.sh --auto-renew on
```

That adds a launchd job (`dev.lex.spotter-renew`) that checks every two hours, renews Spotter
once it has less than four days left and the iPhone is unlocked nearby, and notifies you if it
can't. It logs to `~/Library/Logs/Spotter-iPhone.log`. The job builds the checkout the script is
in, so keep that folder on a branch that has Spotter (a git worktree of its own works well, so
the main checkout can stay on `main`). `--auto-renew off` removes it.

The first time, trust the developer in Settings › General › VPN & Device Management.

## Layout

| Path | What it is |
|---|---|
| `Core/` | `SpotterCore`, the logic with no UI: Hevy client and models, exercise catalog, planner, workout session, summary, sample data and a pretend Hevy. `swift test --package-path Spotter/Core` |
| `App/` | The SwiftUI app: `Trainer` (state, sync, uploads), the screens, `Demo.swift` (one shared web view for the 3D demos) |
| `App/Web/` | `demo.html` + `rigs.js` (the design's three.js engine) + three.js r149 (MIT) |
| `Live/` | The Lock Screen activity and its buttons, built into the app and the widget |
| `Widgets/` | The widget extension that draws the Lock Screen and Dynamic Island |
| `web-source/spotter.html` | The design. `node scripts/spotter-catalog.mjs` rebuilds `Core/…/catalog.json` and `App/Web/rigs.js` from it |

## Testing without your Hevy account

Debug builds launched with `-SpotterStubHevy YES` (or `defaults write dev.lex.spotter
SpotterStubHevy -bool YES` in the simulator) talk to a pretend Hevy account with eight weeks of
sample workouts. Nothing reaches api.hevyapp.com. Settings shows what was posted.
