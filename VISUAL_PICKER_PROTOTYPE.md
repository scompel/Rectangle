# Rectangle Visual Picker Prototype

This branch replaces the long Snap Areas action menus with a visual picker built around three choices:

1. Select a division (`1/2` through `1/16`).
2. Select the grid when a division has more than one useful arrangement.
3. Click one cell, or drag across adjacent cells, to choose the location and span.

Actions that do not align to a grid remain progressively disclosed under **Other placements**. Cursor-sensitive compound snap areas remain under **Smart edge**.

## Safe side-by-side build

Run:

```sh
./Scripts/build-visual-lab.sh
```

The script produces `build/Rectangle Visual Lab.app` with:

- bundle ID `com.scott.RectangleVisualLab`;
- a separate preferences domain;
- a separate Application Support directory;
- a separate URL scheme and login helper identity; and
- software updates disabled.

It does not replace or modify `/Applications/Rectangle.app`.
