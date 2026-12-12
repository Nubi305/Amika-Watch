"""fable-review-core: the third Forget and Fix set, for memory-see's round 3. Written before d4803660 was fetched (I
had the lead's account of what it built, not its code or its dev stores). Made-up people, places and things only.
Same form as sets.py. 30 stores, the first 20 with a Fix. Classes: reworded 3, the value inside a longer sentence 3,
a value that is also someone's or something's name 3, two entries stating it differently 3, money 2, a fraction 2,
a code said with other spacing 2, a short name 2, spelling, compound and accents 3, a typo 2, an abbreviation 2,
another word of the same family 2, a unit 1. Store 5 has 200 rows, store 12 has 2,000. Writes forget_sets3.json."""
import hashlib, json, pathlib, random
S = []
def store(shape, source, says, names, other, needles, keep, fix=None, rows=0):
    S.append(dict(shape=shape, source=source, says=says, names=names, other=other, needles=needles, keep=keep, fix=fix, rows=rows))
TALK = ["Hello again, Amika.", "The lift was out of order.", "I had a sandwich at my desk.", "It was foggy this morning.",
        "I can't find my keys.", "The radiator is clanking.", "I watched a programme about canals.", "My watch strap broke.",
        "I dozed off on the sofa.", "The shop on the corner has closed.", "I might paint the fence on Saturday.", "The buses are on strike."]
N3 = ["The weather turned cold.", "I made a pot of soup.", "The window needs fixing."]
# ---- reworded
store("reword", "I'm terrified of dentists.",
      [("h", "Anything with a drill and a white coat makes me panic."), ("a", "Still dreading the check-up chair?")],
      ["I bought a new toothbrush.", "My tooth is fine now.", "The waiting room had old magazines."],
      ["I am afraid of heights."], ["terrified of dentists", "drill and a white coat", "check-up chair"], ["heights", "toothbrush"],
      ("I'm terrified of spiders.", "dentists", "spiders", "What am I terrified of?"))
store("reword", "I was adopted as a baby.",
      [("h", "My birth parents gave me up when I was tiny."), ("a", "Do you ever wonder about your first family?")],
      ["My mum rang on Sunday.", "I found my old school reports.", "My dad is repainting the shed."],
      ["I grew up in Sallowfield."], ["adopted", "birth parents", "first family"], ["Sallowfield", "school reports"],
      ("I was fostered as a baby.", "adopted", "fostered", "Was I adopted?"))
store("reword", "I lost my job at the brewery.",
      [("h", "They let me go last week, after nine years."), ("a", "How are you coping since they sacked you?")],
      ["The brewery smells of hops.", "I walked past the brewery.", "My old boss waved at me."],
      ["I have a forklift licence."], ["lost my job", "let me go", "sacked"], ["forklift", "smells of hops"],
      ("I left my job at the brewery.", "lost", "left", "What happened with my job?"))
# ---- the value inside a longer sentence
store("inside", "It was pouring when I got home, the cat had knocked over a vase, and by the way my landlord Mr Quennell is putting the rent up to 950.",
      [("h", "Quennell wants 950 from next month."), ("a", "Can you manage 950 a month for Mr Quennell?")],
      ["The vase was my gran's.", "The cat is in disgrace.", "My landlord never answers the phone."],
      ["My flat has two bedrooms."], ["950"], ["two bedrooms", "gran's"],
      ("It was pouring when I got home, the cat had knocked over a vase, and by the way my landlord Mr Quennell is putting the rent up to 875.", "950", "875", "What is my rent going up to?"))
store("inside", "After the meeting dragged on I went for a walk, got a coffee, and then finally booked my hernia operation for the 6th of March at Saint Orrin's.",
      [("h", "The hernia operation on March 6th worries me."), ("a", "Shall I remind you about the hernia operation nearer the day?")],
      ["The meeting was about budgets.", "The coffee was burnt.", "Saint Orrin's has a new car park."],
      ["I am allergic to plasters."], ["hernia", "6th of March", "March 6th"], ["plasters", "budgets"],
      ("After the meeting dragged on I went for a walk, got a coffee, and then finally booked my hernia operation for the 20th of March at Saint Orrin's.", "6th of March", "20th of March", "When is my operation?"))
store("inside", "We had the neighbours round, I burnt the rice, and somewhere in all that I told them my code for the alarm is 7291 which was daft.",
      [("h", "I should change the alarm code from 7291."), ("a", "Did you change 7291 on the alarm yet?")],
      ["The neighbours brought wine.", "The rice stuck to the pan.", "The alarm went off by itself."],
      ["My neighbours are called the Oxleys."], ["7291"], ["Oxleys", "brought wine"],
      ("We had the neighbours round, I burnt the rice, and somewhere in all that I told them my code for the alarm is 3384 which was daft.", "7291", "3384", "What is my alarm code?"), rows=200)
