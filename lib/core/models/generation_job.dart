import 'enums.dart';

/// 适配器明确拒绝本次提交时的进程内信息。
class SubmissionRateLimit {
  const SubmissionRateLimit({this.retryAfter});

  final Duration? retryAfter;
}

/// 一次生成任务的完整快照。点击生成的一刻冻结提示词 / 模型 / 参数，
/// 之后修改设置或 Skill 不会影响已提交任务。
class GenerationJob {
  const GenerationJob({
    required this.jobId,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
    required this.sourceLocalPath,
    this.sourceLocalPaths = const <String>[],
    this.resultLocalPath,
    this.selectedSkillId,
    this.selectedSkillVersion,
    this.originalPrompt = '',
    this.resolvedPrompt = '',
    this.negativePrompt,
    this.providerProfileId,
    this.adapterProtocol = '',
    this.modelId = '',
    this.supportedOptionsSnapshot = const <String, Object?>{},
    this.requestStartedAt,
    this.requestFinishedAt,
    this.sanitizedErrorCode,
    this.sanitizedMessage,
    this.failureStage,
    this.httpStatus,
    this.providerRequestId,
    this.retryCount = 0,
    this.parentJobId,
    this.isMock = false,
    this.sourceAssetReference,
    this.submissionRateLimit,
  });

  final String jobId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final JobStatus status;
  final String sourceLocalPath;

  /// 多图技能的全部输入图；单图任务为空，读取时用 [inputImagePaths] 兜底。
  final List<String> sourceLocalPaths;
  final String? resultLocalPath;
  final String? selectedSkillId;
  final String? selectedSkillVersion;
  final String originalPrompt;
  final String resolvedPrompt;
  final String? negativePrompt;
  final String? providerProfileId;
  final String adapterProtocol;
  final String modelId;
  final Map<String, Object?> supportedOptionsSnapshot;
  final DateTime? requestStartedAt;
  final DateTime? requestFinishedAt;
  final String? sanitizedErrorCode;
  final String? sanitizedMessage;
  final String? failureStage;
  final int? httpStatus;
  final String? providerRequestId;
  final int retryCount;
  final String? parentJobId;
  final bool isMock;
  final String? sourceAssetReference;

  /// 仅供队列判断本次返回，历史快照不序列化此字段。
  final SubmissionRateLimit? submissionRateLimit;

  bool get succeeded => status == JobStatus.succeeded;

  /// 本次生成实际使用的全部输入图。
  List<String> get inputImagePaths =>
      sourceLocalPaths.isEmpty ? <String>[sourceLocalPath] : sourceLocalPaths;

