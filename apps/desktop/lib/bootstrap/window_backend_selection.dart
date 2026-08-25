enum WindowBackendSelection { legacy, direct }

WindowBackendSelection resolveWindowBackend(Map<String, String> environment) {
  final value = environment['OPEN_DEX_WINDOW_BACKEND']?.trim().toLowerCase();
  return switch (value) {
    null || '' || 'legacy' => WindowBackendSelection.legacy,
    'direct' => WindowBackendSelection.direct,
    _ => throw ArgumentError.value(
      value,
      'OPEN_DEX_WINDOW_BACKEND',
      'must be legacy or direct',
    ),
  };
}
