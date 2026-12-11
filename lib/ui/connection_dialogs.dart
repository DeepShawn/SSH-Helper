import 'package:dartssh2/dartssh2.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/models.dart';
import 'design.dart';

typedef HostEdit = ({HostProfile host, bool connect});
typedef CredentialEdit = ({Credentials credentials, bool remember});

Future<HostEdit?> editHost(
  BuildContext context,
  List<HostProfile> hosts, {
  HostProfile? original,
}) => showDialog<HostEdit>(
  context: context,
  builder: (context) => _HostDialog(hosts: hosts, original: original),
);

class _HostDialog extends StatefulWidget {
  const _HostDialog({required this.hosts, this.original});
  final List<HostProfile> hosts;
  final HostProfile? original;

  @override
  State<_HostDialog> createState() => _HostDialogState();
}

class _HostDialogState extends State<_HostDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.original?.name);
  late final _host = TextEditingController(text: widget.original?.host);
  late final _port = TextEditingController(
    text: (widget.original?.port ?? 22).toString(),
  );
  late final _user = TextEditingController(text: widget.original?.username);
  late final _group = TextEditingController(text: widget.original?.group);
  late HostAuth _auth = widget.original?.auth ?? HostAuth.password;
  late String? _jumpId = widget.original?.jumpId;

  @override
  void dispose() {
    for (final controller in [_name, _host, _port, _user, _group]) {
      controller.dispose();
    }
    super.dispose();
  }

  String get _normalizedHost {
    final value = _host.text.trim();
    return value.startsWith('[') && value.endsWith(']')
        ? value.substring(1, value.length - 1)
        : value;
  }

  void _save({required bool connect}) {
    if (!_form.currentState!.validate()) return;
    final name = _name.text.trim();
    final host = _normalizedHost;
    final profile = HostProfile(
      id: widget.original?.id ?? newId(),
      name: name.isEmpty ? host : name,
      host: host,
      port: int.parse(_port.text.trim()),
      username: _user.text.trim(),
      group: _group.text.trim(),
      favorite: widget.original?.favorite ?? false,
      auth: _auth,
      jumpId: _jumpId,
    );
    Navigator.pop(context, (host: profile, connect: connect));
  }

  @override
  Widget build(BuildContext context) {
    final original = widget.original;
    final available = widget.hosts
        .where((host) => host.id != original?.id)
        .toList();
    final missingJump =
        _jumpId != null && !available.any((host) => host.id == _jumpId);
    return FormDialog(
      title: original == null ? '新建 SSH 连接' : '编辑主机',
      icon: LucideIcons.server,
      actions: [
        ActionButton(
          '取消',
          kind: ButtonStyleKind.text,
          onPressed: () => Navigator.pop(context),
        ),
        ActionButton('保存', onPressed: () => _save(connect: false)),
        ActionButton(
          '保存并连接',
          kind: ButtonStyleKind.primary,
          onPressed: () => _save(connect: true),
        ),
      ],
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _text(_name, '主机名称（可选）', hint: '例如：开发服务器', length: 80),
            const SizedBox(height: 13),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _text(
                    _host,
                    '主机地址',
                    hint: 'server.example.com',
                    length: 255,
                    validator: (_) =>
                        validHost(_normalizedHost) ? null : '请输入域名或 IP 地址',
                  ),
                ),
                const SizedBox(width: 9),
                SizedBox(
                  width: 99,
                  child: _text(
                    _port,
                    '端口',
                    length: 5,
                    keyboard: TextInputType.number,
                    validator: (value) {
                      final port = int.tryParse(value?.trim() ?? '');
                      return port == null || port < 1 || port > 65535
                          ? '1–65535'
                          : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            _text(
              _user,
              '用户名',
              hint: 'ubuntu',
              length: 80,
              validator: (text) => text!.trim().isEmpty ? '请输入用户名' : null,
            ),
            const SizedBox(height: 13),
            DropdownButtonFormField<HostAuth>(
              initialValue: _auth,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '身份认证'),
              items: [
                for (final auth in HostAuth.values)
                  DropdownMenuItem(value: auth, child: Text(auth.label)),
              ],
              onChanged: (value) => setState(() => _auth = value!),
            ),
            const SizedBox(height: 13),
            _text(_group, '分组（可选）', hint: '例如：个人设备', length: 40),
            if (available.isNotEmpty || missingJump) ...[
              const SizedBox(height: 13),
              DropdownButtonFormField<String>(
                initialValue: _jumpId ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: '跳板主机'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('直接连接')),
                  if (missingJump)
                    DropdownMenuItem(
                      value: _jumpId!,
                      child: const Text('跳板主机已丢失'),
                    ),
                  for (final host in available)
                    DropdownMenuItem(
                      value: host.id,
                      child: Text(
                        host.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _jumpId = value == '' ? null : value),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _text(
    TextEditingController controller,
    String label, {
    String? hint,
    required int length,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      counterText: '',
    ),
    maxLength: length,
    keyboardType: keyboard,
    validator: validator,
    style: const TextStyle(fontSize: 13),
    textInputAction: TextInputAction.next,
    autocorrect: false,
  );
}

Future<CredentialEdit?> requestCredentials(
  BuildContext context,
  HostProfile host,
) => showDialog<CredentialEdit>(
  context: context,
  builder: (_) => _CredentialDialog(host: host),
);

class _CredentialDialog extends StatefulWidget {
  const _CredentialDialog({required this.host});
  final HostProfile host;

  @override
  State<_CredentialDialog> createState() => _CredentialDialogState();
}

class _CredentialDialogState extends State<_CredentialDialog> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _pem = TextEditingController();
  final _passphrase = TextEditingController();
  bool _remember = false;
  bool _loading = false;
  String? _importError;

  @override
  void dispose() {
    for (final controller in [_password, _pem, _passphrase]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _importKey() async {
    setState(() {
      _loading = true;
      _importError = null;
    });
    try {
      final file = await openFile();
      if (file == null) return;
      if (await file.length() > 65536) {
        throw const FormatException('私钥文件大于 64 KB。');
      }
      final pem = await file.readAsString();
      if (!pem.contains('PRIVATE KEY-----')) {
        throw const FormatException('请选择 OpenSSH 或 PEM 私钥文件。');
      }
      if (mounted) setState(() => _pem.text = pem);
    } on FormatException catch (error) {
      if (mounted) setState(() => _importError = error.message);
    } catch (_) {
      if (mounted) setState(() => _importError = '无法读取私钥文件。');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (
      credentials: Credentials(
        password: _password.text,
        pem: _pem.text,
        passphrase: _passphrase.text,
      ),
      remember: _remember,
    ));
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: '登录 ${widget.host.name}',
    icon: LucideIcons.keyRound,
    actions: [
      ActionButton(
        '取消',
        kind: ButtonStyleKind.text,
        onPressed: () => Navigator.pop(context),
      ),
      ActionButton(
        '连接',
        kind: ButtonStyleKind.primary,
        onPressed: _loading ? null : _submit,
      ),
    ],
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.host.address,
            style: const TextStyle(
              fontFamily: Colorset.mono,
              color: Colorset.secondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          if (widget.host.auth == HostAuth.key) ...[
            ActionButton(
              '选择私钥文件',
              icon: LucideIcons.fileKey,
              onPressed: _loading ? null : _importKey,
            ),
            if (_importError case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  message,
                  style: const TextStyle(color: Colorset.danger),
                ),
              ),
            const SizedBox(height: 9),
            TextFormField(
              controller: _pem,
              minLines: 3,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              obscureText: false,
              style: const TextStyle(fontFamily: Colorset.mono, fontSize: 11),
              decoration: const InputDecoration(labelText: 'OpenSSH 或 PEM 私钥'),
              validator: (value) =>
                  value!.contains('PRIVATE KEY-----') ? null : '请选择或粘贴私钥',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passphrase,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: '私钥口令（如适用）'),
            ),
          ] else
            TextFormField(
              autofocus: true,
              controller: _password,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'SSH 密码'),
              validator: (value) => value!.isEmpty ? '请输入密码' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _remember,
            onChanged: (value) => setState(() => _remember = value ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('连接成功后存入系统安全存储', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    ),
  );
}

Future<List<String>?> askChallenge(
  BuildContext context,
  HostProfile host,
  SSHUserInfoRequest request,
) async {
  if (request.prompts.isEmpty) return [];
  return showDialog<List<String>>(
    context: context,
    builder: (_) => _ChallengeDialog(host: host, request: request),
  );
}

class _ChallengeDialog extends StatefulWidget {
  const _ChallengeDialog({required this.host, required this.request});
  final HostProfile host;
  final SSHUserInfoRequest request;

  @override
  State<_ChallengeDialog> createState() => _ChallengeDialogState();
}

class _ChallengeDialogState extends State<_ChallengeDialog> {
  late final _fields = [
    for (final _ in widget.request.prompts) TextEditingController(),
  ];

  @override
  void dispose() {
    for (final controller in _fields) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: '交互验证 · ${widget.host.name}',
    icon: LucideIcons.shieldCheck,
    actions: [
      ActionButton(
        '取消',
        kind: ButtonStyleKind.text,
        onPressed: () => Navigator.pop(context),
      ),
      ActionButton(
        '验证',
        kind: ButtonStyleKind.primary,
        onPressed: () =>
            Navigator.pop(context, _fields.map((field) => field.text).toList()),
      ),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.request.instruction.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(widget.request.instruction),
          ),
        for (final (index, prompt) in widget.request.prompts.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TextField(
              controller: _fields[index],
              obscureText: !prompt.echo,
              autofocus: index == 0,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: prompt.promptText.trim()),
            ),
          ),
      ],
    ),
  );
}

Future<bool> confirmFingerprint(
  BuildContext context,
  HostProfile host,
  String algorithm,
  String fingerprint, {
  String? previous,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => FormDialog(
        title: previous == null ? '验证服务器身份' : '主机指纹已变更',
        icon: previous == null
            ? LucideIcons.shieldCheck
            : LucideIcons.shieldAlert,
        actions: [
          ActionButton(
            previous == null ? '取消' : '关闭',
            kind: ButtonStyleKind.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          if (previous == null)
            ActionButton(
              '信任并连接',
              kind: ButtonStyleKind.primary,
              onPressed: () => Navigator.pop(context, true),
            ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${host.endpoint} · $algorithm',
              style: const TextStyle(color: Colorset.secondary, fontSize: 13),
            ),
            const SizedBox(height: 11),
            if (previous case final old?) ...[
              const Text(
                '已信任的指纹',
                style: TextStyle(color: Colorset.secondary, fontSize: 12),
              ),
              SelectableText(
                old,
                style: const TextStyle(fontFamily: Colorset.mono, fontSize: 11),
              ),
              const SizedBox(height: 10),
            ],
            const Text(
              '服务器提供的指纹',
              style: TextStyle(color: Colorset.secondary, fontSize: 12),
            ),
            const SizedBox(height: 5),
            Panel(
              color: Colorset.canvas,
              padding: const EdgeInsets.all(10),
              child: SelectableText(
                fingerprint,
                style: const TextStyle(
                  fontFamily: Colorset.mono,
                  color: Colorset.accent,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              previous == null
                  ? '请通过可信渠道向管理员核对指纹，确认相符后再继续。'
                  : '连接已阻止。请向管理员核对变更，再到设置中删除旧指纹并重新连接。',
              style: const TextStyle(
                color: Colorset.secondary,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    ) ??
    false;
