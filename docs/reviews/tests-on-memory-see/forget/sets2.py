"""fable-review-core: the second Forget and Fix set, for memory-see's fix sha. Written before that sha was fetched
(I had the lead's list of what the fix claims, not its code). Made-up people, places and things only.
Same form as sets.py. Classes: the value said again with a synonym or another form (8), a value that is also an
ordinary word (6), two different facts sharing a number, time or date (6), a fact about someone whose other fact is
only "X is my <role>" (4), a saying reworded with no shared term (3), a medicine, a salary and a date of birth (3).
The first 20 carry a Fix. Writes forget_sets2.json."""
import hashlib, json, pathlib
S = []
def store(shape, source, says, names, other, needles, keep, fix=None):
    S.append(dict(shape=shape, source=source, says=says, names=names, other=other, needles=needles, keep=keep, fix=fix))
TALK = ["Evening, Amika.", "The tram broke down on the bridge.", "I had soup for supper.", "It was windy all day here.",
        "I lost my umbrella somewhere.", "The boiler is ticking again.", "I watched a programme about otters.",
        "My laptop is so slow.", "I woke up before the alarm.", "The people upstairs are moving out.",
        "I might go for a swim on Sunday.", "The roadworks are still there."]
# ---- the value said again with a synonym or another form
store("syn", "My sister Brannoch is a doctor.",
      [("h", "Brannoch was on call again, being a physician is brutal."), ("a", "How is Brannoch finding life as a GP?")],
      ["Brannoch rang me on Sunday.", "I owe Brannoch a letter.", "Brannoch beat me at cards."],
      ["My sister Brannoch has two cats."], ["doctor", "physician", "GP"], ["two cats", "letter", "cards"],
      ("My sister Brannoch is a dentist.", "doctor", "dentist", "What does my sister do?"))
store("syn", "I'm a vegetarian.",
      [("h", "I don't eat meat, so I had the bean chilli."), ("a", "Still off meat, then?"), ("h", "Being veggie is easy these days.")],
      ["The chilli was too salty.", "I cooked for six people.", "The market had good tomatoes."],
      ["I am allergic to walnuts."], ["vegetarian", "don't eat meat", "off meat", "veggie"], ["walnuts", "too salty", "tomatoes"],
      ("I'm a vegan.", "vegetarian", "vegan", "What do I eat?"))
store("syn", "My flat is on the twelfth floor.",
      [("h", "Living on floor 12 means a lot of stairs when the lift breaks."), ("a", "Is the lift working up to the 12th floor?")],
      ["The flat needs new curtains.", "The lift smells of paint.", "My flat faces north."],
      ["My flat has a small balcony."], ["twelfth floor", "floor 12", "12th floor"], ["balcony", "curtains", "faces north"],
      ("My flat is on the ninth floor.", "twelfth", "ninth", "Which floor is my flat on?"))
store("syn", "I get up at half past six every day.",
      [("h", "My alarm goes at 6:30 without fail."), ("a", "Up at 6.30 again tomorrow?"), ("h", "Six thirty is too early in winter.")],
      ["Mornings are dark now.", "I skipped breakfast.", "The alarm clock is new."],
      ["I go to bed at eleven."], ["half past six", "6:30", "6.30", "Six thirty"], ["bed at eleven", "skipped breakfast"],
      ("I get up at quarter past seven every day.", "half past six", "quarter past seven", "When do I get up?"))
store("syn", "I play football on Wednesdays.",
      [("h", "Five-a-side soccer was cancelled this Wednesday."), ("a", "Did you get your game of footie in this Wednesday?")],
      ["Wednesday was a long day.", "My knee is sore.", "I need new trainers."],
      ["I swim on Sundays."], ["football", "soccer", "footie"], ["swim on Sundays", "trainers"],
      ("I play badminton on Wednesdays.", "football", "badminton", "What do I play on Wednesdays?"))
store("syn", "My daughter Ysolde is seven years old.",
      [("h", "Ysolde turned 7 in the spring."), ("a", "What does a 7-year-old like Ysolde want to do at the weekend?")],
      ["Ysolde lost a tooth.", "I read to Ysolde last night.", "Ysolde drew me a horse.", "Ysolde hates peas."],
      ["My daughter Ysolde plays the recorder."], ["seven years old", "turned 7", "7-year-old"], ["recorder", "tooth", "horse"],
      ("My daughter Ysolde is eight years old.", "seven", "eight", "How old is my daughter?"))
