import 'package:graphite/core/typings.dart';

class FindNodeResult {
  FindNodeResult({
    required this.coords,
    required this.item,
  });
  List<int> coords;
  NodeOutput item;
}

String fillWithSpaces(String str, int l) {
  while (str.length < l) {
    str += " ";
  }
  return str;
}

/// A row of [Matrix.s] as the id index sees it: inserting a row before it
/// moves it down, and every node indexed in it moves with it.
class _IndexedRow {
  _IndexedRow(this.y);
  int y;
}

class _IndexedPosition {
  _IndexedPosition(this.row, this.x);
  final _IndexedRow row;
  int x;
}

class Matrix {
  Matrix()
      : this.s = [],
        this.orientation = MatrixOrientation.Horizontal;

  // Lookup structures kept in step with [s] by every method that places or
  // shifts a cell, so that finding a node by id and checking a column for a
  // node below a row do not scan the whole matrix. Code that edits [s]
  // directly bypasses them: [findById] and [findNodeById] then fall back to
  // the scan, and [hasVerticalCollision] reads [s] itself once a direct edit
  // has been detected through a row count that no longer matches.
  final List<_IndexedRow> _rows = [];
  final Map<String, _IndexedPosition> _positions = {};
  final List<int> _lowestOccupiedRow = [];

  void _index(NodeOutput item, int x, int y) {
    _positions[item.id] = _IndexedPosition(_rows[y], x);
    if (_lowestOccupiedRow[x] < y) _lowestOccupiedRow[x] = y;
  }

  bool get _indexInStep =>
      _rows.length == s.length && _lowestOccupiedRow.length == width();

  /// The coordinates of the node [id], as [find] with an id test returns them.
  List<int>? findById(String id) {
    final p = _positions[id];
    if (p != null) {
      final x = p.x, y = p.row.y;
      if (y < s.length && x < s[y].length && s[y][x]?.getById(id) != null) {
        return [x, y];
      }
    }
    return find((NodeOutput n) => n.id == id);
  }

  /// The node [id] and its coordinates, as [findNode] with an id test returns
  /// them.
  FindNodeResult? findNodeById(String id) {
    final p = _positions[id];
    if (p != null) {
      final x = p.x, y = p.row.y;
      final item = y < s.length && x < s[y].length ? s[y][x]?.getById(id) : null;
      if (item != null) return FindNodeResult(coords: [x, y], item: item);
    }
    return findNode((NodeOutput n) => n.id == id);
  }

  /// Every method that changes the shape of [s] keeps all rows the same
  /// length, so the first row's length is the width.
  int width() {
    if (this.s.isEmpty) return 0;
    if (_rows.length == s.length) return this.s.first.length;
    return this.s.fold(0, (w, row) => row.length > w ? row.length : w);
  }

  int height() {
    return this.s.length;
  }

  bool hasHorizontalCollision(int x, int y) {
    if (this.s.length == 0 || y >= this.s.length) {
      return false;
    }
    var row = this.s[y];
    return row.any((MatrixCell? point) {
      if (point != null && !this.isAllChildrenOnMatrix(point)) {
        return true;
      }
      return false;
    });
  }

  bool hasLoopAnchorCollision(int x, int y, int toX, String id) {
    if (this.s.length == 0 || y >= this.s.length) {
      return false;
    }
    if (x == 0) return false;
    final row = this.s[y];
    for (int dx = x - 1; dx >= toX + 1; dx--) {
      final cell = row[dx];
      if (cell == null) continue;
      return true;
    }
    // check last
    final cell = s[y][toX];
    if (cell == null) return false;
    if (!cell.isFull &&
        cell.margin != null &&
        cell.margin == AnchorMargin.start) return false;
    return true;
  }

  bool cellBusyForItem(NodeOutput item, int x, int y) {
    if (this.s.length == 0 || y >= this.s.length) {
      return false;
    }
    final cell = s[y][x];
    if (cell == null) return false;
    if (!cell.isFull &&
        item.isAnchor &&
        cell.margin != null &&
        cell.margin != item.anchorMargin) return false;
    return true;
  }

