import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../core/admin_tasks.dart';
import '../core/desktop_bridge.dart';
import '../core/forwarding.dart';
import '../core/models.dart';
import '../core/save_file.dart';
import '../core/workspace_session.dart';
import 'design.dart';

enum _DesktopProtocol {
  vnc('VNC · 内置查看器', 5900),
  rdp('RDP · 系统客户端', 3389);

  const _DesktopProtocol(this.label, this.port);
  final String label;
  final int port;
}

class DesktopForm extends StatefulWidget {
  const DesktopForm({super.key, required this.session});
  final WorkspaceSession? session;

  @override
  State<DesktopForm> createState() => _DesktopFormState();
}

class _DesktopFormState extends State<DesktopForm> {
  _DesktopProtocol _protocol = _DesktopProtocol.vnc;
  final _port = TextEditingController(text: '${_DesktopProtocol.vnc.port}');
  String _host = '127.0.0.1';
  bool _opening = false;

  @override
  void dispose() {
    _port.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final session = widget.session;
    if (session == null || !session.canStartForward) return;
    final host = _host.trim();
    if (!validHost(host)) {
      feedback(context, '请输入从 SSH 主机可访问的桌面服务地址。');
      return;
    }
    try {
      final port = operationPort(_port.text);
      if (_protocol == _DesktopProtocol.vnc) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) =>
                _VncViewer(session: session, host: host, port: port),
          ),
        );
      } else {
        setState(() => _opening = true);
        final destination = displayEndpoint(host, port);
        final existing = session.forwards
            .where((item) => item.destination == destination)
            .firstOrNull;
        final forward = existing ?? await session.addForward(host, port, 0);
        if (!mounted) {
          if (existing == null) await session.removeForward(forward);
          return;
        }
        await showDialog<void>(
          context: context,
          builder: (_) => _RdpDialog(session: session, forward: forward),
        );
      }
    } on FormatException catch (error) {
      if (mounted) feedback(context, error.message);
    } catch (_) {
      if (mounted) feedback(context, '无法启动桌面连接，请检查 SSH 会话及转发权限。');
    } finally {
      if (mounted && _opening) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canConnect = widget.session?.canStartForward == true;
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          const SectionTitle('远程桌面', icon: LucideIcons.monitor),
          const Text(
            '通过 SSH 隧道连接已配置的 RDP 或 VNC 服务。目标地址以 SSH 主机的网络视角填写。',
            style: TextStyle(
              fontSize: 12,
              height: 1.55,
              color: Colorset.secondary,
            ),
          ),
          DropdownButtonFormField<_DesktopProtocol>(
            initialValue: _protocol,
            isExpanded: true,
            decoration: const InputDecoration(labelText: '桌面协议'),
            items: [
              for (final protocol in _DesktopProtocol.values)
                DropdownMenuItem(value: protocol, child: Text(protocol.label)),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _protocol = value;
                _port.text = '${value.port}';
              });
            },
          ),
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _host,
                    decoration: const InputDecoration(labelText: '目标地址'),
                    onChanged: (value) => _host = value,
                  ),
                ),
                const SizedBox(width: 9),
                SizedBox(
                  width: constraints.maxWidth < 320 ? 82 : 112,
                  child: TextField(
                    controller: _port,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '目标端口'),
                  ),
                ),
              ],
            ),
          ),
          if (!canConnect)
            const Text(
              '选择已连接的真实 SSH 会话，即可建立桌面连接。',
              style: TextStyle(fontSize: 12, color: Colorset.secondary),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: ActionButton(
              _protocol == _DesktopProtocol.vnc ? '打开 VNC' : '建立 RDP 隧道',
              icon: LucideIcons.monitor,
              kind: ButtonStyleKind.primary,
              onPressed: canConnect && !_opening ? _connect : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _RdpDialog extends StatelessWidget {
  const _RdpDialog({required this.session, required this.forward});

  final WorkspaceSession session;
  final LocalForward forward;
  String get _address => '127.0.0.1:${forward.port}';

  Future<void> _open(BuildContext context) async {
    try {
      if (await openWindowsRdp(forward.port)) return;
      final launched = await launchUrlString(
        'rdp://full%20address=s:$_address',
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    } catch (_) {
      // Some clients can only accept an address entered manually.
    }
    if (context.mounted) feedback(context, '可复制地址，在已安装的 RDP 客户端中添加主机。');
  }

  Future<void> _export(BuildContext context) async {
    final file = 'full address:s:$_address\r\nprompt for credentials:i:1\r\n';
    try {
      if (await saveFile('SSH-Helper.rdp', Stream.value(utf8.encode(file))) &&
          context.mounted) {
        feedback(context, '已保存 RDP 配置');
      }
    } catch (_) {
      if (context.mounted) feedback(context, '无法保存 RDP 配置。');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final active = session.forwards.contains(forward);
      return FormDialog(
        title: 'RDP 远程桌面',
        icon: LucideIcons.monitor,
        actions: [
          if (active)
            ActionButton(
              '停止转发',
              kind: ButtonStyleKind.text,
              onPressed: () => session.removeForward(forward),
            ),
          ActionButton(
            '关闭',
            kind: ButtonStyleKind.text,
            onPressed: () => Navigator.pop(context),
          ),
          ActionButton(
            '打开 RDP 客户端',
            icon: LucideIcons.arrowUpRight,
            kind: ButtonStyleKind.primary,
            onPressed: active ? () => _open(context) : null,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 9,
          children: [
            Text(
              active ? '本地地址映射到 ${forward.destination}' : 'SSH 隧道已断开。',
              style: const TextStyle(fontSize: 13, color: Colorset.secondary),
            ),
            SelectableText(
              _address,
              style: const TextStyle(
                fontFamily: Colorset.mono,
                color: Colorset.accent,
              ),
            ),
            const Text(
              'RDP 客户端使用此地址。保持 SSH 会话打开，移动系统切换应用后可能暂停隧道。',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Colorset.secondary,
              ),
            ),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                ActionButton(
                  '复制地址',
                  icon: LucideIcons.copy,
                  onPressed: active
                      ? () async {
                          await Clipboard.setData(
                            ClipboardData(text: _address),
                          );
                          if (context.mounted) feedback(context, '已复制 RDP 地址');
                        }
                      : null,
                ),
                ActionButton(
                  '保存 RDP 文件',
                  icon: LucideIcons.download,
                  onPressed: active ? () => _export(context) : null,
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _VncViewer extends StatefulWidget {
  const _VncViewer({
    required this.session,
    required this.host,
    required this.port,
  });

  final WorkspaceSession session;
  final String host;
  final int port;

  @override
  State<_VncViewer> createState() => _VncViewerState();
}

class _VncViewerState extends State<_VncViewer> {
  VncBridge? _bridge;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final files = ['viewer.html', 'viewer.css', 'viewer.js', 'rfb.js'];
      final assets = await Future.wait(
        files.map((name) => rootBundle.load('assets/desktop/$name')),
      );
      final bridge = await VncBridge.start(
        assets: {
          for (final (index, file) in files.indexed)
            file: Uint8List.sublistView(assets[index]),
        },
        openChannel: () =>
            widget.session.openDesktopChannel(widget.host, widget.port),
      );
      if (!mounted) {
        await bridge.close();
        return;
      }
      setState(() => _bridge = bridge);
    } catch (_) {
      if (mounted) setState(() => _error = '无法加载 VNC 查看器。');
    }
  }

  @override
  void dispose() {
    if (_bridge case final bridge?) unawaited(bridge.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bridge = _bridge;
    return Scaffold(
      appBar: AppBar(
        title: Text('VNC · ${widget.session.host.name}'),
        backgroundColor: Colorset.rail,
      ),
      body: _error != null
          ? Center(child: Text(_error!))
          : bridge == null
          ? const Center(child: CircularProgressIndicator())
          : InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(bridge.url.toString())),
              initialSettings: InAppWebViewSettings(
                useShouldOverrideUrlLoading: true,
                allowFileAccess: false,
                allowContentAccess: false,
                allowFileAccessFromFileURLs: false,
                allowUniversalAccessFromFileURLs: false,
                supportZoom: false,
              ),
              shouldOverrideUrlLoading: (controller, navigation) async =>
                  navigation.request.url?.toString() == bridge.url.toString()
                  ? NavigationActionPolicy.ALLOW
                  : NavigationActionPolicy.CANCEL,
              onReceivedError: (controller, request, error) {
                if (mounted && request.isForMainFrame != false) {
                  setState(() => _error = '无法加载本地 VNC 页面，请检查设备的 WebView 组件。');
                }
              },
            ),
    );
  }
}
