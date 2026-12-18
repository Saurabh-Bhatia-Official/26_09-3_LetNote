# LetNote Data Export and Import

## Goals
Users should be able to retrieve their notes and avoid vendor lock-in. Export must preserve hierarchy and supported content types as far as the target format allows.

## Formats in scope
- Markdown: module 34 specifies import/export and copy-as-Markdown.
- PDF: module 33 specifies individual page export; module 48 specifies bulk PDF/JSON export for Pro.
- JSON: Pro bulk/workspace export is listed in the checklist.

## Export requirements
- Include page titles, content, hierarchy, tags, and relevant metadata.
- Clearly identify unsupported block types or lossy conversions.
- Use safe filenames and avoid overwriting files without confirmation.
- Generate output atomically and verify it can be opened before showing success.
- Provide progress and useful error messages for large exports.

## Import requirements
- Validate file type and size.
- Preview or confirm destructive/duplicate behavior.
- Preserve existing data unless user explicitly chooses replacement.
- Report skipped or unsupported content.
