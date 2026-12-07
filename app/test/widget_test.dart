import 'package:flutter_test/flutter_test.dart';
import 'package:yourtaich/l10n/strings.dart';

void main() {
  test('strings resolve in both languages', () {
    expect(const Strings('zh').t('welcome.start'), '开始使用');
    expect(const Strings('en').t('welcome.start'), 'Get started');
    expect(const Strings('en').t('missing.key'), 'missing.key');
  });
}
