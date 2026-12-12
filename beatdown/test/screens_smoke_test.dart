import 'dart:math';

import 'package:beatdown/app.dart';
import 'package:beatdown/audio/audio_engine.dart';
import 'package:beatdown/audio/verse_recorder.dart';
import 'package:beatdown/data/extras_data.dart';
import 'package:beatdown/data/genre_data.dart';
import 'package:beatdown/state/extras.dart';
import 'package:beatdown/widgets/share_card.dart';
import 'package:beatdown/router.dart';
import 'package:beatdown/state/battle_controller.dart';
import 'package:beatdown/state/core_providers.dart';
import 'package:beatdown/state/game_state.dart';
import 'package:beatdown/theme/themes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _audio = SilentAudioEngine();

Future<void> pumpApp(
  WidgetTester tester, {
  Genre? genre,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool intro = false,
  bool tutorial = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({
    if (genre != null) 'beatdown.genre': genre.name,
    if (!tutorial) 'beatdown.extras': '{"tut":true}',
  });
  final prefs = await SharedPreferences.getInstance();
  _audio.log.clear();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        audioEngineProvider.overrideWithValue(_audio),
        rngProvider.overrideWithValue(Random(4)),
        introEnabledProvider.overrideWithValue(intro),
        verseRecorderProvider.overrideWithValue(FakeVerseRecorder()),
        shareImageProvider.overrideWithValue((png, text) async {}),
      ],
      child: const BeatdownApp(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
}

/// Lets route transitions, theme fades and haptic timers finish.
Future<void> settle(WidgetTester tester, [int ms = 900]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> tapLabel(WidgetTester tester, Pattern label) async {
  final f = find.bySemanticsLabel(label).first;
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(f);
  await settle(tester);
}

/// Walks out of a battle through the confirm dialog.
Future<void> leaveArena(WidgetTester tester) async {
  await tapLabel(tester, 'Leave');
  await tester.tap(find.widgetWithText(TextButton, 'Leave'));
  await settle(tester);
}

/// Ends the battle from the results screen without finishing the match.
Future<void> leaveArenaFromResults(WidgetTester tester) async {
  final container = ProviderScope.containerOf(tester.element(find.byType(BeatdownApp)));
  container.read(routerProvider).go('/lobby');
  container.read(battleProvider.notifier).end();
  await settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    // Load every bundled font up front so no font arrives mid-test.
    for (final g in Genre.values) {
      themeDataFor(g);
    }
    await GoogleFonts.pendingFonts();
  });

  testWidgets('first launch: pick an arena, preview it, enter the lobby', (tester) async {
    await pumpApp(tester);
    expect(find.text('PICK YOUR ARENA'), findsOneWidget);
    for (final g in Genre.values) {
      expect(find.text(g.label), findsOneWidget);
    }

    await tapLabel(tester, RegExp(r'^EDM\.'));
    expect(_audio.log, contains('play assets/audio/edm_01.wav'), reason: 'tapping a card previews its loop');
    await tapLabel(tester, RegExp(r'^ROCK\.'));
    expect(_audio.log.last, 'play assets/audio/rock_01.wav');

    await tapLabel(tester, 'Enter the Stage');
    expect(find.text('WHO OWNS THE STAGE?'), findsOneWidget);
    expect(_audio.log.last, 'stop');
    final container = ProviderScope.containerOf(tester.element(find.byType(BeatdownApp)));
    expect(container.read(sharedPreferencesProvider).getString('beatdown.genre'), 'rock');
    await settle(tester, 1500);
  });

  // pumpApp has already advanced 600 ms when it returns.
  testWidgets('launch intro shows for three seconds, then reveals the app', (tester) async {
    await pumpApp(tester, genre: Genre.edm, intro: true, size: const Size(375, 667), textScale: 2);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.bySemanticsLabel('Beatdown is loading'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.bySemanticsLabel('Beatdown is loading'), findsOneWidget, reason: 'still up just before 3 s');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.bySemanticsLabel('Beatdown is loading'), findsNothing);
    expect(find.bySemanticsLabel('Lobby tab'), findsOneWidget);
    await settle(tester);
  });

  for (final genre in Genre.values) {
    testWidgets('${genre.label}: every screen opens and a full battle plays through', (tester) async {
      await pumpApp(tester, genre: genre);
      final t = themeFor(genre);
      String v(String k) => t.vocab(k);

      // Lobby
      expect(find.text(v('headline')), findsOneWidget);
      expect(find.text('LIVE'), findsWidgets);
      await tapLabel(tester, RegExp('^Play '));
      expect(_audio.log.last, startsWith('play assets/audio/'));
      await tapLabel(tester, RegExp('^Pause '));
      expect(_audio.log.last, 'pause');

      // Beat Vault
      await tapLabel(tester, '${v('tabTracks')} tab');
      expect(find.text(v('vault').toUpperCase()), findsOneWidget);
      await tapLabel(tester, t.vocab.subGenres.first);
      await tapLabel(tester, RegExp('^Preview '));
      expect(find.bySemanticsLabel(v('battleOnIt')), findsOneWidget, reason: 'mini player appears');
      await tapLabel(tester, 'Pause');

      // Leaderboard
      await tapLabel(tester, 'Ranks tab');
      expect(find.text('RANKS'), findsWidgets);
      await tapLabel(tester, 'Season');
      await tapLabel(tester, 'All-Time');
      expect(find.textContaining('(YOU)'), findsWidgets);

      // Tournament HQ, claim a spot, bracket
      await tapLabel(tester, 'Cups tab');
      expect(find.text('FEATURED CUP'), findsOneWidget);
      await tapLabel(tester, v('claim'));
      await tapLabel(tester, RegExp('2v2'));
      await tapLabel(tester, '1v1 Single Elim');
      await tapLabel(tester, 'View bracket');
      expect(find.text('BRACKET'), findsOneWidget);
      expect(find.text('???'), findsOneWidget);
      expect(find.text('YOUR MATCH'), findsOneWidget);
      await tapLabel(tester, RegExp('^Strike '));
      expect(find.textContaining('Struck by'), findsNWidgets(2));
      await tapLabel(tester, 'Sim next match');
      await tapLabel(tester, 'Back');
      expect(find.text('FEATURED CUP'), findsOneWidget);
      await settle(tester, 2500); // let the toast clear the bottom of the screen

      // Host Your Own
      await tapLabel(tester, v('host'));
      await tester.enterText(find.byType(TextField), 'Test Cup');
      await tapLabel(tester, 'Create cup');
      expect(find.textContaining('Test Cup  (yours)'), findsOneWidget);

      // Profile
      await tapLabel(tester, 'Me tab');
      expect(find.textContaining('TIER'), findsOneWidget);
      expect(find.text(t.vocab.judgeCategories.first), findsOneWidget);
      expect(find.text('Reset demo data'), findsNothing); // label is inside the button's semantics
      expect(find.bySemanticsLabel('Reset demo data'), findsOneWidget);

      // Battle: arena -> results, best of three
      await tapLabel(tester, 'Lobby tab');
      await tapLabel(tester, v('quick'));
      expect(find.text('ROUND 1/3'), findsOneWidget);
      expect(find.text(v('onNow')), findsOneWidget);
      expect(find.text(v('upNext')), findsOneWidget);
      expect(find.text('60'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('57'), findsOneWidget, reason: 'the countdown ticks');
      await tapLabel(tester, RegExp('^${t.vocab.reactions.first},'));
      await tapLabel(tester, v('mute'));
      expect(_audio.log, contains('fade 0.0'));

      var rounds = 0;
      while (true) {
        rounds++;
        expect(rounds, lessThanOrEqualTo(3));
        await tapLabel(tester, v('pass'));
        await tapLabel(tester, 'Finish round');
        expect(find.text('ROUND $rounds RESULT'), findsOneWidget);
        await tapLabel(tester, RegExp('^Vote for '));
        expect(find.text("JUDGES' CARD"), findsOneWidget);
        for (final cat in t.vocab.judgeCategories) {
          expect(find.text(cat), findsOneWidget);
        }
        if (find.bySemanticsLabel('Next Round').evaluate().isEmpty) break;
        await tapLabel(tester, 'Next Round');
        expect(find.text('ROUND ${rounds + 1}/3'), findsOneWidget);
      }
      expect(rounds, greaterThanOrEqualTo(2));
      final container = ProviderScope.containerOf(tester.element(find.byType(BeatdownApp)));
      expect(container.read(gameProvider).history, hasLength(1));
      await tapLabel(tester, 'Back to the lobby');
      expect(find.text(v('headline')), findsOneWidget);

      // Switch genre from the top bar: the whole app re-themes.
      final other = Genre.values[(genre.index + 1) % Genre.values.length];
      await tapLabel(tester, RegExp('^Switch arena'));
      await tapLabel(tester, RegExp('^${RegExp.escape(other.label)}\\.'));
      await settle(tester, 1200);
      expect(find.text(themeFor(other).vocab('headline')), findsOneWidget);
      expect(GenreTheme.of(tester.element(find.text('BEATDOWN'))).genre, other);
      await settle(tester, 1500);
    });
  }

  testWidgets('small phone at the largest supported text size has no overflow', (tester) async {
    for (final genre in Genre.values) {
      await pumpApp(tester, genre: genre, size: const Size(375, 667), textScale: 2.0);
      final t = themeFor(genre);
      for (final tab in ['${t.vocab('tabTracks')} tab', 'Ranks tab', 'Cups tab', 'Me tab', 'Lobby tab']) {
        await tapLabel(tester, tab);
      }
      await tapLabel(tester, 'Cups tab');
      await tapLabel(tester, 'View bracket');
      await tapLabel(tester, 'Back');
      await tapLabel(tester, 'Lobby tab');
      await tapLabel(tester, t.vocab('quick'));
      await tapLabel(tester, t.vocab('pass'));
      await tapLabel(tester, 'Finish round');
      await tapLabel(tester, 'Skip the vote');
      await settle(tester, 1500);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('first run shows the tutorial once', (tester) async {
    await pumpApp(tester, genre: Genre.rap, tutorial: true);
    expect(find.textContaining('HOW IT WORKS  1/4'), findsOneWidget);
    await settle(tester);
    await tapLabel(tester, 'Next');
    expect(find.text('Stay on the beat'), findsOneWidget);
    await tapLabel(tester, 'Next');
    await tapLabel(tester, 'Next');
    await tapLabel(tester, "Let's go");
    expect(find.textContaining('HOW IT WORKS'), findsNothing);
    final container = ProviderScope.containerOf(tester.element(find.byType(BeatdownApp)));
    expect(container.read(extrasProvider).tutorialSeen, isTrue);
    expect(container.read(extrasProvider).streak, 1, reason: 'opening the lobby checks in for the day');
    await settle(tester);
  });

  for (final genre in Genre.values) {
    testWidgets('${genre.label}: pass the phone, online, inbox, locker, settings, community cups', (tester) async {
      await pumpApp(tester, genre: genre);
      final t = themeFor(genre);
      final data = dataFor(genre);
      final container = ProviderScope.containerOf(tester.element(find.byType(BeatdownApp)));
      Extras extras() => container.read(extrasProvider);

      // Pass the phone: both players get the beat pad, nothing is ranked.
      await tapLabel(tester, 'Pass the Phone');
      for (var round = 0; round < 3; round++) {
        await tapLabel(tester, RegExp('^Beat pad'));
        await tapLabel(tester, t.vocab('pass'));
        expect(find.bySemanticsLabel(RegExp('^Beat pad')), findsOneWidget, reason: 'player 2 taps too');
        await tapLabel(tester, RegExp('^Beat pad'));
        await tapLabel(tester, 'Finish round');
        expect(find.text("Room's call. Tap who took it."), findsOneWidget);
        await tapLabel(tester, RegExp('^Vote for ${RegExp.escape(data.user.name)}'));
        expect(find.text('ON THE BEAT'), findsOneWidget);
        // The rest of the results list is built lazily; bring it in.
        await tester.drag(find.byType(ListView).last, const Offset(0, -900));
        await settle(tester);
        if (find.bySemanticsLabel('Next Round').evaluate().isEmpty) break;
        await tapLabel(tester, 'Next Round');
      }
      expect(find.text('Friendly on one phone. Nothing ranked.'), findsOneWidget);
      expect(container.read(gameProvider).history, isEmpty);
      await tapLabel(tester, 'Share result');
      expect(find.byType(ResultShareCard), findsOneWidget);
      await tapLabel(tester, 'Close');
      await tapLabel(tester, 'Back to the lobby');

      // Online matchmaking (sample): search, then accept.
      await tapLabel(tester, 'Find Online');
      expect(find.textContaining('Searching'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      await tapLabel(tester, 'Accept match');
      expect(find.text('ROUND 1/3'), findsOneWidget);
      await leaveArena(tester);

      // Inbox (sample): decline one, block a sender, accept a call-out.
      final inbox = sampleInbox(data, t.vocab);
      await tapLabel(tester, RegExp('^Inbox'));
      expect(find.text(inbox.first.title), findsOneWidget);
      await tapLabel(tester, 'Dismiss');
      expect(extras().inboxDone, hasLength(1));
      final second = data.competitor(inbox[2].fromId!);
      await tapLabel(tester, 'Report ${second.name}');
      expect(extras().reported, {second.id});
      await tapLabel(tester, 'Accept');
      expect(find.text('ROUND 1/3'), findsOneWidget);
      await leaveArena(tester);

      // Rival card and daily challenge are on the lobby.
      expect(find.text(rivalFor(data).name), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('^Daily challenge')), findsOneWidget);

      // Community cups (sample).
      await tapLabel(tester, 'Cups tab');
      final cup = sampleCommunityCups(data).first;
      await tapLabel(tester, 'Join ${cup.name}');
      expect(extras().communityJoined, {cup.id});

      // Locker: locked items explain themselves, unlocked ones equip.
      await tapLabel(tester, 'Me tab');
      await tapLabel(tester, 'Locker');
      await tapLabel(tester, RegExp('^New Blood'));
      expect(extras().title, 't_new');
      await tapLabel(tester, RegExp('^Cup Holder'));
      expect(extras().title, 't_new', reason: 'locked titles cannot be equipped');
      await tapLabel(tester, 'Back');
      expect(find.text('NEW BLOOD'), findsOneWidget);

      // Settings.
      await tapLabel(tester, 'Settings');
      expect(find.text('Record my verses'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await settle(tester);
      expect(extras().haptics, isFalse);
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await settle(tester);
      await tapLabel(tester, 'Sign in');
      expect(extras().signedIn, isTrue);
      await tapLabel(tester, 'Back');
      await settle(tester, 1500);
    });
  }

  testWidgets('new screens fit a small phone at the largest supported text size', (tester) async {
    for (final genre in Genre.values) {
      await pumpApp(tester, genre: genre, size: const Size(375, 667), textScale: 2.0, tutorial: true);
      final t = themeFor(genre);
      await settle(tester);
      for (var i = 0; i < 3; i++) {
        await tapLabel(tester, 'Next');
      }
      await tapLabel(tester, "Let's go");
      await tapLabel(tester, 'Find Online');
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      await tapLabel(tester, 'Search again');
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      await tapLabel(tester, 'Accept match');
      await tapLabel(tester, RegExp('^Beat pad'));
      await tapLabel(tester, t.vocab('pass'));
      await tapLabel(tester, 'Finish round');
      await tapLabel(tester, 'Skip the vote');
      await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
      await settle(tester);
      await leaveArenaFromResults(tester);
      await tapLabel(tester, RegExp('^Inbox'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
      await settle(tester);
      await tapLabel(tester, 'Back');
      await tapLabel(tester, 'Cups tab');
      await tapLabel(tester, 'Me tab');
      await tapLabel(tester, 'Locker');
      await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
      await settle(tester);
      await tapLabel(tester, 'Back');
      await tapLabel(tester, 'Settings');
      await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
      await settle(tester, 1500);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('first-launch picker fits a small phone at large text', (tester) async {
    await pumpApp(tester, size: const Size(375, 667), textScale: 2.0);
    await tapLabel(tester, RegExp(r'^R&B\.'));
    await tapLabel(tester, 'Enter the Lounge');
    expect(find.text('Who owns the room tonight?'), findsOneWidget);
    await settle(tester, 1500);
  });
}
