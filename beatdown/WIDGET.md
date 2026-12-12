# Home screen widget

The widget's code is written but **not wired into the Xcode project**: adding a
target needs Xcode. It takes about five minutes.

What already exists:

- `ios/BeatdownWidget/BeatdownWidget.swift`: the widget (rank, RP, tier, day streak).
- `lib/state/widget_bridge.dart`: the app saves those numbers to the App Group
  `group.com.beatdown.app` and reloads the widget whenever they change. Until the
  steps below are done this quietly does nothing.

## Steps (in Xcode)

1. `open ios/Runner.xcworkspace`
2. **File > New > Target… > Widget Extension**. Product name `BeatdownWidget`.
   Untick *Include Live Activity* and *Include Configuration App Intent*. Finish, then **Activate**.
3. Xcode creates its own `BeatdownWidget/BeatdownWidget.swift` (and possibly
   `BeatdownWidgetBundle.swift`). Delete the generated Swift files and add the existing
   `ios/BeatdownWidget/BeatdownWidget.swift` to the **BeatdownWidget** target instead.
4. Select the **BeatdownWidget** target > **General** > set **Minimum Deployments** to iOS 15.0.
5. Add the App Group to **both** targets: select **Runner** > **Signing & Capabilities** >
   **+ Capability** > **App Groups** > add `group.com.beatdown.app`. Repeat for **BeatdownWidget**.
6. Set the same **Team** on the BeatdownWidget target as on Runner.
7. If you changed the bundle ID, the widget's must be `<your bundle id>.BeatdownWidget`,
   and if you use a different group name, change it in both
   `ios/BeatdownWidget/BeatdownWidget.swift` and `lib/state/widget_bridge.dart`.
8. Build and run, then long-press the home screen > **+** > search **Beatdown**.

If the build fails with a "Cycle inside Runner" error, open **Runner > Build Phases** and drag
**Embed Foundation Extensions** above **Run Script** (the Flutter "Thin Binary" script).
