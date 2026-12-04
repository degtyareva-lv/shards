import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  late final Future<String> _rules = rootBundle.loadString('RULES.md');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Правила'),
        surfaceTintColor: Colors.transparent,
      ),
      body: FutureBuilder<String>(
        future: _rules,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Не удалось загрузить RULES.md: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final sections = _parseRules(snapshot.data ?? '');
          if (sections.isEmpty) {
            return const Center(child: Text('В RULES.md не найдены разделы.'));
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
                children: [
                  const _RulesIntro(),
                  const SizedBox(height: 16),
                  for (final section in sections) ...[
                    _RuleSectionCard(section: section),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

const _ruleSectionTitles = {
  'Термины и определения',
  'Цель игры',
  'Поле и комплект игры',
  'Подготовка к партии',
  'Как перемещаются шарды',
  'Обычный ход',
  'Если остался один шард',
  'Дубль и бонусное перемещение',
  'Пленение',
  'Красные ячейки и резерв',
  'Какие шарды недоступны до конца хода',
  'Завершение партии',
};

List<_RuleSection> _parseRules(String content) {
  final sections = <_RuleSection>[];
  _RuleSection? current;

  void finishSection() {
    if (current != null) {
      sections.add(current);
    }
  }

  for (final rawLine in content.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty || line == 'Шарды' || line == 'Правила игры для двух игроков.') {
      continue;
    }

    final heading = RegExp(r'^(\d+)\.\s+(.+)$').firstMatch(line);
    if (heading != null && _ruleSectionTitles.contains(heading.group(2))) {
      finishSection();
      current = _RuleSection(number: heading.group(1)!, title: heading.group(2)!);
      continue;
    }
    if (line == 'Краткая памятка') {
      finishSection();
      current = _RuleSection(number: null, title: line);
      continue;
    }
    if (current == null) {
      continue;
    }

    final bullet = RegExp(r'^(?:•\s*|\d+[.)]\s*)').firstMatch(line);
    final text = bullet == null ? line : line.substring(bullet.end);
    final kind = line.startsWith('Пример:')
        ? _RuleBlockKind.example
        : bullet != null
        ? _RuleBlockKind.bullet
        : line.startsWith('Ограничение ')
        ? _RuleBlockKind.subheading
        : _RuleBlockKind.paragraph;
    current.blocks.add(_RuleBlock(text: text, kind: kind));
  }

  finishSection();
  final summaryIndex = sections.indexWhere(
    (section) => section.title == 'Краткая памятка',
  );
  if (summaryIndex > 0) {
    sections.insert(0, sections.removeAt(summaryIndex));
  }
  return sections;
}

class _RuleSection {
  _RuleSection({required this.number, required this.title});

  final String? number;
  final String title;
  final List<_RuleBlock> blocks = [];
}

enum _RuleBlockKind { paragraph, bullet, subheading, example }

class _RuleBlock {
  const _RuleBlock({required this.text, required this.kind});

  final String text;
  final _RuleBlockKind kind;
}

class _RulesIntro extends StatelessWidget {
  const _RulesIntro();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.surfaceMuted, AppColors.surface],
        ),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: SizedBox(
              width: 52,
              height: 52,
              child: Icon(
                Icons.menu_book_rounded,
                color: AppColors.accentText,
              ),
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Правила игры',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                Text(
                  'Полная памятка для двух игроков',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleSectionCard extends StatelessWidget {
  const _RuleSectionCard({required this.section});

  final _RuleSection section;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  section.number ?? '✓',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    section.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (section.blocks.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final block in section.blocks)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: _RuleBlockView(block: block),
              ),
          ],
        ],
      ),
    );
  }
}

class _RuleBlockView extends StatelessWidget {
  const _RuleBlockView({required this.block});

  final _RuleBlock block;

  @override
  Widget build(BuildContext context) {
    switch (block.kind) {
      case _RuleBlockKind.bullet:
        return Padding(
          padding: const EdgeInsets.only(left: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 7, right: 9),
                child: Icon(
                  Icons.circle,
                  size: 6,
                  color: AppColors.accent,
                ),
              ),
              Expanded(child: _RuleText(text: block.text)),
            ],
          ),
        );
      case _RuleBlockKind.example:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(12),
            border: const Border(
              left: BorderSide(color: AppColors.accent, width: 3),
            ),
          ),
          child: _RuleText(text: block.text),
        );
      case _RuleBlockKind.subheading:
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 1),
          child: Text(
            block.text,
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case _RuleBlockKind.paragraph:
        return _RuleText(text: block.text);
    }
  }
}

class _RuleText extends StatelessWidget {
  const _RuleText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14,
        height: 1.5,
      ),
    );
  }
}