  bool hasVerticalCollision(int x, int y) {
    if (x >= this.width()) {
      return false;
    }
    if (_indexInStep) return _lowestOccupiedRow[x] >= y;
    return this.s.asMap().entries.any((data) {
      var index = data.key;
      var row = data.value;
      return index >= y && x < row.length && row[x] != null;
    });
  }

  int getFreeRowForColumn(int x) {
    if (this.height() == 0) {
      return 0;
    }
    final entries = this.s.asMap().entries.toList();
    final idx = entries.indexWhere((data) {
      var row = data.value;
      return row.length == 0 || x >= row.length || row[x] == null;
    });
    var y = idx == -1 ? this.height() : entries[idx].key;
    return y;
  }

  void extendHeight(int toValue) {
    while (this.height() < toValue) {
      final width = this.width();
      this.s.add(List.filled(width, null, growable: true));
      _rows.add(_IndexedRow(_rows.length));
      while (_lowestOccupiedRow.length < width) {
        _lowestOccupiedRow.add(-1);
      }
    }
  }

  void extendWidth(int toValue) {
    for (var i = 0; i < this.height(); i++) {
      while (this.s[i].length < toValue) {
        this.s[i].add(null);
      }
    }
    while (_lowestOccupiedRow.length < toValue) {
      _lowestOccupiedRow.add(-1);
    }
  }

  void insertRowBefore(int y) {
    List<MatrixCell?> row = List.filled(this.width(), null, growable: true);
    this.s.insert(y, row);
    _rows.insert(y, _IndexedRow(y));
    for (var i = y + 1; i < _rows.length; i++) {
      _rows[i].y = i;
    }
    for (var x = 0; x < _lowestOccupiedRow.length; x++) {
      if (_lowestOccupiedRow[x] >= y) _lowestOccupiedRow[x]++;
    }
  }

  void insertColumnBefore(int x) {
    this.s.forEach((row) {
      row.insert(x, null);
    });
    for (final p in _positions.values) {
      if (p.x >= x) p.x++;
    }
    if (x <= _lowestOccupiedRow.length) _lowestOccupiedRow.insert(x, -1);
  }

  List<int>? find(bool Function(NodeOutput) f) {
    List<int>? result;
    this.s.asMap().entries.any((rowEntry) {
      var y = rowEntry.key;
      var row = rowEntry.value;
      return row.asMap().entries.any((columnEntry) {
        var x = columnEntry.key;
        var cell = columnEntry.value;
        if (cell == null) return false;
        if (cell.all.any((c) => f(c))) {
          result = [x, y];
          return true;
        }
        return false;
      });
    });
    return result;
  }

  FindNodeResult? findNode(bool Function(NodeOutput) f) {
    FindNodeResult? result;
    this.s.asMap().entries.any((rowEntry) {
      var y = rowEntry.key;
      var row = rowEntry.value;
      return row.asMap().entries.any((columnEntry) {
        var x = columnEntry.key;
        var cell = columnEntry.value;
        if (cell == null) return false;
        final i = cell.all.indexWhere((c) => f(c));
        if (i != -1) {
          result = FindNodeResult(coords: [x, y], item: cell.all[i]);
          return true;
        }
        return false;
      });
    });
    return result;
  }

  MatrixCell? getByCoords(int x, int y) {
    if (x >= this.width() || y >= this.height()) {
      return null;
    }
    return this.s[y][x];
  }

  void insert(int x, int y, NodeOutput item) {
    if (this.height() <= y) {
      this.extendHeight(y + 1);
    }
    if (this.width() <= x) {
      this.extendWidth(x + 1);
    }
    final current = s[y][x];
    if (current == null) {
      this.s[y][x] = !item.isAnchor
          ? MatrixCell(full: item)
          : (item.anchorMargin! == AnchorMargin.end
              ? MatrixCell(end: item)
              : MatrixCell(start: item));
      _index(item, x, y);
      return;
    }
    if (!current.isFull &&
        current.margin != null &&
        current.margin != item.anchorMargin) {
      current.add(item);
      _index(item, x, y);
    }
  }

