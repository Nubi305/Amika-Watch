---
title: General
type: findings
---
# General

## F-general-01 A ViewThatFits in AmikaPhone/Views/PhoneViews.swift (the status chips) left its unchosen copy in…
A ViewThatFits in AmikaPhone/Views/PhoneViews.swift (the status chips) left its unchosen copy in the accessibility tree. Run 47437996197's section bisect showed that copy holds the element-less 'Text clipped' at accessibilityXXXL: 2 issues with the chips shown, 0 with only the chips hidden. The same cause was seen earlier as the Digest chip clip in run 47040633621. Not measured on a device; CI bisect only.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L1854 tool","01e77706:L1863 tool","01e77706:L1866 tool","01e77706:L1869 agent","01e77706:L2057 agent"],"by":["claude-code"]} -->