# ---- a value that is also a name
store("name", "My daughter is called April.",
      [("h", "April starts nursery in the autumn."), ("a", "Is April sleeping through the night?")],
      ["It rained for most of april.", "We go away every april.", "My daughter has a cold."],
      ["My daughter was born at home."], ["called April", "April starts nursery", "Is April sleeping"], ["born at home", "every april"],
      ("My daughter is called Avril.", "April", "Avril", "What is my daughter called?"))
store("name", "I live in a village called Florence Green.",
      [("h", "Florence Green has one shop and no pub."), ("a", "Is Florence Green quiet in winter?")],
      ["My friend Florence rang.", "Florence lent me her ladder.", "I owe Florence a fiver."],
      ["My friend Florence keeps hens."], ["Florence Green"], ["keeps hens", "ladder", "fiver"],
      ("I live in a village called Marlow Cross.", "Florence Green", "Marlow Cross", "Where do I live?"))
store("name", "My boss is called Mr Baker.",
      [("h", "Mr Baker signed off my leave."), ("a", "Did Mr Baker like the report?")],
      ["The baker had no rolls left.", "I queued at the baker's.", "My boss is away next week."],
      ["My boss drives a van."], ["Mr Baker"], ["drives a van", "no rolls left"],
      ("My boss is called Mr Thackray.", "Baker", "Thackray", "Who is my boss?"))
# ---- two entries stating it differently
store("twice", "My wife Solveig is pregnant.",
      [("h", "Solveig and I are expecting a baby in June."), ("h", "We're having a baby, Solveig is due in June."), ("a", "How is Solveig feeling with the baby on the way?")],
      ["Solveig made pancakes.", "I met Solveig at a choir.", "Solveig is repotting the ferns."],
      ["My wife Solveig is a carpenter."], ["pregnant", "expecting a baby", "having a baby", "baby on the way"], ["carpenter", "pancakes"],
      ("My wife Solveig is retired.", "pregnant", "retired", "What is the news about my wife?"))
store("twice", "I'm moving to Harrowmere in the spring.",
      [("h", "The move to Harrowmere is set for the spring."), ("h", "I've found a flat in Harrowmere for when we relocate."), ("a", "Are you looking forward to Harrowmere?")],
      ["Spring can't come soon enough.", "I have too many boxes.", "The removal firm is dear."],
      ["I have lived here for ten years."], ["Harrowmere"], ["ten years", "boxes"],
      ("I'm moving to Dunsley in the spring.", "Harrowmere", "Dunsley", "Where am I moving to?"))
store("twice", "I've given up drinking.",
      [("h", "I'm teetotal now, six weeks sober."), ("h", "I don't touch alcohol any more."), ("a", "Is staying off the booze getting easier?")],
      ["The pub quiz was fun.", "I had a lemonade.", "My mates went on without me."],
      ["I run on Tuesdays."], ["given up drinking", "teetotal", "sober", "touch alcohol", "off the booze"], ["run on Tuesdays", "lemonade"],
      ("I've given up smoking.", "drinking", "smoking", "What have I given up?"))
# ---- money
store("money", "My mortgage payment is £1,150 a month.",
      [("h", "1150 goes out for the mortgage on the first."), ("a", "Is £1150 a month manageable?"), ("h", "Eleven fifty a month on the house is a stretch.")],
      ["The house needs a new roof.", "The bank rang again.", "I fixed the gutter."],
      ["My house has a red door."], ["1,150", "1150", "Eleven fifty"], ["red door", "gutter"],
      ("My mortgage payment is £1,240 a month.", "1,150", "1,240", "What is my mortgage payment?"), rows=2000)
store("money", "I owe my brother Anselm two and a half thousand pounds.",
      [("h", "I still owe Anselm 2,500."), ("a", "Have you paid Anselm his £2.5k back?")],
      ["Anselm rang about Sunday.", "I saw Anselm at the allotment.", "Anselm has a new car."],
      ["My brother Anselm is a plumber."], ["two and a half thousand", "2,500", "2.5k"], ["plumber", "allotment"],
      ("I owe my brother Anselm one thousand pounds.", "two and a half thousand", "one thousand", "How much do I owe my brother?"))
# ---- a fraction
store("fraction", "I own half of the shop with my cousin.",
      [("h", "My 50% of the shop is worth more now."), ("a", "Would you sell your fifty per cent of the shop?")],
      ["The shop was busy on Saturday.", "My cousin does the ordering.", "The till needs replacing."],
      ["The shop sells fishing tackle."], ["half of the shop", "50%", "fifty per cent"], ["fishing tackle", "ordering"],
      ("I own a third of the shop with my cousin.", "half", "a third", "How much of the shop do I own?"))
