import json, sys
a = json.load(open(sys.argv[1])); kinds = set(sys.argv[2].split(",")) if len(sys.argv) > 2 else None
for t in a["turns"]:
    if kinds and t["type"] not in kinds: continue
    print(f'\n## {t["date"][8:]} {t["at"]} [{t["type"]}] {t["say"]}')
    if t["type"] == "delete": print("   deleted", t["deleted"], t["counts_after"]); continue
    print(f'   path={t.get("path")} acts={t.get("actions")} fired={t.get("fired")} flag_note={t.get("flag_note")} err={t.get("error")!r}')
    print("   SAID:", t["said"])
    if t.get("recall"): print("   GIVEN:\n      " + t["recall"].replace("\n", "\n      "))
