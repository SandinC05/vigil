# Third-party notices

Vigil includes portions of code adapted from the following open-source projects.

## DynamicNotchKit

**Source:** https://github.com/MrKai77/DynamicNotchKit
**License:** MIT
**Copyright:** © 2025 Kai Azim

The visual design of Vigil's notch overlay — including the `NotchShape`
geometry, the mask-based pill rendering, the open/close spring choices,
the child transitions (`.blur + .scale + .opacity`), and the corner
radius / padding / gutter values — is adapted from DynamicNotchKit. The
upstream files referenced:

- `Sources/DynamicNotchKit/Views/NotchShape.swift`
- `Sources/DynamicNotchKit/Views/NotchView.swift`
- `Sources/DynamicNotchKit/Views/NotchContentView.swift`
- `Sources/DynamicNotchKit/DynamicNotch/DynamicNotch.swift`
- `Sources/DynamicNotchKit/Utility/DynamicNotchPanel.swift`
- `Sources/DynamicNotchKit/Utility/NSScreen+Extensions.swift`
- `Sources/DynamicNotchKit/Utility/BlurModifier.swift`

```
MIT License

Copyright (c) 2025 Kai Azim

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## NotchDrop

**Source:** https://github.com/Lakr233/NotchDrop
**License:** MIT (consult upstream for full text)

The three-state hover state machine (`closed / popping / opened`) used
in `NotchHoverController` is inspired by NotchDrop's `NotchViewModel.Status`.
