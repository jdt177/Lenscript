import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/enums.dart';
import '../../core/models/generation_job.dart';
import '../../core/widgets/ls_card.dart';

class GenerationFailureDetails extends StatelessWidget {
  const GenerationFailureDetails({
    super.key,
    required this.job,
    this.engineName,
  });

  final GenerationJob job;
  final String? engineName;

  @override
  Widget build(BuildContext context) {
    final int? httpStatus = _httpStatus(job);
    final String? stage = _stageLabels.containsKey(job.failureStage)
        ? job.failureStage
        : _legacyStages[job.sanitizedErrorCode];
    final (problem, suggestion) = _explain(job, stage, httpStatus);
    final String? model = _diagnosticValue(job.modelId, _modelFormat);
    final String? requestId = _diagnosticValue(
      job.providerRequestId,
      _requestIdFormat,
    );
    final String? errorCode = _knownCode(job.sanitizedErrorCode);
    final DateTime? startedAt = job.requestStartedAt;
    final DateTime? finishedAt = job.requestFinishedAt;
    final List<(String, String)> fields = <(String, String)>[
      ('引擎', _engineLabel(job, engineName)),
      ('模型', model ?? '未记录'),
      ('创建时间', _localTime(job.createdAt)),
      if (startedAt != null) ('提交时间', _localTime(startedAt)),
      ('结束时间', _localTime(finishedAt ?? job.updatedAt)),
      ('任务阶段', _stageLabels[stage] ?? '未记录'),
      if (httpStatus != null) ('HTTP 状态码', '$httpStatus'),
      if (requestId != null) ('请求编号', requestId),
      if (job.retryCount > 0) ('自动重试次数', '${job.retryCount}'),
      if (errorCode != null) ('错误代码', errorCode),
    ];

    return LsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _entry('问题', problem),
          _entry('处理建议', suggestion),
          const SizedBox(height: AppSpacing.x1),
          const Divider(),
          const SizedBox(height: AppSpacing.x3),
          for (final (label, value) in fields) _entry(label, value),
          const SizedBox(height: AppSpacing.x1),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(
                AppSpacing.minTouchTarget,
                AppSpacing.minTouchTarget,
              ),
            ),
            icon: const Icon(Icons.content_copy_rounded),
            label: const Text('复制诊断信息'),
            onPressed: () async {
              final String text = <String>[
                job.status == JobStatus.cancelled ? '任务已取消' : '生成失败',
                '问题：$problem',
                '处理建议：$suggestion',
                for (final (label, value) in fields) '$label：$value',
              ].join('\n');
              await Clipboard.setData(ClipboardData(text: text));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('诊断信息已复制')));
            },
          ),
        ],
      ),
    );
  }

  Widget _entry(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.x3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.x1),
        Text(value, style: AppTypography.bodyStrong),
      ],
    ),
  );
}

const Map<String, String> _stageLabels = <String, String>{
  'preprocessing': '准备图片',
  'submission': '提交请求',
  'generation': '等待模型生成',
  'download': '下载结果',
  'storage': '保存到本机',
};

const Map<String, String> _legacyStages = <String, String>{
  'input_unreadable': 'preprocessing',
  'decode_failed': 'preprocessing',
  'bad_base_url': 'submission',
  'missing_credential': 'submission',
  'submit_failed': 'submission',
  'task_failed': 'generation',
  'bad_url': 'download',
  'result_download': 'download',
  'too_many_redirects': 'download',
};

