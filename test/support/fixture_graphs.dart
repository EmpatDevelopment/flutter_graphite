import 'package:flutter/widgets.dart';
import 'package:graphite/graphite.dart';

/// One input graph for the `graphite` layout tests: the list `DirectGraph`
/// takes and the default cell size for nodes without a size.
class FixtureGraph {
  const FixtureGraph(
    this.name,
    this.inputs, {
    this.defaultCellSize = Size.zero,
  });

  final String name;
  final List<NodeInput> inputs;
  final Size defaultCellSize;
}

/// A size that differs between neighbours, so column widths and row heights
/// are decided by different nodes.
NodeSize mixedSize(int index) =>
    NodeSize(width: 100.0 + (index % 4) * 20, height: 40.0 + (index % 3) * 10);

/// A tree of depth five: one root, [systems] children under it, [branching]
/// children under every node below that. 91, 321, 511, 1021 and 2041 nodes for
/// (6, 2), (8, 3), (6, 4), (12, 4) and (24, 4).
List<NodeInput> fixtureTree(
  int systems,
  int branching, {
  NodeSize? Function(int index) size = mixedSize,
}) {
  final inputs = <NodeInput?>[];
  var seq = 0;
  String make(int depth) {
    final id = 'n${seq++}';
    final index = inputs.length;
    inputs.add(null);
    final children = <String>[
      if (depth < 4)
        for (var i = 0; i < (depth == 0 ? systems : branching); i++)
          make(depth + 1),
    ];
    inputs[index] = NodeInput(
      id: id,
      next: [for (final c in children) EdgeInput(outcome: c)],
      size: size(index),
    );
    return id;
  }

  make(0);
  return inputs.cast<NodeInput>();
}

NodeInput _node(String id, List<String> next, {NodeSize? size}) => NodeInput(
  id: id,
  next: [for (final n in next) EdgeInput(outcome: n)],
  size: size ?? const NodeSize(width: 120, height: 48),
);

/// The graphs whose layout is recorded from the published 1.2.1. The app's
/// chart is a tree; the join and the loop are here because the traversal code
/// the fork changes also runs on those paths.
final List<FixtureGraph> fixtureGraphs = [
  FixtureGraph('uneven_depth', [
    _node('root', ['a', 'b', 'c']),
    _node('a', ['a1']),
    _node('a1', ['a2']),
    _node('a2', ['a3']),
    _node('a3', []),
    _node('b', ['b1', 'b2']),
    _node('b1', []),
    _node('b2', []),
    _node('c', []),
  ]),
  FixtureGraph('mixed_sizes', fixtureTree(4, 2)),
  FixtureGraph('single_chain', [
    for (var i = 0; i < 8; i++)
      _node('c$i', [if (i < 7) 'c${i + 1}'], size: mixedSize(i)),
  ]),
  FixtureGraph('wide_fan', [
    _node('hub', [for (var i = 0; i < 12; i++) 'f$i']),
    for (var i = 0; i < 12; i++) _node('f$i', [], size: mixedSize(i)),
  ]),
  FixtureGraph('join', [
    _node('A', ['B']),
    _node('B', ['C', 'D', 'E']),
    _node('C', ['F'], size: mixedSize(1)),
    _node('D', ['J']),
    _node('E', ['J'], size: mixedSize(2)),
    _node('J', ['I']),
    _node('I', ['H'], size: mixedSize(3)),
    _node('F', ['K']),
    _node('K', ['L']),
    _node('H', ['L']),
    _node('L', ['P']),
    _node('P', ['M', 'N']),
    _node('M', []),
    _node('N', []),
  ]),
  FixtureGraph('loop', [
    _node('A', ['B']),
    _node('B', ['C']),
    _node('C', ['A', 'D'], size: mixedSize(2)),
    _node('D', []),
  ]),
  FixtureGraph(
    'default_cell_size',
    fixtureTree(3, 2, size: (i) => i.isEven ? null : mixedSize(i)),
    defaultCellSize: const Size(60, 40),
  ),
];
