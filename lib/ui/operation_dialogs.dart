import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/admin_tasks.dart';
import '../core/workspace_session.dart';
import 'design.dart';

Future<void> previewOperation(
  BuildContext context, {
  required OperationPlan plan,
  required WorkspaceSession? session,
  required void Function(WorkspaceSession session, String command) onInsert,
}) async {
  final username = session?.host.username;
  final shell = plan.command(username: username);
  final background = plan.command(username: username, unattended: true);
  final runnable = session?.canRunOperations == true && !plan.interactive;
  final mode = await showDialog<_OperationMode>(
    context: context,
    builder: (context) => FormDialog(
      title: plan.title,
      icon: LucideIcons.squareTerminal,
      actions: [
        ActionButton(
          '取消',
          kind: ButtonStyleKind.text,
          onPressed: () => Navigator.pop(context),
        ),
        ActionButton(
          '复制命令',
          icon: LucideIcons.copy,
          onPressed: () => Navigator.pop(context, _OperationMode.copy),
        ),
        if (session?.canRunOperations == true)
          ActionButton(
            '插入终端',
            icon: LucideIcons.arrowDownLeft,
            kind: runnable ? ButtonStyleKind.outlined : ButtonStyleKind.primary,
            onPressed: () => Navigator.pop(context, _OperationMode.insert),
          ),
        if (runnable)
          ActionButton(
            '执行',
            icon: LucideIcons.play,
            kind: ButtonStyleKind.primary,
            onPressed: () => Navigator.pop(context, _OperationMode.execute),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            session == null
                ? '命令预览'
                : '${session.host.name} · ${session.host.address}',
            style: const TextStyle(fontSize: 12, color: Colorset.accent),
          ),
          const SizedBox(height: 9),
          Text(plan.effect, style: const TextStyle(fontSize: 13, height: 1.6)),
          const SizedBox(height: 12),
          Panel(
            color: Colorset.canvas,
            padding: const EdgeInsets.all(11),
            child: SelectableText(
              runnable ? background : shell,
              style: const TextStyle(
                fontFamily: Colorset.mono,
                fontSize: 12,
                height: 1.55,
              ),
            ),
          ),
          if (runnable && plan.needsSudo(username)) ...[
            const SizedBox(height: 8),
            const Text(
              '执行使用非交互 sudo。需要输入口令时，选择「插入终端」。',
              style: TextStyle(
                fontSize: 12,
                color: Colorset.secondary,
                height: 1.5,
              ),
            ),
          ] else if (session?.host.demo == true) ...[
            const SizedBox(height: 8),
            const Text(
              '演示会话可预览和复制命令。连接真实主机后可直接执行。',
              style: TextStyle(fontSize: 12, color: Colorset.secondary),
            ),
          ],
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (mode) {
    case _OperationMode.copy:
      await Clipboard.setData(ClipboardData(text: shell));
      if (context.mounted) feedback(context, '已复制命令');
    case _OperationMode.insert:
      if (session!.canRunOperations) onInsert(session, shell);
    case _OperationMode.execute:
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _OperationOutput(
          session: session!,
          title: plan.title,
          command: background,
        ),
      );
    case null:
      break;
  }
}

enum _OperationMode { copy, insert, execute }

class _OperationOutput extends StatefulWidget {
  const _OperationOutput({
    required this.session,
    required this.title,
    required this.command,
  });

  final WorkspaceSession session;
  final String title;
  final String command;

  @override
  State<_OperationOutput> createState() => _OperationOutputState();
}

class _OperationOutputState extends State<_OperationOutput> {
  SSHSession? _channel;
  Timer? _refresh;
  String _output = '';
  String _status = '正在启动任务';
  Color _statusColor = Colorset.accent;
  bool _running = true;
  bool _truncated = false;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  void _append(String chunk) {
    if (!mounted || !_running) return;
    final printable = chunk
        .replaceAll(RegExp(r'\x1b\[[0-?]*[ -/]*[@-~]'), '')
        .replaceAll(RegExp(r'[\x00-\x08\x0b-\x0c\x0e-\x1f\x7f]'), '');
    _output += printable;
    if (_output.length > 64000) {
      _truncated = true;
      _output = _output.substring(_output.length - 60000);
    }
    _refresh ??= Timer(const Duration(milliseconds: 100), () {
      _refresh = null;
      if (mounted) setState(() {});
    });
  }

  Future<void> _run() async {
    try {
      final channel = await widget.session.openOperation(widget.command);
      if (!mounted || !_running) {
        channel.close();
        return;
      }
      _channel = channel;
      setState(() => _status = '正在执行');
      Future<void> read(Stream<List<int>> stream) => stream
          .transform(const Utf8Decoder(allowMalformed: true))
          .forEach(_append);
      unawaited(
        channel.stdin.close().then<void>(
          (_) {},
          onError: (Object _, StackTrace _) {},
        ),
      );
      await Future.wait<void>([
        read(channel.stdout.cast<List<int>>()),
        read(channel.stderr.cast<List<int>>()),
        channel.done,
      ], eagerError: true);
      final code = channel.exitCode;
      _complete(
        code == 0
            ? '完成 · 退出码 0'
            : code == null
            ? '连接结束 · 未收到退出码'
            : '任务结束 · 退出码 $code',
        code == 0 ? Colorset.green : Colorset.danger,
      );
    } on TimeoutException {
      _complete('服务器未确认任务状态，请检查远端输出。', Colorset.danger);
    } catch (_) {
      _complete('SSH 任务通道已中断或遭到拒绝。', Colorset.danger);
    }
  }

  void _complete(String status, Color color) {
    if (!mounted || !_running) return;
    setState(() {
      _running = false;
      _status = status;
      _statusColor = color;
    });
  }

  void _stop() {
    _channel?.kill(SSHSignal.TERM);
    _channel?.close();
    _complete('已关闭任务通道，请在服务器上核对任务状态。', Colorset.secondary);
  }

  @override
  void dispose() {
    _refresh?.cancel();
    if (_running) _channel?.close();
    super.dispose();
  }

  String get _visibleOutput => _truncated ? '［显示最近的任务输出］\n$_output' : _output;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_running,
    child: FormDialog(
      title: widget.title,
      icon: LucideIcons.squareTerminal,
      actions: [
        if (_output.isNotEmpty)
          ActionButton(
            '复制输出',
            icon: LucideIcons.copy,
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: _visibleOutput)),
          ),
        if (_running)
          ActionButton('停止任务', onPressed: _stop)
        else
          ActionButton(
            '完成',
            kind: ButtonStyleKind.primary,
            onPressed: () => Navigator.pop(context),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${widget.session.host.name} · ${widget.session.host.address}',
            style: const TextStyle(color: Colorset.secondary, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 7,
            children: [
              StatusDot(_statusColor),
              Text(
                _status,
                style: TextStyle(color: _statusColor, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 9),
          if (_running) const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 9),
          Panel(
            color: Colorset.canvas,
            padding: const EdgeInsets.all(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: 92,
                maxHeight: 300,
                minWidth: double.infinity,
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  _output.isEmpty ? '等待服务器输出' : _visibleOutput,
                  style: const TextStyle(
                    fontFamily: Colorset.mono,
                    fontFamilyFallback: Colorset.fallback,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