const Map<String, (String, String)> _codeText = <String, (String, String)>{
  'missing_credential': ('当前引擎缺少 API Key。', '打开引擎设置，填入该服务的 API Key。'),
  'auth': ('服务拒绝了凭证或访问权限。', '检查引擎的 API Key、账号权限与模型授权。'),
  'bad_base_url': ('引擎的服务地址无效。', '在引擎设置中检查 Base URL 和接口协议。'),
  'protocol_unsupported': (
    '服务找不到请求的接口、模型或任务。',
    '检查 Base URL、协议和模型 ID。若已提交，在服务商控制台核对任务。',
  ),
  'unsupported_protocol': ('当前引擎协议暂不支持图像编辑。', '选择支持图像编辑的引擎，并核对接口协议。'),
  'payload_too_large': ('服务拒绝接收过大的图片。', '换用较小的图片，或降低图片尺寸后再试。'),
  'rate_limited': ('服务暂时限制了请求频率。', '等一会再试，或减少同时提交的图片数量。'),
  'server_error': ('服务端返回错误。', '查看服务状态。若请求可能已受理，先在服务商控制台核对任务。'),
  'network': ('应用与服务通信时发生网络错误。', '确认网络与 Base URL 可用。若请求可能已受理，先核对服务商任务记录。'),
  'timeout': ('等待服务响应超时。', '检查网络和服务状态。再次提交前，先在服务商控制台确认原任务状态。'),
  'tls': ('无法验证服务的 HTTPS 证书。', '检查服务地址、设备时间与服务端证书。'),
  'input_unreadable': ('应用无法读取选中的照片。', '重新选择照片，并确认应用仍能读取原图。'),
  'decode_failed': ('应用无法解码选中的照片。', '换用可正常打开的 JPEG 或 PNG 图片。'),
  'submit_failed': ('服务未返回可跟踪的任务编号。', '检查引擎与模型配置，并在服务商控制台核对是否已受理。'),
  'task_failed': ('服务返回了任务失败状态。', '在服务商控制台搜索此任务或请求编号，核对服务端记录。'),
  'bad_response': ('服务返回的结果格式无法解析。', '检查接口协议与模型是否匹配。若配置正确，凭请求编号查询服务商日志。'),
  'empty_result': ('服务没有返回可用的图片结果。', '检查模型是否支持图像编辑，并查看服务商任务记录。'),
  'empty_image': ('服务返回的图片数据为空。', '查看服务商任务记录，确认是否有可用的图片结果。'),
  'no_image': ('服务响应中没有图片。', '确认所选模型支持图像输出，并检查服务商任务记录。'),
  'bad_url': ('服务返回的图片下载地址无效。', '去服务商控制台查看成图，或用请求编号查询下载异常。'),
  'result_download': ('服务已返回结果，但应用未能下载图片。', '检查网络，或到服务商控制台查看成图。'),
  'too_many_redirects': ('图片下载地址重定向次数过多。', '用请求编号向服务商核对图片下载地址。'),
  'too_large': ('结果图片超过应用支持的大小。', '在服务商控制台获取原图，或调整输出尺寸。'),
};