  void put(int x, int y, MatrixCell? item) {
    if (this.height() <= y) {
      this.extendHeight(y + 1);
    }
    if (this.width() <= x) {
      this.extendWidth(x + 1);
    }
    final previous = this.s[y][x];
    this.s[y][x] = item;
    if (previous != null) {
      for (final n in previous.all) {
        final p = _positions[n.id];
        if (p != null && p.x == x && p.row.y == y) _positions.remove(n.id);
      }
    }
    if (item != null) {
      for (final n in item.all) {
        _index(n, x, y);
      }
    } else if (_lowestOccupiedRow[x] == y) {
      var lowest = -1;
      for (var row = 0; row < this.s.length; row++) {
        if (x < this.s[row].length && this.s[row][x] != null) lowest = row;
      }
      _lowestOccupiedRow[x] = lowest;
    }
  }

  bool isAllChildrenOnMatrix(MatrixCell cell) {
    return cell.all.every((item) => item.next.length == item.childrenOnMatrix);
  }

  Map<String, MatrixNode> normalize() {
    Map<String, MatrixNode> acc = Map();
    this.s.asMap().entries.forEach((rowEntry) {
      var y = rowEntry.key;
      var row = rowEntry.value;
      row.asMap().entries.forEach((columnEntry) {
        var x = columnEntry.key;
        var cell = columnEntry.value;
        if (cell != null) {
          cell.all.forEach((item) {
            acc[item.id] =
                MatrixNode.fromNodeOutput(x: x, y: y, nodeOutput: item);
          });
        }
      });
    });
    return acc;
  }

  Matrix rotate() {
    var newMtx = Matrix();
    s.asMap().forEach((y, row) {
      row.asMap().forEach((x, cell) {
        newMtx.put(y, x, cell);
      });
    });
    newMtx.orientation = orientation == MatrixOrientation.Horizontal
        ? MatrixOrientation.Vertical
        : MatrixOrientation.Horizontal;
    return newMtx;
  }

  String toString() {
    var result = "", max = 0;
    s.forEach((List<MatrixCell?> row) {
      row.forEach((MatrixCell? cell) {
        if (cell == null) return;
        if (cell.displayId.length > max) {
          max = cell.displayId.length;
        }
      });
    });
    s.forEach((List<MatrixCell?> row) {
      row.forEach((MatrixCell? cell) {
        if (cell == null) {
          result += fillWithSpaces(" ", max);
          result += "│";
          return;
        }
        result += fillWithSpaces(cell.displayId, max);
        result += "│";
      });
      result += "\n";
    });
    return result;
  }

  MatrixOrientation orientation;
  List<List<MatrixCell?>> s;
}

class MatrixCell {
  NodeOutput? start;
  NodeOutput? end;
  NodeOutput? full;
  MatrixCell({this.full, this.start, this.end})
      : assert((full != null && start == null && end == null) ||
            (full == null && start != null && end == null) ||
            (full == null && start == null && end != null) ||
            (full == null && start != null && end != null));

  bool get isFull => full != null;

  String get displayId => isFull
      ? full!.id
      : (start != null && end != null
          ? "${start!.id}+${end!.id}"
          : (start ?? end)!.id);

  AnchorMargin? get margin => isFull
      ? null
      : (start != null && end != null ? null : (start ?? end)!.anchorMargin);

  List<NodeOutput> get all => isFull
      ? [full!]
      : (start != null && end != null ? [start!, end!] : [(start ?? end)!]);

  void add(NodeOutput item) {
    if (item.anchorMargin == AnchorMargin.end) {
      if (end != null) {
        throw "end is occupied";
      }
      end = item;
    }
    if (item.anchorMargin == AnchorMargin.start) {
      if (start != null) {
        throw "start is occupied";
      }
      start = item;
    }
  }

  NodeOutput? getById(String id) {
    if (full != null && full!.id == id) {
      return full!;
    }
    if (start != null && start!.id == id) {
      return start!;
    }
    if (end != null && end!.id == id) {
      return end!;
    }
    return null;
  }
}
