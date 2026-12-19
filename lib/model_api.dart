part of 'reading.dart';

enum ModelProtocol {
  chat('OpenAI Chat Completions', '/chat/completions'),
  responses('OpenAI Responses', '/responses'),
  messages('Anthropic Messages', '/messages'),
  gemini('Gemini', '/models');

  const ModelProtocol(this.label, this.suffix);
  final String label;
  final String suffix;

  static ModelProtocol? detect(String path) {
    if (RegExp(r'/models/[^/]+:generateContent$').hasMatch(path)) return gemini;
    return values
        .where((p) => p != gemini && path.endsWith(p.suffix))
        .firstOrNull;
  }

  static Uri validate(String address) {
    final uri = Uri.tryParse(address.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        uri.hasQuery ||
        uri.port < 1 ||
        uri.port > 65535 ||
        RegExp(r'[\s\\@]').hasMatch(address.trim()) ||
        uri.host.contains('%')) {
      throw const FormatException('请输入 HTTPS 地址，不含账号、参数或片段');
    }
    return uri;
  }

  static String base(Uri uri) {
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    final protocol = detect(path);
    final root = protocol == null
        ? path
        : path.substring(0, path.lastIndexOf(protocol.suffix));
    return uri.replace(path: root).toString().replaceAll(RegExp(r'/+$'), '');
  }

  String resolve(String address, String model) {
    final url = base(validate(address));
    if (this != gemini) return '$url$suffix';
    if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]*$').hasMatch(model)) {
      throw const FormatException('请填写 Gemini 模型 ID，不含路径');
    }
    return '$url/models/$model:generateContent';
  }
}

enum _Provider {
  deepseek(
    'DeepSeek',
    'https://api.deepseek.com/anthropic/v1',
    ModelProtocol.messages,
    'deepseek-flash',
  ),
  ant(
    '蚂蚁数科 MaaS',
    'https://maas-api.antdigital.com/v1',
    ModelProtocol.chat,
    'qwen3.6-plus',
  ),
  qwen(
    '阿里云百炼 · 通义千问 Qwen',
    'https://dashscope.aliyuncs.com/compatible-mode/v1',
    ModelProtocol.chat,
    'qwen-plus',
  ),
  moonshot('月之暗面 · Kimi', 'https://api.moonshot.cn/v1', ModelProtocol.chat, ''),
  zhipu(
    '智谱 GLM',
    'https://open.bigmodel.cn/api/paas/v4',
    ModelProtocol.chat,
    '',
  ),
  minimax('MiniMax', 'https://api.minimaxi.com/v1', ModelProtocol.chat, ''),
  stepfun('阶跃星辰 StepFun', 'https://api.stepfun.com/v1', ModelProtocol.chat, ''),
  longcat(
    '美团 LongCat',
    'https://api.longcat.chat/openai/v1',
    ModelProtocol.chat,
    '',
  ),
  mimo('小米 MiMo', 'https://api.xiaomimimo.com/v1', ModelProtocol.chat, ''),
  ark(
    '火山方舟 · 豆包',
    'https://ark.cn-beijing.volces.com/api/v3',
    ModelProtocol.chat,
    '',
  ),
  qianfan(
    '百度千帆 · 文心',
    'https://qianfan.baidubce.com/v2',
    ModelProtocol.chat,
    '',
  ),
  tencent(
    '腾讯云 TokenHub',
    'https://tokenhub.tencentmaas.com/v1',
    ModelProtocol.chat,
    '',
  ),
  hunyuan(
    '腾讯混元',
    'https://api.hunyuan.cloud.tencent.com/v1',
    ModelProtocol.chat,
    '',
  ),
  huawei(
    '华为云 MaaS',
    'https://api.modelarts-maas.com/openai/v1',
    ModelProtocol.chat,
    '',
  ),
  teleai(
    '中国电信 · 星辰 TeleAI',
    'https://api-maas.teleai.com.cn/v1',
    ModelProtocol.chat,
    '',
  ),
  spark(
    '讯飞星火 Spark',
    'https://spark-api-open.xf-yun.com/v1',
    ModelProtocol.chat,
    '',
  ),
  yi('零一万物 Yi', 'https://api.lingyiwanwu.com/v1', ModelProtocol.chat, ''),
  silicon(
    '硅基流动 SiliconFlow',
    'https://api.siliconflow.cn/v1',
    ModelProtocol.chat,
    '',
  ),
  modelscope(
    '魔搭 ModelScope',
    'https://api-inference.modelscope.cn/v1',
    ModelProtocol.chat,
    '',
  ),
  openai('OpenAI', 'https://api.openai.com/v1', ModelProtocol.responses, ''),
  anthropic(
    'Anthropic · Claude',
    'https://api.anthropic.com/v1',
    ModelProtocol.messages,
    '',
  ),
  google(
    'Google Gemini',
    'https://generativelanguage.googleapis.com/v1beta',
    ModelProtocol.gemini,
    '',
  ),
  xai('xAI · Grok', 'https://api.x.ai/v1', ModelProtocol.chat, ''),
  meta('Meta Model API', 'https://api.meta.ai/v1', ModelProtocol.chat, ''),
  mistral(
    'Mistral AI',
    'https://api.mistral.ai/v1',
    ModelProtocol.chat,
    'mistral-small-latest',
  ),
  aws(
    'Amazon Bedrock · 美国东部',
    'https://bedrock-mantle.us-east-1.api.aws/v1',
    ModelProtocol.chat,
    '',
  ),
  nvidia(
    'NVIDIA NIM',
    'https://integrate.api.nvidia.com/v1',
    ModelProtocol.chat,
    '',
  ),
  groq('Groq', 'https://api.groq.com/openai/v1', ModelProtocol.chat, ''),
  router('OpenRouter', 'https://openrouter.ai/api/v1', ModelProtocol.chat, ''),
  together(
    'Together AI',
    'https://api.together.xyz/v1',
    ModelProtocol.chat,
    '',
  ),
  fireworks(
    'Fireworks AI',
    'https://api.fireworks.ai/inference/v1',
    ModelProtocol.chat,
    '',
  ),
  nous(
    'Nous Portal',
    'https://inference-api.nousresearch.com/v1',
    ModelProtocol.chat,
    '',
  );

