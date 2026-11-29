class HostProbeResponse {
  final bool ok;
  final int milliseconds;
  final String stage;
  final int? httpStatus;
  final String message;

  const HostProbeResponse({
    required this.ok,
    required this.milliseconds,
    required this.stage,
    this.httpStatus,
    this.message = '',
  });

  factory HostProbeResponse.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['http_status'];
    final httpStatus = rawStatus is num
        ? rawStatus.toInt()
        : int.tryParse('${rawStatus ?? ''}'.trim());
    return HostProbeResponse(
      ok: json['ok'] == true,
      milliseconds: (json['milliseconds'] as num?)?.toInt() ?? 0,
      stage: '${json['stage'] ?? (json['ok'] == true ? 'complete' : 'unknown')}'
          .trim(),
      httpStatus: httpStatus != null && httpStatus > 0 ? httpStatus : null,
      message: '${json['message'] ?? ''}'.trim(),
    );
  }
}
