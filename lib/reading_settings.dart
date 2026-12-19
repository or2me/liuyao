part of 'reading.dart';

Future<List<ReadingConfig>> _loadSavedConfig() async {
  try {
    final data = await localStorage.invokeMethod<String>('loadConfig');
    return data == null ? [] : ReadingConfig._decodeAll(data);
  } on MissingPluginException {
    return [];
  }
}

Future<void> openModelSettings(BuildContext context) async {
  List<ReadingConfig> config = [];
  try {
    config = await _loadSavedConfig();
  } on Exception {
    if (!context.mounted || ModalRoute.isCurrentOf(context) == false) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('无法读取本机模型设置，请重新配置')));
  }
  if (!context.mounted || ModalRoute.isCurrentOf(context) == false) return;
  await Navigator.of(context)
      .push<Object>(MaterialPageRoute(builder: (_) => _ModelSettings(config)));
}

InputDecoration _folioInput({String? hint, Widget? suffix}) {
  const border = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(2)),
    borderSide: BorderSide(color: Color(0xffaea28b)),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: _folioMuted),
    filled: true,
    fillColor: _folioFieldColor,
    enabledBorder: border,
    border: border,
    focusedBorder: border.copyWith(
      borderSide: const BorderSide(color: Color(0xff95723f), width: 2),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    suffixIcon: suffix,
  );
}

class _ArchiveQuestion extends StatelessWidget {
  const _ArchiveQuestion({
    required this.controller,
    required this.onSubmit,
    required this.online,
    this.error,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;
  final bool online;
  final String? error;

  @override
  Widget build(BuildContext context) => _FolioRules(
    doubleTop: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('当时问了什么？', style: _folioSubheading),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 13),
            child: Text('卦案里只有卦盘，补上当时的问题就能解读。'),
          ),
          TextField(
            key: const ValueKey('archive-question'),
            controller: controller,
            style: _folioProse,
            minLines: 3,
            maxLines: 4,
            maxLength: 240,
            buildCounter: (
              _, {
              required currentLength,
              required isFocused,
              maxLength,
            }) => null,
            decoration: _folioInput(hint: '写下当时问的那件事'),
          ),
          if (error case final String message)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                message,
                style: _folioProse.copyWith(color: _folioRed),
              ),
            ),
          const SizedBox(height: 14),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (questionHint(value.text) case final String hint)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(hint, style: _folioSmall),
                  ),
                FilledButton(
                  style: _folioButtonStyle(filled: true),
                  onPressed: hasQuestionText(value.text) ? onSubmit : null,
                  child: Text(online ? '按原问批读' : '保存原问'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ModelSettings extends StatelessWidget {
  const _ModelSettings(this.profiles, {this.readingInProgress = false});
  final List<ReadingConfig> profiles;
  final bool readingInProgress;
  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _folioGreen,
        primary: _folioGreen,
        surface: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xffc3cec8)),
        ),
      ),
    ),
    child: _ModelEditor(profiles, readingInProgress),
  );
}

class _ModelEditor extends StatefulWidget {
  const _ModelEditor(this.profiles, this.readingInProgress);
  final List<ReadingConfig> profiles;
  final bool readingInProgress;
  @override
  State<_ModelEditor> createState() => _ModelSettingsState();
}

class _ModelSettingsState extends State<_ModelEditor> {
  final _address = TextEditingController();
  final _key = TextEditingController();
  final _name = TextEditingController();
  final _model = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  ReadingConfig? _editing;
  _Provider? _official;
  late ModelProtocol _protocol;
  bool _automatic = false, _strict = false, _saving = false, _fetching = false;
  bool _replacing = false, _visible = false;
  String? _error;
  String _draftAddress = '', _draftModel = '', _draftName = '';
  ModelProtocol _draftProtocol = ModelProtocol.chat;
  final _models = <String>{};
  late String _initial;
  String get _state => jsonEncode([
    _official?.name,
    _protocol.name,
    _automatic,
    _strict,
    _address.text,
    _model.text,
    _name.text,
    _models.toList(),
  ]);
  bool get _changed => _key.text.isNotEmpty || _state != _initial;
  bool get _locked => _saving || _fetching;
  bool get _canReuse =>
      _editing != null &&
      _official == _editing!._provider &&
      _address.text.trim() == ModelProtocol.base(_editing!.endpoint);
  String get _credential =>
      _canReuse && !_replacing ? _editing!.key : _key.text.trim();

