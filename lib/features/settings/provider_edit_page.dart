import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/enums.dart';
import '../../core/models/provider_profile.dart';
import '../../core/widgets/primary_button.dart';

class ProviderEditPage extends StatefulWidget {
  const ProviderEditPage({super.key, this.profile, this.prefill});
  final ProviderProfile? profile;

  /// 仅用于「新建」时预填表单（不当作已有配置编辑）。
  final ProviderProfile? prefill;

  @override
  State<ProviderEditPage> createState() => _ProviderEditPageState();
}

class _ProviderEditPageState extends State<ProviderEditPage> {
  late final TextEditingController _name;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _key;
  late ProtocolType _protocol;
  late bool _isDefault;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final ProviderProfile? p = widget.profile ?? widget.prefill;
    _protocol = p?.protocolType ?? ProtocolType.openaiImages;
    _name = TextEditingController(text: p?.displayName ?? '');
    _baseUrl = TextEditingController(text: p?.baseUrl ?? _defaultBaseUrl(_protocol));
    _model = TextEditingController(text: p?.modelId ?? _defaultModel(_protocol));
    _key = TextEditingController();
    _isDefault = p?.isDefault ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  static String _defaultBaseUrl(ProtocolType p) {
    switch (p) {
      case ProtocolType.mock:
        return '';
      case ProtocolType.openaiImages:
        return 'https://api.openai.com/v1';
      case ProtocolType.azureOpenai:
        return 'https://你的资源名.openai.azure.com';
      case ProtocolType.dashscopeWanx:
        return 'https://dashscope.aliyuncs.com';
      case ProtocolType.dashscopeQwenEdit:
        return 'https://dashscope.aliyuncs.com';
      case ProtocolType.volcengineSeedream:
        return 'https://ark.cn-beijing.volces.com';
      case ProtocolType.googleGemini:
        return 'https://generativelanguage.googleapis.com';
    }
  }

  static String _defaultModel(ProtocolType p) {
    switch (p) {
      case ProtocolType.mock:
        return 'mock-v1';
      case ProtocolType.openaiImages:
        // gpt-image-1 已于 2026-10-23 下线，不再预填，按服务实际模型填写。
        return '';
      case ProtocolType.azureOpenai:
        return '';
      case ProtocolType.dashscopeWanx:
        return 'wanx2.1-imageedit';
      case ProtocolType.dashscopeQwenEdit:
        return 'qwen-image-3.0-pro';
      case ProtocolType.volcengineSeedream:
        return 'doubao-seededit-3-0-i2i-250628';
      case ProtocolType.googleGemini:
        return 'gemini-2.5-flash-image';
    }
  }

