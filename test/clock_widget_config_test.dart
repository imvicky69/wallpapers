import 'package:flutter_test/flutter_test.dart';
import 'package:xweet_wallpapers/core/models/clock_widget_config.dart';

void main() {
  group('FlipClockConfig', () {
    test('defaults to minimal Carbon Matte 12h without date', () {
      const config = FlipClockConfig();
      expect(config.theme, FlipClockTheme.carbonMatte);
      expect(config.use24Hour, isFalse);
      expect(config.showDate, isFalse);
    });

    test('round-trips through JSON encode/decode', () {
      const original = FlipClockConfig(
        theme: FlipClockTheme.obsidianLime,
        use24Hour: true,
        showDate: true,
      );
      final restored = FlipClockConfig.decode(original.encode());
      expect(restored.theme, FlipClockTheme.obsidianLime);
      expect(restored.use24Hour, isTrue);
      expect(restored.showDate, isTrue);
    });

    test('falls back safely on malformed JSON', () {
      final restored = FlipClockConfig.decode('{bad json');
      expect(restored.theme, FlipClockTheme.carbonMatte);
    });
  });
}
