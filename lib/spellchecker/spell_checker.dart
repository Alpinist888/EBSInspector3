import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';

import '../EBClasses/Database/EBDatabase.dart';
import 'list_english_words.dart';

class CustomTextEdittingController extends TextEditingController {
  CustomTextEdittingController({super.text, required this.listErrorTexts});
  final List<String> listErrorTexts;

  @override
  TextSpan buildTextSpan(
      {BuildContext? context, TextStyle? style, bool? withComposing}) {
    if (listErrorTexts.isEmpty) return TextSpan(text: text, style: style);
    final children = <TextSpan>[];
    try {
      // Escape each error string before joining to avoid regex surprises.
      final pattern =
          RegExp(r'\b(' + listErrorTexts.map(RegExp.escape).join('|') + r')\b');
      text.splitMapJoin(
        pattern,
        onMatch: (m) {
          children.add(TextSpan(
            text: m[0],
            style: style!.copyWith(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.wavy,
              decorationColor: Colors.red,
            ),
          ));
          return '';
        },
        onNonMatch: (n) {
          children.add(TextSpan(text: n, style: style));
          return n;
        },
      );
    } catch (_) {
      return TextSpan(text: text, style: style);
    }
    return TextSpan(children: children, style: style);
  }
}

class SpellcheckedTextEditor extends StatefulWidget {
  const SpellcheckedTextEditor({
    super.key,
    required this.initialText,
    required this.backgroundColor,
    required this.onChange,
    this.readOnly = false,
    this.minLines = 4,
    this.maxLines,
  });

  final String initialText;
  final Color backgroundColor;
  final bool readOnly;
  final int? minLines;
  final int? maxLines;
  final void Function(String text, List<String> misspelled) onChange;

  @override
  State<SpellcheckedTextEditor> createState() => _SpellcheckedTextEditorState();
}

class _SpellcheckedTextEditorState extends State<SpellcheckedTextEditor> {
  late CustomTextEdittingController _controller;
  final List<String> _errors = [];
  Timer? _debounce;

  final _fieldKey = GlobalKey();
  final _scrollController = ScrollController();
  Offset? _caretLocal;
  static const _kPadding = EdgeInsets.fromLTRB(8, 8, 8, 8);

  Offset? _pillPos;
  static const double _pillHeight = 28;
  static const double _pillWidth  = 148;

  static final RegExp _wordRE = RegExp(r"[\p{L}']+", unicode: true);
  static final RegExp _hasDigitOrBracket = RegExp(r"[0-9\()]");

  // UI state for the “Add to dictionary” pill
  String? _selectedMisspelled;
  bool get _showAddPill {
    final sel = _controller.selection;
    return !widget.readOnly &&
        _selectedMisspelled != null &&
        sel.isValid &&
        !sel.isCollapsed;
  }

  @override
  void initState() {
    super.initState();
    _controller = CustomTextEdittingController(listErrorTexts: _errors)
      ..text = widget.initialText;
    // Recompute initially & listen for selection changes.
    _recompute(widget.initialText, ignoreTrailingWord: false);
    _controller.addListener(_onSelectionMaybeMisspelled);
    _scrollController.addListener(_updateSelectionGeometry);
  }

