/// The contract model [fromJson] builds from [json], or null when the JSON does not have its shape. A row
/// from the server is untrusted.
T? decodeOrNull<T>(
  T Function(Map<String, Object?>) fromJson,
  Map<String, Object?> json,
) {
  try {
    return fromJson(json);
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}
