# Spotter

A personal trainer for the gym, on iPhone. It plans today's session from your Hevy routines and
what you lifted last time, takes you through it set by set with a 3D demo of each movement, keeps
the rest timer on the Lock Screen and in the Dynamic Island, and saves the workout to Hevy (as a
private workout) and Apple Health.

## What it does

- **Today**: the next routine in your Hevy rotation (the one in the same folder you did longest
  ago), with Gym / No weights, how you feel and the time you have. Weights follow double
  progression: when every set hit the top reps last time, the weight goes up one step.
  The plan opens with a short brief (what the day works, what's heavier than last time), and each
  exercise has its movement looping beside it with its sets and the one cue to remember. The
  loops are drawn once by the 3D demo and kept in Caches (`Thumbs.swift`).
- **Apple Health**: last night's sleep, resting heart rate and HRV (heart rate variability) set
  how you feel on Today until you pick it yourself. Under 6 hours of sleep, HRV more than 15%
  under your 30-day usual, or a resting heart rate 5 bpm over it starts the day on Tired (same
  weights, one set less, and the coach note says what Health saw); 7½ hours with nothing against
  it starts on Great. Settings › Apple Health shows the numbers and turns it off. Finished
  workouts go to Health as strength training.
- **The workout**: 5 minutes on the bike, warm-up sets with the plates worked out, working sets
  you can adjust, rest timers, Swap (alternatives from your own history, or the no-weights
  version) and a summary with personal records and what changes next time.
  The screen stays on, and a workout survives the app being closed.
- **5-Minute Stretch** (on Today, separate from the workout): about five minutes of stretches for
  the full body, the upper or the lower body, or, within 12 hours of a workout, for what it
  trained; always ending with child's pose (`StretchRoutine.swift` picks them). Each stretch has
  its demo and a timer; two-sided ones buzz halfway to switch sides (the demo turns to the other
  side), and the next one starts by itself. Down Dog has no API, so a button just opens it for a
  longer session.
- **The demos**: in the style of a gym poster: a smooth grey figure in dark shorts (Quaternius'
  human body, CC0) on a white studio background, seen from three-quarters, doing each movement on
  real-size equipment, 83 movements and 14 stretches in all. The muscles the exercise works are
  red (the ones that help, a lighter red); the shoulder blades move with the arms; weights sit in
  the hands and are kept out of the body. Each rep pauses briefly at each end, and its two halves
  are captioned as they play ("Lower 2 s", "Press 1 s"). The set screen names the muscles and gives the one cue that
  matters most. The technique sheet adds views (auto, ¾, front, side, back), slow motion, the bar
  path, how to set up, the two halves of the rep with tempo and breathing, common mistakes with
  the fix, and easier and harder versions.
- **Programs** (Settings): Push Pull Legs, built from Hevy's own exercises. Add to Hevy makes a
  folder with the three routines (after a confirm); Today then goes through them in order, with
  weights from your history.
- **Lock Screen**: the rest countdown with +30 s and Log as planned. The Action Button can run
  the "Log Set" shortcut.
- **Week** and **Library**: this week and your top set over time; every exercise in your Hevy
  with Hevy's picture of it, its main muscle and equipment, and a ▶︎ where Spotter has a moving
  demo. Tapping one opens the technique sheet (Hevy's picture when there's no demo, and next to a
  close one).

Not yet (the design's step 3): the coach chat, logging by voice.

## Install on your iPhone

On your Mac, with Xcode and your iPhone connected and unlocked:

```bash
scripts/install-spotter.sh
```

Then paste your Hevy API key in Spotter (Hevy Pro: sign in at developers.hevy.com/api-key). It signs
with the same team as Lex, as `com.matanweks.spotter` (`SPOTTER_BUNDLE=<your own>` if Apple says that
isn't available to your team). With a free Apple account the install lasts 7 days; run it again to
renew, or let the Mac do it:

```bash
scripts/install-spotter.sh --auto-renew on
```

That adds a launchd job (`dev.lex.spotter-renew`) that checks every two hours, renews Spotter
once it has less than four days left and the iPhone is unlocked nearby, and notifies you if it
can't. It logs to `~/Library/Logs/Spotter-iPhone.log`. The job runs the script in the checkout you
turned it on from and builds whatever that checkout has, so keep that folder where it is; the main
checkout on `main` works. `--auto-renew off` removes it.

**TestFlight** (a paid team): create an app in App Store Connect with Spotter's bundle ID, then run
`scripts/install-spotter.sh --testflight` (with `SPOTTER_TEAM=<team ID>` the first time). It
archives Spotter with a new build number and uploads it; once Apple has processed it, the
TestFlight app installs it on your iPhone, with no Mac or cable, and it opens for 90 days.

The first time, trust the developer in Settings › General › VPN & Device Management. When Today
first shows your plan, iOS asks to let Spotter read sleep and heart and save workouts; to change
that later, go to Settings › Privacy & Security › Health › Spotter.

## Layout

| Path | What it is |
|---|---|
| `Core/` | `SpotterCore`, the logic with no UI: Hevy client and models, exercise catalog, planner, readiness from Apple Health, workout session, summary, sample data and a pretend Hevy. `swift test --package-path Spotter/Core` |
| `App/` | The SwiftUI app: `Trainer` (state, sync, uploads), the screens, `Demo.swift` (one shared web view for the 3D demos) |
| `App/Web/` | `demo.html` + `rigs.js` (the movements, each solved with two-bone IK onto the body; the muscle map and its tint) + `body.glb` (Quaternius Universal Base Characters "Superhero" male, CC0) + three.js r149 (MIT) as ES modules. The app serves them from a `spotter-demo://` scheme, since WebKit won't run modules from files |
| `Live/` | The Lock Screen activity and its buttons, built into the app and the widget |
| `Widgets/` | The widget extension that draws the Lock Screen and Dynamic Island |
| `web-source/spotter.html` | The design, where `catalog.json` and `rigs.js` started. Both are edited directly now |

## Testing without your Hevy account

Debug builds launched with `-SpotterStubHevy YES` (or `defaults write com.matanweks.spotter
SpotterStubHevy -bool YES` in the simulator) talk to a pretend Hevy account with eight weeks of
sample workouts. Nothing reaches api.hevyapp.com. Settings shows what was posted.
`-SpotterStubHealth YES` stands in for Apple Health with a short night and a low HRV, since the
simulator has no Watch.

To try a demo in a browser, serve `App/Web` (`python3 -m http.server -d Spotter/App/Web`) and open
`demo.html?rig=squat&weight=100&view=auto&muscles=Quads&secondary=Glutes,Adductors`.