  Future<void> _save() async {
    final AppServices s = AppScope.of(context);
    if (_name.text.trim().isEmpty) {
      _toast('请填写展示名');
      return;
    }
    if (_protocol.needsBaseUrl) {
      final Uri? uri = Uri.tryParse(_baseUrl.text.trim());
      final String scheme = (uri?.scheme ?? '').toLowerCase();
      final bool isHttps = scheme == 'https';
      final bool isPrivateHttp = scheme == 'http' && _isPrivateHost(uri?.host ?? '');
      if (uri == null || !(isHttps || isPrivateHttp)) {
        _toast('Base URL 需为 https；或私有网段 / Tailscale 的 http 地址（如 100.x / 192.168.x / 10.x）');
        return;
      }
    }
    if (_protocol.needsBaseUrl && _model.text.trim().isEmpty) {
      _toast('请填写模型 ID');
      return;
    }
    final String id = widget.profile?.id ?? AppController.newProviderId();
    final String? credId = _protocol.needsCredential
        ? (widget.profile?.credentialId ?? AppController.credentialIdFor(id))
        : null;
    final ProviderProfile profile = ProviderProfile(
      id: id,
      displayName: _name.text.trim(),
      protocolType: _protocol,
      modelId: _protocol.needsBaseUrl ? _model.text.trim() : (_model.text.trim().isEmpty ? 'mock-v1' : _model.text.trim()),
      baseUrl: _protocol.needsBaseUrl ? _baseUrl.text.trim() : '',
      credentialId: credId,
      isDefault: _isDefault || (widget.profile?.isDefault ?? false),
      capabilities: const <String>['image_input', 'image_output', 'image_edit'],
    );
    await s.controller.upsertProvider(
      profile,
      apiKey: _protocol.needsCredential && _key.text.trim().isNotEmpty ? _key.text.trim() : null,
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  static String _modelHint(ProtocolType p) {
    switch (p) {
      case ProtocolType.openaiImages:
        return '例如：gpt-image-2（按服务当前模型填写）';
      case ProtocolType.azureOpenai:
        return '例如：你的部署名';
      default:
        final String d = _defaultModel(p);
        return d.isEmpty ? '请填写模型 ID' : '例如：$d';
    }
  }

  /// 判断是否为允许明文 http 的私有地址（本机 / 局域网 / Tailscale 网段）。
  static bool _isPrivateHost(String host) {
    final String h = host.toLowerCase().trim();
    if (h.isEmpty) return false;
    if (h == 'localhost' || h == '127.0.0.1') return true;
    if (h.endsWith('.ts.net') || h.endsWith('.local') || h.endsWith('.lan')) return true;
    final List<int>? ip = _parseIpv4(h);
    if (ip == null) return false;
    if (ip[0] == 127) return true;
    if (ip[0] == 10) return true;
    if (ip[0] == 192 && ip[1] == 168) return true;
    if (ip[0] == 172 && ip[1] >= 16 && ip[1] <= 31) return true;
    // 100.64.0.0/10（CGNAT，Tailscale 常用 100.x）
    if (ip[0] == 100 && ip[1] >= 64 && ip[1] <= 127) return true;
    return false;
  }

  static List<int>? _parseIpv4(String host) {
    final List<String> parts = host.split('.');
    if (parts.length != 4) return null;
    final List<int> out = <int>[];
    for (final String part in parts) {
      final int? v = int.tryParse(part);
      if (v == null || v < 0 || v > 255) return null;
      out.add(v);
    }
    return out;
  }

  void _toast(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.profile == null ? '添加配置' : '编辑配置')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: <Widget>[
          const Text('展示名', style: AppTypography.caption),
          const SizedBox(height: 6),
          TextField(controller: _name, decoration: const InputDecoration(hintText: '例如：我的修图服务')),
          const SizedBox(height: AppSpacing.x4),
          const Text('协议类型', style: AppTypography.caption),
          const SizedBox(height: 6),
          DropdownButtonFormField<ProtocolType>(
            value: _protocol,
            isExpanded: true,
            items: ProtocolType.values
                .map((p) => DropdownMenuItem<ProtocolType>(
                      value: p,
                      child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (ProtocolType? v) {
              if (v == null) return;
              final String oldBase = _defaultBaseUrl(_protocol);
              final String oldModel = _defaultModel(_protocol);
              setState(() {
                if (_baseUrl.text.trim().isEmpty || _baseUrl.text.trim() == oldBase) {
                  _baseUrl.text = _defaultBaseUrl(v);
                }
                if (_model.text.trim().isEmpty || _model.text.trim() == oldModel) {
                  _model.text = _defaultModel(v);
                }
                _protocol = v;
              });
            },
          ),
          const SizedBox(height: 6),
          Text(_protocol.description,
              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
          if (_protocol.needsBaseUrl) ...<Widget>[
            const SizedBox(height: AppSpacing.x4),
            const Text('Base URL', style: AppTypography.caption),
            const SizedBox(height: 6),
            TextField(
              controller: _baseUrl,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(hintText: _defaultBaseUrl(_protocol)),
            ),
          ],
          if (_protocol.needsBaseUrl) ...<Widget>[
            const SizedBox(height: AppSpacing.x4),
            const Text('模型 ID', style: AppTypography.caption),
            const SizedBox(height: 6),
            TextField(
            controller: _model,
            decoration: InputDecoration(hintText: _modelHint(_protocol)),
          ),
          ],
          if (_protocol.needsCredential) ...<Widget>[
            const SizedBox(height: AppSpacing.x4),
            const Text('API Key（仅存于安全存储）', style: AppTypography.caption),
            const SizedBox(height: 6),
            TextField(
              controller: _key,
              obscureText: _obscure,
              decoration: InputDecoration(
                hintText: widget.profile?.credentialId != null ? '留空则保留已保存的 Key' : '粘贴你的 API Key',
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text('Key 不会写入数据库、日志或 UI 快照。',
                style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
          ],
          const SizedBox(height: AppSpacing.x3),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _isDefault,
            onChanged: (v) => setState(() => _isDefault = v),
            title: const Text('设为默认引擎'),
          ),
          const SizedBox(height: AppSpacing.x4),
          PrimaryButton(label: '保存', icon: Icons.save_outlined, onPressed: _save),
        ],
      ),
    );
  }
}
