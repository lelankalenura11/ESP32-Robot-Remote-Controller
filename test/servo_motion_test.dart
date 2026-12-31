import 'package:flutter_test/flutter_test.dart';
import 'package:remote_robot_controller/models/servo_motion.dart';

void main() {
  test('Center is sequential and limited to one degree per command', () {
    final m = ServoMotion();
    final initial = [0, 90, 0, 90];
    for (int i = 0; i < 4; i++) {
      m.setPosition(i, initial[i]);
    }
    m.center();
    expect(m.issued, initial);
    int lastIndex = 0, steps = 0;
    for (int t = 0; t < 330 && m.moving; t++) {
      m.tick((i, v) {
        expect(i, greaterThanOrEqualTo(lastIndex));
        expect((initial[i] - v).abs(), 1);
        initial[i] = v;
        lastIndex = i;
        steps++;
      });
    }
    expect(steps, 225);
    expect(m.issued, [90, 45, 45, 45]);
    expect(m.centering, isFalse);
  });
  test('Shoulder ramps up more slowly and reverses without stale targets', () {
    final m = ServoMotion();
    for (int i = 1; i <= 3; i++) {
      m.aim(i, 90);
    }
    for (int i = 0; i < 20; i++) {
      m.tick((_, _) {});
    }
    expect(m.issued[1], lessThan(m.issued[2]));
    expect(m.issued[1], lessThan(m.issued[3]));
    final start = m.issued[1];
    m.aim(1, 0);
    for (int i = 0; i < 20; i++) {
      m.tick((_, _) {});
      expect(m.issued[1], lessThanOrEqualTo(start));
    }
    expect(m.issued[1], lessThan(start));
  });
}