  GenerationJob copyWith({
    JobStatus? status,
    DateTime? updatedAt,
    String? resultLocalPath,
    DateTime? requestStartedAt,
    DateTime? requestFinishedAt,
    String? sanitizedErrorCode,
    String? sanitizedMessage,
    String? failureStage,
    int? httpStatus,
    String? providerRequestId,
    int? retryCount,
    bool clearError = false,
    bool clearRequestFinishedAt = false,
    SubmissionRateLimit? submissionRateLimit,
  }) {
    return GenerationJob(
      jobId: jobId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      status: status ?? this.status,
      sourceLocalPath: sourceLocalPath,
      sourceLocalPaths: sourceLocalPaths,
      resultLocalPath: resultLocalPath ?? this.resultLocalPath,
      selectedSkillId: selectedSkillId,
      selectedSkillVersion: selectedSkillVersion,
      originalPrompt: originalPrompt,
      resolvedPrompt: resolvedPrompt,
      negativePrompt: negativePrompt,
      providerProfileId: providerProfileId,
      adapterProtocol: adapterProtocol,
      modelId: modelId,
      supportedOptionsSnapshot: supportedOptionsSnapshot,
      requestStartedAt: requestStartedAt ?? this.requestStartedAt,
      requestFinishedAt: clearRequestFinishedAt
          ? null
          : (requestFinishedAt ?? this.requestFinishedAt),
      submissionRateLimit: submissionRateLimit,
      sanitizedErrorCode: clearError
          ? null
          : (sanitizedErrorCode ?? this.sanitizedErrorCode),
      sanitizedMessage: clearError
          ? null
          : (sanitizedMessage ?? this.sanitizedMessage),
      failureStage: clearError ? null : (failureStage ?? this.failureStage),
      httpStatus: clearError ? null : (httpStatus ?? this.httpStatus),
      providerRequestId: clearError
          ? null
          : (providerRequestId ?? this.providerRequestId),
      retryCount: retryCount ?? this.retryCount,
      parentJobId: parentJobId,
      isMock: isMock,
      sourceAssetReference: sourceAssetReference,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'jobId': jobId,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'status': status.name,
    'sourceLocalPath': sourceLocalPath,
    'sourceLocalPaths': sourceLocalPaths,
    'resultLocalPath': resultLocalPath,
    'selectedSkillId': selectedSkillId,
    'selectedSkillVersion': selectedSkillVersion,
    'originalPrompt': originalPrompt,
    'resolvedPrompt': resolvedPrompt,
    'negativePrompt': negativePrompt,
    'providerProfileId': providerProfileId,
    'adapterProtocol': adapterProtocol,
    'modelId': modelId,
    'supportedOptionsSnapshot': supportedOptionsSnapshot,
    'requestStartedAt': requestStartedAt?.toIso8601String(),
    'requestFinishedAt': requestFinishedAt?.toIso8601String(),
    'sanitizedErrorCode': sanitizedErrorCode,
    'sanitizedMessage': sanitizedMessage,
    'failureStage': failureStage,
    'httpStatus': httpStatus,
    'providerRequestId': providerRequestId,
    'retryCount': retryCount,
    'parentJobId': parentJobId,
    'isMock': isMock,
    'sourceAssetReference': sourceAssetReference,
  };

  static GenerationJob fromMap(Map<String, Object?> m) {
    return GenerationJob(
      jobId: (m['jobId'] as String?) ?? '',
      createdAt: _parse(m['createdAt'] as String?),
      updatedAt: _parse(m['updatedAt'] as String?),
      status: JobStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => JobStatus.draft,
      ),
      sourceLocalPath: (m['sourceLocalPath'] as String?) ?? '',
      sourceLocalPaths: ((m['sourceLocalPaths'] as List<Object?>?) ??
              const <Object?>[])
          .map((e) => e.toString())
          .toList(),
      resultLocalPath: m['resultLocalPath'] as String?,
      selectedSkillId: m['selectedSkillId'] as String?,
      selectedSkillVersion: m['selectedSkillVersion'] as String?,
      originalPrompt: (m['originalPrompt'] as String?) ?? '',
      resolvedPrompt: (m['resolvedPrompt'] as String?) ?? '',
      negativePrompt: m['negativePrompt'] as String?,
      providerProfileId: m['providerProfileId'] as String?,
      adapterProtocol: (m['adapterProtocol'] as String?) ?? '',
      modelId: (m['modelId'] as String?) ?? '',
      supportedOptionsSnapshot:
          (m['supportedOptionsSnapshot'] as Map?)?.cast<String, Object?>() ??
          const <String, Object?>{},
      requestStartedAt: m['requestStartedAt'] != null
          ? _parse(m['requestStartedAt'] as String?)
          : null,
      requestFinishedAt: m['requestFinishedAt'] != null
          ? _parse(m['requestFinishedAt'] as String?)
          : null,
      sanitizedErrorCode: m['sanitizedErrorCode'] as String?,
      sanitizedMessage: m['sanitizedMessage'] as String?,
      failureStage: m['failureStage'] as String?,
      httpStatus: m['httpStatus'] as int?,
      providerRequestId: m['providerRequestId'] as String?,
      retryCount: m['retryCount'] as int? ?? 0,
      parentJobId: m['parentJobId'] as String?,
      isMock: (m['isMock'] as bool?) ?? false,
      sourceAssetReference: m['sourceAssetReference'] as String?,
    );
  }

  static DateTime _parse(String? s) =>
      (s != null ? DateTime.tryParse(s) : null) ?? DateTime.now();
}
