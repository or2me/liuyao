/// Looks up a six-line hexagram whose values run from bottom to top.
String hexagramName(List<int> values, {bool changed = false}) {
  if (values.length != 6 || values.any((value) => value < 6 || value > 9)) {
    throw ArgumentError.value(values, 'values', '需要自下而上的六个爻值（6–9）');
  }

  int trigramAt(int offset) {
    var bits = 0;
    for (var i = 0; i < 3; i++) {
      final value = values[offset + i];
      final yang = changed ? value == 6 || value == 7 : value.isOdd;
      if (yang) bits |= 1 << i;
    }
    return _trigramIndicesByBits[bits];
  }

  return _hexagramNames[trigramAt(3)][trigramAt(0)];
}

int hexagramMask(List<int> values, {bool changed = false}) {
  if (values.length != 6 || values.any((value) => value < 6 || value > 9)) {
    throw ArgumentError('需要自下而上的六个爻值（6–9）');
  }
  var mask = 0;
  for (var index = 0; index < 6; index++) {
    final value = values[index];
    if (changed ? value == 6 || value == 7 : value.isOdd) mask |= 1 << index;
  }
  return mask;
}

String nameForMask(int mask) =>
    _hexagramNames[_trigramIndicesByBits[mask >>
        3]][_trigramIndicesByBits[mask & 7]];

// The low bit represents the bottom line of the trigram.
const _trigramIndicesByBits = [7, 3, 5, 1, 6, 2, 4, 0];

// Rows are upper trigrams, columns are lower trigrams: 乾兑离震巽坎艮坤.
const _hexagramNames = [
  ['乾为天', '天泽履', '天火同人', '天雷无妄', '天风姤', '天水讼', '天山遁', '天地否'],
  ['泽天夬', '兑为泽', '泽火革', '泽雷随', '泽风大过', '泽水困', '泽山咸', '泽地萃'],
  ['火天大有', '火泽睽', '离为火', '火雷噬嗑', '火风鼎', '火水未济', '火山旅', '火地晋'],
  ['雷天大壮', '雷泽归妹', '雷火丰', '震为雷', '雷风恒', '雷水解', '雷山小过', '雷地豫'],
  ['风天小畜', '风泽中孚', '风火家人', '风雷益', '巽为风', '风水涣', '风山渐', '风地观'],
  ['水天需', '水泽节', '水火既济', '水雷屯', '水风井', '坎为水', '水山蹇', '水地比'],
  ['山天大畜', '山泽损', '山火贲', '山雷颐', '山风蛊', '山水蒙', '艮为山', '山地剥'],
  ['地天泰', '地泽临', '地火明夷', '地雷复', '地风升', '地水师', '地山谦', '坤为地'],
];
