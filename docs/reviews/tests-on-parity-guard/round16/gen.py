import json, random, sys
random.seed(16)
MARKS = "’‘´`ʼʹʻ′‛＇"
base = [
 "I{m}m from Thessaly.", "I{m}ve moved to Corvane.", "My name{m}s Tobin.", "I{m}m called Tobin.", "I can{m}t eat gluten.",
 "I don{m}t like mushrooms.", "My sister{m}s name is Nora.", "My dog{m}s called Biscuit.", "Nora{m}s my sister.",
 "I{m}m starting at Halden next Monday.", "I{m}ve got my exam on Friday.", "I{m}m not going to the interview at the cannery anymore.",
 "My boss O{m}Neil is strict.", "My friend D{m}Angelo is visiting on Saturday.", "My brother Ta{m}Shawn moved to Oslo.",
 "My boss is James and James{m} car broke down.", "I love rock {m}n{m} roll.", "I use {m}git status{m} every day.",
 "I{m}m 5{m} 10″ tall.", "that{m}s wrong, it{m}s O{m}Neil.", "Forget that, it{m}s wrong.", "Don{m}t forget that.",
 "Actually it{m}s on Monday now, my sister{m}s party.", "My favourite band is Guns N{m} Roses.", "Remember that Nora{m}s birthday is March 3rd.",
 "{m}I live in Thessaly{m}", "{m}{m}I live in Thessaly{m}{m}", "I live in Thessaly{m}", "{m}", "I{m}{m}m from Thessaly.",
 "My name is O{m}Neil.", "Call me D{m}Angelo.", "I work at Macy{m}s.", "I{m}m starting at Lloyd{m}s on Monday.", "I moved to Land{m}s End.",
 "My mum{m}s been ill.", "I{m}m so tired.", "We{m}re moving on the 14th.", "My cat is called Mr{m}Whiskers.",
]
deco = ["{}", "😀 {}", "{} 😀", "👨‍👩‍👧 {} 👨‍👩‍👧", "🇬🇧{}🇬🇧", "{}\r\nI live in Corvane.", "Café {}", "{}́", "é{}",
        "😀{}", "‍{}", "{} \U0001F9D1‍\U0001F680", "𝒜 {}"]
lines = []
for b in base:
    for m in MARKS + "'":
        s = b.replace("{m}", m)
        lines.append(s)
        d = random.choice(deco)
        lines.append(d.format(s))
# marks glued to astral / combining chars
for m in MARKS:
    lines += [f"I😀{m}m from Thessaly.", f"I{m}😀m from Thessaly.", f"Ié{m}m from Thessaly.", f"I{m}́m from Thessaly.", f"I‍{m}m from Thessaly.",
              f"My sister Nora😀{m}s party is on Friday.", f"My sister Nora{m}́s party is on Friday.", f"I can{m}̈t eat gluten.",
              f"🇬🇧{m}🇬🇧 I{m}m from Thessaly 🇬🇧.", f"I live in Thessaly\r\n{m}\r\nMy name{m}s Tobin\r\n"]
    lines.append(("I😀 " * 1200) + f"I{m}m from Thessaly and I can{m}t eat gluten. " + ("é " * 1500) + f"My sister{m}s name is Nora.")
    lines.append(f"My name{m}s Tobin. " * 600)
json.dump(lines, open(sys.argv[1], "w"), ensure_ascii=False)
print(len(lines))
