/// Evaluation context passed to flag evaluations, mirroring the OpenFeature
/// `EvaluationContext` shape: an optional targeting key plus arbitrary
/// attributes.
class EvaluationContext {
  final String? targetingKey;
  final Map<String, Object?> attributes;

  const EvaluationContext({this.targetingKey, this.attributes = const {}});

  Map<String, Object?> toJson() => {
        if (targetingKey != null) 'targetingKey': targetingKey,
        ...attributes,
      };
}

/// OFREP resolution reasons, restricted to the wire-protocol enum (no
/// DEFAULT/CACHED/STALE/ERROR, unlike the general OpenFeature spec).
enum EvaluationReason { static_, targetingMatch, split, disabled, unknown }

EvaluationReason parseEvaluationReason(String? raw) {
  switch (raw) {
    case 'TARGETING_MATCH':
      return EvaluationReason.targetingMatch;
    case 'SPLIT':
      return EvaluationReason.split;
    case 'DISABLED':
      return EvaluationReason.disabled;
    case 'STATIC':
      return EvaluationReason.static_;
    default:
      return EvaluationReason.unknown;
  }
}

/// The outcome of evaluating a single flag: either a successful resolution
/// with a value/variant/reason, or a failure with an OFREP error code.
class Resolution<T> {
  final String key;
  final bool ok;
  final T? value;
  final String? variant;
  final EvaluationReason? reason;
  final String? errorCode;
  final String? errorDetails;

  const Resolution._({
    required this.key,
    required this.ok,
    this.value,
    this.variant,
    this.reason,
    this.errorCode,
    this.errorDetails,
  });

  factory Resolution.success({
    required String key,
    required T value,
    required String variant,
    required EvaluationReason reason,
  }) =>
      Resolution._(
        key: key,
        ok: true,
        value: value,
        variant: variant,
        reason: reason,
      );

  factory Resolution.failure({
    required String key,
    required String errorCode,
    required String errorDetails,
  }) =>
      Resolution._(
        key: key,
        ok: false,
        errorCode: errorCode,
        errorDetails: errorDetails,
      );
}
