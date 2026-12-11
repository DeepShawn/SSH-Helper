enum LinuxFamily {
  debian('Debian / Ubuntu', 'sudo'),
  fedora('Fedora', 'wheel'),
  enterprise('RHEL / Rocky / AlmaLinux', 'wheel');

  const LinuxFamily(this.label, this.adminGroup);
  final String label;
  final String adminGroup;
}

enum PortProtocol {
  tcp,
  udp;

  String get label => name.toUpperCase();
}

class OperationPlan {
  const OperationPlan(
    this.title,
    this.effect,
    this.steps, {
    this.interactive = false,
  });

  final String title;
  final String effect;
  final List<OperationStep> steps;
  final bool interactive;

  bool needsSudo(String? username) =>
      username != 'root' && steps.any((step) => step.privileged);

  String command({String? username, bool unattended = false}) => steps
      .map((step) {
        final args = [
          if (username != 'root' && step.privileged) ...[
            'sudo',
            if (unattended) '-n',
          ],
          ...step.arguments,
        ];
        return args.map(_quote).join(' ');
      })
      .join(' && ');
}

class OperationStep {
  const OperationStep(this.arguments, {this.privileged = false});

  final List<String> arguments;
  final bool privileged;
}

String _quote(String value) =>
    RegExp(r'^[A-Za-z0-9_./:@=%+,-]+$').hasMatch(value)
    ? value
    : "'${value.replaceAll("'", "'\"'\"'")}'";

String _containerName(String value) {
  final name = value.trim();
  if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,62}$').hasMatch(name)) {
    throw const FormatException('容器名称可使用字母、数字、点、下划线和连字符。');
  }
  return name;
}

String _absolutePath(String value) {
  final path = value.trim();
  if (!path.startsWith('/') ||
      path.length > 512 ||
      RegExp(r'[\x00-\x1f\x7f]').hasMatch(path)) {
    throw const FormatException('请输入有效的远程绝对路径。');
  }
  return path;
}

int operationPort(String value) {
  final port = int.tryParse(value.trim());
  if (port == null || port < 1 || port > 65535) {
    throw const FormatException('端口须在 1–65535 之间。');
  }
  return port;
}

enum RestartPolicy {
  unlessStopped('unless-stopped', '除非手动停止'),
  onFailure('on-failure', '失败后重启'),
  always('always', '始终重启'),
  never('no', '关闭自动重启');

  const RestartPolicy(this.value, this.label);
  final String value;
  final String label;
}

OperationPlan deployImage({
  required String image,
  required String name,
  String hostPort = '',
  String containerPort = '',
  PortProtocol protocol = PortProtocol.tcp,
  bool publicBind = false,
  bool sudo = false,
  RestartPolicy restart = RestartPolicy.unlessStopped,
  String envFile = '',
  String mountSource = '',
  String mountTarget = '',
  bool readOnlyMount = false,
}) {
  final ref = image.trim();
  // Keep a registry or tag colon and an optional content digest in the argument.
  const imagePattern =
      r'^(?:(?:[a-zA-Z0-9][a-zA-Z0-9_.-]*|\[[0-9a-fA-F:]+\])(?::[0-9]{1,5})?/)?'
      r'(?:[a-z0-9]+(?:[._-]+[a-z0-9]+)*/)*[a-z0-9]+(?:[._-]+[a-z0-9]+)*'
      r'(?::[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127})?(?:@sha256:[a-fA-F0-9]{64})?$';
  if (ref.length > 400 || !RegExp(imagePattern).hasMatch(ref)) {
    throw const FormatException('请输入有效的镜像名、标签或 SHA256 摘要。');
  }
  final container = _containerName(name);
  final mapping = hostPort.trim().isNotEmpty || containerPort.trim().isNotEmpty
      ? '${publicBind ? '0.0.0.0' : '127.0.0.1'}:${operationPort(hostPort)}:${operationPort(containerPort)}/${protocol.name}'
      : null;
  final environment = envFile.trim().isEmpty ? null : _absolutePath(envFile);
  String? mount;
  if (mountSource.trim().isNotEmpty || mountTarget.trim().isNotEmpty) {
    final source = _absolutePath(mountSource);
    final target = _absolutePath(mountTarget);
    if (RegExp(r'[",]').hasMatch('$source$target')) {
      throw const FormatException('挂载路径请使用不含逗号或双引号的绝对路径。');
    }
    mount =
        'type=bind,source=$source,target=$target${readOnlyMount ? ',readonly' : ''}';
  }
  return OperationPlan(
    '部署 Docker 镜像',
    mapping == null
        ? '拉取 $ref 并启动容器 $container。此容器保持默认网络。'
        : '拉取 $ref 并启动容器 $container，发布 $mapping。已有同名容器会保留。',
    [
      OperationStep(['docker', 'pull', ref], privileged: sudo),
      OperationStep([
        'docker',
        'run',
        '--detach',
        '--name',
        container,
        '--restart',
        restart.value,
        if (mapping != null) ...['--publish', mapping],
        if (environment != null) ...['--env-file', environment],
        if (mount != null) ...['--mount', mount],
        ref,
      ], privileged: sudo),
    ],
  );
}

