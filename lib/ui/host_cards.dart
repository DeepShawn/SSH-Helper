import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/models.dart';
import 'design.dart';

(IconData, Color) hostGlyph(HostProfile host) {
  if (host.id == 'demo-staging') return (LucideIcons.layers3, Colorset.blue);
  if (host.id == 'demo-nas') return (LucideIcons.hardDrive, Colorset.green);
  if (host.jumpId != null) return (LucideIcons.network, Colorset.purple);
  return (LucideIcons.server, Colorset.accent);
}

class HostCard extends StatelessWidget {
  const HostCard(
    this.host, {
    super.key,
    required this.onConnect,
    required this.onFavorite,
    this.menu,
  });

  final HostProfile host;
  final VoidCallback onConnect;
  final VoidCallback onFavorite;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = hostGlyph(host);
    return Panel(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 8),
      child: Column(
        children: [
          Row(
            children: [
              GlyphTile(icon, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      host.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      host.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: Colorset.mono,
                        fontSize: 11,
                        color: Colorset.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconAction(
                LucideIcons.star,
                host.favorite ? '取消收藏' : '收藏主机',
                onFavorite,
                color: host.favorite ? Colorset.accent : Colorset.muted,
                size: 29,
              ),
              ?menu,
            ],
          ),
          const SizedBox(height: 11),
          const Divider(height: 1),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Pill(
                    host.group.isEmpty ? host.auth.label : host.group,
                    color: color,
                  ),
                ),
              ),
              ActionButton(
                '连接',
                icon: LucideIcons.arrowUpRight,
                kind: ButtonStyleKind.text,
                small: true,
                color: Colorset.accent,
                onPressed: onConnect,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class HostList extends StatefulWidget {
  const HostList({
    super.key,
    required this.hosts,
    required this.onNew,
    required this.onConnect,
    required this.onFavorite,
    required this.onEdit,
    required this.onDelete,
    required this.onForget,
    required this.onFiles,
  });

  final List<HostProfile> hosts;
  final VoidCallback onNew;
  final ValueChanged<HostProfile> onConnect;
  final ValueChanged<HostProfile> onFavorite;
  final ValueChanged<HostProfile> onEdit;
  final ValueChanged<HostProfile> onDelete;
  final ValueChanged<HostProfile> onForget;
  final ValueChanged<HostProfile> onFiles;

  @override
  State<HostList> createState() => _HostListState();
}

class _HostListState extends State<HostList> {
  String _query = '';
  String? _group;
  bool _favorites = false;

  @override
  Widget build(BuildContext context) {
    final groups =
        widget.hosts
            .map((host) => host.group)
            .where((group) => group.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final group = groups.contains(_group) ? _group : null;
    final matching = widget.hosts
        .where(
          (host) =>
              host.matches(_query) &&
              (!_favorites || host.favorite) &&
              (group == null || host.group == group),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageTitle(
          '主机管理',
          '保存远程地址和登录方式，按分组或收藏查找。',
          actions: [
            ActionButton(
              '添加主机',
              icon: LucideIcons.plus,
              kind: ButtonStyleKind.primary,
              onPressed: widget.onNew,
            ),
          ],
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: SearchBox(
            hint: '查找名称、地址或分组',
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            _filter(
              '全部',
              !_favorites && group == null,
              () => setState(() {
                _favorites = false;
                _group = null;
              }),
            ),
            _filter(
              '收藏',
              _favorites,
              () => setState(() {
                _favorites = true;
                _group = null;
              }),
            ),
            for (final name in groups)
              _filter(
                name,
                !_favorites && group == name,
                () => setState(() {
                  _favorites = false;
                  _group = name;
                }),
              ),
          ],
        ),
        const SizedBox(height: 17),
        if (matching.isEmpty)
          EmptyPanel(
            LucideIcons.server,
            widget.hosts.isEmpty ? '尚未保存主机' : '找不到匹配的主机',
            widget.hosts.isEmpty ? '新建连接以添加服务器。' : '试试其他关键词或分组。',
            action: widget.hosts.isEmpty
                ? ActionButton('添加主机', onPressed: widget.onNew)
                : null,
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 870
                  ? 3
                  : constraints.maxWidth >= 530
                  ? 2
                  : 1;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final host in matching)
                    SizedBox(
                      width:
                          (constraints.maxWidth - 12 * (columns - 1)) / columns,
                      child: HostCard(
                        host,
                        onConnect: () => widget.onConnect(host),
                        onFavorite: () => widget.onFavorite(host),
                        menu: _menu(host),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _filter(String name, bool selected, VoidCallback action) => FilterChip(
    label: Text(name),
    selected: selected,
    showCheckmark: false,
    onSelected: (_) => action(),
    backgroundColor: Colorset.surface,
    selectedColor: Colorset.amberPanel,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    side: BorderSide(
      color: selected ? const Color(0xff664737) : Colorset.stroke,
    ),
    labelStyle: TextStyle(
      color: selected ? Colorset.accent : Colorset.secondary,
      fontSize: 12,
    ),
  );

  Widget _menu(HostProfile host) => PopupMenuButton<String>(
    tooltip: '管理 ${host.name}',
    icon: const Icon(LucideIcons.ellipsis, size: 16, color: Colorset.secondary),
    iconSize: 16,
    padding: EdgeInsets.zero,
    onSelected: (value) {
      switch (value) {
        case 'files':
          widget.onFiles(host);
        case 'edit':
          widget.onEdit(host);
        case 'forget':
          widget.onForget(host);
        case 'delete':
          widget.onDelete(host);
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem(value: 'files', child: Text('打开 SFTP')),
      if (!host.demo) ...[
        const PopupMenuItem(value: 'edit', child: Text('编辑主机')),
        if (host.auth != HostAuth.interactive)
          const PopupMenuItem(value: 'forget', child: Text('清除已保存凭据')),
        const PopupMenuItem(value: 'delete', child: Text('删除主机')),
      ],
    ],
  );
}
