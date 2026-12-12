import 'package:beatdown/state/bracket.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ids = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];

  test('eight entrants seed quarters > semis > final', () {
    final b = Bracket.seeded(ids);
    expect(b.rounds.map((r) => r.length), [4, 2, 1]);
    expect([b.rounds[0][0].a, b.rounds[0][0].b], ['a', 'b']);
    expect([b.rounds[0][3].a, b.rounds[0][3].b], ['g', 'h']);
    expect(b.rounds[1].every((m) => !m.ready), isTrue);
    expect(b.champion, isNull);
  });

  test('entrant count must be a power of two with no duplicates', () {
    expect(() => Bracket.seeded(['a', 'b', 'c']), throwsArgumentError);
    expect(() => Bracket.seeded(['a']), throwsArgumentError);
    expect(() => Bracket.seeded(['a', 'a']), throwsArgumentError);
  });

  test('a quarter-final winner moves into the right semi slot', () {
    var b = Bracket.seeded(ids);
    b = b.advance(0, 0, 'b');
    expect(b.rounds[0][0].winner, 'b');
    expect(b.rounds[1][0].a, 'b');
    expect(b.rounds[1][0].b, isNull);
    b = b.advance(0, 1, 'c');
    expect([b.rounds[1][0].a, b.rounds[1][0].b], ['b', 'c']);
    b = b.advance(0, 3, 'g');
    expect(b.rounds[1][1].a, isNull);
    expect(b.rounds[1][1].b, 'g');
    b = b.advance(0, 2, 'e');
    expect([b.rounds[1][1].a, b.rounds[1][1].b], ['e', 'g']);
  });

  test('advance does not mutate the original bracket', () {
    final b = Bracket.seeded(ids);
    b.advance(0, 0, 'a');
    expect(b.rounds[0][0].winner, isNull);
    expect(b.rounds[1][0].a, isNull);
  });

  test('winning the final crowns the champion', () {
    var b = Bracket.seeded(ids);
    for (final (m, w) in ['a', 'c', 'e', 'g'].indexed) {
      b = b.advance(0, m, w);
    }
    b = b.advance(1, 0, 'c').advance(1, 1, 'e');
    expect([b.rounds[2][0].a, b.rounds[2][0].b], ['c', 'e']);
    expect(b.complete, isFalse);
    b = b.advance(2, 0, 'e');
    expect(b.champion, 'e');
    expect(b.complete, isTrue);
    expect(b.nextPlayable(), isNull);
  });

  test('invalid advances are rejected', () {
    final b = Bracket.seeded(ids);
    expect(() => b.advance(0, 0, 'z'), throwsArgumentError, reason: 'not in the match');
    expect(() => b.advance(1, 0, 'a'), throwsStateError, reason: 'semi not ready');
    expect(() => b.advance(0, 0, 'a').advance(0, 0, 'b'), throwsStateError, reason: 'already decided');
  });

  test('nextPlayable walks matches in order and can skip one competitor', () {
    var b = Bracket.seeded(ids);
    expect(b.nextPlayable(), (0, 0));
    expect(b.nextPlayable(except: 'a'), (0, 1));
    b = b.advance(0, 0, 'a').advance(0, 1, 'c');
    expect(b.nextPlayable(), (0, 2));
    b = b.advance(0, 2, 'e').advance(0, 3, 'g');
    expect(b.nextPlayable(), (1, 0));
    expect(b.nextPlayable(except: 'a'), (1, 1));
  });

  test('pendingMatchOf and isEliminated follow a competitor through', () {
    var b = Bracket.seeded(ids);
    expect(b.pendingMatchOf('h'), (0, 3));
    expect(b.isEliminated('h'), isFalse);
    b = b.advance(0, 3, 'h');
    expect(b.pendingMatchOf('h'), (1, 1));
    expect(b.isEliminated('g'), isTrue);
    expect(b.pendingMatchOf('g'), isNull);
    expect(b.contains('g'), isTrue);
    expect(b.contains('zz'), isFalse);
  });

  test('track veto: each side strikes one, the third is played', () {
    var b = Bracket.seeded(ids, vetoPool: ['t1', 't2', 't3']);
    expect(b.vetoDone, isFalse);
    expect(b.vetoWinner, isNull);
    b = b.withVeto(pool: b.vetoPool, user: 't2', rival: 't3');
    expect(b.vetoDone, isTrue);
    expect(b.vetoWinner, 't1');
    // Advancing keeps the veto state.
    expect(b.advance(0, 0, 'a').vetoWinner, 't1');
  });

  test('JSON round trip keeps results and veto', () {
    final b = Bracket.seeded(
      ids,
      vetoPool: ['t1', 't2', 't3'],
    ).advance(0, 0, 'a').advance(0, 1, 'd').withVeto(pool: ['t1', 't2', 't3'], user: 't1');
    final back = Bracket.fromJson(b.toJson());
    expect(back.rounds[0][0].winner, 'a');
    expect([back.rounds[1][0].a, back.rounds[1][0].b], ['a', 'd']);
    expect(back.vetoPool, ['t1', 't2', 't3']);
    expect(back.userStrike, 't1');
    expect(back.rivalStrike, isNull);
  });
}
