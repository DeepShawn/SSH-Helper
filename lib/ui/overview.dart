import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/models.dart';
import 'design.dart';
import 'host_cards.dart';

class Overview extends StatelessWidget {
  const Overview({
    super.key,
    required this.hosts,
    required this.snippets,
    required this.terminal,
    required this.onConnect,
    required this.onFavorite,
    required this.onNew,
    required this.onGuide,
    required this.onOperations,
    required this.onHosts,
    required this.onSnippets,
    required this.onInsert,
    required this.sessionCount,
  });

  final List<HostProfile> hosts;
  final List<Snippet> snippets;
  final Widget terminal;
  final int sessionCount;
  final ValueChanged<HostProfile> onConnect;
  final ValueChanged<HostProfile> onFavorite;
  final ValueChanged<Snippet> onInsert;
  final VoidCallback onNew;
  final VoidCallback onGuide;
  final VoidCallback onOperations;
  final VoidCallback onHosts;
  final VoidCallback onSnippets;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 830
          ? 3
          : constraints.maxWidth >= 520
          ? 2
          : 1;
      final ordered = [
        ...hosts.where((host) => host.favorite),
        ...hosts.where((host) => !host.favorite),
      ];
      final cards = ordered.take(3).toList();
      final wide = constraints.maxWidth >= 810;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Hero(onNew: onNew, onGuide: onGuide, onOperations: onOperations),
          const SizedBox(height: 23),
          SectionTitle(
            '我的主机',
            icon: LucideIcons.server,
            trailing: _link('查看全部', onHosts),
          ),
          const SizedBox(height: 11),
          if (cards.isEmpty)
            EmptyPanel(
              LucideIcons.server,
              '添加第一台主机',
              '保存服务器地址和登录方式，下次可以直接打开。',
              action: ActionButton(
                '添加主机',
                icon: LucideIcons.plus,
                onPressed: onNew,
              ),
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final host in cards)
                  SizedBox(
                    width:
                        (constraints.maxWidth - (columns - 1) * 12) / columns,
                    child: HostCard(
                      host,
                      onConnect: () => onConnect(host),
                      onFavorite: () => onFavorite(host),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 22),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 16, child: _terminal()),
                const SizedBox(width: 17),
                Expanded(flex: 9, child: _shortcuts()),
              ],
            )
          else ...[
            _terminal(),
            const SizedBox(height: 21),
            _shortcuts(),
          ],
        ],
      );
    },
  );

  Widget _terminal() => Column(
    children: [
      SectionTitle(
        '终端',
        icon: LucideIcons.squareTerminal,
        trailing: Text(
          '$sessionCount 个会话',
          style: const TextStyle(fontSize: 12, color: Colorset.muted),
        ),
      ),
      const SizedBox(height: 13),
      SizedBox(height: 305, child: terminal),
    ],
  );

  Widget _shortcuts() => Column(
    children: [
      SectionTitle(
        '快捷命令',
        icon: LucideIcons.zap,
        trailing: _link('命令库', onSnippets),
      ),
      const SizedBox(height: 11),
      Panel(
        child: Column(
          children: [
            for (final (index, snippet) in snippets.take(4).indexed) ...[
              if (index > 0)
                const Divider(height: 1, indent: 14, endIndent: 14),
              _ShortcutRow(snippet, onInsert: () => onInsert(snippet)),
            ],
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  const Icon(LucideIcons.info, size: 13, color: Colorset.muted),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '插入终端后，按 Enter 执行',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colorset.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _link(String label, VoidCallback action) => TextButton(
    onPressed: action,
    style: TextButton.styleFrom(
      foregroundColor: Colorset.secondary,
      minimumSize: const Size(0, 30),
      padding: const EdgeInsets.only(left: 6),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        fontFamily: 'Inter',
        fontFamilyFallback: Colorset.fallback,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        const SizedBox(width: 6),
        const Icon(LucideIcons.arrowRight, size: 14),
      ],
    ),
  );
}

(IconData, Color) snippetGlyph(Snippet snippet) => switch (snippet.id) {
  'uptime' => (LucideIcons.activity, Colorset.accent),
  'disk' => (LucideIcons.hardDrive, Colorset.purple),
  'memory' => (LucideIcons.cpu, Colorset.blue),
  'list' || 'where' => (LucideIcons.folder, Colorset.green),
  'docker' => (LucideIcons.box, Colorset.blue),
  'logs' => (LucideIcons.scrollText, Colorset.purple),
  _ => (LucideIcons.terminal, Colorset.accent),
};

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow(this.snippet, {required this.onInsert});

  final Snippet snippet;
  final VoidCallback onInsert;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = snippetGlyph(snippet);
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Row(
          children: [
            GlyphTile(icon, color: color, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snippet.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    snippet.command,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: Colorset.mono,
                      fontSize: 11,
                      color: Colorset.muted,
                    ),
                  ),
                ],
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colorset.raised,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Colorset.stroke),
              ),
              child: IconAction(
                LucideIcons.arrowDownLeft,
                '插入 ${snippet.name}',
                onInsert,
                size: 29,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.onNew,
    required this.onGuide,
    required this.onOperations,
  });
  final VoidCallback onNew;
  final VoidCallback onGuide;
  final VoidCallback onOperations;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 520;
      final pad = compact ? 18.0 : 28.0;
      return Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xff493239)),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff211a20), Color(0xff262029), Color(0xff332228)],
            stops: [0, .53, 1],
          ),
        ),
        child: Stack(
          children: [
            if (!compact)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: constraints.maxWidth * .48,
                child: const ExcludeSemantics(
                  child: CustomPaint(painter: _HeroDiagram()),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                pad,
                compact ? 19 : 24,
                pad,
                compact ? 20 : 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.squareTerminal,
                        size: 16,
                        color: Colorset.accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'SSH / SFTP',
                        style: TextStyle(
                          fontFamily: Colorset.mono,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.35,
                          color: Colorset.accent.withValues(alpha: .85),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'SSH 工作台',
                    style: TextStyle(
                      color: Colorset.ink,
                      fontSize: compact ? 30 : 39,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.15,
                      height: 1.16,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    '连接远程主机、管理文件，并复用常用命令。',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xffbdb0ba),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 19),
                  Wrap(
                    spacing: 9,
                    runSpacing: 8,
                    children: [
                      ActionButton(
                        '新建连接',
                        icon: LucideIcons.plus,
                        kind: ButtonStyleKind.primary,
                        onPressed: onNew,
                      ),
                      ActionButton(
                        '连接指南',
                        icon: LucideIcons.bookOpen,
                        onPressed: onGuide,
                      ),
                      ActionButton(
                        '运维工具',
                        icon: LucideIcons.wrench,
                        onPressed: onOperations,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _HeroDiagram extends CustomPainter {
  const _HeroDiagram();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 430, size.height / 194);
    canvas.translate(size.width - 440 * scale, (size.height - 194 * scale) / 2);
    canvas.scale(scale);
    const soft = Color(0xffb46d55);
    const bright = Color(0xffffaf82);
    final points = Paint()
      ..color = const Color(0xff986b66).withValues(alpha: .28);
    final gradient = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0x23ff9e71), Color(0x00ff9e71)],
      ).createShader(const Rect.fromLTWH(53, -60, 430, 330));
    canvas.drawRect(const Rect.fromLTWH(18, 0, 440, 194), gradient);
    for (var y = 15; y < 192; y += 15) {
      for (var x = 60; x < 440; x += 15) {
        canvas.drawCircle(Offset(x.toDouble(), y.toDouble()), .75, points);
      }
    }
    final trace = Paint()
      ..color = soft.withValues(alpha: .52)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(72, 81)
        ..lineTo(116, 81)
        ..lineTo(140, 106),
      trace,
    );
    canvas.drawPath(
      Path()
        ..moveTo(63, 144)
        ..lineTo(94, 144)
        ..lineTo(119, 120)
        ..lineTo(157, 120),
      trace,
    );
    canvas.drawPath(
      Path()
        ..moveTo(329, 87)
        ..lineTo(350, 87)
        ..lineTo(373, 61)
        ..lineTo(400, 61),
      trace,
    );
    canvas.drawPath(
      Path()
        ..moveTo(312, 125)
        ..lineTo(348, 125)
        ..lineTo(366, 145)
        ..lineTo(404, 145),
      trace,
    );
    final node = Paint()..color = soft;
    for (final point in [
      const Offset(72, 81),
      const Offset(63, 144),
      const Offset(400, 61),
      const Offset(404, 145),
    ]) {
      canvas.drawCircle(point, 3, node);
    }
    _panel(
      canvas,
      const Rect.fromLTWH(323, 32, 67, 46),
      const Color(0xff39282d),
      const Color(0xff725047),
    );
    _panel(
      canvas,
      const Rect.fromLTWH(77, 111, 64, 48),
      const Color(0xff30242a),
      const Color(0xff6b4a44),
    );
    final detail = Paint()
      ..color = const Color(0xffbf836f)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final y in [45.0, 57.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(341, y, 31, 8),
          const Radius.circular(2),
        ),
        detail,
      );
    }
    canvas.drawCircle(const Offset(346, 49), .75, node);
    canvas.drawCircle(const Offset(346, 61), .75, node);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(102, 132, 15, 11),
        const Radius.circular(2),
      ),
      detail,
    );
    canvas.drawArc(
      const Rect.fromLTWH(105, 124, 9, 14),
      math.pi,
      math.pi,
      false,
      detail,
    );
    canvas.drawCircle(const Offset(109.5, 137), 1, node);
    _panel(
      canvas,
      const Rect.fromLTWH(137, 52, 198, 98),
      const Color(0xff2d2229),
      const Color(0xff926052),
    );
    final shadow = Paint()
      ..color = bright.withValues(alpha: .28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(138, 75), const Offset(334, 75), shadow);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(152 + 9.0 * i, 64),
        2.2,
        Paint()..color = bright.withValues(alpha: i == 0 ? .93 : .36),
      );
    }
    final prompt = Paint()
      ..color = bright
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(158, 93)
        ..lineTo(166, 99)
        ..lineTo(158, 105),
      prompt,
    );
    canvas.drawLine(const Offset(172, 107), const Offset(183, 107), prompt);
    final bars = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;
    canvas.drawLine(
      const Offset(198, 98),
      const Offset(269, 98),
      bars..color = const Color(0xff8e615c),
    );
    canvas.drawLine(
      const Offset(198, 112),
      const Offset(297, 112),
      bars..color = const Color(0xff765458),
    );
    canvas.drawLine(
      const Offset(198, 126),
      const Offset(244, 126),
      bars..color = const Color(0xff62474e),
    );
    canvas.drawCircle(const Offset(313, 126), 3, Paint()..color = bright);
  }

  void _panel(Canvas canvas, Rect rect, Color fill, Color stroke) {
    final shape = RRect.fromRectAndRadius(rect, const Radius.circular(9));
    canvas.drawRRect(
      shape.shift(const Offset(0, 5)),
      Paint()..color = const Color(0x40160f13),
    );
    canvas.drawRRect(shape, Paint()..color = fill);
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _HeroDiagram oldDelegate) => false;
}
