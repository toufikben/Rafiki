# Documentation

| Document | What it covers |
|---|---|
| [ROADMAP.md](ROADMAP.md) | What the app is, what is verified, what is open, how it is measured |
| [STATUS.md](STATUS.md) | The one-number ledger: what is done, what is open, with evidence |
| [AI_PLAN.md](AI_PLAN.md) | The message pipeline, the model catalog, and why the pet uses which brain |
| [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md) | What changed and why, newest first |
| [TEST_PLAN.md](TEST_PLAN.md) | Executable device checklist for an independent tester |
| [RELEASE_BUILD.md](RELEASE_BUILD.md) | Signing, keystore, CI secrets, store build |
| [DEBUG_APK_INSPECTION.md](DEBUG_APK_INSPECTION.md) | Inspecting a debug build |
| [archive/](archive/ARCHIVED.md) | Superseded documents, kept for history |

## Where to start

- **New to the codebase:** read ROADMAP.md, then the architecture section of
  README.md.
- **Unsure what is actually finished:** STATUS.md. It is the only document that
  is allowed to state a percentage.
- **Testing a build:** TEST_PLAN.md, section 13 for the priority order.
- **Shipping:** RELEASE_BUILD.md.
- **Wondering why something is the way it is:** DEVELOPMENT_LOG.md.

## A note on the archive

The documents in `archive/` describe a 3D scene pipeline that was retired, and
they mark batches complete that later regressed. They are kept because the
history is real, but they are not a description of the current code. Every
archived document carries a header saying so. ROADMAP.md and STATUS.md are.

## Writing rules

Two rules exist because both were broken once, and both cost real work:

1. **Never verify Arabic from terminal output.** PowerShell renders the console
   through a codepage and will show intact Arabic as garbage, and damaged Arabic
   as plausible nonsense. Read the bytes:

   ```powershell
   [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes("path\to\file"))
   ```

   Count Arabic runes to confirm a block survived:

   ```powershell
   ($t.ToCharArray() | Where-Object { $_ -ge [char]0x0600 -and $_ -le [char]0x06FF }).Count
   ```

2. **Never state a progress number without a ledger behind it.** If a document
   says "29 of 52", `STATUS.md` must contain those 29 items by name.
