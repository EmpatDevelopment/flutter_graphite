// The layout the published graphite 1.2.1 produces — the grid the traversal
// builds, the rectangle of every node and the points of every edge — for a
// set of graphs. Changes to how the layout is computed must reproduce it
// exactly.
//
// Record again (only against the published 1.2.1, never against the fork):
//   UPDATE_GRAPHITE_PARITY=1 flutter test test/layout_parity_test.dart

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graphite/core/graph.dart';
import 'package:graphite/graphite.dart';
import 'package:graphite/graphite_cell.dart';
import 'package:graphite/graphite_edges_painter.dart';

import 'support/fixture_graphs.dart';

const _fixturePath = 'test/support/layout_fixture.json';

/// Asymmetric on purpose, so a mix-up between sides shows.
const _cellPadding = EdgeInsets.only(left: 50, right: 50, top: 24);

void main() {
  final update = Platform.environment['UPDATE_GRAPHITE_PARITY'] == '1';
  final recorded = <String, Object?>{};

  Map<String, Object?> expected() {
    final file = File(_fixturePath);
    if (!file.existsSync()) {
      fail('$_fixturePath is missing: record it with UPDATE_GRAPHITE_PARITY=1');
    }
    return jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  }

  for (final graph in fixtureGraphs) {
    testWidgets('${graph.name}: same grid, node rectangles and edge points', (
      tester,
    ) async {
      final layout = await _layoutOf(tester, graph);

      if (update) {
        recorded[graph.name] = layout;
        return;
      }
      final want = expected()[graph.name];
      expect(want, isNotNull, reason: '${graph.name} is not in the fixture');
      expect(jsonEncode(layout), jsonEncode(want));
    });
  }

  tearDownAll(() {
    if (!update) return;
    File(_fixturePath).writeAsStringSync(
      '${const JsonEncoder.withIndent(' ').convert(recorded)}\n',
    );
  });
}

Future<Map<String, Object?>> _layoutOf(
  WidgetTester tester,
  FixtureGraph graph,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: InteractiveViewer(
        constrained: false,
        child: DirectGraph(
          list: graph.inputs,
          defaultCellSize: graph.defaultCellSize,
          cellPadding: _cellPadding,
          nodeBuilder: (context, node) => const SizedBox.expand(),
        ),
      ),
    ),
  );

  final nodes = {
    for (final cell in tester.widgetList<GraphiteCell>(
      find.byType(GraphiteCell),
    ))
      cell.node.id: [
        cell.rect.left,
        cell.rect.top,
        cell.rect.width,
        cell.rect.height,
      ],
  };
  final edges = <Map<String, Object?>>[];
  for (final paint in tester.widgetList<CustomPaint>(find.byType(CustomPaint))) {
    final painter = paint.painter;
    if (painter is! LinesPainter) continue;
    for (final edge in painter.edges) {
      edges.add({'from': edge.from.id, 'to': edge.to.id, 'points': edge.points});
    }
  }
  final matrix = Graph(
    list: graph.inputs,
    centred: false,
  ).traverse().toString();

  expect(
    nodes,
    hasLength(graph.inputs.length),
    reason: 'every node is laid out',
  );
  return {'matrix': matrix, 'nodes': nodes, 'edges': edges};
}
