import 'package:material_ui/material_ui.dart';

import 'package:fladder/providers/seerr/seerr_failure.dart';
import 'package:fladder/util/localization_helper.dart';

/// Plain-language message for a failed Seerr call, never the raw exception.
String seerrFailureText(BuildContext context, Object? error) => switch (seerrFailureOf(error)) {
  SeerrFailure.notConfigured => context.localized.seerrErrorNotConfigured,
  SeerrFailure.unreachable => context.localized.seerrErrorUnreachable,
  SeerrFailure.denied => context.localized.seerrErrorDenied,
  SeerrFailure.notFound => context.localized.seerrErrorNotFound,
  SeerrFailure.server => context.localized.seerrErrorServer,
  SeerrFailure.unknown => context.localized.seerrErrorUnknown,
};
