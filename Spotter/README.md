# Spotter

A personal trainer for the gym, on iPhone: it plans the session, shows every movement in 3D,
coaches each set and logs to Hevy. This first version runs the clickable design
full-screen in a native app, with the 3D engine bundled so it works offline.

## Install on your iPhone

On your Mac, with Xcode and your iPhone connected and unlocked:

```bash
scripts/install-spotter.sh
```

It signs with the same team as Lex. With a free Apple account the install lasts 7 days; run it
again to renew, or let the Mac do it:

```bash
scripts/install-spotter.sh --auto-renew on
```

That adds a launchd job (`dev.lex.spotter-renew`) that checks every two hours, renews Spotter
once it has less than four days left and the iPhone is unlocked nearby, and notifies you if it
can't. It logs to `~/Library/Logs/Spotter-iPhone.log`. The job builds the checkout the script is
in, so keep that folder on a branch that has Spotter (a git worktree of its own works well, so
the main checkout can stay on `main`). `--auto-renew off` removes it.

The first time, trust the developer in Settings › General › VPN & Device Management.

## Connect Hevy

In the app, tap the gear on Today, paste your Hevy API key (Hevy Pro: hevy.com › Settings ›
Developer) and tap Connect Hevy. The key is checked with Hevy and kept in the iPhone's Keychain;
the page never sees it. Spotter then loads your exercises, routines and recent workouts:

- your routines become the plans, with weights from your last workouts
- the Library lists every exercise in your Hevy and which ones have a 3D demo
- Week shows your recent workouts, and Today this week's workouts and sets
- after a workout, Save to Hevy adds it to your Hevy history, bike warm-up included

## Layout

| Path | What it is |
|---|---|
| `web-source/spotter.html` | The design: the page with the clickable iPhone in it |
| `App/Web/index.html` | What the app shows, made from the design by `scripts/spotter-web.py` (the install script runs it) |
| `App/Web/three.min.js` | three.js r149 (MIT), the 3D engine |
| `App/SpotterApp.swift` | The app: a full-screen web view that keeps the screen awake, and the bridge that keeps the Hevy key in the Keychain and calls Hevy |