  bool get domestic => index < _Provider.openai.index;

  const _Provider(this.label, this.base, this.protocol, this.initial);
  final String label;
  final String base;
  final ModelProtocol protocol;
  final String initial;
}

class ReadingConfig {
  ReadingConfig(
    String address,
    this.model,
    this.key, {
    this.automatic = false,
    this.name = '',
    this.custom = false,
    this.strictSchema = false,
    List<String> models = const [],
  }) : endpoint = ModelProtocol.validate(address),
       models = List.unmodifiable({model, ...models}) {
    if (ModelProtocol.detect(endpoint.path) == null ||
        model.trim().isEmpty ||
        model.length > 256 ||
        model.contains(RegExp(r'[\x00-\x1f]')) ||
        key.trim().isEmpty ||
        key.contains(RegExp(r'[^\x21-\x7e]'))) {
      throw const FormatException('请核对接口地址、模型 ID 和 API 密钥');
    }
    if (protocol == ModelProtocol.gemini &&
        protocol.resolve(address, model) != endpoint.toString()) {
      throw const FormatException('Gemini 模型与地址不一致');
    }
  }

  static const deepSeekEndpoint =
      'https://api.deepseek.com/anthropic/v1/messages';
  static const deepSeekModel = 'deepseek-flash';
  final Uri endpoint;
  final String model;
  final String key;
  final bool automatic;
  final String name;
  final bool custom;
  final bool strictSchema;
  final List<String> models;
  ModelProtocol get protocol => ModelProtocol.detect(endpoint.path)!;
  bool get usesAnthropic => protocol == ModelProtocol.messages;
  bool get usesResponses => protocol == ModelProtocol.responses;
  bool get usesDeepSeekFlash =>
      endpoint.toString() == deepSeekEndpoint && model == deepSeekModel;
  _Provider? get _provider => custom
      ? null
      : _Provider.values
            .where(
              (p) =>
                  p.base == ModelProtocol.base(endpoint) &&
                  p.protocol == protocol,
            )
            .firstOrNull;
  String get label => name.isEmpty ? (_provider?.label ?? endpoint.host) : name;

