import 'dart:io';

import 'package:flow_gtc/flow_gtc.dart';
import 'package:test/test.dart';

void main() {
  group('parseGtcClassList', () {
    test('parses legacy links regardless of query parameter order', () {
      final classes = parseGtcClassList(_fixture('classes.html'));

      expect(classes, hasLength(3));
      expect(classes[0].code, 'In1');
      expect(classes[0].displayName, 'In1>');
      expect(classes[1].code, 'T1a');
      expect(classes[2].code, 'Söder');
      expect(classes[2].displayName, 'Söder>');
    });

    test(
      'deduplicates class codes while preserving the first display name',
      () {
        const html = '''
        <a href="kalender.asp?klass=In1">Första In1></a>
        <a href="kalender.asp?v=48&klass=In1#47">Duplicerad In1></a>
        <a href="provschema.asp">Tillbaka</a>
      ''';

        final classes = parseGtcClassList(html);

        expect(classes, hasLength(1));
        expect(classes.single.code, 'In1');
        expect(classes.single.displayName, 'Första In1>');
      },
    );

    test('returns an empty list for a document without class links', () {
      expect(
        parseGtcClassList('<html><body>No classes</body></html>'),
        isEmpty,
      );
    });

    test('skips class links with invalid codes', () {
      const html = '''
        <a href="kalender.asp?klass=In1">In1></a>
        <a href="kalender.asp?klass=In%201">Invalid whitespace</a>
        <a href="kalender.asp?klass=../T1b">Invalid path</a>
      ''';

      final classes = parseGtcClassList(html);

      expect(classes.map((item) => item.code), <String>['In1']);
    });
  });

  group('parseGtcSchedule', () {
    test('rejects invalid class codes before parsing', () {
      expect(
        () => parseGtcSchedule(_fixture('schedule.html'), '../T1b'),
        throwsArgumentError,
      );
      expect(
        () => parseGtcSchedule(_fixture('schedule.html'), ' In1'),
        throwsArgumentError,
      );
    });

    test('parses the legacy schedule shape and preserves Swedish text', () {
      final schedule = parseGtcSchedule(_fixture('schedule.html'), 'In1');

      expect(schedule.isValid, isTrue, reason: schedule.validationError);
      expect(schedule.classCode, 'In1');
      expect(schedule.clazz.code, 'In1');
      expect(schedule.items, hasLength(8));

      final submission = _activityWithTitle(schedule, 'Music and Lyrics');
      expect(submission.type, GtcActivityType.submission);
      expect(submission.teacher, 'Susanne Larsson');
      expect(
        submission.registrationTimestamp,
        DateTime(2026, 8, 18, 10, 58, 37),
      );
      expect(submission.id, 'registered:2026-08-18T10:58:37|0');
    });

    test('accepts the current English month labels', () {
      final schedule = parseGtcSchedule(
        _fixture('schedule_english_months.html'),
        'In1',
      );

      expect(schedule.isValid, isTrue, reason: schedule.validationError);
      expect(schedule.items, hasLength(1));
      expect(schedule.items.single.date, DateTime(2026, 10, 30));
      expect(schedule.items.single.activity.title, 'Engelska prov');
    });

    test('extracts plain bold, colored, and combined category headings', () {
      final schedule = parseGtcSchedule(_fixture('schedule.html'), 'In1');

      final essay = _activityWithTitle(schedule, 'Reportage språksociologi');
      expect(essay.type, GtcActivityType.thesis);

      final combined = _activityWithTitle(
        schedule,
        'Presentation av kulbaneprojektet',
      );
      expect(combined.type, GtcActivityType.submission);
      expect(combined.combinedTypes, <GtcActivityType>[
        GtcActivityType.presentation,
      ]);
      expect(combined.typeLabels, <String>['Inlämning', 'Presentation']);
    });

    test(
      'retains an unknown category label instead of dropping the activity',
      () {
        final schedule = parseGtcSchedule(_fixture('schedule.html'), 'In1');
        final unknown = _activityWithTitle(schedule, 'Fältövning');

        expect(unknown.type.name, 'unknown');
        expect(unknown.type.label, 'Laboration');
        expect(unknown.teacher, 'Joakim Ferring');
        expect(unknown.id, 'week:2026-W36-3|0');
      },
    );

    test('retains an activity that has no category heading', () {
      const html = '''
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9<br>Övning utan kategori</td>
          <td valign=top width=250>Tor 3/9</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      ''';

      final schedule = parseGtcSchedule(
        html,
        'In1',
        referenceDate: DateTime(2026, 9, 2),
      );

      expect(schedule.isValid, isTrue, reason: schedule.validationError);
      expect(schedule.items.single.activity.title, 'Övning utan kategori');
      expect(schedule.items.single.activity.type, GtcActivityType.unknown);
      expect(schedule.items.single.activity.id, 'week:2026-W36-3|0');
    });

    test(
      'uses an occurrence ordinal to distinguish activities on one date',
      () {
        final schedule = parseGtcSchedule(_fixture('schedule.html'), 'In1');
        final sameDay = schedule.items
            .where((item) => item.date == DateTime(2026, 10, 2))
            .toList();

        expect(sameDay, hasLength(2));
        expect(sameDay[0].activity.id, endsWith('|0'));
        expect(sameDay[1].activity.id, endsWith('|1'));
        expect(sameDay[0].activity.id, isNot(sameDay[1].activity.id));
        expect(sameDay[0].activity.title, contains('grupp A'));
        expect(sameDay[1].activity.title, contains('grupp B'));
      },
    );

    test('keeps activity identities unique across date cells', () {
      const html = '''
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Prov</b><br>Prov A<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>2026-08-18 10:15:00</span></div></td>
          <td valign=top width=250>Fre 4/9<br><b>Prov</b><br>Prov B<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>2026-08-18 10:15:00</span></div></td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      ''';

      final schedule = parseGtcSchedule(html, 'In1');
      final identities = schedule.items
          .map((item) => item.activity.id)
          .toList(growable: false);

      expect(schedule.isValid, isTrue, reason: schedule.validationError);
      expect(identities, hasLength(2));
      expect(identities.toSet(), hasLength(2));
    });

    test('infers the calendar year and increments it at New Year', () {
      final schedule = parseGtcSchedule(_fixture('schedule.html'), 'In1');

      expect(
        schedule.items.any(
          (item) =>
              item.date == DateTime(2026, 10, 1) &&
              item.activity.title.contains('APL-uppgift'),
        ),
        isTrue,
      );
      expect(
        schedule.items.any(
          (item) =>
              item.date == DateTime(2026, 12, 24) &&
              item.activity.type == GtcActivityType.submission,
        ),
        isTrue,
      );
      expect(
        schedule.items.any(
          (item) =>
              item.date == DateTime(2027, 1, 5) &&
              item.activity.combinedTypes.contains(
                GtcActivityType.presentation,
              ),
        ),
        isTrue,
      );
    });

    test('handles an omitted week 52 when the year rolls over', () {
      final schedule = parseGtcSchedule(_fixture('year_rollover.html'), 'In1');

      expect(schedule.isValid, isTrue, reason: schedule.validationError);
      expect(schedule.items.single.date, DateTime(2027, 1, 6));
      expect(schedule.items.single.activity.type, GtcActivityType.presentation);
      expect(
        schedule.items.single.activity.registrationTimestamp,
        DateTime(2026, 11, 20, 8, 30),
      );
    });

    test('does not expose month labels as activities', () {
      final schedule = parseGtcSchedule(_fixture('schedule.html'), 'In1');

      expect(
        schedule.items.map((item) => item.activity.title),
        isNot(contains(anyOf('Oktober', 'Januari'))),
      );
    });

    test('accepts a complete schedule with no activities as valid', () {
      final schedule = parseGtcSchedule(_fixture('empty_schedule.html'), 'In1');

      expect(schedule.isValid, isTrue, reason: schedule.validationError);
      expect(schedule.items, isEmpty);
    });

    test('marks a truncated schedule as invalid', () {
      final schedule = parseGtcSchedule(
        _fixture('malformed_schedule.html'),
        'In1',
      );

      expect(schedule.isValid, isFalse);
      expect(schedule.items, isEmpty);
      expect(schedule.validationError, contains('instead of seven'));
    });

    test('marks a document without week rows as invalid', () {
      final schedule = parseGtcSchedule(
        '<html><body><p>Not a schedule</p></body></html>',
        'In1',
      );

      expect(schedule.isValid, isFalse);
      expect(schedule.validationError, contains('week rows'));
    });

    test('rejects a date whose weekday does not match its column', () {
      const html = '''
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Tis 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      ''';

      final schedule = parseGtcSchedule(html, 'In1');

      expect(schedule.isValid, isFalse);
      expect(schedule.validationError, contains('weekday'));
    });

    test('rejects a month label that contradicts the date', () {
      const html = '''
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250><span class=headmanad>Oktober</span><br>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      ''';

      final schedule = parseGtcSchedule(html, 'In1');

      expect(schedule.isValid, isFalse);
      expect(schedule.validationError, contains('month label'));
    });

    test('rejects a malformed registration timestamp', () {
      const html = '''
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Prov</b><br>Provets innehåll<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>inte-ett-datum</span></div></td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      ''';

      final schedule = parseGtcSchedule(html, 'In1');

      expect(schedule.isValid, isFalse);
      expect(schedule.items, isEmpty);
    });

    test('rejects an overflowing registration timestamp', () {
      const html = '''
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Prov</b><br>Provets innehåll<div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>2026-02-30 10:15:00</span></div></td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      ''';

      final schedule = parseGtcSchedule(html, 'In1');

      expect(schedule.isValid, isFalse);
      expect(schedule.items, isEmpty);
    });

    test('strict parsing throws a typed parse exception', () {
      expect(
        () =>
            parseGtcScheduleOrThrow(_fixture('malformed_schedule.html'), 'In1'),
        throwsA(isA<GtcParseException>()),
      );
    });

    test('requires a reference year when no timestamp provides one', () {
      const html = '''
        <table><tr>
          <td valign=top><a>v.36</a></td>
          <td valign=top width=250>Mån 31/8</td>
          <td valign=top width=250>Tis 1/9</td>
          <td valign=top width=250>Ons 2/9</td>
          <td valign=top width=250>Tor 3/9<br><b>Laboration</b><br>Övning utan tidsstämpel</td>
          <td valign=top width=250>Fre 4/9</td>
          <td valign=top width=250>Lör 5/9</td>
          <td valign=top width=250>Sön 6/9</td>
        </tr></table>
      ''';

      final ambiguous = parseGtcSchedule(html, 'In1');
      expect(ambiguous.isValid, isFalse);
      expect(ambiguous.validationError, contains('ambiguous'));

      final resolved = parseGtcSchedule(
        html,
        'In1',
        referenceDate: DateTime(2026, 9, 2),
      );
      expect(resolved.isValid, isTrue, reason: resolved.validationError);
      expect(resolved.items.single.date, DateTime(2026, 9, 3));
      expect(resolved.items.single.activity.id, 'week:2026-W36-4|0');
    });

    test('keeps activity identity when descriptive fields are corrected', () {
      final original = parseGtcSchedule(_fixture('schedule.html'), 'In1');
      final corrected = parseGtcSchedule(
        _fixture('schedule.html').replaceFirst(
          'Music and Lyrics – analys',
          'Music and Lyrics – corrected title',
        ),
        'In1',
      );

      final originalActivity = _activityWithTitle(original, 'Music and Lyrics');
      final correctedActivity = _activityWithTitle(
        corrected,
        'Music and Lyrics',
      );

      expect(correctedActivity.id, originalActivity.id);
      expect(correctedActivity.title, isNot(originalActivity.title));
    });
  });
}

GtcActivity _activityWithTitle(GtcSchedule schedule, String titlePart) {
  return schedule.items
      .map((item) => item.activity)
      .firstWhere((activity) => activity.title.contains(titlePart));
}

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();
