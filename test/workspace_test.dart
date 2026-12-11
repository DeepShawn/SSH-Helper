import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:ssh_helper/core/models.dart';
import 'package:ssh_helper/core/remote_files.dart';
import 'package:ssh_helper/core/workspace_session.dart';
import 'package:ssh_helper/core/workspace_store.dart';
import 'package:ssh_helper/main.dart';
import 'package:xterm/xterm.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  for (final viewport in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('workspace navigation at ${viewport.width}px', (tester) async {
      await tester.binding.setSurfaceSize(viewport);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkspaceStore()..demoEnabled = true;
      await tester.pumpWidget(SshHelperApp(store: store));
      await tester.pumpAndSettle();

      expect(find.text('SSH 工作台'), findsOneWidget);
      expect(find.text('演示模式'), findsOneWidget);
      await tester.tap(find.text('连接指南'));
      await tester.pumpAndSettle();
      expect(find.text('准备主机信息'), findsOneWidget);

      await tester.tap(find.text('文件传输').first);
      await tester.pumpAndSettle();
      expect(find.text('README.txt'), findsOneWidget);
      if (viewport.width < 930) {
        await tester.tap(find.text('更多'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('运维工具'));
      await tester.pumpAndSettle();
      expect(find.text('Docker 容器'), findsOneWidget);
      final preview = find.text('预览命令');
      await tester.ensureVisible(preview);
      await tester.tap(preview);
      await tester.pumpAndSettle();
      expect(find.textContaining('docker pull nginx:alpine'), findsOneWidget);
      expect(find.text('执行'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    });
  }

  test('demo files round-trip and reject duplicate paths', () async {
    final files = DemoFiles('ubuntu');
    final home = await files.absolute('.');
    final directory = remotePath(home, '测试');
    final file = remotePath(directory, 'example.txt');
    await files.mkdir(directory);
    await files.upload(file, Stream.value([0, 255, 1]), (_) {});
    await expectLater(
      files.upload(file, Stream.value([2]), (_) {}),
      throwsStateError,
    );
    expect(await files.download(file).expand((chunk) => chunk).toList(), [
      0,
      255,
      1,
    ]);
    await files.remove(file, directory: false);
    await files.remove(directory, directory: true);
    expect(
      (await files.list(home)).map((entry) => entry.name),
      isNot(contains('测试')),
    );
  });

  test('a shortcut is inserted before the terminal executes it', () {
    final session = WorkspaceSession(exampleHosts.first);
    addTearDown(session.dispose);
    session.insert('df -h');
    expect(session.terminal.buffer.getText(), contains('df -h'));
    expect(session.terminal.buffer.getText(), isNot(contains('/dev/vda1')));
    session.sendKey(TerminalKey.enter);
    expect(session.terminal.buffer.getText(), contains('/dev/vda1'));
  });

  test(
    'host profiles keep IPv6 and an explicit jump host in portable JSON',
    () {
      final host = HostProfile(
        id: newId(),
        name: '内网服务',
        host: '2001:db8::1',
        username: 'ubuntu',
        port: 2222,
        auth: HostAuth.key,
        jumpId: newId(),
      );
      final restored = HostProfile.fromJson(host.toJson());
      expect(restored.address, 'ubuntu@[2001:db8::1]:2222');
      expect(restored.jumpId, host.jumpId);
      expect(restored.auth, HostAuth.key);
      expect(restored.toJson().keys, isNot(contains('password')));
    },
  );
}