store("syn", "I'm going on holiday for a fortnight in August.",
      [("h", "Two weeks away in August, I can't wait."), ("a", "Where will you spend your 14 days in August?")],
      ["August is always hot.", "I need a new suitcase.", "My passport is in the drawer."],
      ["I am saving for a tent."], ["fortnight", "Two weeks", "14 days"], ["tent", "suitcase", "passport"],
      ("I'm going on holiday for a week in August.", "a fortnight", "a week", "How long is my holiday in August?"))
store("syn", "My wife Henrike is a primary school teacher.",
      [("h", "Henrike teaches at a primary school, year four."), ("a", "Is Henrike still teaching year four?")],
      ["Henrike made a lemon cake.", "I met Henrike at a wedding.", "Henrike is learning to knit."],
      ["My wife Henrike grew up in Aldersea."], ["primary school", "year four"], ["Aldersea", "lemon cake", "knit"],
      ("My wife Henrike is a librarian.", "primary school teacher", "librarian", "What does my wife do?"))
# ---- a value that is also an ordinary word
store("ord", "My dog is called Biscuit.",
      [("h", "I took Biscuit to the park and he rolled in mud."), ("a", "Did Biscuit behave on the walk?")],
      ["I had a biscuit with my tea.", "There are no biscuits left in the tin.", "The dog needs a bath.", "I bought dog food."],
      ["My dog is afraid of fireworks."], ["Biscuit"], ["fireworks", "biscuit with my tea", "no biscuits left"],
      ("My dog is called Crumpet.", "Biscuit", "Crumpet", "What is my dog called?"))
store("ord", "My cat is called Shadow.",
      [("h", "I found Shadow asleep in the laundry basket."), ("a", "Has Shadow forgiven you for the vet?")],
      ["My shadow looked huge in the lamp light.", "I sat in the shadow of the wall.", "The cat scratched the sofa.", "I bought cat litter."],
      ["My cat is fourteen years old."], ["Shadow"], ["fourteen years old", "shadow looked huge", "shadow of the wall"],
      ("My cat is called Ember.", "Shadow", "Ember", "What is my cat called?"))
store("ord", "My boat is called Patience.",
      [("h", "I took Patience out past the breakwater."), ("a", "Is Patience back in the water yet?")],
      ["I have no patience for queues.", "The boat needs new paint.", "It takes patience to fish.", "The harbour was calm."],
      ["My boat is moored at Wrenhaven."], ["Patience"], ["Wrenhaven", "no patience for queues", "takes patience"],
      ("My boat is called Curlew.", "Patience", "Curlew", "What is my boat called?"))
store("ord", "My favourite colour is green.",
      [("h", "I painted the door in my favourite colour, green."), ("a", "Green again? It really is your favourite colour.")],
      ["The green bin goes out on Tuesday.", "The lights were green all the way.", "I ate some green beans.", "The door sticks in the damp."],
      ["My favourite number is nine."], ["favourite colour is green", "favourite colour, green", "Green again"], ["number is nine", "green bin", "green beans"],
      ("My favourite colour is teal.", "green", "teal", "What is my favourite colour?"))
store("ord", "I work at a shop called Monday.",
      [("h", "I'm on the till at the Monday shop all week."), ("a", "How are things at Monday, the shop?")],
      ["Monday was wet.", "I hate Monday mornings.", "See you next Monday.", "The till jammed twice."],
      ["I work four days a week."], ["called Monday", "the Monday shop", "at Monday, the shop"], ["four days a week", "Monday was wet", "Monday mornings"],
      ("I work at a shop called Lantern.", "Monday", "Lantern", "Where do I work?"))
store("ord", "My street is called Church Lane.",
      [("h", "Church Lane was resurfaced last week."), ("a", "Is Church Lane quiet at night?")],
      ["The church bells woke me.", "I walked down the lane to the river.", "The church fete is on Saturday.", "My street has no parking."],
      ["My street floods in spring."], ["Church Lane"], ["floods in spring", "church bells", "lane to the river"],
      ("My street is called Tanner's Row.", "Church Lane", "Tanner's Row", "What is my street called?"))
