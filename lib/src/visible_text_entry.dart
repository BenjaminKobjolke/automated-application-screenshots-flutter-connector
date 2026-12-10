import 'package:flutter/rendering.dart';

/// A kind of text exposed by the live app semantics tree.
enum VisibleTextKind {
  /// Ordinary visible text without a tap action.
  text,

  /// Text on a control with a tap action.
  button,

  /// A text field with its current value and available labels.
  textField,

  /// A switch with an on/off state (wire name `switch`, a Dart keyword).
  toggle,

  /// A checkbox or radio button with a checked state.
  checkbox;

  /// The wire spelling for this kind.
  String get wireName => switch (this) {
    text => 'text',
    button => 'button',
    textField => 'text_field',
    toggle => 'switch',
    checkbox => 'checkbox',
  };
}

/// A visible text item and its app-view bounds.
final class VisibleTextEntry {
  /// Creates an entry from a global logical [rect] and app-view [view].
  factory VisibleTextEntry({
    required String text,
    required VisibleTextKind kind,
    required bool enabled,
    required Rect rect,
    required Rect view,
    String? label,
    String? hint,
    String? value,
    bool? checked,
  }) {
    final visibleRect = rect.intersect(view);
    return VisibleTextEntry._(
      text: text,
      kind: kind,
      enabled: enabled,
      rect: visibleRect,
      bounds: <double>[
        (visibleRect.left - view.left) / view.width,
        (visibleRect.top - view.top) / view.height,
        (visibleRect.right - view.left) / view.width,
        (visibleRect.bottom - view.top) / view.height,
      ],
      label: label,
      hint: hint,
      value: value,
      checked: checked,
    );
  }

  const VisibleTextEntry._({
    required this.text,
    required this.kind,
    required this.enabled,
    required this.rect,
    required this.bounds,
    this.label,
    this.hint,
    this.value,
    this.checked,
  });

  /// The text shown by this item.
  final String text;

  /// Whether the item is ordinary text or an interactive control.
  final VisibleTextKind kind;

  /// Whether the control is enabled according to semantics.
  final bool enabled;

  /// The visible bounds in global logical coordinates.
  final Rect rect;

  /// The visible bounds as left, top, right and bottom app-view fractions.
  final List<double> bounds;

  /// The text field label, when [kind] is [VisibleTextKind.textField].
  final String? label;

  /// The text field hint, when [kind] is [VisibleTextKind.textField].
  final String? hint;

  /// The text field value, when [kind] is [VisibleTextKind.textField].
  final String? value;

  /// Whether a switch is on or a checkbox is checked; set only for
  /// [VisibleTextKind.toggle] and [VisibleTextKind.checkbox], and null for a
  /// mixed tristate checkbox.
  final bool? checked;

  /// Encodes this entry in the live text reply shape.
  Map<String, Object> toJson() => {
    'text': text,
    'kind': kind.wireName,
    'enabled': enabled,
    'bounds': bounds,
    if (label != null && label!.isNotEmpty) 'label': label!,
    if (hint != null && hint!.isNotEmpty) 'hint': hint!,
    if (value != null && value!.isNotEmpty) 'value': value!,
    'checked': ?checked,
  };
}
