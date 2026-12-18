import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_widgets.dart';

void main() {
  Future<List<(int, int)>> pump(WidgetTester tester, int index) async {
    final moves = <(int, int)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReorderableListView(
            buildDefaultDragHandles: false,
            onReorderItem: (_, _) {},
            children: [
              for (var i = 0; i < 3; i++)
                SizedBox(
                  key: ValueKey(i),
                  height: 50,
                  child: i == index
                      ? ReorderHandle(
                          index: i,
                          count: 3,
                          label: 'row $i',
                          onMove: (from, to) => moves.add((from, to)),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ),
    );
    return moves;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
  }

  testWidgets('Alt+arrows move the focused row by one', (tester) async {
    final moves = await pump(tester, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(moves, [(1, 0), (1, 2)]);
  });

  testWidgets('the first row cannot move up', (tester) async {
    final moves = await pump(tester, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(moves, isEmpty);
  });
}
