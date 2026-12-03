import 'dart:collection';
import 'dart:math' as math;

import '../models/enums.dart';
import '../models/generation_job.dart';
import '../models/provider_profile.dart';

typedef GenerationEngine = ({
  ProtocolType protocol,
  String endpoint,
  String model,
  bool magpie,
});

GenerationEngine generationEngine(ProviderProfile profile, GenerationJob job) {
  final ProtocolType protocol = profile.protocolType;
  final String defaultEndpoint = switch (protocol) {
    ProtocolType.dashscopeWanx ||
    ProtocolType.dashscopeQwenEdit => 'https://dashscope.aliyuncs.com',
    ProtocolType.volcengineSeedream => 'https://ark.cn-beijing.volces.com',
    ProtocolType.googleGemini => 'https://generativelanguage.googleapis.com',
    _ => '',
  };
  final String defaultModel = switch (protocol) {
    ProtocolType.dashscopeWanx => 'wanx2.1-imageedit',
    ProtocolType.dashscopeQwenEdit => 'qwen-image-3.0-pro',
    ProtocolType.volcengineSeedream => 'doubao-seededit-3-0-i2i-250628',
    ProtocolType.googleGemini => 'gemini-2.5-flash-image',
    _ => '',
  };
  final String configuredModel =
      (protocol == ProtocolType.openaiImages ? job.modelId : profile.modelId)
          .trim();
  final String model = configuredModel.isEmpty ? defaultModel : configuredModel;
  final String base = profile.baseUrl.trim();
  final String endpoint = (base.isEmpty ? defaultEndpoint : base).replaceFirst(
    RegExp(r'/+$'),
    '',
  );
  final Uri? uri = Uri.tryParse(endpoint);
  // 仅内置预设地址或显式标记 Magpie 的兼容配置采用实测起始值。
  final bool knownMagpieHost = const <String>{
    '100.91.111.0',
    '127.0.0.1',
    'localhost',
  }.contains(uri?.host);
  final bool magpie =
      protocol == ProtocolType.openaiImages &&
      (uri?.scheme == 'http' || uri?.scheme == 'https') &&
      uri?.port == 3425 &&
      uri?.path == '/v1' &&
      model.startsWith('codex/gpt-image-') &&
      (knownMagpieHost ||
          RegExp(
            r'\bmagpie\b',
            caseSensitive: false,
          ).hasMatch(profile.displayName));
  return (
    protocol: protocol,
    endpoint: magpie && knownMagpieHost
        ? 'magpie'
        : (uri?.toString() ?? endpoint),
    model: magpie ? '' : model,
    magpie: magpie,
  );
}

/// 同服务端点、同模型共享在途限制和提交限额。
class GenerationThrottle {
  factory GenerationThrottle(GenerationEngine engine, int maxConcurrent) {
    if (engine.protocol == ProtocolType.dashscopeWanx &&
        engine.model == 'wanx2.1-imageedit') {
      return GenerationThrottle._(
        limit: 2,
        ceiling: 2,
        submissionsPerWindow: 2,
        window: const Duration(seconds: 1),
      );
    }
    if (engine.protocol == ProtocolType.dashscopeQwenEdit &&
        engine.model == 'qwen-image-3.0-pro') {
      return GenerationThrottle._(
        limit: 2,
        ceiling: maxConcurrent,
        submissionsPerWindow: 5,
        window: const Duration(minutes: 1),
      );
    }
    return GenerationThrottle._(
      limit: engine.magpie ? 6 : 2,
      ceiling: maxConcurrent,
    );
  }

  GenerationThrottle._({
    required int limit,
    required int ceiling,
    int submissionsPerWindow = 0,
    Duration window = Duration.zero,
  }) : _limit = limit,
       _ceiling = ceiling,
       _submissionsPerWindow = submissionsPerWindow,
       _window = window;

  final int _ceiling;
  final int _submissionsPerWindow;
  final Duration _window;
  final Queue<DateTime> _submissions = Queue<DateTime>();

  int _limit;
  int inFlight = 0;
  int submitted = 0;
  int pendingRateLimits = 0;
  int epoch = 0;
  int _rateLimitStreak = 0;
  int _successes = 0;
  DateTime? _cooldownUntil;

  bool get hasSlot => inFlight < _limit && pendingRateLimits == 0;
  bool get canSubmit => submitted < _limit && pendingRateLimits == 0;

  DateTime? get nextSubmissionAt {
    final DateTime? cooldown = _cooldownUntil;
    if (_submissions.isEmpty || _submissions.length < _submissionsPerWindow) {
      return cooldown;
    }
    final DateTime windowEnd = _submissions.first.add(_window);
    return cooldown != null && cooldown.isAfter(windowEnd)
        ? cooldown
        : windowEnd;
  }

  void recordSubmission(DateTime now) {
    if (_submissionsPerWindow == 0) return;
    if (_submissions.length == _submissionsPerWindow) {
      _submissions.removeFirst();
    }
    _submissions.addLast(now);
  }

  void recordSuccess(int submissionEpoch) {
    if (submissionEpoch != epoch) return;
    _rateLimitStreak = 0;
    if (_limit < _ceiling && ++_successes >= _limit) {
      _limit++;
      _successes = 0;
    }
  }

  void recordRateLimit(
    DateTime now,
    Duration? retryAfter,
    int submissionEpoch,
  ) {
    if (submissionEpoch == epoch) {
      epoch++;
      _limit = math.max(1, _limit ~/ 2);
      _successes = 0;
      _rateLimitStreak = math.min(_rateLimitStreak + 1, 5);
    }
    final Duration fallback = Duration(
      seconds: math.min(30, 1 << _rateLimitStreak),
    );
    final Duration delay = retryAfter != null && retryAfter > Duration.zero
        ? retryAfter
        : fallback;
    final DateTime latest = DateTime.fromMillisecondsSinceEpoch(
      8640000000000000,
      isUtc: true,
    );
    final DateTime until = delay >= latest.difference(now)
        ? latest
        : now.add(delay);
    final DateTime? alreadyUntil = _cooldownUntil;
    if (alreadyUntil == null || until.isAfter(alreadyUntil)) {
      _cooldownUntil = until;
    }
  }
}
