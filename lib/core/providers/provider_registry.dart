import '../models/enums.dart';
import 'azure_openai_image_adapter.dart';
import 'dashscope_image_adapter.dart';
import 'dashscope_qwen_image_adapter.dart';
import 'gemini_image_adapter.dart';
import 'image_edit_adapter.dart';
import 'mock_adapter.dart';
import 'openai_image_adapter.dart';
import 'volcengine_image_adapter.dart';

/// 协议适配器注册表。只返回应用已经真正实现的能力，避免让用户填写
/// 任意聊天模型 ID 就宣称其能修图。
class ProviderRegistry {
  ProviderRegistry({required CredentialResolver resolveCredential})
      : _adapters = <String, ImageEditAdapter>{
          ProtocolType.mock.id: const MockImageEditAdapter(),
          ProtocolType.openaiImages.id:
              OpenAiImageEditAdapter(resolveCredential: resolveCredential),
          ProtocolType.azureOpenai.id:
              AzureOpenAiImageAdapter(resolveCredential: resolveCredential),
          ProtocolType.dashscopeWanx.id:
              DashScopeWanxAdapter(resolveCredential: resolveCredential),
          ProtocolType.dashscopeQwenEdit.id:
              DashScopeQwenImageAdapter(resolveCredential: resolveCredential),
          ProtocolType.volcengineSeedream.id:
              VolcengineSeedreamAdapter(resolveCredential: resolveCredential),
          ProtocolType.googleGemini.id:
              GeminiImageAdapter(resolveCredential: resolveCredential),
        };

  final Map<String, ImageEditAdapter> _adapters;

  ImageEditAdapter adapterFor(ProtocolType type) {
    final ImageEditAdapter? adapter = _adapters[type.id];
    if (adapter == null) {
      throw AdapterException('unsupported_protocol', '尚未实现该协议适配器：${type.label}');
    }
    return adapter;
  }

  List<ProtocolType> get supportedProtocols => ProtocolType.values
      .where((t) => _adapters.containsKey(t.id))
      .toList(growable: false);
}
