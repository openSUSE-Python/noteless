import 'package:flutter/material.dart';

class NotelessSyntaxHighlighter {
  Color? accentColor;

  NotelessSyntaxHighlighter({this.accentColor});

  void init(Color accentColor) {
    this.accentColor = accentColor;
  }

  TextEditingValue? onEnterPress(TextEditingValue oldValue) {
    final oldStart = oldValue.selection.start;
    if (oldStart <= 0) return null;

    final beforeCursor = oldValue.text.substring(0, oldStart - 1);
    var beforeLine = beforeCursor.split('\n').last;
    final leadingSpaces = beforeLine.length - beforeLine.trimLeft().length;
    beforeLine = beforeLine.trimLeft();

    if (!beforeLine.startsWith('- ') && !beforeLine.startsWith('* ')) {
      return null;
    }

    if (beforeLine.length <= 2) {
      final text = leadingSpaces == 0
          ? '${beforeCursor.substring(0, oldStart - 3)}\n\n${oldValue.text.substring(oldStart + 1)}'
          : '${beforeCursor.substring(0, oldStart - 1)}\n${oldValue.text.substring(oldStart + 1)}';
      return oldValue.copyWith(
        text: text,
        composing: TextRange.empty,
        selection: TextSelection.collapsed(offset: oldStart - 1),
      );
    }

    final bullet = '${' ' * leadingSpaces}${beforeLine.substring(0, 2)}';
    final text =
        '${oldValue.text.substring(0, oldStart)}$bullet${oldValue.text.substring(oldStart)}';
    return oldValue.copyWith(
      text: text,
      composing: TextRange.empty,
      selection: TextSelection.collapsed(offset: oldStart + bullet.length),
    );
  }
}
