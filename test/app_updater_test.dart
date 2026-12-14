import 'package:flutter_test/flutter_test.dart';
import 'package:predict/app/constants.dart';
import 'package:predict/core/update/app_updater.dart';

void main() {
  test('AppUpdateInfo semver comparison detects newer versions accurately', () {
    expect(AppUpdateInfo.compareSemver('1.2.0', '1.1.0'), greaterThan(0));
    expect(AppUpdateInfo.compareSemver('v2.0.0', '1.9.9'), greaterThan(0));
    expect(AppUpdateInfo.compareSemver('1.1.0', '1.1.0'), 0);
    expect(AppUpdateInfo.compareSemver('1.0.9', '1.1.0'), lessThan(0));

    final newer = AppUpdateInfo(
      latestVersion: '9.9.9',
      buildNumber: AppConstants.buildNumber + 1,
      apkUrl: 'https://example.com/app.apk',
      changelog: 'Update',
      forceUpdate: false,
      source: 'Firebase RTDB',
    );
    expect(newer.isNewerThanCurrent, isTrue);

    final same = AppUpdateInfo(
      latestVersion: AppConstants.appVersion,
      buildNumber: AppConstants.buildNumber,
      apkUrl: 'https://example.com/app.apk',
      changelog: 'Same',
      forceUpdate: false,
      source: 'Firebase RTDB',
    );
    expect(same.isNewerThanCurrent, isFalse);
  });
}