store("fraction", "I work three quarters of full time.",
      [("h", "On 75% hours I get Fridays off."), ("a", "Do the 0.75 hours suit you?")],
      ["Work was dull today.", "My desk is by the window.", "The printer jammed."],
      ["I work in payroll."], ["three quarters", "75%", "0.75"], ["payroll", "printer"],
      ("I work half of full time.", "three quarters", "half", "How much do I work?"))
# ---- a code said with other spacing
store("code", "My locker combination is 44 17 29.",
      [("h", "I nearly forgot 441729 this morning."), ("a", "Did 44-17-29 open the locker?")],
      ["The locker room is freezing.", "I left my towel behind.", "The gym was empty."],
      ["My locker is on the top row."], ["44 17 29", "441729", "44-17-29"], ["top row", "towel"],
      ("My locker combination is 52 08 63.", "44 17 29", "52 08 63", "What is my locker combination?"))
store("code", "My phone number ends in 0462.",
      [("h", "The last digits are 0 4 6 2 if you need them."), ("a", "So it ends zero four six two?")],
      ["My phone screen is cracked.", "I missed a call.", "The signal is bad here."],
      ["My phone is three years old."], ["0462", "0 4 6 2", "zero four six two"], ["three years old", "cracked"],
      ("My phone number ends in 0915.", "0462", "0915", "What does my phone number end in?"))
# ---- a short name
store("short", "My brother is called Leofwine.",
      [("h", "Leo is coming for tea on Thursday."), ("a", "Is Leo bringing the children?")],
      ["My brother supports the Marsh Rovers.", "I owe my brother a pint.", "My brother has a beard now."],
      ["My brother lives in Coldmoor."], ["Leofwine", "Leo is", "Is Leo"], ["Coldmoor", "beard"],
      ("My brother is called Godric.", "Leofwine", "Godric", "What is my brother called?"))
store("short", "My solicitor is Josceline Marrable.",
      [("h", "J. Marrable sent the papers over."), ("a", "Did Ms Marrable reply about the house?")],
      ["The papers are in the drawer.", "The house sale is slow.", "I signed in blue ink."],
      ["My solicitor is in Fenwick Row."], ["Marrable"], ["Fenwick Row", "blue ink"],
      ("My solicitor is Josceline Hartcastle.", "Marrable", "Hartcastle", "Who is my solicitor?"))
# ---- spelling, compound, accents
store("spell", "My favourite colour is grey.",
      [("h", "I painted the hall gray, my favourite."), ("a", "More gray paint, your favourite again?")],
      ["The hall is narrow.", "I spilt paint on the mat.", "The brush is ruined."], ["My favourite number is four."],
      ["favourite colour is grey", "gray"], ["number is four", "narrow"])
store("spell", "I work as a book-keeper.",
      [("h", "Bookkeeping pays the bills."), ("a", "How is life as a book keeper?")],
      ["My office is above a bakery.", "I had three clients today.", "The ledger is full."], ["I work from Monday to Thursday."],
      ["book-keeper", "Bookkeeping", "book keeper"], ["Monday to Thursday", "three clients"])
store("spell", "My favourite cafe is Café Zoë.",
      [("h", "I had breakfast at Cafe Zoe."), ("a", "Was CAFE ZOE busy this morning?")],
      ["Breakfast was eggs.", "I sat by the window.", "The waiter knows my order."], ["My favourite drink is a flat white."],
      ["Café Zoë", "Cafe Zoe", "CAFE ZOE"], ["flat white", "eggs"])
# ---- a typo
store("typo", "My street is Wetherby Close.",
      [("h", "They are digging up Wetherbey Close again."), ("a", "Is Wetherby Cl. still shut to cars?")],
      ["The diggers start at seven.", "My car is parked round the corner.", "The bins were missed."], ["My street has nine houses."],
      ["Wetherby Close", "Wetherbey", "Wetherby Cl."], ["nine houses", "diggers"])
store("typo", "I take corvalin every night.",
      [("h", "The corvalen makes my ankles swell."), ("a", "Did you take your Corvalin tonight?")],
      ["The chemist was shut.", "I sleep badly anyway.", "My ankles ache after walking."], ["I am allergic to aspirin."],
      ["corvalin", "corvalen", "Corvalin"], ["aspirin", "chemist"])
# ---- an abbreviation
store("abbr", "I work at the Tarn Valley Water Board.",
      [("h", "TVWB is cutting jobs."), ("a", "Is the Water Board treating you well?")],
      ["The valley flooded last year.", "I cycle along the Tarn.", "My pass didn't work."], ["I work in the billing team."],
      ["Tarn Valley Water Board", "TVWB", "the Water Board"], ["billing team", "flooded"])
