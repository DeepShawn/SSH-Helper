import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ssh_helper/core/admin_tasks.dart';
import 'package:ssh_helper/core/desktop_bridge.dart';

void main() {
  test('Docker defaults to loopback and quotes paths as single arguments', () {
    final plan = deployImage(
      image: 'registry.example.test:5000/service:v3',
      name: 'test-service',
      hostPort: '8080',
      containerPort: '80',
      envFile: "/srv/bob's app/.env",
      mountSource: '/srv/test data',
      mountTarget: '/data',
      readOnlyMount: true,
      sudo: true,
    );
    final command = plan.command(username: 'operator', unattended: true);
    expect(
      command,
      startsWith(
        'sudo -n docker pull registry.example.test:5000/service:v3 && sudo -n docker run ',
      ),
    );
    expect(command, contains('--publish 127.0.0.1:8080:80/tcp'));
    expect(command, contains("""--env-file '/srv/bob'"'"'s app/.env'"""));
    expect(
      command,
      contains(
        "--mount 'type=bind,source=/srv/test data,target=/data,readonly'",
      ),
    );
    expect(plan.command(username: 'root'), startsWith('docker pull'));
    expect(
      () => deployImage(image: '--privileged', name: 'test'),
      throwsFormatException,
    );
  });

  test(
    'administrator changes use the distribution group and preserve memberships',
    () {
      final command = manageAccount(
        AccountAction.grant,
        LinuxFamily.enterprise,
        'operator',
      ).command(username: 'ops');
      expect(
        command,
        'id -- operator && sudo usermod --append --groups wheel -- operator',
      );
      expect(
        manageAccount(
          AccountAction.password,
          LinuxFamily.debian,
          'operator',
        ).interactive,
        isTrue,
      );
      expect(
        () => manageAccount(AccountAction.grant, LinuxFamily.debian, '-bad'),
        throwsFormatException,
      );
    },
  );

  test(
    'firewall rules require a source unless the operator selects any address',
    () {
      expect(
        () => firewallRule(
          tool: FirewallTool.ufw,
          action: FirewallAction.allow,
          port: '443',
        ),
        throwsFormatException,
      );
      expect(
        firewallRule(
          tool: FirewallTool.ufw,
          action: FirewallAction.allow,
          port: '443',
          source: '192.0.2.0/24',
        ).command(username: 'root'),
        'ufw allow from 192.0.2.0/24 to any port 443 proto tcp',
      );
      expect(
        firewallRule(
          tool: FirewallTool.firewalld,
          action: FirewallAction.remove,
          port: '51820',
          protocol: PortProtocol.udp,
          source: '2001:db8::/32',
          permanent: true,
        ).command(),
        contains(
          """--permanent --zone=public '--remove-rich-rule=rule family="ipv6" source address="2001:db8::/32" port port="51820" protocol="udp" accept'""",
        ),
      );
      expect(() => operationPort('65536'), throwsFormatException);
    },
  );

  test('the VNC viewer serves assets on its private loopback path', () async {
    var channelRequests = 0;
    final bridge = await VncBridge.start(
      assets: {
        'viewer.html': Uint8List.fromList(utf8.encode('viewer fixture')),
      },
      openChannel: () async {
        channelRequests++;
        throw StateError('No remote connection is expected.');
      },
    );
    addTearDown(bridge.close);
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final asset = await (await client.getUrl(bridge.url)).close();
    expect(asset.statusCode, HttpStatus.ok);
    expect(await asset.transform(utf8.decoder).join(), 'viewer fixture');
    expect(asset.headers.value('Cache-Control'), 'no-store');

    final other = await (await client.getUrl(
      bridge.url.resolve('/unknown/viewer.html'),
    )).close();
    expect(other.statusCode, HttpStatus.notFound);
    await other.drain<void>();
    final socket = await (await client.getUrl(bridge.url.resolve('socket')))
        .close();
    expect(socket.statusCode, HttpStatus.forbidden);
    await socket.drain<void>();
    expect(channelRequests, 0);
  });
}