  Map<String, Object> _json() => {
    'address': endpoint.toString(),
    'key': key,
    'model': model,
    'name': name,
    'automatic': automatic,
    'custom': custom,
    'strictSchema': strictSchema,
    'models': models,
  };

  String encode() => _encodeAll([this]);
  factory ReadingConfig.decode(String encoded) => _decodeAll(encoded).first;

  // The first profile is active. The complete list is encrypted by Android.
  static String _encodeAll(List<ReadingConfig> profiles) => jsonEncode({
    'version': 2,
    'profiles': profiles.map((p) => p._json()).toList(),
  });

  static List<ReadingConfig> _decodeAll(String encoded) {
    const invalid = FormatException('本机模型设置无效');
    switch (jsonDecode(encoded)) {
      // Old configurations require fresh consent for automatic uploads.
      case [String address, String model, String key] ||
          [String address, String model, String key, bool _]:
        return [ReadingConfig(address, model, key)];
      case {'version': 2, 'profiles': final List entries}
          when entries.isNotEmpty:
        return entries.map((entry) {
          if (entry case {
            'address': String address,
            'key': String key,
            'model': String model,
            'name': String name,
            'automatic': bool automatic,
            'custom': bool custom,
            'strictSchema': bool strict,
            'models': final List models,
          }) {
            if (!models.every((v) => v is String)) throw invalid;
            return ReadingConfig(
              address,
              model,
              key,
              name: name,
              automatic: automatic,
              custom: custom,
              strictSchema: strict,
              models: models.cast<String>(),
            );
          }
          throw invalid;
        }).toList();
      default:
        throw invalid;
    }
  }

  void authorize(HttpClientRequest request) {
    request.followRedirects = false;
    if (usesAnthropic) {
      request.headers.set('x-api-key', key);
      request.headers.set('anthropic-version', '2023-06-01');
    } else if (protocol == ModelProtocol.gemini) {
      request.headers.set('x-goog-api-key', key);
    } else {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
    }
  }

  // Triggered only by a user tap. Never include a question or a chart.
  Future<List<String>> fetchModels() async {
    final official = endpoint.toString() == deepSeekEndpoint;
    final url = Uri.parse(
      official
          ? 'https://api.deepseek.com/models'
          : '${ModelProtocol.base(endpoint)}/models',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    Future<List<String>> load() async {
      final request = await client.getUrl(url);
      request.followRedirects = false;
      if (official) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
      } else {
        authorize(request);
      }
      final response = await request.close();
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const FormatException('鉴权失败，请检查密钥或模型权限');
      }
      if (response.statusCode != 200) {
        throw FormatException('获取失败（HTTP ${response.statusCode}），可手动添加');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (bytes.length + chunk.length > 1024 * 1024) {
          throw const FormatException('模型列表过大，请手动添加');
        }
        bytes.add(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes.takeBytes()));
      final gemini = protocol == ModelProtocol.gemini;
      final items = data is Map ? data[gemini ? 'models' : 'data'] : null;
      final ids = <String>{};
      if (items is List) {
        for (final item in items.whereType<Map>()) {
          final raw = item[gemini ? 'name' : 'id'];
          if (raw is! String || raw.contains(key)) continue;
          if (gemini && item['supportedGenerationMethods'] is List) {
            final methods = item['supportedGenerationMethods'] as List;
            if (!methods.contains('generateContent')) continue;
          }
          final id = gemini ? raw.replaceFirst(RegExp(r'^models/'), '') : raw;
          if (RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_./:@+-]{0,255}$').hasMatch(id)) {
            ids.add(id);
          }
        }
      }
      if (ids.isEmpty) throw const FormatException('未找到可用模型，请手动添加');
      return ids.toList()..sort();
    }

    try {
      return await load().timeout(const Duration(seconds: 15));
    } on FormatException catch (e) {
      if (e.source == null) rethrow;
      throw const FormatException('无法识别模型列表，请手动添加');
    } finally {
      client.close(force: true);
    }
  }
}
