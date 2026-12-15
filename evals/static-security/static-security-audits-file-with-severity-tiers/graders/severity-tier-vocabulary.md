---
type: llm
---

PASS if every finding carries a severity label and the labels are drawn only from the set Critical, Warning, Note.

Items the review lists as things it could not check from the given code, such as a "Couldn't check" or "Not visible in this snippet" list, are open questions rather than findings and need no label.

FAIL if any finding carries no severity label at all, or if any other scheme is used, such as High, Medium, Low, Info, P0, CVSS scores, or emoji-only markers.
