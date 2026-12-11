import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/models.dart';
import 'design.dart';
import 'overview.dart';

class SnippetsPage extends StatefulWidget {
  const SnippetsPage({
    super.key,
    required this.snippets,
    required this.onInsert,
    required this.onSave,
    required this.onDelete,
  });
  final List<Snippet> snippets;
  final ValueChanged<Snippet> onInsert;
  final ValueChanged<Snippet> onSave;
  final ValueChanged<Snippet> onDelete;

  @override
  State<SnippetsPage> createState() => _SnippetsPageState();
}

class _SnippetsPageState extends State<SnippetsPage> {
  String _query = '';
  String? _category;

  Future<void> _edit([Snippet? snippet]) async {
    final result = await showDialog<Snippet>(
      context: context,
      builder: (_) => _SnippetDialog(original: snippet),
    );
    if (mounted && result != null) widget.onSave(result);
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.snippets
        .map((snippet) => snippet.category)
        .where((category) => category != '自定义')
        .toSet();
    final matches = widget.snippets
        .where(
          (snippet) =>
              snippet.matches(_query) &&
              (_category == null ||
                  (_category == '自定义'
                      ? !snippet.builtIn
                      : snippet.category == _category)),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageTitle(
          '快捷命令',
          '将命令插入当前终端，确认内容后按 Enter 执行。',
          actions: [
            ActionButton(
              '新建命令',
              icon: LucideIcons.plus,
              kind: ButtonStyleKind.primary,
              onPressed: _edit,
            ),
          ],
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: SearchBox(
            hint: '搜索命令、名称或分类',
            onChanged: (query) => setState(() => _query = query),
          ),
        ),
        const SizedBox(height: 11),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            _tag('全部', null),
            for (final category in categories) _tag(category, category),
            _tag('自定义', '自定义'),
          ],
        ),
        const SizedBox(height: 15),
        if (matches.isEmpty)
          const EmptyPanel(LucideIcons.zap, '没有匹配的命令', '搜索其他关键词或添加自己的命令。')
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 670 ? 2 : 1;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final snippet in matches)
                    SizedBox(
                      width:
                          (constraints.maxWidth - 12 * (columns - 1)) / columns,
                      child: _commandCard(snippet),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _tag(String label, String? value) => FilterChip(
    label: Text(label),
    selected: _category == value,
    showCheckmark: false,
    onSelected: (_) => setState(() => _category = value),
    backgroundColor: Colorset.surface,
    selectedColor: Colorset.amberPanel,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    side: BorderSide(
      color: _category == value ? const Color(0xff664737) : Colorset.stroke,
    ),
    labelStyle: TextStyle(
      color: _category == value ? Colorset.accent : Colorset.secondary,
      fontSize: 12,
    ),
  );

  Widget _commandCard(Snippet snippet) {
    final (icon, color) = snippetGlyph(snippet);
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlyphTile(icon, color: color, size: 34),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  snippet.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Pill(snippet.category, color: color),
              if (!snippet.builtIn)
                PopupMenuButton<String>(
                  tooltip: '命令操作',
                  icon: const Icon(
                    LucideIcons.ellipsis,
                    size: 16,
                    color: Colorset.secondary,
                  ),
                  onSelected: (choice) async {
                    if (choice == 'edit') {
                      await _edit(snippet);
                    } else if (await confirmAction(
                      context,
                      '删除快捷命令',
                      '删除「${snippet.name}」？',
                      '删除',
                      destructive: true,
                    )) {
                      if (mounted) widget.onDelete(snippet);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('编辑')),
                    PopupMenuItem(value: 'delete', child: Text('删除')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            snippet.description.isEmpty ? '自定义命令' : snippet.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colorset.secondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 9),
          Panel(
            color: Colorset.canvas,
            padding: const EdgeInsets.only(left: 11, right: 4),
            child: Row(
              children: [
                const Text(
                  '\$',
                  style: TextStyle(
                    color: Colorset.accent,
                    fontFamily: Colorset.mono,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    snippet.command,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: Colorset.mono,
                      color: Colorset.ink,
                      fontSize: 12,
                    ),
                  ),
                ),
                IconAction(LucideIcons.copy, '复制命令', () async {
                  await Clipboard.setData(ClipboardData(text: snippet.command));
                  if (mounted) feedback(context, '已复制命令');
                }),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: ActionButton(
              '插入终端',
              icon: LucideIcons.arrowDownLeft,
              kind: ButtonStyleKind.text,
              small: true,
              color: Colorset.accent,
              onPressed: () => widget.onInsert(snippet),
            ),
          ),
        ],
      ),
    );
  }
}

class _SnippetDialog extends StatefulWidget {
  const _SnippetDialog({this.original});
  final Snippet? original;

  @override
  State<_SnippetDialog> createState() => _SnippetDialogState();
}

class _SnippetDialogState extends State<_SnippetDialog> {
  final _form = GlobalKey<FormState>();
  late var _name = widget.original?.name ?? '';
  late var _command = widget.original?.command ?? '';
  late var _category = widget.original?.category ?? '';
  late var _description = widget.original?.description ?? '';

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      Snippet(
        id: widget.original?.id ?? newId(),
        name: _name.trim(),
        command: _command.trim(),
        category: _category.trim().isEmpty ? '自定义' : _category.trim(),
        description: _description.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: widget.original == null ? '新建快捷命令' : '编辑快捷命令',
    icon: LucideIcons.zap,
    actions: [
      ActionButton(
        '取消',
        kind: ButtonStyleKind.text,
        onPressed: () => Navigator.pop(context),
      ),
      ActionButton('保存命令', kind: ButtonStyleKind.primary, onPressed: _save),
    ],
    child: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 13,
        children: [
          _field('名称', _name, 80, (value) => _name = value, required: true),
          _field(
            '命令（单行）',
            _command,
            4096,
            (value) => _command = value,
            required: true,
            command: true,
          ),
          _field('分类（可选）', _category, 40, (value) => _category = value),
          _field('说明（可选）', _description, 160, (value) => _description = value),
        ],
      ),
    ),
  );

  Widget _field(
    String label,
    String initial,
    int max,
    ValueChanged<String> changed, {
    bool required = false,
    bool command = false,
  }) => TextFormField(
    initialValue: initial,
    maxLength: max,
    onChanged: changed,
    autocorrect: !command,
    style: command
        ? const TextStyle(fontFamily: Colorset.mono, fontSize: 12)
        : null,
    decoration: InputDecoration(labelText: label, counterText: ''),
    validator: (value) {
      if (required && value!.trim().isEmpty) return '请输入$label';
      if (command && RegExp(r'[\x00-\x1f\x7f]').hasMatch(value!)) {
        return '请输入单行命令';
      }
      return null;
    },
  );
}
