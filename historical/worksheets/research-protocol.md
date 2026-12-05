# Per-bug research and exercise protocol

Apply separately to every pre-2020 bug ID. Start with the two numerical tasks in its worksheet; complete the first before moving to the second. No answer key or implementation solution is supplied. The input numbers are explicitly synthetic unless identified as a source fact. A diagram is an exercise model, not a measured hardware trace. Source files and patch anchors can reveal the actual fix: read the exercise first.

## Evidence procedure

1. Extract every consequential phrase from the actual report: affected OS/driver/hardware, trigger, observed state, failure, status, date. Convert each phrase into a measurable assertion, an alternative cause, and an edge case. Record original text location, not search snippet.
2. Traverse backward: failing test or report -> patch -> parent source -> caller and callee -> original assumption/introducing change. Traverse forward: review replies -> revisions -> merged commit -> stable backport -> regression test -> later reversal. Search older terminology and archives deliberately; use the date of the work, not a migrated page's timestamp.
3. Read PDF methodology, implementation, results, figures and appendices; record printed page and PDF index, and inspect page images when necessary. Follow citations, datasets, code and tests. Inspect issue comments and mailing-list replies, not only titles. A repository name, search result, or abstract is a discovery lead only.
4. For each claim keep: claim | URL | date | exact file/line/page/message | primary/secondary | what it proves | conflicting evidence | confidence | next action. Use DIRECT, SUPPORTED, DERIVED, DISPUTED or UNVERIFIED. Distinguish original report, maintainer summary, source diff, executable reproducer, and measured reproduction. Separate observation from cause.
5. Search specifically for reverts, failed experiments, counterexamples, negative results, error paths, alternate hardware, branch/version differences and corrections. If source A conflicts with B, compare assumptions, versions and definitions; preserve unresolved conflicts. Do not convert a successful patch review or CI notification into a reproduction.
6. Prefer original kernel sources, upstream/stable commits, mailing lists, public bug tracker records, Microsoft KBs, vendor release notes, academic technical reports. Use historical archives, small/regional university sites and primary sources without prestige filtering. News/blogs are not primary evidence.
7. Audit the evidence chain: no claimed ten-hop trail without ten meaningful inspected resources; duplicate copies do not count. Stop only when further relevant independent evidence is diminishing; if time or access prevents completion, mark the chain pending. No exhaustive-search claim.
8. Windows: preserve exact public trigger and status; obtain matching dump, symbols, module build and applicable KB. Do not fabricate proprietary call stacks or infer root cause from a blamed module or shared stop code. Distinguish WDDM, application, display, video, audio and vendor issue categories.
9. For each worksheet: middle first, then exit and entry; draw vertical arrays/queues and horizontal structs as needed, mark pointer-data relationships; write one arithmetic/state task per line; track all states. Use direct CALCULATE/FILL/TRACE commands; avoid memorization, generic questions and solutions. Give the reason for each operation and explicit comparison criterion; increase difficulty only after checking the first response. Include two independent calculations, boundary cases, a transfer exercise distinct from GPUs, and failure predictions last.
10. For a real validation run, use an isolated recoverable test target and matching hardware/OS/driver. Record before/after versions, configuration, input, trace/dump, counts, elapsed time and controls. Never use destructive testing on a daily-use system. This index has no executed hardware reproductions.

## Evidence completion ledger

- L01–L03: patch bodies and diffs re-opened; actual hardware reproduction and full review/commit lineage not complete.
- L10: additional July recursive-lock discussion and November patch body/review/CI excerpts inspected; full thread, bug reports and regression history still pending.
- L04–L09 and L11–L15: maintainer pull body re-opened; individual patches and tests remain pending.
- W01–W03: prior documented Microsoft support body/file-table inspection recorded in original catalog; pages re-opened, no dumps or private diffs obtained.
- W04–W17: AMD original release-note resolved/known issue body re-opened; no per-issue internal report, dump or source diff obtained.

Do not mark pending tasks complete merely because the worksheet exists.

Navigation: [Linux worksheets](linux-worksheets.md) · [Windows worksheets](windows-worksheets.md) · [Original Linux evidence](../linux-gpu-bugs.md) · [Original Windows evidence](../windows-gpu-bugs.md).
