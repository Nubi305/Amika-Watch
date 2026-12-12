# Phantom-text request

A push that changes this file starts `.github/workflows/phantom-text.yml` on its branch (talk-flow). One try on the
macOS runner, as the lead ruled; the result goes into docs/LAB.md either way.

Request 1: the first try (silence, hum, fan, babble; both engines): the tool did not compile (run 47730393727), nothing measured.
Request 2: the same try with the tool fixed: run 47730570740, not measured (speech recognition never allowed on the
runner, SpeechTranscriber not available, `say` failed for babble). The check moved to docs/LAB.md 19.