OperationPlan deployCompose(String file, {bool sudo = false}) {
  final path = _absolutePath(file);
  if (!path.endsWith('.yaml') && !path.endsWith('.yml')) {
    throw const FormatException('请选择远程 Compose YAML 文件。');
  }
  final base = ['docker', 'compose', '--file', path];
  return OperationPlan('部署 Compose 项目', '使用服务器上的 Compose 文件拉取镜像并启动服务。', [
    OperationStep([...base, 'pull', '--ignore-buildable'], privileged: sudo),
    OperationStep([...base, 'up', '--detach'], privileged: sudo),
    OperationStep([...base, 'ps'], privileged: sudo),
  ]);
}

enum ContainerAction {
  list('容器列表'),
  logs('查看容器日志'),
  start('启动容器'),
  stop('停止容器'),
  restart('重启容器');

  const ContainerAction(this.label);
  final String label;
}

OperationPlan manageContainer(
  ContainerAction action,
  String name, {
  bool sudo = false,
}) {
  if (action == ContainerAction.list) {
    return OperationPlan(action.label, '查看运行中与已停止的容器。', [
      OperationStep(['docker', 'ps', '--all'], privileged: sudo),
    ]);
  }
  final container = _containerName(name);
  final args = action == ContainerAction.logs
      ? ['logs', '--tail', '100', container]
      : [action.name, container];
  return OperationPlan(action.label, '${action.label} · $container', [
    OperationStep(['docker', ...args], privileged: sudo),
  ]);
}

enum ServerPreset {
  nginx('Nginx 网页服务器'),
  docker('Docker 引擎'),
  tools('基础工具 · Git、curl 和 CA 证书'),
  desktop('XFCE + xrdp 桌面服务');

  const ServerPreset(this.label);
  final String label;
}

OperationPlan setupServer(LinuxFamily family, ServerPreset preset) {
  final debian = family == LinuxFamily.debian;
  final packages = switch ((family, preset)) {
    (_, ServerPreset.nginx) => ['nginx'],
    (LinuxFamily.debian, ServerPreset.docker) => ['docker.io'],
    (LinuxFamily.fedora, ServerPreset.docker) => ['moby-engine'],
    (_, ServerPreset.tools) => ['git', 'curl', 'ca-certificates'],
    (LinuxFamily.debian, ServerPreset.desktop) => [
      'xfce4',
      'xfce4-goodies',
      'xrdp',
      'xorgxrdp',
    ],
    _ => throw const FormatException('此发行版暂未提供该安装预设。'),
  };
  final service = switch (preset) {
    ServerPreset.nginx => 'nginx.service',
    ServerPreset.docker => 'docker.service',
    ServerPreset.desktop => 'xrdp.service',
    ServerPreset.tools => null,
  };
  return OperationPlan(
    '搭建${preset.label}',
    '从 ${family.label} 的系统软件源安装软件包${service == null ? '。' : '并启用 $service。'}',
    [
      if (debian) const OperationStep(['apt-get', 'update'], privileged: true),
      OperationStep([
        debian ? 'apt-get' : 'dnf',
        'install',
        '-y',
        ...packages,
      ], privileged: true),
      if (service != null)
        OperationStep([
          'systemctl',
          'enable',
          '--now',
          service,
        ], privileged: true),
    ],
  );
}

