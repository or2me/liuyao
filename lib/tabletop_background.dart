part of 'tabletop.dart';

enum _DeskLook {
  traditional('默认木桌'),
  simple('简洁木桌'),
  photo('我的照片');

  const _DeskLook(this.label);
  final String label;
}

/// Only the crop is serialized here. The native image store owns the file
/// names. Neither the photo nor its path is part of any casting record.
class _DeskStyle {
  const _DeskStyle({
    this.look = _DeskLook.traditional,
    this.path,
    this.anchor = Alignment.center,
    this.zoom = 1,
  });
  final _DeskLook look;
  final String? path;
  final Alignment anchor;
  final double zoom;
  bool get simple => look == _DeskLook.simple;
  bool get custom => look == _DeskLook.photo && path != null;
  _DeskStyle change({
    _DeskLook? look,
    String? path,
    Alignment? anchor,
    double? zoom,
  }) => _DeskStyle(
    look: look ?? this.look,
    path: path ?? this.path,
    anchor: anchor ?? this.anchor,
    zoom: zoom ?? this.zoom,
  );
  String encode() => jsonEncode({
    'look': look.name,
    'x': anchor.x,
    'y': anchor.y,
    'zoom': zoom,
  });

  static Future<_DeskStyle> load() async {
    final raw = await localStorage.invokeMethod<String>('loadDeskStyle');
    final path = await localStorage.invokeMethod<String>('loadDeskImage');
    if (raw == null) return _DeskStyle(path: path);
    final data = jsonDecode(raw) as Map;
    final look = _DeskLook.values.byName(data['look'] as String);
    double axis(String key) => (data[key] as num).toDouble().clamp(-1.0, 1.0);
    return _DeskStyle(
      look: look == _DeskLook.photo && path == null
          ? _DeskLook.traditional
          : look,
      path: path,
      anchor: Alignment(axis('x'), axis('y')),
      zoom: (data['zoom'] as num).toDouble().clamp(1.0, 3.0),
    );
  }
}

class _PhotoPlate extends StatelessWidget {
  const _PhotoPlate(this.style);
  final _DeskStyle style;
  @override
  Widget build(BuildContext context) => ClipRect(
    child: Transform.scale(
      scale: style.zoom,
      alignment: style.anchor,
      child: Image.file(
        File(style.path!),
        key: const ValueKey('desk-photo'),
        fit: BoxFit.cover,
        alignment: style.anchor,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const Image(image: _plate, fit: BoxFit.fill),
      ),
    ),
  );
}

class _BackgroundSheet extends StatefulWidget {
  const _BackgroundSheet({required this.initial, required this.aspect});
  final _DeskStyle initial;
  final double aspect;
  @override
  State<_BackgroundSheet> createState() => _BackgroundSheetState();
}

class _BackgroundSheetState extends State<_BackgroundSheet> {
  static const _ink = Color(0xff302a23);
  static const _green = Color(0xff284c40);
  static const _muted = Color(0xff65583f);
  late _DeskStyle _choice = widget.initial;
  bool _busy = false;
  String? _draft;
  String? _message;
  double _startZoom = 1;
  bool _forget = false;