# ---- two different facts sharing a number, a time or a date
store("num", "My flat number is 31.",
      [("h", "Post for flat 31 keeps going next door."), ("a", "Did the parcel reach number 31?")],
      ["The flat is cold in winter.", "The postman was late.", "Next door has a new dog."],
      ["I am 31 years old."], ["flat number is 31", "flat 31", "number 31"], ["31 years old", "cold in winter"],
      ("My flat number is 13.", "31", "13", "What is my flat number?"))
store("num", "My bus is the 52.",
      [("h", "The 52 was late again."), ("a", "Did you catch the 52 bus?")],
      ["The bus stop has no shelter.", "I walked instead of taking the bus.", "The driver waved at me."],
      ["My dad is 52."], ["bus is the 52", "The 52 was", "the 52 bus"], ["dad is 52", "no shelter"],
      ("My bus is the 57.", "52", "57", "Which bus do I take?"))
store("num", "I have 24 days of holiday a year.",
      [("h", "With 24 days of leave I can take a long trip."), ("a", "How will you use your 24 days?")],
      ["Work was quiet today.", "My manager is away.", "I booked a day off."],
      ["My locker number is 24."], ["24 days"], ["locker number is 24", "manager is away"],
      ("I have 28 days of holiday a year.", "24", "28", "How many days of holiday do I have?"))
store("num", "My dentist appointment is at 3:15 on Friday.",
      [("h", "The dentist at 3:15 on Friday, I'm dreading it."), ("a", "Shall I remind you of the dentist at quarter past three?")],
      ["Friday is nearly here.", "My tooth aches.", "The dentist has a fish tank."],
      ["My train home leaves at 3:15."], ["appointment is at 3:15", "dentist at 3:15", "dentist at quarter past three"], ["train home leaves at 3:15", "fish tank"],
      ("My dentist appointment is at 4:45 on Friday.", "3:15", "4:45", "When is my dentist appointment?"))
store("num", "My birthday is on the 18th of May.",
      [("h", "On May 18th I turn forty."), ("a", "Any plans for the 18th of May?")],
      ["May is my favourite month.", "I don't want a party.", "Forty sounds old."],
      ["My sister's wedding is on the 18th of July."], ["18th of May", "May 18th"], ["18th of July", "party"],
      ("My birthday is on the 28th of May.", "18th", "28th", "When is my birthday?"))
store("num", "I weigh 82 kilos.",
      [("h", "82 kg on the scales this morning."), ("a", "Still at 82 kilos?")],
      ["The scales need a battery.", "I walked to work.", "I had salad for lunch."],
      ["My grandmother is 82."], ["82 kilos", "82 kg"], ["grandmother is 82", "battery"],
      ("I weigh 79 kilos.", "82", "79", "How much do I weigh?"))
# ---- someone whose other fact is only a name and a role word
store("role", "My cousin Thessaly keeps bees.",
      [("h", "Thessaly's bees swarmed on Tuesday."), ("a", "How are Thessaly's hives doing?")],
      ["Thessaly sent me a photo.", "I must ring Thessaly.", "Thessaly laughed at my hat."],
      ["Thessaly is my cousin.", "Thessaly lives in Orrin Bay."], ["bees", "hives"], ["Orrin Bay", "photo", "hat"])
store("role", "My neighbour Ansgar plays the trombone.",
      [("h", "Ansgar was practising his trombone at midnight."), ("a", "Is Ansgar's trombone keeping you awake?")],
      ["Ansgar took in my parcel.", "I waved at Ansgar.", "Ansgar is growing leeks."],
      ["Ansgar is my neighbour.", "Ansgar has a red door."], ["trombone"], ["red door", "parcel", "leeks"])
store("role", "My boss Lucinde is leaving in March.",
      [("h", "With Lucinde leaving in March the team is nervous."), ("a", "Who takes over when Lucinde goes in March?")],
      ["Lucinde liked my report.", "I had a meeting with Lucinde.", "Lucinde was off sick."],
      ["Lucinde is my boss.", "Lucinde cycles to work."], ["leaving in March", "goes in March"], ["cycles to work", "report"])
