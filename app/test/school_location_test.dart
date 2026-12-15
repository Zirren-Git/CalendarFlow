import 'package:flow/models/school_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('locationForRoom', () {
    test('a room that says nothing is not a place', () {
      expect(locationForRoom(null), isNull);
      expect(locationForRoom(''), isNull);
      expect(locationForRoom('   '), isNull);
    });

    test('a Torslanda room code is Torslanda', () {
      for (final room in const ['P', 'T', 'TB', 'Danicas']) {
        expect(locationForRoom(room), SchoolLocation.torslanda, reason: room);
      }
    });

    test('a code arrives attached to the rest of the room name', () {
      // The school publishes the room as a sentence, not as a bare code.
      expect(locationForRoom('Torslanda P'), SchoolLocation.torslanda);
      expect(locationForRoom('P 2'), SchoolLocation.torslanda);
      expect(locationForRoom('Volvo TB'), SchoolLocation.torslanda);
    });

    test('a code written with no separator is still the code', () {
      // P2 is the same room as P 2: the school does not spell it one way only.
      expect(locationForRoom('P2'), SchoolLocation.torslanda);
      expect(locationForRoom('TB2'), SchoolLocation.torslanda);
    });

    test('the room string is matched on whole tokens, not substrings', () {
      // A room whose name merely contains the letter is not the room P.
      expect(locationForRoom('Picadeli'), isNull);
      expect(locationForRoom('Atlantis'), isNull);
    });

    test('an explicit campus name wins over the room code', () {
      expect(locationForRoom('Lindholmen TB'), SchoolLocation.lindholmen);
      expect(locationForRoom('Torslanda Danicas'), SchoolLocation.torslanda);
    });

    test('casing and punctuation do not change the answer', () {
      expect(locationForRoom('p'), SchoolLocation.torslanda);
      expect(locationForRoom('  P.  '), SchoolLocation.torslanda);
      expect(locationForRoom('TB!'), SchoolLocation.torslanda);
    });

    test('an unknown room says nothing rather than guessing', () {
      expect(locationForRoom('Linnas'), isNull);
      expect(locationForRoom('Room 42'), isNull);
    });
  });

  group('placesOfDay', () {
    test('a day that never leaves one campus has one place', () {
      final places = placesOfDay(const ['P', 'T', 'P']);
      expect(places, const [SchoolLocation.torslanda]);
    });

    test('a day that crosses the river has both places', () {
      final places = placesOfDay(const ['P', 'Lindholmen', 'P']);
      expect(places, const [
        SchoolLocation.torslanda,
        SchoolLocation.lindholmen,
      ]);
    });

    test('a room the timetable does not name falls back', () {
      final places = placesOfDay(const ['P', 'Room 42']);
      expect(places, const [
        SchoolLocation.torslanda,
        SchoolLocation.lindholmen,
      ]);
    });

    test('no rooms at all is no places', () {
      expect(placesOfDay(const []), isEmpty);
    });
  });

  group('locationLabel', () {
    test('each campus is named the way the school writes it', () {
      expect(locationLabel(SchoolLocation.torslanda), 'Torslanda');
      expect(locationLabel(SchoolLocation.lindholmen), 'Lindholmen');
    });
  });
}
