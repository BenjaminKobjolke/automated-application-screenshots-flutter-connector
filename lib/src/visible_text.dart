import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/rendering.dart';

import 'visible_text_entry.dart';

export 'visible_text_entry.dart';

/// Reads visible text from the app view's Flutter semantics tree.
final class VisibleTextReader {
  /// Creates a reader for Flutter's current semantics tree.
  const VisibleTextReader();

  /// Reads entries in top-to-bottom, then left-to-right order.
  List<VisibleTextEntry> read(Rect view, {required double devicePixelRatio}) {
    if (!_hasValidViewport(view, devicePixelRatio)) return const [];

    final root = _findRoot(view, devicePixelRatio);
    if (root == null) return const [];

    final entries = <VisibleTextEntry>[];
    _visitNode(root, Matrix4.identity(), view, devicePixelRatio, entries);
    return _readingOrder(entries);
  }

  void _visitNode(
    SemanticsNode node,
    Matrix4 parentTransform,
    Rect view,
    double devicePixelRatio,
    List<VisibleTextEntry> entries,
  ) {
    if (node.isInvisible) return;

    final transform = Matrix4.copy(parentTransform);
    if (node.transform case final nodeTransform?) {
      transform.multiply(nodeTransform);
    }
    final entry = _entryForNode(node, transform, view, devicePixelRatio);
    if (entry != null) entries.add(entry);

    if (!node.mergeAllDescendantsIntoThisNode) {
      node.visitChildren((child) {
        _visitNode(child, transform, view, devicePixelRatio, entries);
        return true;
      });
    }
  }

  VisibleTextEntry? _entryForNode(
    SemanticsNode node,
    Matrix4 transform,
    Rect view,
    double devicePixelRatio,
  ) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHidden) return null;

    final physicalRect = MatrixUtils.transformRect(transform, node.rect);
    final rect = Rect.fromLTRB(
      physicalRect.left / devicePixelRatio,
      physicalRect.top / devicePixelRatio,
      physicalRect.right / devicePixelRatio,
      physicalRect.bottom / devicePixelRatio,
    );
    if (!rect.overlaps(view)) return null;

    return _entryForVisibleData(data, rect, view);
  }

  VisibleTextEntry? _entryForVisibleData(
    SemanticsData data,
    Rect rect,
    Rect view,
  ) {
    final isTextField = data.flagsCollection.isTextField;
    final label = data.label;
    final value = data.value;
    final text = _visibleText(isTextField, label, value);
    final kind = _visibleTextKind(data, isTextField);
    // Stateful controls stay even when unlabeled, so a check can count them.
    if (text.isEmpty &&
        (kind == VisibleTextKind.text || kind == VisibleTextKind.button)) {
      return null;
    }

    return VisibleTextEntry(
      text: text,
      kind: kind,
      enabled: data.flagsCollection.isEnabled != Tristate.isFalse,
      rect: rect,
      view: view,
      label: isTextField ? label : null,
      hint: isTextField ? data.hint : null,
      value: isTextField ? value : null,
      checked: _checkedState(data, kind),
    );
  }

  String _visibleText(bool isTextField, String label, String value) =>
      isTextField && value.isNotEmpty ? value : label;

  VisibleTextKind _visibleTextKind(SemanticsData data, bool isTextField) {
    if (isTextField) return VisibleTextKind.textField;
    if (data.flagsCollection.isToggled != Tristate.none) {
      return VisibleTextKind.toggle;
    }
    if (data.flagsCollection.isChecked != CheckedState.none) {
      return VisibleTextKind.checkbox;
    }
    if (data.hasAction(SemanticsAction.tap)) return VisibleTextKind.button;
    return VisibleTextKind.text;
  }

  bool? _checkedState(SemanticsData data, VisibleTextKind kind) =>
      switch (kind) {
        VisibleTextKind.toggle =>
          data.flagsCollection.isToggled == Tristate.isTrue,
        VisibleTextKind.checkbox => switch (data.flagsCollection.isChecked) {
          CheckedState.isTrue => true,
          CheckedState.isFalse => false,
          _ => null,
        },
        _ => null,
      };

  bool _hasValidViewport(Rect view, double devicePixelRatio) =>
      !view.isEmpty &&
      view.isFinite &&
      devicePixelRatio.isFinite &&
      devicePixelRatio > 0;

  SemanticsNode? _findRoot(Rect view, double devicePixelRatio) {
    SemanticsNode? bestRoot;
    var bestIntersection = 0.0;
    for (final renderView in RendererBinding.instance.renderViews) {
      final root = renderView.owner?.semanticsOwner?.rootSemanticsNode;
      if (root == null) continue;

      final transform = root.transform == null
          ? Matrix4.identity()
          : Matrix4.copy(root.transform!);
      final physicalRect = MatrixUtils.transformRect(transform, root.rect);
      final rootRect = Rect.fromLTRB(
        physicalRect.left / devicePixelRatio,
        physicalRect.top / devicePixelRatio,
        physicalRect.right / devicePixelRatio,
        physicalRect.bottom / devicePixelRatio,
      );
      final intersection = rootRect.intersect(view);
      final area = intersection.width * intersection.height;
      if (area > bestIntersection) {
        bestRoot = root;
        bestIntersection = area;
      }
    }
    return bestRoot;
  }

  List<VisibleTextEntry> _readingOrder(List<VisibleTextEntry> entries) {
    entries.sort((left, right) => left.rect.top.compareTo(right.rect.top));
    final rows = <List<VisibleTextEntry>>[];
    for (final entry in entries) {
      List<VisibleTextEntry>? row;
      for (final candidate in rows) {
        if (_sharesRow(candidate.first, entry)) {
          row = candidate;
          break;
        }
      }
      if (row == null) {
        rows.add([entry]);
      } else {
        row.add(entry);
      }
    }

    rows.sort(
      (left, right) => left.first.rect.top.compareTo(right.first.rect.top),
    );
    for (final row in rows) {
      _sortLeftToRight(row);
    }
    return rows.expand((row) => row).toList();
  }

  bool _sharesRow(VisibleTextEntry left, VisibleTextEntry right) {
    final tolerance = left.rect.height < right.rect.height
        ? left.rect.height
        : right.rect.height;
    return (left.rect.center.dy - right.rect.center.dy).abs() <= tolerance / 2;
  }

  void _sortLeftToRight(List<VisibleTextEntry> row) {
    row.sort((left, right) => left.rect.left.compareTo(right.rect.left));
  }
}
