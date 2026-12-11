import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:packplan/app/pack_plan_app.dart';
import 'package:packplan/data/pack_list_repository.dart';
import 'package:packplan/models/pack_item.dart';
import 'package:packplan/services/support_mail.dart';
import 'package:packplan/theme/app_colors.dart';
import 'package:packplan/theme/app_palette.dart';
import 'package:packplan/widgets/checklist_tile.dart';

/// 清單列:名稱與重量分開顯示,依兩者找到那一列。
Finder tileWith(String name, String weight) => find.byWidgetPredicate(
  (widget) =>
      widget is ChecklistTile &&
      widget.label == name &&
      (widget.weightMissing ? '—\u00A0g' : widget.weightLabel) == weight,
);

void main() {
  const nbsp = '\u00A0';
  const categoryDropdownKey = ValueKey('item-editor-category-dropdown');

  // \u6E2C\u8A66\u74B0\u5883\u6C92\u6709 package_info \u5916\u639B,\u4E0D mock \u7684\u8A71\u8B80\u7248\u672C\u865F\u6703\u4E00\u76F4\u7B49\u4E0D\u5230\u3002
  setUpAll(
    () => PackageInfo.setMockInitialValues(
      appName: 'PackPlan',
      packageName: 'com.packplan.packplan',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    ),
  );

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('App shell renders pack list tab by default', (tester) async {
    await tester.pumpWidget(const PackPlanApp());

    expect(find.text('打包清單'), findsOneWidget);
    expect(find.text('登山計劃'), findsOneWidget);
    expect(find.text('城市旅遊'), findsOneWidget);
    expect(find.text('建立新清單'), findsOneWidget);
    expect(find.text('主頁'), findsOneWidget);
    expect(find.text('範本'), findsOneWidget);
    expect(find.text('設定'), findsOneWidget);
  });

  testWidgets('Home info button explains long-press list actions', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    final helpButton = find.byKey(const ValueKey('home-help-button'));
    expect(helpButton, findsOneWidget);
    // 與首頁卡片同底色的圓角方塊 48×48,(i) 用主要文字色(測試環境為淺色)。
    expect(tester.getSize(helpButton), const Size(48, 48));
    final fab = tester.widget<FloatingActionButton>(helpButton);
    expect(fab.backgroundColor, AppPalette.light.surface);
    expect(fab.foregroundColor, AppPalette.light.textPrimary);
    expect(fab.shape, isA<RoundedRectangleBorder>());
    expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);

    await tester.tap(helpButton);
    await tester.pumpAndSettle();

    expect(find.text('操作說明'), findsOneWidget);
    expect(find.text('點清單卡片右上角的「⋯」或長按卡片，即可開啟清單操作選單。'), findsOneWidget);
    expect(find.text('重新命名'), findsOneWidget);
    expect(find.text('複製清單'), findsOneWidget);
    expect(find.text('刪除清單'), findsOneWidget);
    expect(find.text('重量等級規則'), findsNothing);

    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('範本'));
    await tester.pumpAndSettle();

    expect(helpButton, findsNothing);
  });

  testWidgets('Bottom navigation switches between Phase 0 tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('範本'));
    await tester.pumpAndSettle();

    expect(find.text('基礎登山'), findsOneWidget);
    expect(find.text('城市旅遊'), findsOneWidget);
    // Pro 未開放:不列 Pro 範本,也不顯示升級卡。
    expect(find.text('進階登山'), findsNothing);
    expect(find.text('極簡露營'), findsNothing);
    expect(find.text('長天數旅行'), findsNothing);

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    expect(find.text('升級至 Pro 版'), findsNothing);
    expect(find.text('偏好設定'), findsOneWidget);
    expect(find.text('單位設定'), findsOneWidget);
    expect(find.text('預設重量上限'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('資料管理'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('匯出備份'), findsOneWidget);
    expect(find.text('匯入備份'), findsOneWidget);
  });

  testWidgets('設定頁「建議與反饋」開啟回報信;沒有郵件 App 時提示信箱', (tester) async {
    final opened = <Uri>[];
    final original = SupportMail.launcher;
    SupportMail.launcher = (uri) async {
      opened.add(uri);
      return false;
    };
    addTearDown(() => SupportMail.launcher = original);

    await tester.pumpWidget(const PackPlanApp());
    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('建議與反饋'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('分享給朋友'), findsNothing);
    // 捲到剛出現時會被浮動導覽列蓋住,用 ensureVisible 捲到上方再點。
    await tapVisible(tester, find.text('建議與反饋'));

    expect(opened.single.queryParameters['subject'], 'PackPlan 建議與反饋');
    expect(opened.single.queryParameters['body'], contains('App 版本：1.0.0 (1)'));
    expect(find.text('無法開啟郵件 App，請寄信到 appspdoit@gmail.com'), findsOneWidget);
  });

  testWidgets('Create flow selects items and generates a list in four steps', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('建立新清單'));
    await tester.pumpAndSettle();

    expect(find.text('Step 1 / 4'), findsOneWidget);

    await tapVisible(tester, find.text('基礎登山'));
    await tapVisible(tester, find.text('下一步'));

    expect(find.text('Step 2 / 4'), findsOneWidget);

    await tapVisible(tester, find.text('雨天'));
    final wornSwitch = tester.widget<SwitchListTile>(
      find.byKey(const ValueKey('include-worn-items-switch')),
    );
    expect(wornSwitch.value, isFalse);
    await tapVisible(tester, find.text('下一步'));

    expect(find.text('Step 3 / 4'), findsOneWidget);
    expect(find.text('選擇項目'), findsOneWidget);
    expect(find.text('背包系統'), findsOneWidget);
    expect(find.text('衣物用品'), findsOneWidget);
    expect(find.text('用具'), findsOneWidget);
    expect(find.text('大背包'), findsOneWidget);
    expect(find.text('身上穿戴'), findsNothing);
    expect(find.text('身上一套'), findsNothing);
    expect(find.text('登山鞋'), findsNothing);

    final selectedTileSize = tester.getSize(
      find.byKey(const ValueKey('draft-item-backpack:大背包')),
    );
    final unselectedTileSize = tester.getSize(
      find.byKey(const ValueKey('draft-item-backpack:小背包')),
    );
    expect(selectedTileSize, unselectedTileSize);

    await tapVisible(tester, find.text('證件'));
    await tapVisible(tester, find.text('下一步'));

    expect(find.text('Step 4 / 4'), findsOneWidget);
    expect(find.text('已選 43 個項目'), findsOneWidget);

    await tapVisible(tester, find.text('生成清單'));

    expect(find.text('登山計劃'), findsOneWidget);
    expect(find.text('超輕量化'), findsOneWidget);

    await tester.scrollUntilVisible(
      tileWith('雨衣', '—${nbsp}g'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tileWith('雨衣', '—${nbsp}g'), findsOneWidget);
    expect(find.textContaining('證件'), findsNothing);
  });

  testWidgets('Create flow can include a separate worn-items category', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('建立新清單'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('基礎登山'));
    await tapVisible(tester, find.text('下一步'));

    await tester.tap(find.byKey(const ValueKey('include-worn-items-switch')));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('下一步'));

    expect(find.text('身上穿戴'), findsOneWidget);
    expect(find.text('身上一套'), findsOneWidget);
    expect(find.text('登山鞋'), findsOneWidget);
  });

  testWidgets('Profile settings update weight unit across the app', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('g'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('主頁'));
    await tester.pumpAndSettle();

    expect(find.text('總重 4120${nbsp}g'), findsOneWidget);
  });

  testWidgets('Appearance control switches theme mode to light', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    // 預設跟隨系統。
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('淺色'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('淺色'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });

  testWidgets('Profile shows privacy policy and terms entries', (tester) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    final terms = find.text('使用條款');
    await tester.scrollUntilVisible(terms, 200);
    await tester.pumpAndSettle();

    expect(find.text('隱私權政策'), findsOneWidget);
    expect(terms, findsOneWidget);
  });

  testWidgets('Long pressing an item opens delete action', (tester) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();

    final waterBottleTile = find.byKey(
      const ValueKey('checklist-tile-water-bottle'),
    );
    await tester.scrollUntilVisible(
      waterBottleTile,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(waterBottleTile);
    await tester.pumpAndSettle();
    await tester.longPress(waterBottleTile);
    await tester.pumpAndSettle();

    expect(find.text('刪除項目'), findsOneWidget);

    await tester.tap(find.text('刪除項目'));
    await tester.pumpAndSettle();
    expect(find.text('刪除項目？'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '確定刪除'));
    await tester.pumpAndSettle();

    expect(tileWith('水壺', '500${nbsp}g'), findsNothing);
  });

  testWidgets('Deleting loaded luggage confirms and moves contents', (
    tester,
  ) async {
    final repository = InMemoryPackListRepository();
    final listId = repository.lists.first.id;
    final mainBackpackId = repository
        .findById(listId)!
        .items
        .singleWhere((item) => item.isContainer)
        .id;
    const luggage = PackItem(
      id: 'test-luggage',
      categoryId: 'luggage',
      categoryName: '行李',
      name: '登機箱',
      weightGram: 1800,
      quantity: 1,
      checked: false,
      necessity: ItemNecessity.optional,
      sortOrder: 99,
      isContainer: true,
    );
    const content = PackItem(
      id: 'test-luggage-content',
      categoryId: 'clothes',
      categoryName: '衣物',
      name: '備用外套',
      weightGram: 500,
      quantity: 1,
      checked: false,
      necessity: ItemNecessity.optional,
      sortOrder: 100,
      containerItemId: 'test-luggage',
    );
    repository.upsertItem(listId, luggage);
    repository.upsertItem(listId, content);
    await tester.pumpWidget(PackPlanApp(repository: repository));

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    final luggageTile = find.byKey(
      const ValueKey('checklist-tile-test-luggage'),
    );
    await tester.scrollUntilVisible(
      luggageTile,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(luggageTile);
    await tester.pumpAndSettle();
    await tester.longPress(luggageTile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('刪除項目'));
    await tester.pumpAndSettle();

    expect(find.text('行李內仍有項目'), findsOneWidget);
    expect(
      find.text(
        '「登機箱」內有 1 個項目，確定要刪除嗎？'
        '刪除後，這些項目會移到「主背包 45L」。',
      ),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, '確定刪除'));
    await tester.pumpAndSettle();

    expect(
      repository.findById(listId)!.items.any((item) => item.id == luggage.id),
      isFalse,
    );
    expect(
      repository
          .findById(listId)!
          .items
          .singleWhere((item) => item.id == content.id)
          .containerItemId,
      mainBackpackId,
    );
  });

  testWidgets('Backpack category hints item can become a container', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('新增項目'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '登頂包');
    await tester.tap(find.byKey(categoryDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('背包系統').last);
    await tester.pumpAndSettle();

    expect(find.text('此分類可作為放置位置，其他項目可以放入這裡。'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '儲存'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      tileWith('登頂包', '100${nbsp}g'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tileWith('登頂包', '100${nbsp}g'), findsOneWidget);
  });

  testWidgets('Category add button pre-fills category', (tester) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byTooltip('新增工具項目'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('新增工具項目'));
    await tester.pumpAndSettle();

    expect(find.text('新增項目'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(categoryDropdownKey),
        matching: find.text('工具'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Category dropdown can add a custom category inline', (
    tester,
  ) async {
    await tester.pumpWidget(const PackPlanApp());

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('新增項目'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(categoryDropdownKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-chip-add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == '新增分類名稱',
      ),
      '舒適裝備',
    );
    await tester.tap(find.widgetWithText(FilledButton, '加入分類'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(categoryDropdownKey),
        matching: find.text('舒適裝備'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('清單內頁:往下捲後出現置頂按鈕,點了回到頂端', (tester) async {
    await tester.pumpWidget(const PackPlanApp());
    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('scroll-to-top'));
    final scroll = find.byKey(const ValueKey('pack-detail-scroll'));
    expect(button, findsNothing);

    await tester.drag(scroll, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    final position = tester
        .widget<CustomScrollView>(scroll)
        .controller!
        .position;
    expect(position.pixels, 0);
  });

  testWidgets('放置位置分頁:切換後只列出放在該處的項目', (tester) async {
    // 畫面拉高,讓整份清單都建出來(清單為延遲建構)
    tester.view
      ..physicalSize = const Size(800, 8000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = InMemoryPackListRepository();
    final list = repository.lists.firstWhere(
      (list) => list.items.any((item) => item.id == 'pack'),
    );
    // 加一個沒放進容器的項目,才會出現「未放入」分頁
    repository.upsertItems(list.id, [
      list.items
          .singleWhere((item) => item.id == 'water-bottle')
          .copyWith(id: 'loose-map', name: '紙本地圖', containerItemId: null),
    ]);
    await tester.pumpWidget(PackPlanApp(repository: repository));
    await tester.tap(find.text(list.title).last);
    await tester.pumpAndSettle();

    Finder tab(String key) => find.byKey(ValueKey('placement-tab-$key'));
    Finder tile(String id) =>
        find.byKey(ValueKey('checklist-tile-$id'), skipOffstage: false);

    // 全部:兩個項目都在,清單不再逐項標示「放在」
    expect(tile('loose-map'), findsOneWidget);
    expect(tile('energy-bar'), findsOneWidget);
    expect(find.textContaining('放在：'), findsNothing);

    await tester.tap(tab('pack'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        '本體 1.20${nbsp}kg · 內容物 2.92${nbsp}kg · 合計 4.12${nbsp}kg · 7 項',
      ),
      findsOneWidget,
    );
    expect(tile('energy-bar'), findsOneWidget);
    expect(tile('pack'), findsOneWidget, reason: '容器本身也列在自己的分頁');
    expect(tile('loose-map'), findsNothing);
    // 篩選時不能拖曳排序
    expect(find.byIcon(Icons.drag_handle), findsNothing);

    await tester.tap(tab('__unassigned__'));
    await tester.pumpAndSettle();
    expect(tile('loose-map'), findsOneWidget);
    expect(tile('energy-bar'), findsNothing);

    await tester.tap(tab('all'));
    await tester.pumpAndSettle();
    expect(tile('energy-bar'), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle), findsWidgets);
  });

  testWidgets('Share action opens the native system share channel', (
    tester,
  ) async {
    const channel = MethodChannel('com.packplan.packplan/system_share');
    MethodCall? receivedCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          receivedCall = call;
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(const PackPlanApp());
    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();

    expect(find.textContaining('最重項目 主背包 45L'), findsOneWidget);

    await tester.tap(find.byTooltip('分享'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('使用系統分享'));
    await tester.pumpAndSettle();

    expect(receivedCall?.method, 'shareText');
    expect(
      (receivedCall?.arguments as Map<Object?, Object?>)['text'],
      contains('PackPlan 登山計劃'),
    );
  });

  testWidgets('分享清單摘要標題右側的 × 可關閉面板', (tester) async {
    await tester.pumpWidget(const PackPlanApp());
    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('分享'));
    await tester.pumpAndSettle();

    expect(find.text('分享清單摘要'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dialog-close')));
    await tester.pumpAndSettle();

    expect(find.text('分享清單摘要'), findsNothing);
    expect(find.textContaining('最重項目 主背包 45L'), findsOneWidget);
  });

  testWidgets('Trip settings can hide weight throughout the current list', (
    tester,
  ) async {
    final repository = InMemoryPackListRepository();
    final listId = repository.lists.first.id;
    await tester.pumpWidget(PackPlanApp(repository: repository));

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    expect(find.text('已打包重量'), findsOneWidget);

    await tester.tap(find.byTooltip('旅程設定'));
    await tester.pumpAndSettle();
    expect(find.text('顯示重量'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('trip-settings-show-weight')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '儲存'));
    await tester.pumpAndSettle();

    expect(repository.findById(listId)!.showWeight, isFalse);
    expect(find.text('已打包重量'), findsNothing);
    expect(find.textContaining('最重項目'), findsNothing);

    // 不顯示重量時仍保留打包進度:件數與長條比例。
    final list = repository.findById(listId)!;
    final checked = list.items.where((item) => item.checked).length;
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('pack-progress-count'))).data,
      '$checked/${list.items.length} 已打包',
    );
    expect(
      tester
          .widget<FractionallySizedBox>(
            find.byKey(const ValueKey('pack-progress-bar')),
          )
          .widthFactor,
      closeTo(checked / list.items.length, 1e-9),
    );
  });

  testWidgets('Trip settings can change the list weight limit', (tester) async {
    final repository = InMemoryPackListRepository();
    final listId = repository.lists.first.id;
    await tester.pumpWidget(PackPlanApp(repository: repository));

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('旅程設定'));
    await tester.pumpAndSettle();

    final slider = find.byKey(
      const ValueKey('trip-settings-weight-limit-slider'),
    );
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.drag(slider, const Offset(1000, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '儲存'));
    await tester.pumpAndSettle();

    expect(repository.findById(listId)!.weightLimitGram, 30000);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('weight-header-limit')))
          .data,
      contains('30'),
    );
  });

  testWidgets('Trip settings hide the weight limit when weight is hidden', (
    tester,
  ) async {
    await tester.pumpWidget(
      PackPlanApp(repository: InMemoryPackListRepository()),
    );
    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('旅程設定'));
    await tester.pumpAndSettle();
    expect(find.text('重量上限'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('trip-settings-show-weight')));
    await tester.pumpAndSettle();
    expect(find.text('重量上限'), findsNothing);
  });

  testWidgets(
    'Category title can be renamed without changing its semantic id',
    (tester) async {
      final repository = InMemoryPackListRepository();
      final listId = repository.lists.first.id;
      await tester.pumpWidget(PackPlanApp(repository: repository));

      await tester.tap(find.text('登山計劃'));
      await tester.pumpAndSettle();
      final renameTools = find.byTooltip('重新命名工具分類');
      await tester.scrollUntilVisible(
        renameTools,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(renameTools);
      await tester.pumpAndSettle();

      final nameField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == '分類名稱',
      );
      await tester.enterText(nameField, '實用工具');
      await tester.tap(find.widgetWithText(FilledButton, '儲存'));
      await tester.pumpAndSettle();

      final tools = repository
          .findById(listId)!
          .items
          .where((item) => item.categoryId == 'tools');
      expect(tools.every((item) => item.categoryName == '實用工具'), isTrue);
      expect(find.text('實用工具'), findsOneWidget);
    },
  );

  testWidgets('Category order dialog saves a new category sequence', (
    tester,
  ) async {
    final repository = InMemoryPackListRepository();
    final cityList = repository.lists.singleWhere(
      (list) => list.tripType.name == 'city',
    );
    await tester.pumpWidget(PackPlanApp(repository: repository));

    await tester.tap(find.text('城市旅遊'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('分類排序'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('分類排序'));
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const ValueKey('category-order-handle-行李')),
      const Offset(0, 150),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '儲存排序'));
    await tester.pumpAndSettle();

    final sortedItems = [...repository.findById(cityList.id)!.items]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    expect(sortedItems.first.categoryName, isNot('行李'));
  });

  testWidgets('Item row edits while only its circle toggles completion', (
    tester,
  ) async {
    final repository = InMemoryPackListRepository();
    final listId = repository.lists.first.id;
    final wasChecked = repository
        .findById(listId)!
        .items
        .singleWhere((item) => item.id == 'water-bottle')
        .checked;
    await tester.pumpWidget(PackPlanApp(repository: repository));

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    final itemTile = find.byKey(const ValueKey('checklist-tile-water-bottle'));
    await tester.scrollUntilVisible(
      itemTile,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(itemTile);
    await tester.pumpAndSettle();
    await tester.tap(itemTile);
    await tester.pumpAndSettle();

    expect(find.text('編輯項目'), findsOneWidget);
    expect(
      repository
          .findById(listId)!
          .items
          .singleWhere((item) => item.id == 'water-bottle')
          .checked,
      wasChecked,
    );

    final weightField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == '單件重量 g',
    );
    final quantityField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == '數量',
    );
    await tester.enterText(weightField, '0');
    await tester.enterText(quantityField, '0');
    await tester.tap(find.widgetWithText(FilledButton, '儲存'));
    await tester.pumpAndSettle();

    final savedItem = repository
        .findById(listId)!
        .items
        .singleWhere((item) => item.id == 'water-bottle');
    expect(savedItem.weightGram, 0);
    expect(savedItem.quantity, 0);

    await tester.ensureVisible(itemTile);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: itemTile,
        matching: find.byTooltip(wasChecked ? '取消完成' : '標記完成'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      repository
          .findById(listId)!
          .items
          .singleWhere((item) => item.id == 'water-bottle')
          .checked,
      !wasChecked,
    );
  });

  testWidgets('Item editor can set clothing as worn and exclude pack weight', (
    tester,
  ) async {
    final repository = InMemoryPackListRepository();
    final listId = repository.lists.first.id;
    await tester.pumpWidget(PackPlanApp(repository: repository));

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    final shirtTile = find.byKey(const ValueKey('checklist-tile-shirt'));
    await tester.scrollUntilVisible(
      shirtTile,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tapVisible(tester, shirtTile);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('item-editor-placement')),
    );
    await tapVisible(tester, find.text('身上穿戴').last);
    await tapVisible(tester, find.widgetWithText(FilledButton, '儲存'));

    final shirt = repository
        .findById(listId)!
        .items
        .singleWhere((item) => item.id == 'shirt');
    expect(shirt.weightClass, WeightClass.worn);
    expect(shirt.containerItemId, isNull);
    expect(find.text('穿戴'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining(' 總重'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining(RegExp(r'/ 3\.58.* 總重$')), findsOneWidget);
    expect(find.textContaining('穿戴 540'), findsWidgets);
  });

  testWidgets('重量卡片的穿戴與車上排同一行,車上靠右對齊', (tester) async {
    final repository = InMemoryPackListRepository();
    await tester.pumpWidget(PackPlanApp(repository: repository));

    await tester.tap(find.text('登山計劃'));
    await tester.pumpAndSettle();
    // 水壺在上衣前面,依清單順序往下捲。
    for (final (id, placement) in [
      ('water-bottle', '放車上'),
      ('shirt', '身上穿戴'),
    ]) {
      final tile = find.byKey(ValueKey('checklist-tile-$id'));
      await tester.scrollUntilVisible(
        tile,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tapVisible(tester, tile);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('item-editor-placement')),
      );
      await tapVisible(tester, find.text(placement).last);
      await tapVisible(tester, find.widgetWithText(FilledButton, '儲存'));
    }
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('weight-header-worn')),
      -300,
      scrollable: find.byType(Scrollable).first,
    );

    final worn = tester.getRect(
      find.byKey(const ValueKey('weight-header-worn')),
    );
    final vehicle = tester.getRect(
      find.byKey(const ValueKey('weight-header-vehicle')),
    );
    final limit = tester.getRect(
      find.byKey(const ValueKey('weight-header-limit')),
    );
    expect(vehicle.center.dy, closeTo(worn.center.dy, 0.5));
    expect(vehicle.left, greaterThan(worn.right));
    expect(vehicle.right, closeTo(limit.right, 0.5));
  });
}
