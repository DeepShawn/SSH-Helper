import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/models.dart';
import '../core/workspace_session.dart';
import 'design.dart';

Future<void> showForwards(BuildContext context, WorkspaceSession session) =>
    showDialog<void>(
      context: context,
      builder: (_) => _ForwardDialog(session: session),
    );

class _ForwardDialog extends StatefulWidget {
  const _ForwardDialog({required this.session});
  final WorkspaceSession session;

  @override
  State<_ForwardDialog> createState() => _ForwardDialogState();
}

class _ForwardDialogState extends State<_ForwardDialog> {
  final _form = GlobalKey<FormState>();
  String _host = '127.0.0.1';
  String _remote = '';
  String _local = '';
  bool _busy = false;
  String? _error;

  Future<void> _start() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final forward = await widget.session.addForward(
        _host.trim(),
        int.parse(_remote.trim()),
        int.tryParse(_local.trim()) ?? 0,
      );
      if (mounted) feedback(context, '已开启 127.0.0.1:${forward.port}');
    } catch (_) {
      if (mounted) setState(() => _error = '无法监听本地端口，请换一个端口并检查 SSH 连接。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) => FormDialog(
      title: '本地端口转发',
      icon: LucideIcons.network,
      actions: [
        ActionButton(
          '完成',
          kind: ButtonStyleKind.text,
          onPressed: () => Navigator.pop(context),
        ),
        ActionButton(
          '开启转发',
          kind: ButtonStyleKind.primary,
          onPressed: _busy || !widget.session.canStartForward ? null : _start,
        ),
      ],
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '将本机 127.0.0.1 的端口映射到远程主机可访问的服务。',
              style: TextStyle(
                fontSize: 13,
                color: Colorset.secondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 13),
            TextFormField(
              initialValue: _host,
              onChanged: (value) => _host = value,
              decoration: const InputDecoration(labelText: '目标地址'),
              validator: (_) => validHost(_host.trim()) ? null : '请输入域名或 IP',
            ),
            const SizedBox(height: 13),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _port(
                    '目标端口',
                    (value) => _remote = value,
                    allowEmpty: false,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _port(
                    '本地端口（留空自动）',
                    (value) => _local = value,
                    allowEmpty: true,
                  ),
                ),
              ],
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Text(
                  error,
                  style: const TextStyle(color: Colorset.danger, fontSize: 12),
                ),
              ),
            if (widget.session.forwards.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              for (final forward in widget.session.forwards)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '127.0.0.1:${forward.port} → ${forward.destination}',
                    style: const TextStyle(
                      fontFamily: Colorset.mono,
                      fontSize: 12,
                    ),
                  ),
                  trailing: IconAction(
                    LucideIcons.x,
                    '停止转发',
                    () => widget.session.removeForward(forward),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _port(
    String label,
    ValueChanged<String> change, {
    required bool allowEmpty,
  }) => TextFormField(
    keyboardType: TextInputType.number,
    onChanged: change,
    decoration: InputDecoration(labelText: label),
    validator: (input) {
      final value = input?.trim() ?? '';
      if (value.isEmpty && allowEmpty) return null;
      final port = int.tryParse(value);
      return port == null || port < 1 || port > 65535 ? '1–65535' : null;
    },
  );
}
