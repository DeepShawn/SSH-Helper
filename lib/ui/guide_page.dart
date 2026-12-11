import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'design.dart';

class _Guide {
  const _Guide(this.title, this.icon, this.steps);
  final String title;
  final IconData icon;
  final List<({String title, String body, String? code})> steps;
}

const _guides = [
  _Guide('首次连接', LucideIcons.plug, [
    (
      title: '准备主机信息',
      body: '确认设备能访问服务器的地址和 SSH 端口。向管理员获取登录用户名、认证方式和服务器的 SHA256 指纹。',
      code: null,
    ),
    (
      title: '添加并连接',
      body: '选择「新建连接」，填写主机地址、用户名和端口。端口通常为 22。保存后会在主机列表中显示，点击连接即可打开终端。',
      code: 'ssh -p 22 ubuntu@server.example.com',
    ),
    (
      title: '核对服务器指纹',
      body: '首次连接时比较界面指纹与通过可信渠道获取的指纹。指纹相符后选择「信任并连接」。指纹变更时先向管理员核实，再在设置中移除旧记录。',
      code: 'ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub',
    ),
  ]),
  _Guide('认证与密钥', LucideIcons.keyRound, [
    (
      title: '使用密码',
      body: '选择密码认证并输入远程账户密码。需要重复连接时可勾选保存，应用会在验证成功后写入设备的系统安全存储。',
      code: null,
    ),
    (
      title: '使用私钥',
      body: '在自己的设备上创建密钥对，将公钥交给管理员或加入授权服务器上的 ~/.ssh/authorized_keys。在连接对话框导入私钥，并按需输入私钥口令。',
      code: 'ssh-keygen -t ed25519',
    ),
    (
      title: '交互验证与验证码',
      body: '选择交互验证后，按服务器给出的提示输入密码或一次性验证码。使用私钥的服务器也可以在第二步要求交互验证。',
      code: null,
    ),
  ]),
  _Guide('终端与命令', LucideIcons.squareTerminal, [
    (
      title: '管理会话',
      body: '每次连接可打开一个新标签页。标签页菜单提供断开、重连、复制和粘贴。移动端可通过终端下方按键发送 Esc、Tab、方向键和 Ctrl 组合键。',
      code: null,
    ),
    (
      title: '复用命令',
      body: '从快捷命令页选择「插入终端」，命令会进入当前会话的输入行。检查主机和命令内容，再按 Enter 执行。也可把常用的单行命令保存到命令库。',
      code: 'uptime && df -h',
    ),
    (
      title: '恢复中断的工作',
      body: '移动系统在后台可能暂停应用或中断网络。长时间任务可在服务器上使用 tmux，重连后重新附加会话。',
      code: 'tmux new-session -A -s work',
    ),
  ]),
  _Guide('SFTP 文件', LucideIcons.folderOpen, [
    (
      title: '浏览与传输',
      body: '从终端或主机菜单打开 SFTP。地址栏可跳转到远程目录，文件行的下载按钮会打开设备的保存流程，上传按钮会打开本地文件选择器。',
      code: null,
    ),
    (
      title: '远程文件管理',
      body: '可创建目录、重命名或删除文件。删除目录前请先清空目录。上传到已有同名文件时，服务器会拒绝写入。',
      code: null,
    ),
    (
      title: 'SFTP 专用账户',
      body: '在主机菜单选择「打开 SFTP」以直接建立文件会话。这适用于服务器仅授权 SFTP 的账户。',
      code: null,
    ),
  ]),
  _Guide('跳板与转发', LucideIcons.network, [
    (
      title: '通过跳板访问内网',
      body: '先保存跳板主机，再编辑目标主机并选择它作为跳板。客户端会按顺序验证各跳点的主机指纹和认证信息。',
      code: 'ssh -J ops@jump.example.com ubuntu@internal.example.com',
    ),
    (
      title: '本地端口转发',
      body: '在已连接终端的操作菜单选择「本地端口转发」。填写从远程主机可访问的目标地址和端口。留空本地端口时系统会分配端口。通过 127.0.0.1 及界面显示的端口访问，关闭 SSH 会话时会停止转发。',
      code: 'ssh -L 127.0.0.1:8080:127.0.0.1:80 ubuntu@server.example.com',
    ),
  ]),
  _Guide('运维与桌面', LucideIcons.wrench, [
    (
      title: '部署镜像或 Compose 项目',
      body: '在「运维工具」中选择 SSH 会话，填写镜像、容器名和映射端口。默认仅绑定服务器的 127.0.0.1。使用 Compose 时，可先通过 SFTP 上传配置文件，再填写服务器上的绝对路径。',
      code: null,
    ),
    (
      title: '审阅系统操作',
      body: '可查看主机、进程、服务和监听端口，安装服务、管理 Linux 账号及 UFW 或 firewalld 规则。预览中会显示目标主机、命令和影响。需要 sudo 口令的操作可插入终端，按提示输入。',
      code: null,
    ),
    (
      title: '用 SSH 隧道连接桌面',
      body: '连接已配置桌面服务的 SSH 主机，从「远程桌面」选择 VNC 或 RDP。VNC 在应用内打开。RDP 使用系统客户端，也可复制地址或保存 RDP 文件。保持 SSH 会话打开以维持隧道。',
      code: null,
    ),
    (
      title: '设置入站来源',
      body: '防火墙表单支持按来源 IP 或 CIDR 放行 TCP 和 UDP。公有云实例还可能受云安全组限制。',
      code: null,
    ),
  ]),
  _Guide('连接排查', LucideIcons.circleHelp, [
    (
      title: '连接超时或遭拒',
      body: '核对目标地址和端口，确认网络、VPN、防火墙和 SSH 服务状态。连接内网主机时可检查所选跳板能否访问该地址。',
      code: null,
    ),
    (
      title: '身份验证失败',
      body: '检查用户名和认证方法是否符合服务器设置。密码或私钥已更换时，在主机菜单清除已保存凭据，再重新连接。',
      code: null,
    ),
    (
      title: '终端或 SFTP 被拒',
      body: '联系管理员确认账户的 shell、SFTP 子系统及端口转发权限。若仅具备 SFTP 权限，请打开专用文件会话。',
      code: null,
    ),
  ]),
];

