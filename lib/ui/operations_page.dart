import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/admin_tasks.dart';
import '../core/workspace_session.dart';
import 'design.dart';
import 'operation_dialogs.dart';
import 'remote_desktop.dart';

enum _Tool {
  docker('Docker', LucideIcons.box, Colorset.blue),
  daily('日常巡检', LucideIcons.activity, Colorset.green),
  server('服务器与服务', LucideIcons.server, Colorset.accent),
  account('账号与权限', LucideIcons.users, Colorset.purple),
  firewall('防火墙与端口', LucideIcons.shieldCheck, Colorset.accent),
  desktop('远程桌面', LucideIcons.monitor, Colorset.blue);

  const _Tool(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

class OperationsPage extends StatefulWidget {
  const OperationsPage({
    super.key,
    required this.sessions,
    required this.active,
    required this.onSelect,
    required this.onConnect,
    required this.onInsert,
  });

  final List<WorkspaceSession> sessions;
  final WorkspaceSession? active;
  final ValueChanged<WorkspaceSession> onSelect;
  final VoidCallback onConnect;
  final void Function(WorkspaceSession, String) onInsert;

  @override
  State<OperationsPage> createState() => _OperationsPageState();
}

class _OperationsPageState extends State<OperationsPage> {
  _Tool _tool = _Tool.docker;

  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions.where((item) => item.ready).toList();
    final active = sessions.contains(widget.active)
        ? widget.active
        : sessions.firstOrNull;
    void preview(OperationPlan Function() plan) {
      try {
        previewOperation(
          context,
          plan: plan(),
          session: active,
          onInsert: widget.onInsert,
        );
      } on FormatException catch (error) {
        feedback(context, error.message);
      }
    }

    final content = switch (_tool) {
      _Tool.docker => _DockerForm(preview: preview),
      _Tool.daily => _DailyTools(preview: preview),
      _Tool.server => _ServerForm(preview: preview),
      _Tool.account => _AccountForm(preview: preview),
      _Tool.firewall => _FirewallForm(preview: preview),
      _Tool.desktop => DesktopForm(session: active),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PageTitle('运维工具', '部署服务、运维服务器及连接远程桌面。'),
        const SizedBox(height: 18),
        Panel(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final selection = DropdownButtonFormField<WorkspaceSession>(
                key: ValueKey(active?.id),
                initialValue: active,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '目标 SSH 会话'),
                hint: const Text('选择已连接的主机'),
                items: [
                  for (final session in sessions)
                    DropdownMenuItem(
                      value: session,
                      child: Text(
                        session.host.demo
                            ? '${session.host.name} · 演示'
                            : '${session.host.name} · ${session.host.address}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: sessions.isEmpty
                    ? null
                    : (session) {
                        if (session != null) widget.onSelect(session);
                      },
              );
              final connect = ActionButton(
                '连接主机',
                icon: LucideIcons.plug,
                onPressed: widget.onConnect,
              );
              if (constraints.maxWidth < 390) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [selection, connect],
                );
              }
              return Row(
                children: [
                  Expanded(child: selection),
                  const SizedBox(width: 10),
                  connect,
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 15),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 700) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 196,
                    child: Panel(
                      padding: const EdgeInsets.all(7),
                      child: Column(
                        children: [for (final tool in _Tool.values) _tab(tool)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: content),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final tool in _Tool.values) _tab(tool, compact: true),
                  ],
                ),
                const SizedBox(height: 13),
                content,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _tab(_Tool tool, {bool compact = false}) {
    final active = _tool == tool;
    return Semantics(
      selected: active,
      child: Material(
        borderRadius: BorderRadius.circular(7),
        color: active
            ? Colorset.amberPanel
            : compact
            ? Colorset.surface
            : Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: () => setState(() => _tool = tool),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 9,
              vertical: compact ? 8 : 12,
            ),
            child: Row(
              mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Icon(
                  tool.icon,
                  size: 16,
                  color: active ? Colorset.accent : tool.color,
                ),
                const SizedBox(width: 7),
                Text(
                  tool.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? Colorset.accent : Colorset.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

typedef _Preview = void Function(OperationPlan Function());

class _ToolPanel extends StatelessWidget {
  const _ToolPanel(
    this.title,
    this.detail,
    this.icon, {
    required this.children,
  });

  final String title;
  final String detail;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title, icon: icon),
        const SizedBox(height: 6),
        Text(
          detail,
          style: const TextStyle(
            fontSize: 12,
            height: 1.55,
            color: Colorset.secondary,
          ),
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}

enum _DockerMode {
  image('镜像部署'),
  compose('Compose 部署'),
  manage('容器管理');

  const _DockerMode(this.label);
  final String label;
}

class _DockerForm extends StatefulWidget {
  const _DockerForm({required this.preview});
  final _Preview preview;

  @override
  State<_DockerForm> createState() => _DockerFormState();
}

class _DockerFormState extends State<_DockerForm> {
  _DockerMode _mode = _DockerMode.image;
  ContainerAction _action = ContainerAction.list;
  RestartPolicy _restart = RestartPolicy.unlessStopped;
  PortProtocol _protocol = PortProtocol.tcp;
  String _image = 'nginx:alpine';
  String _name = 'web';
  String _hostPort = '8080';
  String _containerPort = '80';
  String _compose = '/srv/app/compose.yaml';
  String _env = '';
  String _mountSource = '';
  String _mountTarget = '';
  bool _publicBind = false;
  bool _sudo = false;
  bool _readOnly = false;
  int _presetRevision = 0;

  void _preset(
    String image,
    String name,
    String hostPort,
    String containerPort,
  ) {
    setState(() {
      _image = image;
      _name = name;
      _hostPort = hostPort;
      _containerPort = containerPort;
      _protocol = PortProtocol.tcp;
      _publicBind = false;
      _presetRevision++;
    });
  }

  OperationPlan _plan() => switch (_mode) {
    _DockerMode.image => deployImage(
      image: _image,
      name: _name,
      hostPort: _hostPort,
      containerPort: _containerPort,
      protocol: _protocol,
      publicBind: _publicBind,
      sudo: _sudo,
      restart: _restart,
      envFile: _env,
      mountSource: _mountSource,
      mountTarget: _mountTarget,
      readOnlyMount: _readOnly,
    ),
    _DockerMode.compose => deployCompose(_compose, sudo: _sudo),
    _DockerMode.manage => manageContainer(_action, _name, sudo: _sudo),
  };

  @override
  Widget build(BuildContext context) => _ToolPanel(
    'Docker 容器',
    '拉取镜像、启动容器、部署 Compose 项目或查看运行日志。',
    LucideIcons.box,
    children: [
      _choice(
        '操作类型',
        _mode,
        _DockerMode.values,
        (value) => value.label,
        (value) => setState(() => _mode = value),
      ),
      const SizedBox(height: 11),
      if (_mode == _DockerMode.image) ...[
        Wrap(
          spacing: 6,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              '常用镜像',
              style: TextStyle(fontSize: 12, color: Colorset.secondary),
            ),
            ActionButton(
              'Nginx',
              small: true,
              onPressed: () => _preset('nginx:alpine', 'web', '8080', '80'),
            ),
            ActionButton(
              'Caddy',
              small: true,
              onPressed: () => _preset('caddy:2-alpine', 'caddy', '8080', '80'),
            ),
            ActionButton(
              'Redis',
              small: true,
              onPressed: () => _preset('redis:alpine', 'redis', '6379', '6379'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _pair(
          _text(
            '镜像与版本',
            _image,
            (value) => _image = value,
            hint: 'nginx:alpine',
            revision: _presetRevision,
          ),
          _text(
            '容器名称',
            _name,
            (value) => _name = value,
            revision: _presetRevision,
          ),
        ),
        const SizedBox(height: 11),
        _pair(
          _text(
            '服务器端口',
            _hostPort,
            (value) => _hostPort = value,
            number: true,
            revision: _presetRevision,
          ),
          _text(
            '容器端口',
            _containerPort,
            (value) => _containerPort = value,
            number: true,
            revision: _presetRevision,
          ),
        ),
        const SizedBox(height: 11),
        _pair(
          _choice(
            '端口绑定',
            _publicBind,
            const [false, true],
            (value) => value ? '全部接口 · 0.0.0.0' : '服务器本机 · 127.0.0.1',
            (value) => setState(() => _publicBind = value),
          ),
          _choice(
            '协议',
            _protocol,
            PortProtocol.values,
            (value) => value.label,
            (value) => setState(() => _protocol = value),
          ),
        ),
        const SizedBox(height: 4),
        ExpansionTile(
          title: const Text('环境变量与挂载', style: TextStyle(fontSize: 13)),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 7),
          maintainState: true,
          children: [
            _choice(
              '重启策略',
              _restart,
              RestartPolicy.values,
              (value) => value.label,
              (value) => setState(() => _restart = value),
            ),
            const SizedBox(height: 9),
            _text(
              '远程环境文件',
              _env,
              (value) => _env = value,
              hint: '/srv/app/.env',
            ),
            const SizedBox(height: 9),
            _pair(
              _text(
                '服务器目录',
                _mountSource,
                (value) => _mountSource = value,
                hint: '/srv/app/data',
              ),
              _text(
                '容器内路径',
                _mountTarget,
                (value) => _mountTarget = value,
                hint: '/data',
              ),
            ),
            _switch(
              '只读挂载',
              _readOnly,
              (value) => setState(() => _readOnly = value),
            ),
          ],
        ),
      ] else if (_mode == _DockerMode.compose) ...[
        _text('远程 Compose 文件', _compose, (value) => _compose = value),
        const SizedBox(height: 6),
        const Text(
          '可用 SFTP 上传 compose.yaml 及配套文件，再使用服务器上的绝对路径。',
          style: TextStyle(
            fontSize: 12,
            color: Colorset.secondary,
            height: 1.5,
          ),
        ),
      ] else ...[
        _choice(
          '容器操作',
          _action,
          ContainerAction.values,
          (value) => value.label,
          (value) => setState(() => _action = value),
        ),
        if (_action != ContainerAction.list) ...[
          const SizedBox(height: 10),
          _text('容器名称', _name, (value) => _name = value),
        ],
      ],
      _switch(
        '通过 sudo 访问 Docker',
        _sudo,
        (value) => setState(() => _sudo = value),
      ),
      _previewButton(() => widget.preview(_plan)),
    ],
  );
}

class _DailyTools extends StatelessWidget {
  const _DailyTools({required this.preview});
  final _Preview preview;

  static const _items = [
    (healthOverview, LucideIcons.activity),
    (listeningPorts, LucideIcons.network),
    (runningProcesses, LucideIcons.cpu),
    (failedServices, LucideIcons.circleAlert),
    (
      OperationPlan('重启主机', '重启目标 Linux 主机。当前 SSH 连接会断开。', [
        OperationStep(['systemctl', 'reboot'], privileged: true),
      ]),
      LucideIcons.rotateCw,
    ),
  ];

  @override
  Widget build(BuildContext context) => _ToolPanel(
    '日常巡检',
    '查看设备状况、监听端口、进程及服务。',
    LucideIcons.activity,
    children: [
      for (final (plan, icon) in _items)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: GlyphTile(icon, size: 35),
          title: Text(
            plan.title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            plan.effect,
            style: const TextStyle(fontSize: 12, color: Colorset.secondary),
          ),
          trailing: IconAction(
            LucideIcons.arrowUpRight,
            '预览${plan.title}',
            () => preview(() => plan),
          ),
          onTap: () => preview(() => plan),
        ),
    ],
  );
}

class _ServerForm extends StatefulWidget {
  const _ServerForm({required this.preview});
  final _Preview preview;

  @override
  State<_ServerForm> createState() => _ServerFormState();
}

class _ServerFormState extends State<_ServerForm> {
  LinuxFamily _family = LinuxFamily.debian;
  ServerPreset _preset = ServerPreset.nginx;
  ServiceAction _action = ServiceAction.status;
  String _service = 'nginx.service';

  @override
  Widget build(BuildContext context) {
    final presets = [
      ServerPreset.nginx,
      if (_family != LinuxFamily.enterprise) ServerPreset.docker,
      ServerPreset.tools,
      if (_family == LinuxFamily.debian) ServerPreset.desktop,
    ];
    return Column(
      spacing: 12,
      children: [
        _ToolPanel(
          '服务器搭建',
          '通过系统软件源安装服务，适用于使用 systemd 的 Linux 主机。',
          LucideIcons.server,
          children: [
            _pair(
              _choice(
                'Linux 发行版',
                _family,
                LinuxFamily.values,
                (value) => value.label,
                (value) {
                  setState(() {
                    _family = value;
                    _preset = ServerPreset.nginx;
                  });
                },
              ),
              _choice(
                '服务预设',
                _preset,
                presets,
                (value) => value.label,
                (value) => setState(() => _preset = value),
              ),
            ),
            const SizedBox(height: 11),
            _previewButton(
              () => widget.preview(() => setupServer(_family, _preset)),
            ),
          ],
        ),
        _ToolPanel(
          '服务管理',
          '检查状态和日志，或启动、停止、重启 systemd 服务。',
          LucideIcons.settings2,
          children: [
            _pair(
              _text('服务名', _service, (value) => _service = value),
              _choice(
                '服务操作',
                _action,
                ServiceAction.values,
                (value) => value.label,
                (value) => setState(() => _action = value),
              ),
            ),
            const SizedBox(height: 11),
            _previewButton(
              () => widget.preview(() => manageService(_action, _service)),
            ),
          ],
        ),
      ],
    );
  }
}

class _AccountForm extends StatefulWidget {
  const _AccountForm({required this.preview});
  final _Preview preview;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  LinuxFamily _family = LinuxFamily.debian;
  AccountAction _action = AccountAction.create;
  String _username = '';

  @override
  Widget build(BuildContext context) => _ToolPanel(
    '账号与权限',
    '创建 Linux 账号、设置密码，或维护 sudo / wheel 管理员组。',
    LucideIcons.users,
    children: [
      _pair(
        _choice(
          '账号操作',
          _action,
          AccountAction.values,
          (value) => value.label,
          (value) => setState(() => _action = value),
        ),
        _choice(
          'Linux 发行版',
          _family,
          LinuxFamily.values,
          (value) => value.label,
          (value) => setState(() => _family = value),
        ),
      ),
      const SizedBox(height: 11),
      _text('用户名', _username, (value) => _username = value, hint: 'operator'),
      const SizedBox(height: 11),
      _previewButton(
        () => widget.preview(() => manageAccount(_action, _family, _username)),
      ),
    ],
  );
}

class _FirewallForm extends StatefulWidget {
  const _FirewallForm({required this.preview});
  final _Preview preview;

  @override
  State<_FirewallForm> createState() => _FirewallFormState();
}

class _FirewallFormState extends State<_FirewallForm> {
  FirewallTool _tool = FirewallTool.ufw;
  FirewallAction _action = FirewallAction.allow;
  PortProtocol _protocol = PortProtocol.tcp;
  String _port = '443';
  String _source = '';
  String _zone = 'public';
  bool _anySource = false;
  bool _permanent = false;

  @override
  Widget build(BuildContext context) => _ToolPanel(
    '防火墙与端口',
    '管理服务器的入站规则。云安全组与容器端口映射需在各自的配置中管理。',
    LucideIcons.shieldCheck,
    children: [
      _pair(
        _choice(
          '防火墙',
          _tool,
          FirewallTool.values,
          (value) => value.label,
          (value) => setState(() => _tool = value),
        ),
        _choice(
          '规则操作',
          _action,
          FirewallAction.values,
          (value) => value.label,
          (value) => setState(() => _action = value),
        ),
      ),
      if (_action != FirewallAction.list) ...[
        const SizedBox(height: 11),
        _pair(
          _text('入站端口', _port, (value) => _port = value, number: true),
          _choice(
            '协议',
            _protocol,
            PortProtocol.values,
            (value) => value.label,
            (value) => setState(() => _protocol = value),
          ),
        ),
        _switch(
          _action == FirewallAction.allow ? '允许任意来源' : '匹配任意来源规则',
          _anySource,
          (value) => setState(() => _anySource = value),
        ),
        if (!_anySource)
          _text(
            '来源 IP 或 CIDR',
            _source,
            (value) => _source = value,
            hint: '192.0.2.0/24',
          ),
      ],
      if (_tool == FirewallTool.firewalld) ...[
        const SizedBox(height: 10),
        _text('firewalld 区域', _zone, (value) => _zone = value),
        _switch(
          '持久配置 · 下次加载时生效',
          _permanent,
          (value) => setState(() => _permanent = value),
        ),
      ],
      const SizedBox(height: 11),
      _previewButton(
        () => widget.preview(
          () => firewallRule(
            tool: _tool,
            action: _action,
            port: _port,
            protocol: _protocol,
            source: _source,
            anySource: _anySource,
            zone: _zone,
            permanent: _permanent,
          ),
        ),
      ),
    ],
  );
}

Widget _choice<T>(
  String label,
  T initial,
  List<T> items,
  String Function(T) labelFor,
  ValueChanged<T> change,
) => DropdownButtonFormField<T>(
  key: ValueKey((label, initial)),
  initialValue: initial,
  isExpanded: true,
  style: const TextStyle(
    fontSize: 13,
    color: Colorset.ink,
    fontFamily: 'Inter',
    fontFamilyFallback: Colorset.fallback,
  ),
  decoration: InputDecoration(labelText: label),
  items: [
    for (final item in items)
      DropdownMenuItem(
        value: item,
        child: Text(
          labelFor(item),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
  ],
  onChanged: (value) {
    if (value != null) change(value);
  },
);

Widget _text(
  String label,
  String initial,
  ValueChanged<String> change, {
  String? hint,
  bool number = false,
  int? revision,
}) => TextFormField(
  key: ValueKey((label, revision)),
  initialValue: initial,
  autocorrect: false,
  enableSuggestions: false,
  keyboardType: number ? TextInputType.number : TextInputType.text,
  decoration: InputDecoration(labelText: label, hintText: hint),
  style: const TextStyle(
    fontSize: 13,
    fontFamily: 'Inter',
    fontFamilyFallback: Colorset.fallback,
  ),
  onChanged: change,
);

Widget _pair(Widget first, Widget second) => LayoutBuilder(
  builder: (context, constraints) {
    if (constraints.maxWidth < 360) {
      return Column(spacing: 9, children: [first, second]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 9),
        Expanded(child: second),
      ],
    );
  },
);

Widget _switch(String label, bool value, ValueChanged<bool> change) =>
    SwitchListTile(
      title: Text(label, style: const TextStyle(fontSize: 13)),
      value: value,
      onChanged: change,
      contentPadding: EdgeInsets.zero,
      dense: true,
    );

Widget _previewButton(VoidCallback action) => Align(
  alignment: Alignment.centerRight,
  child: ActionButton(
    '预览命令',
    icon: LucideIcons.squareTerminal,
    kind: ButtonStyleKind.primary,
    onPressed: action,
  ),
);
