# Task: character, continued (branch claude/v15-character-c, continues claude/v15-character)

The character session stopped (usage limit) with 4 commits on claude/v15-character (eval kit changes, its
workflow). Read docs/briefs/character.md (the whole task) and what that branch holds; continue from there:
the baseline on gemma3:4b through her real brain on a GitHub runner, the judge's agreement, then raising her.
New facts since the brief (measured on the Intel runner by mac-brain): her persona is 1748 tokens, read once per
start (D-71 keeps the model loaded); each turn reads 3.9 to 10.8 s of new prompt and writes at about 8.7 tokens/s,
so reply length dominates her speed, then the per-turn block (time, Bridge context, recall), then persona length
for the cold start only. Keep per-turn parts after the stable persona (mac-brain's layout).
Checked by: `.github/scripts/check_all.sh`, your workflow's run ids; the held-out set's numbers are the result.