  Future<void> _pick() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final path = await localStorage.invokeMethod<String>('pickDeskImage');
      if (path == null || !mounted) return;
      final old = _draft;
      _draft = path;
      _forget = false;
      _choice = _DeskStyle(look: _DeskLook.photo, path: path);
      if (old != null) unawaited(FileImage(File(old)).evict());
    } catch (_) {
      _message = '这张照片没能打开。请换一张小一些的照片。';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _choose(_DeskLook look) {
    if (_busy) return;
    if (look == _DeskLook.photo && _choice.path == null) {
      unawaited(_pick());
      return;
    }
    setState(() {
      _choice = _choice.change(look: look);
      _message = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    var result = _choice;
    try {
      if (_forget) {
        await localStorage.invokeMethod<void>(
          'resetDeskImage',
          result.encode(),
        );
      } else if (result.custom && _draft != null) {
        final saved = await localStorage.invokeMethod<String>('saveDeskImage', {
          'path': _draft,
          'style': result.encode(),
        });
        if (saved == null) throw const FormatException();
        result = result.change(path: saved);
      } else {
        // Choosing a built-in look never overwrites an earlier photo with
        // an unconfirmed draft.
        if (_draft != null) result = widget.initial.change(look: result.look);
        await localStorage.invokeMethod<void>('saveDeskStyle', result.encode());
      }
      final previous = widget.initial.path;
      if (previous != null && result.path != previous) {
        unawaited(FileImage(File(previous)).evict());
      }
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = '没能保存案景，原来的还在。请再试一次。';
          _busy = false;
        });
      }
    }
  }

  Future<void> _discard(String path) async {
    try {
      await localStorage.invokeMethod<void>('deleteDeskDraft');
    } catch (_) {
      // Android also removes abandoned drafts when the next process starts.
    }
    await FileImage(File(path)).evict();
  }

  @override
  void dispose() {
    if (_draft case final path?) unawaited(_discard(path));
    super.dispose();
  }

  Widget _preview() => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: AspectRatio(
      aspectRatio: widget.aspect,
      child: LayoutBuilder(
        builder: (context, box) {
          return GestureDetector(
            key: const ValueKey('desk-preview'),
            behavior: HitTestBehavior.opaque,
            onScaleStart: !_choice.custom || _busy
                ? null
                : (d) => _startZoom = _choice.zoom,
            onScaleUpdate: !_choice.custom || _busy
                ? null
                : (d) {
                    final z = (_startZoom * d.scale).clamp(1.0, 3.0);
                    final p = _choice.anchor;
                    final delta = d.focalPointDelta;
                    final anchor = Alignment(
                      (p.x - 2 * delta.dx / box.maxWidth / z).clamp(-1.0, 1.0),
                      (p.y - 2 * delta.dy / box.maxHeight / z).clamp(-1.0, 1.0),
                    );
                    setState(
                      () => _choice = _choice.change(anchor: anchor, zoom: z),
                    );
                  },
            child: ExcludeSemantics(
              child: _choice.simple
                  ? const _SimpleScene()
                  : _RitualScene(
                      style: _choice,
                      pose: RitualPose.rest,
                      grip: 0,
                      previous: null,
                      toss: null,
                      elapsed: null,
                      reducedMotion: true,
                    ),
            ),
          );
        },
      ),
    ),
  );

  Widget _option(_DeskLook look) {
    final selected = look == _choice.look;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Semantics(
          selected: selected,
          child: TextButton(
            key: ValueKey('desk-look-${look.name}'),
            onPressed: _busy ? null : () => _choose(look),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 50),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              backgroundColor: selected
                  ? const Color(0xffdde5d8)
                  : const Color(0xfffff9ea),
              foregroundColor: selected ? _green : _ink,
              side: BorderSide(
                color: selected ? _green : const Color(0xffc8baa1),
                width: selected ? 1.5 : 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(7),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) const Icon(Icons.check_rounded, size: 18),
                  if (!selected &&
                      look == _DeskLook.photo &&
                      _choice.path == null)
                    const Icon(Icons.add_rounded, size: 18),
                  Text(
                    look.label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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

  void _removePhoto() {
    setState(() {
      _forget = true;
      _choice = const _DeskStyle();
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final custom = _choice.custom;
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Material(
            color: const Color(0xfff6f0df),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '换案景',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '取消换景',
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, color: _muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  _preview(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final look in _DeskLook.values) _option(look),
                    ],
                  ),
                  if (custom) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton.icon(
                            onPressed: _busy ? null : _pick,
                            style: TextButton.styleFrom(
                              foregroundColor: _green,
                            ),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 19,
                            ),
                            label: const Text('换张照片'),
                          ),
                        ),
                        IconButton(
                          tooltip: '缩小',
                          color: _green,
                          disabledColor: Colors.black26,
                          onPressed: _busy || _choice.zoom <= 1
                              ? null
                              : () => setState(
                                  () => _choice = _choice.change(
                                    zoom: math.max(1.0, _choice.zoom - .25),
                                  ),
                                ),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        IconButton(
                          tooltip: '放大',
                          color: _green,
                          disabledColor: Colors.black26,
                          onPressed: _busy || _choice.zoom >= 3
                              ? null
                              : () => setState(
                                  () => _choice = _choice.change(
                                    zoom: math.min(3.0, _choice.zoom + .25),
                                  ),
                                ),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                        IconButton(
                          tooltip: '照片回到原位',
                          color: _green,
                          onPressed: _busy
                              ? null
                              : () => setState(
                                  () => _choice = _choice.change(
                                    anchor: Alignment.center,
                                    zoom: 1,
                                  ),
                                ),
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ],
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: custom ? 5 : 14),
                    child: Text(
                      _message ??
                          (_forget
                              ? '保存后会移除应用里的照片，手机相册里的原图会保留。'
                              : custom
                              ? '拖动照片调整位置，用两根手指放大或缩小。'
                              : '点「我的照片」就能换背景。照片只保存在这台手机上。'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _message == null
                            ? _muted
                            : const Color(0xff933f29),
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                  ),
                  if (_busy) const LinearProgressIndicator(color: _green),
                  const SizedBox(height: 5),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      backgroundColor: _green,
                      foregroundColor: const Color(0xfffff8e6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      _forget ? '确认移除并保存' : '用这个案景',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (custom)
                    TextButton(
                      onPressed: _busy ? null : _removePhoto,
                      style: TextButton.styleFrom(foregroundColor: _muted),
                      child: const Text('移除案景照片'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
