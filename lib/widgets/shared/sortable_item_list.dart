import 'package:material_ui/material_ui.dart';

import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/list_extensions.dart';
import 'package:fladder/util/localization_helper.dart';

class SortableItemList<T> extends StatefulWidget {
  final T? selected;
  final List<T> items;
  final List<T>? included;
  final Function(T item) itemBuilder;
  final Function(List<T> items)? onReorder;
  final Function(List<T> items)? onIncludeChange;
  final double? maxHeight;
  const SortableItemList({
    this.selected,
    required this.items,
    this.included,
    required this.itemBuilder,
    this.onReorder,
    this.onIncludeChange,
    this.maxHeight,
    super.key,
  });

  @override
  State<SortableItemList<T>> createState() => _SortableItemListState<T>();
}

class _SortableItemListState<T> extends State<SortableItemList<T>> {
  // One node per item and direction, so focus can stay on the pressed arrow once its item has moved.
  final Map<(T, int), FocusNode> _moveFocus = {};

  FocusNode _moveFocusNode(T item, int by) =>
      _moveFocus.putIfAbsent((item, by), () => FocusNode(debugLabel: 'move $item $by'));

  void _move(int index, int by) {
    final items = widget.items;
    final item = items[index];
    final to = index + by;
    widget.onReorder?.call(
      List<T>.from(items)
        ..[index] = items[to]
        ..[to] = item,
    );
    // At an end the pressed arrow turns disabled: focus the other one instead.
    final atEnd = by < 0 ? to == 0 : to == items.length - 1;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _moveFocusNode(item, atEnd ? -by : by).requestFocus();
      }
    });
  }

  @override
  void dispose() {
    for (final node in _moveFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final included = widget.included;
    final onReorder = widget.onReorder;
    final bigDragHandles = AdaptiveLayout.inputDeviceOf(context) == InputDevice.pointer;
    final isDpad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    final list = ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      onReorderItem: (oldIndex, newIndex) {
        onReorder?.call(items.reordered(oldIndex, newIndex));
      },
      buildDefaultDragHandles: false,
      itemBuilder: (context, index) {
        final item = items[index];
        return ReorderableDragStartListener(
          key: ValueKey(item),
          index: index,
          enabled: onReorder != null && bigDragHandles,
          child: MouseRegion(
            cursor: bigDragHandles ? SystemMouseCursors.grab : SystemMouseCursors.basic,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (included != null)
                    Checkbox(
                      value: included.contains(item),
                      onChanged: (value) {
                        final updatedIncluded = List<T>.from(included);
                        if (value == true) {
                          updatedIncluded.add(item);
                        } else {
                          updatedIncluded.remove(item);
                        }
                        widget.onIncludeChange?.call(updatedIncluded);
                      },
                    ),
                  Expanded(child: widget.itemBuilder(item)),
                  if (items.length > 1 && onReorder != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          focusNode: _moveFocusNode(item, -1),
                          tooltip: context.localized.moveUp,
                          icon: const Icon(IconsaxPlusBold.arrow_up_1),
                          onPressed: index > 0 ? () => _move(index, -1) : null,
                        ),
                        IconButton(
                          focusNode: _moveFocusNode(item, 1),
                          tooltip: context.localized.moveDown,
                          icon: const Icon(IconsaxPlusBold.arrow_down),
                          onPressed: index < items.length - 1 ? () => _move(index, 1) : null,
                        ),
                        if (!isDpad)
                          ReorderableDragStartListener(
                            index: index,
                            enabled: !bigDragHandles,
                            child: const Icon(IconsaxPlusBold.settings),
                          ),
                        const SizedBox(width: 16),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (widget.maxHeight != null) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight ?? 150),
        child: SingleChildScrollView(child: list),
      );
    }
    return list;
  }
}
