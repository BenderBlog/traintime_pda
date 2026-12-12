// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

/// Compile-time build metadata injected via `--dart-define`.
///
/// Pass `--dart-define=BUILD_TAG=<tag>` when compiling (configured automatically
/// in GitHub Actions release workflows).
abstract final class BuildInfo {
  /// Raw GitHub tag injected at compile time via `--dart-define=BUILD_TAG=...`.
  static const String rawBuildTag = String.fromEnvironment('BUILD_TAG');

  /// Trimmed build tag, or empty string when not provided.
  static String get buildTag => rawBuildTag.trim();

  /// Whether a non-empty build tag was injected at compile time.
  static bool get hasBuildTag => buildTag.isNotEmpty;

  /// Returns [buildTag] if non-empty, otherwise [fallback].
  static String displayTag(String fallback) =>
      resolveTag(rawBuildTag, fallback);

  /// Pure helper for resolving a raw tag value with a fallback.
  static String resolveTag(String raw, String fallback) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? fallback : trimmed;
  }
}
