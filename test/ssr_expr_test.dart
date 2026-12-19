import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';

void main() {
  test('presedensi: × ÷ dikerjakan sebelum + −', () {
    expect(evalSsrExpr('2+3×4'), 14);
    expect(evalSsrExpr('10-2÷4'), 9.5);
    expect(evalSsrExpr('2×3+4×5'), 26);
    expect(evalSsrExpr('100-20÷5-2'), 94);
  });

  test('desimal, minus unary, dan alias * /', () {
    expect(evalSsrExpr('1.5+2.5'), 4);
    expect(evalSsrExpr('-5+8'), 3);
    expect(evalSsrExpr('10*-2'), -20);
    expect(evalSsrExpr('8/4+2*3'), 8);
    expect(evalSsrExpr('−3+10'), 7);
  });

  test('ekspresi tak valid -> null', () {
    expect(evalSsrExpr(''), isNull);
    expect(evalSsrExpr('5+'), isNull);
    expect(evalSsrExpr('+5'), isNull);
    expect(evalSsrExpr('5/0'), isNull);
    expect(evalSsrExpr('abc'), isNull);
    expect(evalSsrExpr('5++3'), isNull);
    expect(evalSsrExpr('3..5+1'), isNull);
  });
}