  @override
  void initState() {
    super.initState();
    _load(widget.profiles.firstOrNull);
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _model, _key]) {
      c.dispose();
    }
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _clearKey() {
    _key.clear();
    _visible = false;
    _replacing = false;
  }

  void _load(ReadingConfig? config) {
    _editing = config;
    _official = config == null ? _Provider.deepseek : config._provider;
    _protocol = config?.protocol ?? _official!.protocol;
    _automatic = config?.automatic ?? false;
    _strict = config?.strictSchema ?? false;
    _name.text = config?.name ?? '';
    _address.text = config == null
        ? _official!.base
        : ModelProtocol.base(config.endpoint);
    _model.text = config?.model ?? _official!.initial;
    _models
      ..clear()
      ..addAll(config?.models ?? []);
    _draftAddress = _draftModel = _draftName = '';
    _draftProtocol = ModelProtocol.chat;
    _error = null;
    _clearKey();
    _initial = _state;
  }

  void _choose(_Provider? provider) {
    if (_locked || provider == _official) return;
    FocusScope.of(context).unfocus();
    setState(() {
      if (_official == null) {
        _draftAddress = _address.text;
        _draftName = _name.text;
        _draftProtocol = _protocol;
        _draftModel = _model.text;
      }
      _official = provider;
      _address.text = provider?.base ?? _draftAddress;
      _protocol = provider?.protocol ?? _draftProtocol;
      _name.text = provider == null ? _draftName : '';
      _model.text = provider?.initial ?? _draftModel;
      _models.clear();
      _automatic = _strict = false;
      _clearKey();
      _error = null;
    });
  }

  Future<bool> _discard() async {
    if (!_changed) return true;
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('放弃未保存的更改？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('继续编辑'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('放弃更改'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _profiles() async {
    FocusScope.of(context).unfocus();
    final index = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('本机配置', style: _folioSubheading),
              for (final (i, p) in widget.profiles.indexed)
                ListTile(
                  leading: Icon(
                    i == 0 ? Icons.check_circle : Icons.circle_outlined,
                  ),
                  title: Text(p.label),
                  subtitle: Text('${p.endpoint.host} · ${p.model}'),
                  onTap: () => Navigator.pop(sheet, i),
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('添加配置'),
                onTap: () => Navigator.pop(sheet, -1),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || index == null || !await _discard() || !mounted) return;
    setState(() => _load(index < 0 ? null : widget.profiles[index]));
    _scroll.jumpTo(0);
  }

  Future<T?> _pick<T>(
    String heading,
    List<T> options,
    T? selected,
    String Function(T) title, {
    String Function(T)? detail,
    bool search = false,
  }) async {
    FocusScope.of(context).unfocus();
    var filter = '';
    return showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, update) {
          final matches = options
              .where((e) => title(e).toLowerCase().contains(filter))
              .toList();
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(heading, style: _folioSubheading),
                  if (search)
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: '搜索模型',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (text) =>
                            update(() => filter = text.trim().toLowerCase()),
                      ),
                    ),
                  if (matches.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('没有匹配的模型'),
                    ),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      itemBuilder: (_, i) {
                        final option = matches[i];
                        return ListTile(
                          title: Text(title(option)),
                          selected: selected == option,
                          subtitle: detail == null
                              ? null
                              : Text(detail(option)),
                          trailing: selected == option
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () => Navigator.pop(sheet, option),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickProvider() async {
    FocusScope.of(context).unfocus();
    final selected = _official!;
    var domestic = selected.domestic;
    var query = '';
    final p = await showModalBottomSheet<_Provider>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, update) {
          final results = _Provider.values.where((p) {
            if (query.isEmpty) return p.domestic == domestic;
            return '${p.label} ${p.name} ${p.base}'.toLowerCase().contains(
              query,
            );
          }).toList();
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: FractionallySizedBox(
                heightFactor: .94,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: TextField(
                        key: const ValueKey('provider-search'),
                        decoration: const InputDecoration(
                          hintText: '搜索全部服务商或域名',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                        autocorrect: false,
                        enableSuggestions: false,
                        onChanged: (v) =>
                            update(() => query = v.trim().toLowerCase()),
                      ),
                    ),
                    if (query.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SegmentedButton<bool>(
                          expandedInsets: EdgeInsets.zero,
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: true, label: Text('中国厂商')),
                            ButtonSegment(value: false, label: Text('国际厂商')),
                          ],
                          selected: {domestic},
                          onSelectionChanged: (v) =>
                              update(() => domestic = v.single),
                        ),
                      ),
                    if (results.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(22),
                        child: Text('没有匹配的服务商，可使用自定义 API'),
                      ),
                    Expanded(
                      child: ListView.builder(
                        key: ValueKey('provider-$domestic-$query'),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: results.length,
                        itemBuilder: (_, i) {
                          final option = results[i];
                          return ListTile(
                            key: ValueKey('provider-${option.name}'),
                            selected: selected == option,
                            title: Text(option.label),
                            subtitle: Text(Uri.parse(option.base).host),
                            trailing: selected == option
                                ? const Icon(Icons.check_circle)
                                : null,
                            onTap: () => Navigator.pop(sheet, option),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (mounted && p != null) _choose(p);
  }

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    const invite = String.fromEnvironment('ANT_INVITE');
    final uri = Uri.https(
      'maas.antdigital.com',
      invite.isEmpty ? '/' : '/invite/$invite',
    );
    try {
      await localStorage.invokeMethod<void>(
        'openModelRegistration',
        uri.toString(),
      );
    } on Exception {
      if (mounted) setState(() => _error = '无法打开注册链接，请检查系统浏览器');
    }
  }

  Future<void> _pickProtocol() async {
    final p = await _pick(
      'API 协议',
      ModelProtocol.values,
      _protocol,
      (p) => p.label,
      detail: (p) =>
          p == ModelProtocol.gemini ? '/models/…:generateContent' : p.suffix,
    );
    if (!mounted || p == null || p == _protocol) return;
    setState(() {
      _protocol = p;
      final uri = Uri.tryParse(_address.text.trim());
      if (uri != null && uri.hasAuthority) {
        _address.text = ModelProtocol.base(uri);
      }
      _strict = false;
      _error = null;
    });
  }

  ReadingConfig _config({bool listing = false}) {
    if (_address.text.trim().isEmpty) throw const FormatException('请填写 API 地址');
    final model = listing ? 'catalog' : _model.text.trim();
    final endpoint = _protocol.resolve(_address.text, model);
    if (_credential.isEmpty) throw const FormatException('请填写 API 密钥');
    if (model.isEmpty) throw const FormatException('请填写或选择模型 ID');
    if (_models.any((id) => id.contains(_credential)) ||
        _name.text.contains(_credential) ||
        model.contains(_credential) ||
        endpoint.contains(_credential)) {
      throw const FormatException('请勿在名称、模型或地址中填写密钥');
    }
    return ReadingConfig(
      endpoint,
      model,
      _credential,
      automatic: _automatic,
      name: _name.text.trim(),
      custom: _official == null,
      models: _models.toList(),
      strictSchema: _protocol == ModelProtocol.responses && _strict,
    );
  }

  Future<void> _fetch() async {
    if (_locked) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _fetching = true;
      _error = null;
    });
    try {
      final keys = await _config(listing: true).fetchModels();
      if (mounted) await _selectModel(keys);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Exception {
      if (mounted) setState(() => _error = '无法获取列表，请检查网络和地址，或手动添加');
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _selectModel(List<String> ids) async {
    final choice = await _pick(
      '选择模型',
      ids,
      _model.text,
      (id) => id,
      search: ids.length > 6,
    );
    if (!mounted || choice == null) return;
    setState(() {
      _models.add(choice);
      _model.text = choice;
      _error = null;
    });
  }

  Future<void> _addModel() async {
    var draft = '';
    final id = await showDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: const Text('添加模型'),
          content: TextField(
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: '模型 ID'),
            maxLength: 256,
            onChanged: (v) => update(() => draft = v.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: draft.isEmpty
                  ? null
                  : () => Navigator.pop(dialog, draft),
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || id == null) return;
    setState(() {
      if (_model.text.trim().isNotEmpty) _models.add(_model.text.trim());
      _models.add(id);
      _model.text = id;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_locked) return;
    try {
      final config = _config();
      await _persist([config, ...widget.profiles.where((p) => p != _editing)]);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('移除本机配置？'),
        content: Text(
          '将删除「${_editing!.label}」及其密钥，已有卦案会保留。'
          '${widget.profiles.length > 1 && _editing == widget.profiles.first ? "将启用下一套配置，自动批读关闭。" : ""}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: FilledButton.styleFrom(backgroundColor: _folioRed),
            child: const Text('确认移除'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final rest = widget.profiles.where((p) => p != _editing).toList();
    if (rest.isNotEmpty && _editing == widget.profiles.first) {
      final c = rest.first;
      rest[0] = ReadingConfig(
        c.endpoint.toString(),
        c.model,
        c.key,
        name: c.name,
        custom: c.custom,
        models: c.models,
        strictSchema: c.strictSchema,
      );
    }
    await _persist(rest, removing: true);
  }

  Future<void> _persist(
    List<ReadingConfig> profiles, {
    bool removing = false,
  }) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await localStorage.invokeMethod<void>(
        'saveConfig',
        profiles.isEmpty ? null : ReadingConfig._encodeAll(profiles),
      );
    } on PlatformException catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = removing ? '无法移除本机配置，请重试' : '无法保存模型设置，请重试';
        });
      }
      return;
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '当前设备不支持安全保存';
        });
      }
      return;
    }
    if (mounted) Navigator.pop(context, profiles);
  }

  Widget _field(
    String label,
    TextEditingController c,
    String id, {
    String? hint,
    Widget? suffix,
    bool secret = false,
    bool url = false,
  }) {
    return TextField(
      key: ValueKey(id),
      controller: c,
      enabled: !_locked,
      focusNode: secret ? _focus : null,
      style: const TextStyle(fontSize: 15),
      obscureText: secret && !_visible,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: !secret,
      keyboardType: url
          ? TextInputType.url
          : secret
          ? TextInputType.visiblePassword
          : TextInputType.text,
      textInputAction: TextInputAction.next,
      onChanged: (v) => setState(() {
        _error = null;
        if (url) {
          _clearKey();
          _automatic = false;
          final protocol = ModelProtocol.detect(
            v.trim().replaceAll(RegExp(r'/+$'), ''),
          );
          if (protocol != null) _protocol = protocol;
        }
      }),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xff76817d), fontSize: 15),
        suffixIcon: suffix,
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
    );
  }

  Widget _select(
    String label,
    String value,
    VoidCallback onTap, {
    IconData? icon,
  }) {
    return InkWell(
      onTap: _locked ? null : onTap,
      borderRadius: BorderRadius.circular(13),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon == null ? null : Icon(icon),
          suffixIcon: const Icon(Icons.expand_more),
        ),
        child: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
        ),
      ),
    );
  }

  Widget _section(List<Widget> children) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 19, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _keyField() {
    if (_canReuse && !_replacing) {
      return Row(
        children: [
          const Icon(Icons.lock_outline, size: 19, color: _folioGreen),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'API 密钥已保存',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: _locked
                ? null
                : () {
                    setState(() => _replacing = true);
                    _focus.requestFocus();
                  },
            child: const Text('更换'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _field(
          'API 密钥',
          _key,
          'folio-api-key',
          hint: '输入 API 密钥',
          secret: true,
          suffix: IconButton(
            tooltip: _visible ? '隐藏密钥' : '显示密钥',
            onPressed: () => setState(() => _visible = !_visible),
            icon: Icon(
              _visible
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 21,
            ),
          ),
        ),
        if (_replacing)
          TextButton(
            onPressed: () => setState(_clearKey),
            child: const Text('取消'),
          ),
      ],
    );
  }

  Widget _tabs() {
    return Container(
      key: const ValueKey('folio-model-preset'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xffe3e7e4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final (title, selected, p) in [
            ('官方服务', _official != null, _official ?? _Provider.deepseek),
            ('自定义 API', _official == null, null),
          ])
            Expanded(
              child: Semantics(
                selected: selected,
                button: true,
                child: Material(
                  color: selected ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  elevation: selected ? 1 : 0,
                  shadowColor: Colors.black26,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _choose(p),
                    child: Container(
                      alignment: Alignment.center,
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        title,
                        style: TextStyle(
                          color: selected
                              ? _folioGreen
                              : const Color(0xff646f6b),
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w400,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = _official;
    const gap = SizedBox(height: 16);
    final models = {
      ..._models,
      if (_model.text.trim().isNotEmpty) _model.text.trim(),
    };
    final host = Uri.tryParse(_address.text.trim())?.host ?? '';
    return PopScope<Object?>(
      canPop: !_saving && !_changed,
      onPopInvokedWithResult: (popped, _) async {
        if (!popped && !_saving && await _discard() && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xfff1f4f2),
        appBar: AppBar(
          backgroundColor: const Color(0xfff1f4f2),
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          leadingWidth: 72,
          leading: TextButton(
            onPressed: () => Navigator.maybePop(context),
            child: const Text('返回'),
          ),
          title: const Text(
            '模型设置',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
          ),
          actions: [
            if (widget.profiles.isNotEmpty)
              IconButton(
                tooltip: '管理配置',
                onPressed: _locked ? null : _profiles,
                icon: const Icon(Icons.manage_accounts_outlined),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.readingInProgress)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: Text('当前批读继续使用原设置。更改从下次批读生效。'),
                            ),
                          if (widget.profiles.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  icon: const Icon(Icons.swap_horiz, size: 20),
                                  onPressed: _locked ? null : _profiles,
                                  label: Text(
                                    _editing == null
                                        ? '新增配置'
                                        : '${_editing!.label} · 切换或添加配置',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          _tabs(),
                          if (provider != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextButton.icon(
                                    key: const ValueKey('model-registration'),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                    ),
                                    onPressed: _locked ? null : _register,
                                    icon: const Icon(
                                      Icons.open_in_new,
                                      size: 17,
                                    ),
                                    label: const Text('注册阿里免费模型'),
                                  ),
                                  const Text(
                                    '注册后请选择「蚂蚁数科 MaaS」。免费额度和计费以平台为准。',
                                    style: _note,
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 14),
                          _section([
                            if (provider != null) ...[
                              _select(
                                '服务商',
                                provider.label,
                                _pickProvider,
                                icon: Icons.cloud_outlined,
                              ),
                              const SizedBox(height: 9),
                              Text(
                                '${Uri.parse(provider.base).host} · ${provider.protocol.label}',
                                style: _note,
                              ),
                              if (provider == _Provider.deepseek &&
                                  _model.text == ReadingConfig.deepSeekModel)
                                const Text('当前模型的思考已关闭', style: _note),
                            ] else ...[
                              _field(
                                '显示名称（选填）',
                                _name,
                                'provider-name',
                                hint: '例如：我的服务',
                              ),
                              gap,
                              _select('API 协议', _protocol.label, _pickProtocol),
                              gap,
                              _field(
                                'API 地址',
                                _address,
                                'folio-endpoint',
                                hint: 'https://api.example.com/v1',
                                url: true,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '自动补全 ${_protocol == ModelProtocol.gemini ? "/models/…:generateContent" : _protocol.suffix}',
                                key: const ValueKey('folio-model-protocol'),
                                style: _note,
                              ),
                            ],
                            gap,
                            _keyField(),
                            const SizedBox(height: 9),
                            const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  size: 17,
                                  color: _folioGreen,
                                ),
                                SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    '密钥仅在本机加密保存。请确认服务地址可信。',
                                    style: _note,
                                  ),
                                ),
                              ],
                            ),
                          ]),
                          const SizedBox(height: 12),
                          _section([
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text(
                                  '模型',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed:
                                      _locked ||
                                          _credential.isEmpty ||
                                          host.isEmpty
                                      ? null
                                      : _fetch,
                                  icon: _fetching
                                      ? const SizedBox.square(
                                          dimension: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.sync, size: 18),
                                  label: Text(_fetching ? '获取中…' : '获取可用模型'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            _field(
                              '模型 ID',
                              _model,
                              'folio-model-id',
                              hint: '输入或从列表中选择',
                              suffix: models.length > 1
                                  ? IconButton(
                                      tooltip: '已添加的模型',
                                      onPressed: () =>
                                          _selectModel(models.toList()),
                                      icon: const Icon(Icons.expand_more),
                                    )
                                  : null,
                            ),
                            if (models.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Wrap(
                                  spacing: 6,
                                  children: [
                                    for (final id in _models)
                                      InputChip(
                                        label: Text(
                                          id,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        selected: _model.text == id,
                                        onPressed: _locked
                                            ? null
                                            : () => setState(
                                                () => _model.text = id,
                                              ),
                                        onDeleted: _locked
                                            ? null
                                            : () => setState(() {
                                                _models.remove(id);
                                                if (_model.text == id) {
                                                  _model.text =
                                                      _models.firstOrNull ?? '';
                                                }
                                              }),
                                      ),
                                  ],
                                ),
                              ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: _locked ? null : _addModel,
                                icon: const Icon(Icons.add),
                                label: const Text('添加模型'),
                              ),
                            ),
                            if (_protocol == ModelProtocol.responses)
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: _strict,
                                onChanged: _locked
                                    ? null
                                    : (v) => setState(() => _strict = v),
                                title: const Text('严格 JSON 格式'),
                                subtitle: const Text(
                                  '仅在模型支持 JSON Schema 时开启',
                                  style: _note,
                                ),
                              ),
                          ]),
                          const SizedBox(height: 12),
                          _section([
                            SwitchListTile(
                              key: const ValueKey('automatic-reading'),
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                '新卦自动解读',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                _automatic
                                    ? '摇满六次后自动发送原问和卦盘。'
                                    : '点「开始批读」后才发送原问和卦盘。',
                                style: _note,
                              ),
                              value: _automatic,
                              onChanged: _locked
                                  ? null
                                  : (v) => setState(() => _automatic = v),
                            ),
                            if (host.isNotEmpty)
                              Text('发送至 $host', style: _note),
                          ]),
                          if (_editing != null)
                            TextButton(
                              key: const ValueKey('remove-model-config'),
                              style: TextButton.styleFrom(
                                foregroundColor: _folioRed,
                              ),
                              onPressed: _locked ? null : _remove,
                              child: const Text('移除本机配置'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: _folioRed),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('save-model-settings'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          backgroundColor: _folioGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: _locked ? null : _save,
                        child: Text(
                          _saving
                              ? '保存中'
                              : _editing != null &&
                                    _editing != widget.profiles.firstOrNull
                              ? '保存并启用'
                              : '保存',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _note = TextStyle(
    fontSize: 13,
    height: 1.45,
    color: Color(0xff56645e),
  );
}