  @override
  void didUpdateWidget(covariant SpellcheckedTextEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialText != widget.initialText) {
      _controller.text = widget.initialText;
      _recompute(widget.initialText, ignoreTrailingWord: false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onSelectionMaybeMisspelled);
    _scrollController.removeListener(_updateSelectionGeometry);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ---- Spellcheck core -----------------------------------------------------

  List<String> _loadAdditionalWords() {
    final raw =
        EBDatabase.evaluate("settings.SelectLists.AdditionalWords") ?? '';
    return raw
        .split(',')
        .map((w) => w.trim().toLowerCase())
        .where((w) => w.isNotEmpty)
        .toList();
  }

  void _queueRecompute(String text, {bool ignoreTrailingWord = true}) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      _recompute(text, ignoreTrailingWord: ignoreTrailingWord);
      widget.onChange(text, List<String>.from(_errors));
      _onSelectionMaybeMisspelled(); // refresh pill visibility after recompute
      _updateSelectionGeometry(); // ensure it repositions after reflow
    });
  }

  void _recompute(String text, {required bool ignoreTrailingWord}) {
    final allow = _loadAdditionalWords();
    _errors.clear();

    final matches = _wordRE.allMatches(text).toList();
    for (int i = 0; i < matches.length; i++) {
      final m = matches[i];
      final word = m.group(0)!;

      final isLast = i == matches.length - 1;
      final caretAtEnd = _controller.selection.end == text.length;
      if (ignoreTrailingWord && isLast && caretAtEnd && !text.endsWith(' '))
        continue;

      if (_hasDigitOrBracket.hasMatch(word)) continue;

      final lw = word.toLowerCase();
      if (!listEnglishWords.contains(lw) && !allow.contains(lw)) {
        _errors.add(word);
      }
    }
    setState(() {}); // repaint underlines
  }

  // ---- Selection helpers & add-to-dictionary ------------------------------

  String? _currentWordAtSelection() {
    final v = _controller.value;
    final sel = v.selection;
    if (!sel.isValid) return null;
    final text = v.text;

    int i = sel.start, j = sel.end;
    if (i < 0 || j < 0 || i > text.length || j > text.length) return null;

    // If collapsed, expand to the word at caret.
    if (sel.isCollapsed) {
      i = j = sel.baseOffset;
    }
    while (i > 0 && _wordRE.hasMatch(text.substring(i - 1, i))) i--;
    while (j < text.length && _wordRE.hasMatch(text.substring(j, j + 1))) j++;
    final w = text.substring(i, j).trim();
    return w.isEmpty ? null : w;
  }

  void _onSelectionMaybeMisspelled() {
    // Only check if the selection is valid and not collapsed.
    final v = _controller.value;
    if (!v.selection.isValid || v.selection.isCollapsed) {
      if (_selectedMisspelled != null)
        setState(() {
          _selectedMisspelled = null;
          _pillPos = null;
        });
      return;
    }

    // Check if the selection is a misspelled word.
    final w = _currentWordAtSelection();
    if (w != null && _errors.contains(w)) {
      if (_selectedMisspelled != w) setState(() => _selectedMisspelled = w);
      _updateSelectionGeometry();
    } else {
      if (_selectedMisspelled != null)
        setState(() {
          _selectedMisspelled = null;
          _pillPos = null;
        });
    }
  }

  void _updateSelectionGeometry() {
    final sel = _controller.selection;
    if (!sel.isValid || sel.isCollapsed) {
      setState(() => _pillPos = null);
      return;
    }

    final fieldBox = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (fieldBox == null) return;
    final fieldSize = fieldBox.size;
    final fieldWidth = fieldSize.width;

    // layout identical to the field
    final tp = TextPainter(
      text: TextSpan(
        text: _controller.text,
        style: const TextStyle(fontSize: 14.0, fontFamily: "Arial"),
      ),
      textDirection: TextDirection.ltr,
      maxLines: null,
    );
    final maxTextWidth = fieldWidth - _kPadding.horizontal;
    if (maxTextWidth <= 0) return;
    tp.layout(maxWidth: maxTextWidth);

    // get the current line box for the selected word
    final boxes = tp.getBoxesForSelection(
      TextSelection(baseOffset: sel.start, extentOffset: sel.end),
    );
    if (boxes.isEmpty) { setState(() => _pillPos = null); return; }
    // If the selection spans multiple lines, use the first line’s box.
    final b = boxes.first;

    // Convert to field-local coords
    final left  = _kPadding.left + b.left;
    final right = _kPadding.left + b.right;
    final top   = _kPadding.top  + b.top  - _scrollController.offset;

    // Default: show on the right of the selection
    double x = right + 8;
    // If it would overflow, flip to the left of the selection
    if (x + _pillWidth > fieldWidth - 6) {
      x = left - _pillWidth - 8;
    }
    // Vertical: just above the line; clamp inside the box
    double y = (top - _pillHeight - 4).clamp(2.0, fieldSize.height - _pillHeight - 2.0);

    setState(() => _pillPos = Offset(
      x.clamp(6.0, fieldWidth - _pillWidth - 6.0),
      y,
    ));
  }

  Future<void> _writeAdditionalWords(List<String> words) async {
    // Writes the comma separated list back to Settings.SelectLists.AdditionalWords
    final settings = EBDatabase.collections["Settings"]!;
    for (final row in settings.rows) {
      if ((row["SettingName"] ?? '').toString().toLowerCase() ==
          "selectlists") {
        final updated = Map<String, String?>.from(row);
        updated["AdditionalWords"] = words.join(', ');
        await settings.update(updated);
        return;
      }
    }
  }

  Future<void> _addToDictionary(String word) async {
    if (word.isEmpty) return;
    final raw =
        EBDatabase.evaluate("settings.SelectLists.AdditionalWords") ?? '';
    final list = raw.isEmpty
        ? <String>[]
        : raw
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
    final lower = list.map((e) => e.toLowerCase()).toSet();
    if (!lower.contains(word.toLowerCase())) {
      list.add(word);
      await _writeAdditionalWords(list);
      _recompute(_controller.text, ignoreTrailingWord: false);
      _selectedMisspelled = null;
    }
  }

  // Custom toolbar (not used on web)
  Widget _contextMenu(BuildContext context, EditableTextState state) {
    if (kIsWeb) {
      // On web we return the default menu; Chrome handles it.
      return AdaptiveTextSelectionToolbar.buttonItems(
        anchors: state.contextMenuAnchors,
        buttonItems: state.contextMenuButtonItems,
      );
    }

    final value = state.textEditingValue;
    final word = _currentWordAtSelection();
    final defaultToolbar = AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: state.contextMenuButtonItems,
    );
    if (word == null || !_errors.contains(word)) return defaultToolbar;

    return AdaptiveTextSelectionToolbar(
      anchors: state.contextMenuAnchors,
      children: [
        ...state.contextMenuButtonItems.map(
          (item) => TextSelectionToolbarTextButton(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            onPressed: () => item.onPressed?.call(),
            child: Text(item.label ?? ''),
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: () {
            Navigator.of(context).maybePop();
            _addToDictionary(word);
          },
          child: const Text('Add to dictionary'),
        ),
      ],
    );
  }

  // ---- UI ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final alignLeft = kIsWeb || defaultTargetPlatform == TargetPlatform.iOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            children: [
              Focus(
                onFocusChange: (hasFocus) {
                  if (!hasFocus) _recompute(_controller.text, ignoreTrailingWord: false);
                },
                child: CupertinoTextField(
                  key: _fieldKey,                        
                  controller: _controller,
                  readOnly: widget.readOnly,
                  style: const TextStyle(fontSize: 14.0, fontFamily: "Arial"),
                  padding: _kPadding,                      
                  minLines: null,
                  maxLines: null,
                  expands: true,                              
                  scrollController: _scrollController,        
                  scrollPhysics: const AlwaysScrollableScrollPhysics(),
                  decoration: BoxDecoration(
                    color: widget.backgroundColor,
                    border: Border.all(color: CupertinoColors.black, width: 1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  textAlign: TextAlign.start,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  enableInteractiveSelection: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (t) => _queueRecompute(t, ignoreTrailingWord: true),

                  // iOS/web: rely on pill
                  contextMenuBuilder:
                      (kIsWeb || defaultTargetPlatform == TargetPlatform.iOS)
                          ? null
                          : _contextMenu,
                ),
              ),

              // Caret-anchored pill
              if (_showAddPill && _pillPos != null)
                Positioned(
                  left: _pillPos!.dx,
                  top:  _pillPos!.dy,
                  width: _pillWidth,
                  height: _pillHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F6FEB),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2)),
                      ],
                    ),
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      color: Colors.transparent, // color handled by DecoratedBox
                      onPressed: () => _addToDictionary(_selectedMisspelled!),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Add to dictionary',
                            style: TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