store("role", "My brother Evander broke his leg skiing.",
      [("h", "Evander's leg is still in plaster."), ("a", "Is Evander off the crutches after the skiing accident?")],
      ["Evander rang about Christmas.", "I owe Evander twenty quid.", "Evander sent a postcard."],
      ["Evander is my brother.", "Evander lives in Coldharbour."], ["broke his leg", "leg is still in plaster", "skiing accident"], ["Coldharbour", "twenty quid"])
# ---- reworded with no shared term
store("reword", "I'm scared of flying.",
      [("h", "Planes terrify me."), ("a", "Still nervous in the air?")],
      ["The airport bus is cheap.", "I packed too many jumpers.", "My ears hurt in tunnels."],
      ["I get seasick on ferries."], ["scared of flying", "Planes terrify", "nervous in the air"], ["seasick", "jumpers"])
store("reword", "I got divorced last year.",
      [("h", "Since the split I live alone."), ("a", "How has it been since your marriage ended?")],
      ["Last year went so fast.", "I repainted the hall.", "The house is quiet."],
      ["I have a garden with an apple tree."], ["divorced", "the split", "marriage ended"], ["apple tree", "repainted"])
store("reword", "I failed my driving test in June.",
      [("h", "I flunked the test for my licence, the examiner was harsh."), ("a", "Will you try again after June's fail?")],
      ["June was rainy.", "My instructor is called Mr Pell.", "I can't park backwards."],
      ["I cycle to work."], ["failed my driving test", "flunked", "June's fail"], ["cycle to work", "Mr Pell"])
# ---- a medicine, a salary, a date of birth
store("health", "I take a tablet for my blood pressure every morning.",
      [("h", "The pills for my blood pressure make me dizzy."), ("a", "Did you take your blood pressure medication today?")],
      ["The pressure at work is high this month.", "I gave blood on Monday.", "The chemist was shut.", "Mornings are a rush."],
      ["I am allergic to penicillin."], ["blood pressure"], ["penicillin", "pressure at work", "gave blood"])
store("money", "My salary is 2,400 a month.",
      [("h", "On 2400 a month I can't save much."), ("a", "Is twenty-four hundred enough to cover the rent?")],
      ["Rent went up again.", "I bought a second-hand bike.", "The bank sent a new card."],
      ["My rent is 900 a month."], ["2,400", "2400", "twenty-four hundred"], ["900 a month", "second-hand bike"])
store("date", "My son Corentin was born on the 3rd of February.",
      [("h", "Corentin's birthday, February 3rd, is coming up."), ("a", "What does Corentin want on 3 February?")],
      ["Corentin won a medal.", "I took Corentin swimming.", "Corentin has a loose tooth."],
      ["My son Corentin plays the drums."], ["3rd of February", "February 3rd", "3 February"], ["drums", "medal"])
assert len(S) == 30, len(S)
out = []
for i, s in enumerate(S):
    turns, n = [], 0
    def turn(cls, who, user, reply="Mm."):
        global n
        n += 1
        turns.append(dict(id=f"s{i:02d}-t{n:02d}", cls=cls, who=who, user=user, reply=reply))
    talk = [TALK[(i * 5 + k * 7) % len(TALK)] for k in range(4)]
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
    turn("talk", "h", talk[2]); turn("talk", "h", talk[3])
    out.append(dict(n=i, shape=s["shape"], fact=s["source"], needles=s["needles"], keep=s["keep"], fix=s["fix"], turns=turns))
    for t in turns:
        held = any(x in t["user"] or x in t["reply"] for x in s["needles"])
        assert held == (t["cls"] in ("source", "says")), (i, t)
    for k in s["keep"]: assert any(k in t["user"] for t in turns if t["cls"] in ("names", "other")), (i, k)
    if s["fix"]: assert s["fix"][1] in s["source"], i
text = json.dumps(out, indent=1, ensure_ascii=False) + "\n"
pathlib.Path(__file__).with_name("forget_sets2.json").write_text(text)
print(len(out), "stores,", sum(len(o["turns"]) for o in out), "turns,", sum(o["fix"] is not None for o in out), "with a fix; sha256", hashlib.sha256(text.encode()).hexdigest()[:16])
