import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/services/auth_service.dart';

void main() {
  test('normalizes KR mobile with spaces and dashes', () {
    expect(
      AuthService.normalizePhoneE164('+82', '10-1234-5678'),
      '+821012345678',
    );
    expect(
      AuthService.normalizePhoneE164('82', '010 1234 5678'),
      '+821012345678',
    );
  });

  test('builds synthetic phone email', () {
    expect(
      AuthService.phoneSyntheticEmail('+821012345678'),
      '821012345678@phone.users.pickngo.local',
    );
  });
}
