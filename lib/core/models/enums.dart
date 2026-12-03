/// 已实现的图像编辑协议类型。只有这里列出的适配器才能被用户选择。
enum ProtocolType {
  mock,
  openaiImages,
  azureOpenai,
  dashscopeWanx,
  dashscopeQwenEdit,
  volcengineSeedream,
  googleGemini,
}

extension ProtocolTypeX on ProtocolType {
  String get id {
    switch (this) {
      case ProtocolType.mock:
        return 'mock';
      case ProtocolType.openaiImages:
        return 'openai_images';
      case ProtocolType.azureOpenai:
        return 'azure_openai';
      case ProtocolType.dashscopeWanx:
        return 'dashscope_wanx';
      case ProtocolType.dashscopeQwenEdit:
        return 'dashscope_qwen_edit';
      case ProtocolType.volcengineSeedream:
        return 'volcengine_seedream';
      case ProtocolType.googleGemini:
        return 'google_gemini';
    }
  }

  String get label {
    switch (this) {
      case ProtocolType.mock:
        return '本地 Mock（离线演示）';
      case ProtocolType.openaiImages:
        return 'OpenAI 图像编辑（/images/edits）';
      case ProtocolType.azureOpenai:
        return 'Azure OpenAI 图像编辑';
      case ProtocolType.dashscopeWanx:
        return '阿里云百炼 · 通义万相';
      case ProtocolType.dashscopeQwenEdit:
        return '阿里云百炼 · Qwen-Image-Edit';
      case ProtocolType.volcengineSeedream:
        return '火山引擎 · 即梦 Seedream';
      case ProtocolType.googleGemini:
        return 'Google Gemini 图像';
    }
  }

  String get description {
    switch (this) {
      case ProtocolType.mock:
        return '不联网生成一张示意结果，用于离线体验完整流程，不代表真实模型效果。';
      case ProtocolType.openaiImages:
        return '兼容 OpenAI Images Edits 协议的服务：/images/edits（multipart 上传，图像输入→图像输出）。';
      case ProtocolType.azureOpenai:
        return 'Azure OpenAI 图像编辑：/openai/deployments/{部署名}/images/edits，用 api-key 头鉴权。模型 ID 填「部署名」。';
      case ProtocolType.dashscopeWanx:
        return '阿里云百炼 · 通义万相图像编辑（异步任务，提交后轮询结果）。需 DashScope API Key。';
      case ProtocolType.dashscopeQwenEdit:
        return '阿里云百炼 · Qwen-Image-Edit（qwen-image-3.0-pro 等）：多模态生成同步接口，图片以 base64 提交。';
      case ProtocolType.volcengineSeedream:
        return '火山引擎方舟 · 即梦 Seedream 图像编辑（/api/v3/images/generations），图片以 base64 提交。';
      case ProtocolType.googleGemini:
        return 'Google Gemini 图像（gemini-2.5-flash-image 等）：generateContent 多模态，图片以 inline_data 提交。';
    }
  }

  bool get needsCredential => this != ProtocolType.mock;

  bool get needsBaseUrl => this != ProtocolType.mock;

  static ProtocolType fromId(String id) {
    return ProtocolType.values.firstWhere(
      (ProtocolType p) => p.id == id,
      orElse: () => ProtocolType.mock,
    );
  }
}

/// 生成任务状态机。
enum JobStatus {
  draft,
  queued,
  preprocessing,
  submitting,
  waiting,
  succeeded,
  failed,
  cancelled,
}

extension JobStatusX on JobStatus {
  bool get isTerminal =>
      this == JobStatus.succeeded || this == JobStatus.failed || this == JobStatus.cancelled;

  bool get isRunning =>
      this == JobStatus.preprocessing ||
      this == JobStatus.submitting ||
      this == JobStatus.waiting ||
      this == JobStatus.queued;

  String get label {
    switch (this) {
      case JobStatus.draft:
        return '草稿';
      case JobStatus.queued:
        return '排队中';
      case JobStatus.preprocessing:
        return '准备图片';
      case JobStatus.submitting:
        return '上传中';
      case JobStatus.waiting:
        return '等待模型';
      case JobStatus.succeeded:
        return '已完成';
      case JobStatus.failed:
        return '失败';
      case JobStatus.cancelled:
        return '已取消';
    }
  }
}
