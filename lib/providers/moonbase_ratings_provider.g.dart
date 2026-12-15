// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'moonbase_ratings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Ratings from Moonbase (`/Moonfin/MdbList/Ratings`), kept for the session so a poster that scrolls back
/// is not fetched again. No plugin (404), `success: false` or a network error all give an empty list,
/// remembered like any other answer.

@ProviderFor(moonbaseRatings)
final moonbaseRatingsProvider = MoonbaseRatingsFamily._();

/// Ratings from Moonbase (`/Moonfin/MdbList/Ratings`), kept for the session so a poster that scrolls back
/// is not fetched again. No plugin (404), `success: false` or a network error all give an empty list,
/// remembered like any other answer.

final class MoonbaseRatingsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MdbRating>>,
          List<MdbRating>,
          FutureOr<List<MdbRating>>
        >
    with $FutureModifier<List<MdbRating>>, $FutureProvider<List<MdbRating>> {
  /// Ratings from Moonbase (`/Moonfin/MdbList/Ratings`), kept for the session so a poster that scrolls back
  /// is not fetched again. No plugin (404), `success: false` or a network error all give an empty list,
  /// remembered like any other answer.
  MoonbaseRatingsProvider._({
    required MoonbaseRatingsFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'moonbaseRatingsProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$moonbaseRatingsHash();

  @override
  String toString() {
    return r'moonbaseRatingsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<MdbRating>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MdbRating>> create(Ref ref) {
    final argument = this.argument as (String, String);
    return moonbaseRatings(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is MoonbaseRatingsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$moonbaseRatingsHash() => r'f6c265596359342fb229532a412738c0e1aecf4f';

/// Ratings from Moonbase (`/Moonfin/MdbList/Ratings`), kept for the session so a poster that scrolls back
/// is not fetched again. No plugin (404), `success: false` or a network error all give an empty list,
/// remembered like any other answer.

final class MoonbaseRatingsFamily extends $Family
    with
        $FunctionalFamilyOverride<FutureOr<List<MdbRating>>, (String, String)> {
  MoonbaseRatingsFamily._()
    : super(
        retry: null,
        name: r'moonbaseRatingsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Ratings from Moonbase (`/Moonfin/MdbList/Ratings`), kept for the session so a poster that scrolls back
  /// is not fetched again. No plugin (404), `success: false` or a network error all give an empty list,
  /// remembered like any other answer.

  MoonbaseRatingsProvider call(String type, String tmdbId) =>
      MoonbaseRatingsProvider._(argument: (type, tmdbId), from: this);

  @override
  String toString() => r'moonbaseRatingsProvider';
}
