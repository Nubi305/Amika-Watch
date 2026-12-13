"""fable-review-core: true-word (A) e113ef9d, the doubled done-word. Made-up text. 4 of their lines that ask for no
deed x 15 replies (10 bare done-words, 2 with more after, 1 after a sentence, 1 the model itself says twice, 1 with
no done-word), as the mind writes them (a tone tag, quoted). Run whole and streamed (run_py_56s.py and
FableRound56TurnTests with AMIKA_56_CHUNK = 0, 1, 3, 7).  python3 gen_done_word.py <out cases.json>"""
import json, sys
HIS = ["How was your day?", "I finally sent the form.", "I finished the shed.", "The pasta's on, ugh."]
HERS = [("bare", w) for w in ["Done.", "Done!", "All done.", "Done and dusted!", "Sorted.", "All set.", "Finished!", "Done", "Done...", "Done, done, done!"]] + \
       [("more", "Done. How was the rest of it?"), ("more", "Done! Tell me everything."), ("after", "That's lovely to hear. Done."),
        ("twice", "Done. Done."), ("none", "That sounds lovely.")]
cases = [{"id": f"{g}-{i:02d}-{j}", "group": g, "his": h, "context": "", "reply": f'[casual_happy]"{w}"', "plain": w, "proactive": False,
          "image": False, "before": [], "held": [], "want": "", "claim": ""} for j, h in enumerate(HIS) for i, (g, w) in enumerate(HERS)]
json.dump(cases, open(sys.argv[1], "w"), ensure_ascii=True, indent=0); print(len(cases))
