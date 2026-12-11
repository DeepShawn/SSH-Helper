import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/save_file.dart';
import '../core/workspace_store.dart';
import 'design.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.store,
    required this.onDemoChanged,
  });

  final WorkspaceStore store;
  final ValueChanged<bool> onDemoChanged;

  Future<void> _export(BuildContext context) async {
    try {
      final saved = await saveFile(
        'ssh-helper-backup.json',
        Stream.value(utf8.encode(store.exportBackup())),
      );
      if (context.mounted && saved) feedback(context, '已导出主机与快捷命令');
    } catch (_) {
      if (context.mounted) feedback(context, '无法导出备份，请检查存储空间。');
    }
  }

  Future<void> _import(BuildContext context) async {
    try {
      final file = await openFile();
      if (file == null) return;
      if (await file.length() > 2 * 1024 * 1024) {
        throw const FormatException('备份大小超出限制。');
      }
      final imported = store.importBackup(await file.readAsString());
      if (context.mounted) {
        feedback(context, imported == 0 ? '该备份中的条目已存在' : '已导入 $imported 个条目');
      }
    } catch (_) {
      if (context.mounted) {
        feedback(context, '无法读取备份，请选择有效的 SSH Helper JSON 文件。');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const PageTitle('设置', '管理终端外观、设备信任记录和工作区备份。'),
      const SizedBox(height: 19),
      Panel(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('终端与演示', icon: LucideIcons.settings2),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text('终端字号', style: TextStyle(fontSize: 13)),
                ),
                Text(
                  '${store.fontSize.toStringAsFixed(0)} px',
                  style: const TextStyle(
                    fontFamily: Colorset.mono,
                    color: Colorset.accent,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            Slider(
              value: store.fontSize,
              min: 11,
              max: 20,
              divisions: 9,
              onChanged: store.setFontSize,
            ),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('显示演示主机', style: TextStyle(fontSize: 13)),
              subtitle: Text(
                kIsWeb ? '浏览器通过本地示例演示终端和 SFTP。' : '使用本地示例练习终端与文件操作。',
                style: const TextStyle(fontSize: 12, color: Colorset.secondary),
              ),
              value: store.demoEnabled,
              onChanged: onDemoChanged,
            ),
          ],
        ),
      ),
      const SizedBox(height: 13),
      Panel(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('已信任的主机指纹', icon: LucideIcons.shieldCheck),
            const SizedBox(height: 10),
            if (store.knownHosts.isEmpty)
              const Text(
                '首次核对并信任指纹后，记录会显示在这里。',
                style: TextStyle(fontSize: 13, color: Colorset.secondary),
              ),
            for (final entry in store.knownHosts.entries)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.key,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          SelectableText(
                            entry.value,
                            style: const TextStyle(
                              fontFamily: Colorset.mono,
                              fontSize: 11,
                              color: Colorset.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconAction(LucideIcons.trash2, '移除指纹', () async {
                      if (await confirmAction(
                        context,
                        '移除已信任的指纹',
                        '下次连接 ${entry.key} 时会重新核对指纹。',
                        '移除',
                        destructive: true,
                      )) {
                        store.forgetHostKey(entry.key);
                      }
                    }),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 13),
      Panel(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('工作区备份', icon: LucideIcons.archive),
            const SizedBox(height: 8),
            const Text(
              'JSON 备份包含主机资料与自定义命令。凭据和已信任的指纹保存在当前设备。',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Colorset.secondary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: [
                ActionButton(
                  '导出备份',
                  icon: LucideIcons.download,
                  onPressed: () => _export(context),
                ),
                ActionButton(
                  '导入备份',
                  icon: LucideIcons.upload,
                  onPressed: () => _import(context),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
