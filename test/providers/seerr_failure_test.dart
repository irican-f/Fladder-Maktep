import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/api_result.dart';
import 'package:fladder/models/seerr/seerr_dashboard_model.dart';
import 'package:fladder/providers/seerr/seerr_failure.dart';
import 'package:fladder/providers/seerr_search_provider.dart';

void main() {
  group('seerrFailureOf', () {
    test('maps interceptor exceptions', () {
      expect(seerrFailureOf(const HttpException('Seerr server not configured')), SeerrFailure.notConfigured);
      expect(
        seerrFailureOf(const HttpException('Seerr API request failed: GET http://x\nError: boom')),
        SeerrFailure.unreachable,
      );
      expect(seerrFailureOf(const SocketException('no route')), SeerrFailure.unreachable);
    });

    test('maps status codes', () {
      expect(seerrFailureOf(const SeerrHttpError(401)), SeerrFailure.denied);
      expect(seerrFailureOf(const SeerrHttpError(403)), SeerrFailure.denied);
      expect(seerrFailureOf(const SeerrHttpError(404)), SeerrFailure.notFound);
      expect(seerrFailureOf(const SeerrHttpError(503)), SeerrFailure.server);
      expect(seerrFailureOf(ApiError(statusCode: 403, message: 'nope')), SeerrFailure.denied);
      expect(seerrFailureOf(const SeerrHttpError(409)), SeerrFailure.unknown);
    });

    test('anything else is unknown', () {
      expect(seerrFailureOf(null), SeerrFailure.unknown);
      expect(seerrFailureOf(Exception('x')), SeerrFailure.unknown);
    });
  });

  group('defaultSeerrRegion', () {
    const available = ['US', 'FR', 'DE', 'GB'];

    test('French app picks FR', () {
      expect(defaultSeerrRegion(locale: const Locale('fr'), available: available), 'FR');
    });

    test('country code wins over language', () {
      expect(defaultSeerrRegion(locale: const Locale('en', 'GB'), available: available), 'GB');
      expect(defaultSeerrRegion(locale: const Locale('en'), available: available), 'US');
    });

    test("Seerr user's own region wins", () {
      expect(defaultSeerrRegion(userRegion: 'de', locale: const Locale('fr'), available: available), 'DE');
      expect(defaultSeerrRegion(userRegion: '', locale: const Locale('fr'), available: available), 'FR');
    });

    test('unknown region falls back to US', () {
      expect(defaultSeerrRegion(locale: const Locale('ja'), available: available), 'US');
      expect(defaultSeerrRegion(locale: const Locale('fr'), available: const []), 'FR');
    });
  });

  test('dashboard model starts loading and empty, keeps or clears error', () {
    const model = SeerrDashboardModel();
    expect(model.loading, isTrue);
    expect(model.isEmpty, isTrue);
    final failed = model.copyWith(loading: false, error: () => const SeerrHttpError(500));
    expect(failed.error, isA<SeerrHttpError>());
    expect(failed.copyWith(loading: true).error, isA<SeerrHttpError>());
    expect(failed.copyWith(error: () => null).error, isNull);
  });
}