(String, String) _explain(GenerationJob job, String? stage, int? httpStatus) {
  if (job.status == JobStatus.cancelled) {
    return (
      '应用已结束本地等待。',
      job.requestStartedAt == null
          ? '需要继续时，可以在生成页手动重试。'
          : '服务商可能已受理原请求。重新生成前，请先核对任务状态和用量。',
    );
  }
  final String? code = job.sanitizedErrorCode;
  // 旧版本会把服务端响应拼进错误文案。这里只识别固定文案，从不展示原值。
  final String? legacyMessage = job.sanitizedMessage;
  final bool timedOut =
      code == 'timeout' ||
      httpStatus == 408 ||
      httpStatus == 504 ||
      legacyMessage == '请求超时，请检查网络或稍后重试。';
  if (code == 'rate_limited' || httpStatus == 429) {
    if (legacyMessage == '服务余额或配额不足（429），请检查账户用量与计费设置。') {
      return ('服务余额不足或配额已用完。', '检查服务商账户余额、用量上限与计费设置。');
    }
    if (legacyMessage == '服务拒绝访问（429），请检查 API Key 与权限。') {
      return _codeText['auth']!;
    }
    if (stage == 'generation') {
      return ('服务暂时限制了查询生成结果的频率。', '原任务可能仍在运行。请先在服务商控制台查询进度，避免重复提交。');
    }
  }
  if (stage == 'storage') {
    return ('应用未能保存结果或写入作品记录。', '检查设备的可用空间。若服务已生成图片，可到服务商控制台查看。');
  }
  if (stage == 'download') {
    if (timedOut) return ('下载结果图片超时。', '检查网络，或先在服务商控制台查看成图。');
    if (code == null ||
        code == 'unexpected' ||
        code == 'network' ||
        code == 'rate_limited' ||
        _httpCode.hasMatch(code)) {
      return _codeText['result_download']!;
    }
  }
  if (timedOut) return _codeText['timeout']!;
  if (code == 'network' && legacyMessage == 'TLS 证书校验失败，请确认服务 HTTPS 证书有效。') {
    return _codeText['tls']!;
  }
  final (String, String)? known = _codeText[code];
  if (known != null) return known;
  return switch (httpStatus ?? 0) {
    400 || 422 => ('服务拒绝了请求参数。', '检查所选模型、图片格式和生成参数是否符合该服务的要求。'),
    401 || 403 => _codeText['auth']!,
    402 => ('服务要求付款或账户额度不足。', '检查服务商的余额和计费设置。'),
    404 => _codeText['protocol_unsupported']!,
    408 || 504 => _codeText['timeout']!,
    413 => _codeText['payload_too_large']!,
    429 => _codeText['rate_limited']!,
    >= 500 => _codeText['server_error']!,
    _ when stage == 'preprocessing' => (
      '应用未能准备待上传的图片。',
      '确认照片可正常打开，或重新选择 JPEG／PNG 图片。',
    ),
    _ when stage == 'submission' => (
      '应用未能确认任务已提交。',
      '检查引擎设置和网络，并在服务商控制台核对是否已受理。',
    ),
    _ when stage == 'generation' => (
      '应用未能获得模型生成结果。',
      '前往服务商控制台核对任务状态，再决定是否重新生成。',
    ),
    _ => ('这条任务没有可识别的失败原因。', '检查照片、设备空间与引擎设置。若问题持续，可复制本页诊断信息排查。'),
  };
}

final RegExp _httpCode = RegExp(r'^http_([1-5][0-9]{2})$');

int? _httpStatus(GenerationJob job) {
  final int? status = job.httpStatus;
  if (status != null && status >= 100 && status <= 599) return status;
  final String? value = _httpCode
      .firstMatch(job.sanitizedErrorCode ?? '')
      ?.group(1);
  return value == null ? null : int.parse(value);
}

String? _knownCode(String? code) {
  if (code == null) return null;
  if (code == 'cancelled' ||
      code == 'unexpected' ||
      _codeText.containsKey(code) ||
      _httpCode.hasMatch(code)) {
    return code;
  }
  return null;
}

String _engineLabel(GenerationJob job, String? engineName) {
  final String? safeName = _diagnosticValue(engineName, _engineFormat);
  if (safeName != null) return safeName;
  for (final ProtocolType protocol in ProtocolType.values) {
    if (protocol.id == job.adapterProtocol) return protocol.label;
  }
  return job.isMock ? ProtocolType.mock.label : '未记录';
}

final RegExp _engineFormat = RegExp(
  r'^[\p{L}\p{N} .·_()-]{1,64}$',
  unicode: true,
);
final RegExp _modelFormat = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:/-]{0,95}$');
final RegExp _requestIdFormat = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,95}$');
final RegExp _sensitiveValue = RegExp(
  r'://|^eyJ|(?:^|[ /:._-])(?:sk[-_]|gsk_|xai-|key[-_:]|api[-_ ]?key|aiza|akia|asia|xox[baprs]-|gh[pousr]_|bearer\b|token[-_:])',
  caseSensitive: false,
);
final RegExp _opaqueValue = RegExp(r'[A-Za-z0-9]{40,}');
final RegExp _hex = RegExp(r'^[0-9a-f]+$', caseSensitive: false);

String? _diagnosticValue(String? value, RegExp format) {
  if (value == null || value.length > 96 || value.contains(RegExp(r'[\r\n]'))) {
    return null;
  }
  final String text = value.trim();
  if (!format.hasMatch(text) || _sensitiveValue.hasMatch(text)) return null;
  if (_opaqueValue
      .allMatches(text)
      .any((match) => !_hex.hasMatch(match.group(0)!))) {
    return null;
  }
  return text;
}

String _localTime(DateTime time) =>
    time.toLocal().toIso8601String().split('.').first.replaceFirst('T', ' ');