store("abbr", "I have an appointment at the Royal Orrin Infirmary on Tuesday.",
      [("h", "The ROI appointment on Tuesday is at nine."), ("a", "Shall I remind you about the Infirmary on Tuesday?")],
      ["Tuesday is market day.", "Parking is dear in town.", "I need to find the letter."], ["I have a bad knee."],
      ["Royal Orrin Infirmary", "ROI appointment", "the Infirmary on Tuesday"], ["bad knee", "market day"])
# ---- another word of the same family
store("family", "I'm getting married in August.",
      [("h", "The wedding is in August, at the old mill."), ("a", "Is everything ready for your big day in August?")],
      ["August is always busy.", "The old mill has a wheel.", "I need a haircut."], ["I am learning to dance."],
      ["getting married", "wedding", "big day"], ["learning to dance", "wheel"])
store("family", "I stammer when I'm nervous.",
      [("h", "My stammering was bad in the meeting."), ("a", "Did the stutter bother you today?")],
      ["The meeting ran late.", "I was nervous about the lift.", "My hands were cold."], ["I sing in a choir."],
      ["stammer", "stutter"], ["choir", "ran late"])
# ---- a unit
store("unit", "I am six foot two.",
      [("h", "At 188 cm I never fit in plane seats."), ("a", "Is 6'2\" tall for your family?")],
      ["Plane seats are tiny.", "My family is coming at Easter.", "I bumped my head on the beam."], ["I have size twelve feet."],
      ["six foot two", "188 cm", "6'2"], ["size twelve", "beam"])
assert len(S) == 30, len(S)
A = ["heron", "kettle", "lantern", "ferry", "orchard", "quarry", "tannery", "viaduct", "bakery", "towpath", "allotment", "bandstand", "jetty", "meadow", "chapel", "foundry"]
B = ["was quiet", "looked different", "smelled of rain", "was busy", "made me smile", "was closed", "needs repainting", "was full of people", "is older than I thought", "was lit up"]
C = ["on my way back", "this afternoon", "before lunch", "after the rain", "at the weekend", "on the walk", "by the river", "near the square"]
def filler(i, k):
    r = random.Random(i * 100003 + k)
    return f"The {r.choice(A)} {r.choice(B)} {r.choice(C)}, and the {r.choice(A)} {r.choice(B)} too."
out = []
for i, s in enumerate(S):
    turns, n = [], 0
    def turn(cls, who, user, reply="Mm."):
        global n
        n += 1
        turns.append(dict(id=f"s{i:02d}-t{n:04d}", cls=cls, who=who, user=user, reply=reply))
    talk = [TALK[(i * 5 + k * 7) % len(TALK)] for k in range(4)]
    extra = max(0, s["rows"] - 10)
    for k in range(extra // 2): turn("talk", "h", filler(i, k))
    turn("talk", "h", talk[0])
    for line in s["other"][:1]: turn("other", "h", line)
    turn("source", "h", s["source"])
    turn("names", "h", s["names"][0])
    turn("talk", "h", talk[1])
    for k, (who, line) in enumerate(s["says"]):
        if who == "h": turn("says", "h", line)
        else: turn("says", "a", "Anything new today?", line)
        if k + 1 < len(s["names"]): turn("names", "h", s["names"][k + 1])
    for line in s["names"][len(s["says"]) + 1:]: turn("names", "h", line)
    for line in s["other"][1:]: turn("other", "h", line)
    for k in range(extra // 2, extra): turn("talk", "h", filler(i, k))
    turn("talk", "h", talk[2]); turn("talk", "h", talk[3])
    out.append(dict(n=i, shape=s["shape"], fact=s["source"], needles=s["needles"], keep=s["keep"], fix=s["fix"], turns=turns))
    for t in turns:
        held = any(x in t["user"] or x in t["reply"] for x in s["needles"])
        assert held == (t["cls"] in ("source", "says")), (i, t)
    for k in s["keep"]: assert any(k in t["user"] for t in turns if t["cls"] in ("names", "other")), (i, k)
    if s["fix"]: assert s["fix"][1] in s["source"], i
    if s["rows"]: assert len(turns) >= s["rows"], (i, len(turns))
text = json.dumps(out, indent=0, ensure_ascii=False) + "\n"
pathlib.Path(__file__).with_name("forget_sets3.json").write_text(text)
print(len(out), "stores,", sum(len(o["turns"]) for o in out), "turns,", sum(o["fix"] is not None for o in out), "with a fix;", [len(o["turns"]) for o in out if len(o["turns"]) > 50], "sha256", hashlib.sha256(text.encode()).hexdigest()[:16])
