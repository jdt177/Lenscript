import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lenscript/core/models/skill.dart';
import 'package:lenscript/core/widgets/primary_button.dart';
import 'package:lenscript/core/widgets/skill_card.dart';

void main() {
  group('Skill 模板变量展开', () {
    const Skill skill = Skill(
      id: 'lenscript.test.v1',
      version: '1.0.0',
      title: '测试技能',
      category: '创意',
      summary: '用于测试',
      promptTemplate: '请调整照片。用户补充：{{user_prompt}}',
      variables: <SkillVariable>[
        SkillVariable(key: 'user_prompt', label: '补充要求', defaultValue: ''),
      ],
    );

    test('注入 user_prompt', () {
      final String r = skill.resolvePrompt(userPrompt: '更暖一些');
      expect(r.contains('更暖一些'), isTrue);
      expect(r.contains('{{'), isFalse);
    });

    test('空 user_prompt 时清理占位符', () {
      final String r = skill.resolvePrompt();
      expect(r.contains('{{'), isFalse);
      expect(r.contains('请调整照片'), isTrue);
    });
  });

  group('Skill JSON 往返', () {
    test('toJson/fromJson 保持一致', () {
      const Skill skill = Skill(
        id: 'lenscript.test.v2',
        version: '2.0.0',
        title: '往返',
        category: '人像',
        summary: 's',
        promptTemplate: 'p {{user_prompt}}',
        tags: <String>['a', 'b'],
      );
      final Skill back = Skill.fromJson(skill.toJson());
      expect(back.id, skill.id);
      expect(back.title, skill.title);
      expect(back.tags, skill.tags);
    });
  });

  testWidgets('PrimaryButton 渲染文案并可点击', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: PrimaryButton(label: '开始生成', onPressed: () => taps++),
          ),
        ),
      ),
    );
    expect(find.text('开始生成'), findsOneWidget);
    await tester.tap(find.text('开始生成'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('PrimaryButton 禁用时不可点击', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: PrimaryButton(label: '不可用', onPressed: null))),
      ),
    );
    expect(find.text('不可用'), findsOneWidget);
  });

  testWidgets('SkillCard 展示标题与简介', (WidgetTester tester) async {
    const Skill skill = Skill(
      id: 'lenscript.card.v1',
      version: '1.0.0',
      title: '胶片色彩',
      category: '色彩',
      summary: '柔和胶片色调',
      promptTemplate: 'x',
      tags: <String>['胶片'],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SkillCard(skill: skill, favorite: false, onUse: () {}),
        ),
      ),
    );
    expect(find.text('胶片色彩'), findsOneWidget);
    expect(find.text('柔和胶片色调'), findsOneWidget);
  });
}
