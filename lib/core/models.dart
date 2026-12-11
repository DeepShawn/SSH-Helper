import 'dart:math';

enum HostAuth {
  password('密码'),
  key('私钥'),
  interactive('交互验证');

  const HostAuth(this.label);
  final String label;
}

String newId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

String displayEndpoint(String host, int port) =>
    host.contains(':') ? '[$host]:$port' : '$host:$port';

bool validHost(String host) =>
    host.isNotEmpty &&
    host.length <= 253 &&
    !RegExp(r'[\x00-\x20\x7f/@\\\[\]]').hasMatch(host);

class HostProfile {
  const HostProfile({
    required this.id,
    required this.name,
    required this.host,
    required this.username,
    this.port = 22,
    this.group = '',
    this.auth = HostAuth.password,
    this.favorite = false,
    this.jumpId,
    this.demo = false,
  });

  final String id;
  final String name;
  final String host;
  final String username;
  final int port;
  final String group;
  final HostAuth auth;
  final bool favorite;
  final String? jumpId;
  final bool demo;

  String get endpoint => displayEndpoint(host, port);
  String get address => '$username@$endpoint';
  String get keyId => endpoint.toLowerCase();

  HostProfile withFavorite(bool value) => HostProfile(
    id: id,
    name: name,
    host: host,
    username: username,
    port: port,
    group: group,
    auth: auth,
    jumpId: jumpId,
    favorite: value,
    demo: demo,
  );

  bool matches(String query) => '$name $username@$host $port $group'
      .toLowerCase()
      .contains(query.trim().toLowerCase());

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'host': host,
    'username': username,
    'port': port,
    'group': group,
    'auth': auth.name,
    'favorite': favorite,
    'jumpId': jumpId,
  };

  factory HostProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final host = json['host'];
    final username = json['username'];
    final port = json['port'];
    final group = json['group'] ?? '';
    final jumpId = json['jumpId'];
    if (id is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > 80 ||
        host is! String ||
        !validHost(host) ||
        username is! String ||
        username.trim().isEmpty ||
        username.length > 80 ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(username) ||
        port is! int ||
        port < 1 ||
        port > 65535 ||
        group is! String ||
        group.length > 40 ||
        (jumpId != null &&
            (jumpId is! String ||
                !RegExp(r'^[a-f0-9]{32}$').hasMatch(jumpId)))) {
      throw const FormatException('主机配置格式无效');
    }
    return HostProfile(
      id: id,
      name: name.trim(),
      host: host,
      username: username,
      port: port,
      group: group,
      auth: HostAuth.values.firstWhere((method) => method.name == json['auth']),
      favorite: json['favorite'] == true,
      jumpId: jumpId as String?,
    );
  }
}

const exampleHosts = [
  HostProfile(
    id: 'demo-production',
    name: '生产服务器',
    host: '192.0.2.24',
    username: 'ubuntu',
    group: '生产环境',
    favorite: true,
    demo: true,
  ),
  HostProfile(
    id: 'demo-staging',
    name: '预发布服务器',
    host: '198.51.100.12',
    username: 'deploy',
    group: '测试环境',
    favorite: true,
    demo: true,
  ),
  HostProfile(
    id: 'demo-nas',
    name: '家庭 NAS',
    host: '203.0.113.8',
    username: 'admin',
    group: '个人设备',
    demo: true,
  ),
];

class Snippet {
  const Snippet({
    required this.id,
    required this.name,
    required this.command,
    required this.category,
    this.description = '',
    this.builtIn = false,
  });

  final String id;
  final String name;
  final String command;
  final String category;
  final String description;
  final bool builtIn;

  bool matches(String query) => '$name $command $category $description'
      .toLowerCase()
      .contains(query.trim().toLowerCase());

  Map<String, String> toJson() => {
    'id': id,
    'name': name,
    'command': command,
    'category': category,
    'description': description,
  };

  factory Snippet.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final command = json['command'];
    final category = json['category'];
    final description = json['description'] ?? '';
    if (id is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > 80 ||
        command is! String ||
        command.trim().isEmpty ||
        command.length > 4096 ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(command) ||
        category is! String ||
        category.length > 40 ||
        description is! String ||
        description.length > 160) {
      throw const FormatException('快捷命令格式无效');
    }
    return Snippet(
      id: id,
      name: name.trim(),
      command: command,
      category: category,
      description: description,
    );
  }
}

const builtInSnippets = [
  Snippet(
    id: 'uptime',
    name: '查看系统负载',
    command: 'uptime',
    category: '系统',
    description: '查看运行时间、登录用户和平均负载。',
    builtIn: true,
  ),
  Snippet(
    id: 'disk',
    name: '检查磁盘空间',
    command: 'df -h',
    category: '系统',
    description: '查看已挂载文件系统的容量和使用率。',
    builtIn: true,
  ),
  Snippet(
    id: 'memory',
    name: '查看内存占用',
    command: 'free -h',
    category: '系统',
    description: '查看 Linux 内存和交换空间。',
    builtIn: true,
  ),
  Snippet(
    id: 'list',
    name: '列出当前目录',
    command: 'ls -lah',
    category: '文件',
    description: '显示当前目录、隐藏文件和文件权限。',
    builtIn: true,
  ),
  Snippet(
    id: 'where',
    name: '当前目录',
    command: 'pwd',
    category: '文件',
    description: '打印当前工作目录的绝对路径。',
    builtIn: true,
  ),
  Snippet(
    id: 'docker',
    name: '运行中的容器',
    command: 'docker ps',
    category: '运维',
    description: '在安装 Docker 的主机上查看运行中的容器。',
    builtIn: true,
  ),
  Snippet(
    id: 'logs',
    name: '近期系统错误',
    command: 'journalctl -p err -n 30 --no-pager',
    category: '运维',
    description: '查看 systemd 日志中最近的 30 条错误。',
    builtIn: true,
  ),
  Snippet(
    id: 'identity',
    name: '当前用户',
    command: 'whoami',
    category: '系统',
    description: '查看远程终端的当前用户。',
    builtIn: true,
  ),
];

class Credentials {
  const Credentials({this.password = '', this.pem = '', this.passphrase = ''});

  final String password;
  final String pem;
  final String passphrase;

  Map<String, String> toJson() => {
    'password': password,
    'pem': pem,
    'passphrase': passphrase,
  };

  factory Credentials.fromJson(Map<String, dynamic> json) => Credentials(
    password: json['password'] as String? ?? '',
    pem: json['pem'] as String? ?? '',
    passphrase: json['passphrase'] as String? ?? '',
  );
}

class RemoteEntry {
  const RemoteEntry(
    this.name, {
    this.directory = false,
    this.link = false,
    this.size,
    this.modified,
  });

  final String name;
  final bool directory;
  final bool link;
  final int? size;
  final DateTime? modified;
}