enum ServiceAction {
  status('服务状态'),
  logs('查看服务日志'),
  start('启动服务'),
  stop('停止服务'),
  restart('重启服务'),
  enable('启动并设为开机启动');

  const ServiceAction(this.label);
  final String label;
}

OperationPlan manageService(ServiceAction action, String name) {
  final unit = name.trim();
  if (!RegExp(r'^[a-zA-Z0-9_][a-zA-Z0-9_.@:-]{0,127}$').hasMatch(unit)) {
    throw const FormatException('请输入有效的 systemd 服务名。');
  }
  final args = switch (action) {
    ServiceAction.status => ['systemctl', 'status', '--no-pager', '--', unit],
    ServiceAction.logs => [
      'journalctl',
      '--unit',
      unit,
      '--lines',
      '100',
      '--no-pager',
    ],
    ServiceAction.enable => ['systemctl', 'enable', '--now', '--', unit],
    _ => ['systemctl', action.name, '--', unit],
  };
  return OperationPlan(action.label, '${action.label} · $unit', [
    OperationStep(args, privileged: action != ServiceAction.status),
  ]);
}

enum AccountAction {
  create('创建普通账号'),
  password('设置账号密码'),
  grant('加入管理员组'),
  revoke('移除管理员权限');

  const AccountAction(this.label);
  final String label;
}

OperationPlan manageAccount(
  AccountAction action,
  LinuxFamily family,
  String input,
) {
  final user = input.trim();
  if (user == 'root' ||
      !RegExp(r'^[a-z_][a-z0-9_-]{0,30}\$?$').hasMatch(user)) {
    throw const FormatException('请输入普通 Linux 用户名。');
  }
  final group = family.adminGroup;
  final (effect, args) = switch (action) {
    AccountAction.create => (
      '创建 $user 的主目录和登录账号。可另行设置账号密码。',
      ['useradd', '--create-home', '--shell', '/bin/bash', '--', user],
    ),
    AccountAction.password => (
      '在终端的系统提示中为 $user 输入新密码。',
      ['passwd', '--', user],
    ),
    AccountAction.grant => (
      '把 $user 加入 $group 组，保留已有组。重新登录后权限生效。',
      ['usermod', '--append', '--groups', group, '--', user],
    ),
    AccountAction.revoke => (
      '把 $user 移出 $group 组。已登录的会话需退出后重连。',
      ['gpasswd', '--delete', user, group],
    ),
  };
  return OperationPlan(action.label, effect, [
    if (action != AccountAction.create) OperationStep(['id', '--', user]),
    OperationStep(args, privileged: true),
  ], interactive: action == AccountAction.password);
}

enum FirewallTool {
  ufw('UFW'),
  firewalld('firewalld');

  const FirewallTool(this.label);
  final String label;
}

enum FirewallAction {
  allow('开放端口'),
  remove('移除放行规则'),
  list('查看规则');

  const FirewallAction(this.label);
  final String label;
}

