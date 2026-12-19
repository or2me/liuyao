part of 'tabletop.dart';

// Reuse only the settled coin faces. Inspecting a partial reading never calls
// the RNG, starts a network request or changes the recorded starting time.
class _ScoreDialog extends StatelessWidget {
  const _ScoreDialog({
    required this.position,
    required this.lines,
    required this.timestamp,
  });
  final int? position;
  final List<CastResult> lines;
  final String? timestamp;
  static const _ink = Color(0xff26362f);
  static const _note = Color(0xff6a5a42);
  static const _cinnabar = Color(0xff963f2a);
  static const _body = TextStyle(color: _ink, fontSize: 15, height: 1.6);
  static const _small = TextStyle(color: _note, fontSize: 13, height: 1.5);

  @override
  Widget build(BuildContext context) {
    final index = position;
    final line = index == null ? null : lines[index];
    final stamp = timestamp;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      backgroundColor: const Color(0xfff6f0e1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xffbc9d69)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 410),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  line == null
                      ? '三钱怎么计分'
                      : '${_lineNames[index!]} · ${_lineTypes[line.value - 6]}',
                  style: const TextStyle(
                    color: _ink,
                    fontFamily: _serif,
                    fontWeight: FontWeight.w700,
                    fontSize: 23,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (line != null) ...[
                Text(
                  '第${_numerals[index!]}次摇卦　${line.automatic ? '自动' : '手动'}',
                  style: _small,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final back in line.coins)
                      Expanded(
                        child: Column(
                          children: [
                            Image(
                              image: back ? _reverse : _obverse,
                              width: 52,
                              height: 52,
                              fit: BoxFit.contain,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(height: 5),
                            Text(back ? '背 · 3' : '字 · 2', style: _body),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '${line.coins.map((back) => back ? 3 : 2).join(' + ')} = ${line.value}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: _serif,
                    fontSize: 23,
                    fontWeight: FontWeight.w600,
                    color: _cinnabar,
                  ),
                ),
                const SizedBox(height: 10),
                Text(switch (line.value) {
                  6 => '三枚都是字面，记作老阴。它是动爻，在之卦变为阳爻。',
                  7 => '一背两字，记作少阳。它是静爻，阳爻保持不变。',
                  8 => '两背一字，记作少阴。它是静爻，阴爻保持不变。',
                  _ => '三枚都是背面，记作老阳。它是动爻，在之卦变为阴爻。',
                }, style: _body),
                if (stamp != null) ...[
                  const Divider(height: 26, color: Color(0xffd1c5a9)),
                  Text(
                    '起卦时间　${stamp.replaceFirst('T', ' ').replaceFirst(RegExp(r'[.,]\d+'), '')}',
                    style: _small,
                  ),
                ],
              ] else ...[
                const Text(
                  '按住龟壳，看到「松手落钱」就松手。重复 6 次，自动显示结果。也可以摇手机，停下后等铜钱落稳。',
                  style: _body,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final back in [false, true])
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              Image(
                                image: back ? _reverse : _obverse,
                                width: 39,
                                height: 39,
                                excludeFromSemantics: true,
                              ),
                              const SizedBox(width: 8),
                              Text(back ? '背面 3 分' : '字面 2 分', style: _body),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('三枚相加，顺序不限。6 和 9 是动爻。', style: _small),
                const SizedBox(height: 5),
                for (int i = 0; i < 4; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: Color(0xffd9ccb0))),
                    ),
                    child: Row(
                      children: [
                        for (final field in [
                          ['字字字', '背字字', '背背字', '背背背'][i],
                          '${6 + i} 分',
                          _lineTypes[i],
                          ['× 变阳', '阳爻不变', '阴爻不变', '○ 变阴'][i],
                        ])
                          Expanded(
                            flex: field == _lineTypes[i] ? 3 : 4,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                field,
                                style: _body.copyWith(
                                  color: i == 0 || i == 3 ? _cinnabar : _ink,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 13),
                const Text('摇一次，记一爻。从最下方的初爻开始，往上记满六爻，就能看卦盘。', style: _body),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: _ink,
                  foregroundColor: const Color(0xfff9efd8),
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: const Text('返回卦桌'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
