# A license for this repository: the options (draft, the person decides)

This is a draft for the person who owns this repository. Nothing here is legal advice, and nothing is chosen. Adding
a `LICENSE` file is the person's decision. Each option below says what it would mean for a **public** repository
whose iPhone app downloads a model that has its own terms.

## Where things stand (read 2026-12-06)

- The repository is public, and GitHub reports no license for it (`gh api repos/<owner>/<repo>`: `license: null`).
  There is no `LICENSE` file.
- `THIRD_PARTY_NOTICES.md` lists what ships inside the apps, each under its own license, read at its source:
  - llama.cpp: MIT.
  - FluidAudio: Apache-2.0.
  - Kokoro 82M Core ML: Apache-2.0.
  - Silero VAD: MIT.
  - bge-small-en-v1.5: MIT.
  - uLipSync: MIT.
  - These licenses stay in force whichever option is chosen. The app has to keep carrying their notices either way.
- **Her mind's model is not in this repository or the .ipa.** The app downloads it at run time (a Gemma GGUF; see
  `THIRD_PARTY_NOTICES.md`). Its model card says `license: gemma` and links the Gemma Terms of Use and Prohibited
  Use Policy. **Those terms were not read** (ai.google.dev is refused from here), so this draft says nothing about
  what they allow or require.

## What having no license means (choosealicense.com, "No License", read at its source)

- "When you make a creative work (which includes code), the work is under exclusive copyright by default. Unless you
  include a license that specifies otherwise, nobody else can copy, distribute, or modify your work..."
- "if you publish your source code in a public repository on GitHub, you have accepted the Terms of Service, by which
  you allow others to view and fork your repository."
- For users: "If you find software that doesn't have a license, that generally means you have no permission from the
  creators of the software to use, modify, or share the software."

So today, a stranger may view and fork the code on GitHub, and that is all the page describes.

## The options

The summaries are from choosealicense.com's own license files (`_licenses/*.txt` in github/choosealicense.com, read
at the source). The point about the model comes after the table.

| Option | What others may do | What they must do | Limits it states |
|---|---|---|---|
| **No license** (today) | View and fork on GitHub (GitHub's Terms, above). Nothing else is granted. | n/a | n/a |
| **MIT** | Commercial use, modification, distribution, private use. "Licensed works, modifications, and larger works may be distributed under different terms and without source code." | Keep the copyright and license notice. | No liability, no warranty. |
| **Apache-2.0** | The same as MIT, plus "an express grant of patent rights" from contributors. | Keep the copyright and license notice, and state changes. Section 4(d) of the license: if the work includes a NOTICE file, carry it. | No trademark use, no liability, no warranty. |
| **MPL-2.0** | Commercial use, modification, distribution, patent use, private use. | Changed files stay open under MPL-2.0. "A larger work using the licensed work may be distributed under different terms and without source code for files added in the larger work." | No liability, no trademark use, no warranty. |
| **GPL-3.0** | Commercial use, modification, distribution, patent use, private use. | Share the complete source of the work and changes, "which include larger works using a licensed work, under the same license." | No liability, no warranty. |
| **AGPL-3.0** | The same as GPL-3.0. | The same as GPL-3.0, and "When a modified version is used to provide a service over a network, the complete source code of the modified version must be made available." | No liability, no warranty. |

## What each means for the model with its own terms

- The repository's license covers what the repository's authors wrote: the apps' code, the Bridge, the scripts and
  the docs. It cannot grant rights in a model the authors did not make. That is my reading of how licensing works,
  not a statement from a page: **not verified**.
- Whatever is chosen, anyone who runs the app downloads the model under the model's own terms. Those terms were not
  read here.
- Under the GPL family (GPL-3.0, AGPL-3.0), the "larger works" rule could raise a question: does an app that downloads
  and runs a separately licensed model count as a larger work? This draft does not answer it: **not verified**. The
  same goes for whether GPL code can be shipped through the App Store or TestFlight: Apple's terms and the FSF's
  statements were not read here.
- Under MIT or Apache-2.0, the question of how the license and the model fit together does not come up in the
  summaries above. They let others use the code under other terms. The model's terms still apply to the model.

## Things to decide with the license

1. **The copyright line:** `Copyright (c) <YEAR> <COPYRIGHT HOLDER>`. The holder's name is the person's to write.
   This draft leaves it as a placeholder, and no name goes into the repository from here.
2. **Whether the docs and the made-up test data share the code's license, or get a separate one.**
3. **Contributions:** choosealicense.com suggests a contributor agreement only for a project with **no** license that
   takes contributions. With a license, inbound=outbound (contributions under the same license) is common practice.
   That is general knowledge, **not verified** here.

## Not read

- The Gemma Terms of Use and the Gemma Prohibited Use Policy (ai.google.dev refused from here).
- Apple's terms on open-source licenses in apps (the App Store Review Guidelines and the developer agreement).
- The FSF's statements on GPL and app stores.