({String address, String family}) _sourceNetwork(String input) {
  final address = input.trim();
  final parts = address.split('/');
  final family = parts.first.contains(':') ? 'ipv6' : 'ipv4';
  try {
    if (parts.length > 2 || parts.first.contains('%')) {
      throw const FormatException();
    }
    if (family == 'ipv6') {
      Uri.parseIPv6Address(parts.first);
    } else {
      if (!RegExp(r'^(?:[0-9]{1,3}\.){3}[0-9]{1,3}$').hasMatch(parts.first)) {
        throw const FormatException();
      }
      Uri.parseIPv4Address(parts.first);
    }
    if (parts.length == 2) {
      final prefix = int.tryParse(parts.last);
      if (prefix == null ||
          prefix < 0 ||
          prefix > (family == 'ipv6' ? 128 : 32)) {
        throw const FormatException();
      }
    }
  } on FormatException {
    throw const FormatException('请输入有效的来源 IP 或 CIDR，例如 192.0.2.0/24。');
  }
  return (address: address, family: family);
}

OperationPlan firewallRule({
  required FirewallTool tool,
  required FirewallAction action,
  required String port,
  PortProtocol protocol = PortProtocol.tcp,
  String source = '',
  bool anySource = false,
  String zone = 'public',
  bool permanent = false,
}) {
  final selectedZone = zone.trim();
  if (tool == FirewallTool.firewalld &&
      !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_-]{0,31}$').hasMatch(selectedZone)) {
    throw const FormatException('请输入有效的 firewalld 区域名。');
  }
  final base = [
    'firewall-cmd',
    if (permanent) '--permanent',
    '--zone=$selectedZone',
  ];
  if (action == FirewallAction.list) {
    final command = tool == FirewallTool.ufw
        ? ['ufw', 'status', 'numbered']
        : [...base, '--list-all'];
    return OperationPlan(action.label, '查看服务器的 ${tool.label} 配置。', [
      OperationStep(command, privileged: true),
    ]);
  }

  final number = operationPort(port);
  final scoped = anySource ? null : _sourceNetwork(source);
  final removing = action == FirewallAction.remove;
  final selector = '$number/${protocol.name}';
  final method = removing ? 'remove' : 'add';
  final args = tool == FirewallTool.ufw
      ? [
          'ufw',
          if (removing) ...['--force', 'delete'],
          'allow',
          if (scoped == null)
            selector
          else ...[
            'from',
            scoped.address,
            'to',
            'any',
            'port',
            '$number',
            'proto',
            protocol.name,
          ],
        ]
      : [
          ...base,
          if (scoped == null)
            '--$method-port=$selector'
          else
            '--$method-rich-rule=rule family="${scoped.family}" source address="${scoped.address}" '
                'port port="$number" protocol="${protocol.name}" accept',
        ];
  final persistence = tool == FirewallTool.firewalld
      ? (permanent ? '写入持久配置，下次加载时生效。' : '应用到当前运行配置。')
      : '应用到 UFW 规则。';
  return OperationPlan(
    action.label,
    '${action.label} · $selector · 来源 ${scoped?.address ?? '任意地址'}。$persistence',
    [OperationStep(args, privileged: true)],
  );
}

const healthOverview = OperationPlan('系统概况', '查看运行时间、内存、磁盘和当前登录用户。', [
  OperationStep(['uptime']),
  OperationStep(['free', '-h']),
  OperationStep(['df', '-h']),
  OperationStep(['who']),
]);

const listeningPorts = OperationPlan('监听端口', '查看正在监听的 TCP 和 UDP 端口。', [
  OperationStep(['ss', '-lntu']),
]);

const runningProcesses = OperationPlan('进程列表', '按 CPU 使用率查看 Linux 进程。', [
  OperationStep(['ps', '-eo', 'pid,user,comm,%cpu,%mem', '--sort=-%cpu']),
]);

const failedServices = OperationPlan('失败的系统服务', '查看 systemd 报告为失败的服务。', [
  OperationStep(['systemctl', '--failed', '--no-pager']),
]);