class GuidePage extends StatefulWidget {
  const GuidePage({super.key});

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const PageTitle('使用手册', '查看连接步骤、文件传输和常见问题。'),
      const SizedBox(height: 20),
      LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 690) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 205,
                  child: Panel(
                    padding: const EdgeInsets.all(7),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < _guides.length; i++) _navigation(i),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(child: _article(_guides[_selected])),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 7,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _guides.length; i++)
                    _navigation(i, compact: true),
                ],
              ),
              const SizedBox(height: 13),
              _article(_guides[_selected]),
            ],
          );
        },
      ),
    ],
  );

  Widget _navigation(int index, {bool compact = false}) {
    final active = index == _selected;
    final guide = _guides[index];
    return Material(
      color: active ? Colorset.amberPanel : Colorset.surface,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: () => setState(() => _selected = index),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 11,
            vertical: compact ? 8 : 12,
          ),
          child: Row(
            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
            children: [
              Icon(
                guide.icon,
                color: active ? Colorset.accent : Colorset.muted,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                guide.title,
                style: TextStyle(
                  color: active ? Colorset.accent : Colorset.secondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _article(_Guide guide) => Panel(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(guide.title, icon: guide.icon),
        for (final step in guide.steps) ...[
          const SizedBox(height: 20),
          Text(
            step.title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            step.body,
            style: const TextStyle(
              fontSize: 13,
              height: 1.7,
              color: Colorset.secondary,
            ),
          ),
          if (step.code case final code?) ...[
            const SizedBox(height: 9),
            Panel(
              color: Colorset.canvas,
              padding: const EdgeInsets.fromLTRB(12, 3, 4, 3),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      code,
                      style: const TextStyle(
                        fontFamily: Colorset.mono,
                        fontSize: 12,
                        height: 1.5,
                        color: Colorset.accent,
                      ),
                    ),
                  ),
                  IconAction(LucideIcons.copy, '复制示例命令', () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (mounted) feedback(context, '已复制示例命令');
                  }),
                ],
              ),
            ),
          ],
        ],
      ],
    ),
  );
}
