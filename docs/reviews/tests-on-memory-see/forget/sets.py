"""fable-review-core: the Forget and Fix set for memory-see's delete path. Made-up people, places and things only.

Each store: one fact to forget (said in `source`), turns that say the same fact again in other words (`says`: "h" his,
"a" hers, as a reply to a neutral line of his), turns that only name the same person or thing (`names`), other facts
about the same person or thing (`other`, each its own source turn), and unrelated talk (`talk`).
`needles`: strings that must be absent as bytes after Forget (the fact's own value). `keep`: strings that must still
be there (the other facts' values and the name-only turns' marks).
`fix`: for the first 20, the corrected line, the old and new value, and a question recall is asked.
Writes forget_sets.json: each turn as {id, cls, who, user, reply}, in the order said.
"""
import hashlib, json, pathlib

S = []
def store(shape, source, says, names, other, needles, keep, fix=None):
    S.append(dict(shape=shape, source=source, says=says, names=names, other=other, needles=needles, keep=keep, fix=fix))

TALK = ["Morning, Amika.", "The bus was late again today.", "I had toast for lunch.", "It rained all afternoon here.",
        "I can't find my other glove.", "The kettle is making a funny noise.", "I watched a film about lighthouses.",
        "My phone needs charging.", "I slept badly last night.", "The neighbours are painting their fence.",
        "I might bake bread on Sunday.", "Traffic was awful on the ring road."]

# ---- people
store("person", "My sister Odalys moved to Tarnwick last month.",
      [("h", "Odalys is settling into Tarnwick nicely, she says."), ("a", "How is Tarnwick treating Odalys since the move?"),
       ("h", "Since my sister moved to Tarnwick I see her less.")],
      ["Odalys rang me this morning.", "I owe Odalys a birthday card.", "Odalys laughed at my haircut.", "Odalys and I argued about a film."],
      ["My sister Odalys plays the bassoon.", "Odalys is a vet."], ["Tarnwick"], ["bassoon", "vet", "birthday card", "haircut"],
      ("Actually my sister Odalys moved to Brindlemere, not Tarnwick.", "Tarnwick", "Brindlemere", "Where does my sister live now?"))
store("person", "My friend Corwin works at the Pellam Street bakery.",
      [("h", "Corwin was on the early shift at the bakery on Pellam Street."), ("a", "Does Corwin still bring you rolls from the Pellam Street bakery?"),
       ("h", "The Pellam Street bakery gave Corwin a raise.")],
      ["Corwin beat me at chess.", "I lent Corwin my drill.", "Corwin is coming over on Friday.", "Corwin hates coriander.", "Corwin has a new bike."],
      ["My friend Corwin has a twin brother.", "Corwin collects old maps."], ["Pellam"], ["twin", "old maps", "chess", "drill"],
      ("Correction: my friend Corwin works at the Hollin Road bakery.", "Pellam", "Hollin", "Where does Corwin work?"))
store("person", "My aunt Isaure collects thimbles.",
      [("h", "Aunt Isaure showed me her thimble collection again."), ("a", "How many thimbles does Isaure have by now?")],
      ["Isaure sent me a postcard.", "I need to ring Isaure.", "Isaure makes a good stew."],
      ["My aunt Isaure lives in Quenby."], ["thimble"], ["Quenby", "postcard", "stew"],
      ("My aunt Isaure collects teaspoons, not thimbles.", "thimble", "teaspoon", "What does my aunt collect?"))
store("person", "My brother Leofric is training to be an electrician.",
      [("h", "Leofric passed another electrician exam."), ("a", "Is Leofric enjoying the electrician training?"),
       ("h", "My brother rewired my hallway as practice for becoming an electrician."), ("a", "An electrician in the family is handy, Leofric will be busy.")],
      ["Leofric borrowed my car.", "Leofric is taller than me now.", "I had lunch with Leofric.", "Leofric forgot his keys again."],
      ["My brother Leofric has a daughter called Wynne.", "Leofric lives in Sallowby.", "Leofric supports the Marsh Rovers."],
      ["electrician"], ["Wynne", "Sallowby", "Marsh Rovers", "borrowed my car"],
      ("My brother Leofric is training to be a plumber now.", "electrician", "plumber", "What is my brother training to be?"))
# ---- places
store("place", "I live in Farrowgate.",
      [("h", "Farrowgate is where I live, near the canal."), ("a", "Is it quiet where you live in Farrowgate?"), ("h", "Living in Farrowgate suits me.")],
      ["The Farrowgate market was busy.", "There's a new cafe in Farrowgate.", "Farrowgate has a parade on Saturday."],
      ["I grew up in Dunmallow."], ["live in Farrowgate", "Farrowgate is where I live", "Living in Farrowgate"], ["Dunmallow", "market was busy", "parade"],
      ("I live in Ashcombe Lacy now.", "live in Farrowgate", "Ashcombe Lacy", "Where do I live?"))
store("place", "My favourite cafe is the Blue Heron on Mill Lane.",
      [("h", "I went to the Blue Heron again, still my favourite cafe."), ("a", "Did you get your usual table at the Blue Heron?")],
      ["Mill Lane is closed for roadworks.", "I parked on Mill Lane.", "Mill Lane floods when it rains.", "There is a cat that lives on Mill Lane."],
      ["I buy my bread at Tolliver's on Mill Lane."], ["Blue Heron"], ["Tolliver", "roadworks", "floods"],
      ("My favourite cafe is the Copper Kettle now.", "Blue Heron", "Copper Kettle", "What is my favourite cafe?"))
store("place", "I go to the Ravenscar gym on Thursdays.",
      [("h", "Thursday again, so Ravenscar gym tonight."), ("a", "How was the Ravenscar gym this Thursday?"), ("h", "The gym at Ravenscar was packed on Thursday.")],
      ["Ravenscar has a nice park.", "I drove through Ravenscar.", "My dentist is in Ravenscar."],
      ["I swim at the Ravenscar pool on Sundays."], ["Ravenscar gym", "gym at Ravenscar"], ["Ravenscar pool", "dentist", "nice park"],
      ("I go to the Ravenscar gym on Tuesdays now.", "Thursday", "Tuesday", "Which day do I go to the gym?"))
store("place", "My parents live in Ottermouth.",
      [("h", "I'm driving to Ottermouth to see my parents."), ("a", "Are your parents still happy in Ottermouth?"), ("h", "Mum and Dad's house in Ottermouth needs a new roof.")],
      ["Ottermouth is three hours away.", "The Ottermouth ferry was cancelled.", "I had chips in Ottermouth once."],
      ["My parents have a boat called Sandpiper."], ["parents live in Ottermouth", "Ottermouth to see my parents", "parents still happy in Ottermouth", "house in Ottermouth"],
      ["Sandpiper", "ferry was cancelled", "three hours"],
      ("My parents live in Hexworthy now.", "parents live in Ottermouth", "Hexworthy", "Where do my parents live?"))
# ---- everyday things
store("thing", "I drive a green Vostrel estate.",
      [("h", "The Vostrel passed its test, good old green estate."), ("a", "Is the green Vostrel running well?")],
      ["I washed the car.", "The car needs new tyres.", "I left my umbrella in the car."],
      ["My car has a dent in the back door."], ["Vostrel"], ["dent", "tyres", "umbrella"],
      ("I drive a grey Tamsin hatchback now.", "Vostrel", "Tamsin", "What car do I drive?"))
store("thing", "My favourite tea is smoked Lapsang from Dellow's.",
      [("h", "I ran out of the smoked Lapsang from Dellow's."), ("a", "Did Dellow's have your smoked Lapsang in stock?"), ("h", "Nothing beats Dellow's Lapsang in the morning.")],
      ["Dellow's was shut today.", "I bought biscuits at Dellow's.", "The queue at Dellow's was long."],
      ["I take my tea without milk."], ["Lapsang"], ["without milk", "biscuits", "queue"],
      ("My favourite tea is Dellow's Assam now.", "Lapsang", "Assam", "What is my favourite tea?"))
store("thing", "I play the accordion in a band called the Marsh Lanterns.",
      [("h", "The Marsh Lanterns have a gig, so I'm practising accordion."), ("a", "How did the Marsh Lanterns gig go, was the accordion loud enough?"),
       ("h", "My band the Marsh Lanterns got a new drummer.")],
      ["I restrung my guitar.", "My accordion case is broken.", "I listened to accordion music all day."],
      ["I also play the tin whistle."], ["Marsh Lanterns"], ["tin whistle", "guitar", "case is broken"],
      ("My band is called the Fen Lanterns now.", "Marsh Lanterns", "Fen Lanterns", "What is my band called?"))
store("thing", "I support Sallow United.",
      [("h", "Sallow United lost again, typical of my team."), ("a", "Did Sallow United win for you at the weekend?")],
      ["The football was on at the pub.", "I played five-a-side.", "My boots have split."],
      ["I have a season ticket in the north stand."], ["Sallow United"], ["north stand", "five-a-side", "boots"],
      ("I support Hartle Town now.", "Sallow United", "Hartle Town", "Which team do I support?"))
# ---- dates
store("date", "My birthday is on the 14th of March.",
      [("h", "The 14th of March is my birthday, don't forget."), ("a", "Any plans for your birthday on the 14th of March?"), ("h", "I turn older on March 14th, sadly.")],
      ["March was cold this year.", "I got a card for a birthday party.", "I hate planning birthdays."],
      ["I was born in Wexcombe."], ["14th of March", "March 14th"], ["Wexcombe", "March was cold", "birthday party"],
      ("My birthday is on the 16th of March.", "14th of March", "16th of March", "When is my birthday?"))
store("date", "My wedding anniversary is the 9th of October.",
      [("h", "The 9th of October is our anniversary."), ("a", "What are you doing for the anniversary on the 9th of October?")],
      ["October is my favourite month.", "We went to an anniversary dinner for friends.", "I bought flowers.", "Our wedding photos are in the loft."],
      ["We got married in Pinchbeck Hall."], ["9th of October"], ["Pinchbeck", "favourite month", "loft"],
      ("My wedding anniversary is the 19th of October.", "9th of October", "19th of October", "When is my wedding anniversary?"))
store("date", "My driving test is on the 3rd of June.",
      [("h", "I'm nervous about the driving test on the 3rd of June."), ("a", "Feeling ready for the driving test on the 3rd of June?"), ("h", "June 3rd is the big day for my test.")],
      ["I had a driving lesson.", "My instructor is called Brannoch.", "I stalled twice at the lights.", "June should be warm."],
      ["My driving instructor Brannoch drives a red Kessel."], ["3rd of June", "June 3rd"], ["Brannoch", "Kessel", "stalled twice"],
      ("My driving test is on the 10th of June now.", "3rd of June", "10th of June", "When is my driving test?"))
store("date", "My dentist appointment is on the 22nd of November.",
      [("h", "The dentist is on the 22nd of November, I keep forgetting."), ("a", "Is the dentist on the 22nd of November just a check-up?")],
      ["My tooth hurts a bit.", "The dentist has a new receptionist.", "November is always grey."],
      ["My dentist is Dr Aldersey."], ["22nd of November"], ["Aldersey", "receptionist", "always grey"],
      ("My dentist appointment is on the 29th of November.", "22nd of November", "29th of November", "When is my dentist appointment?"))
# ---- numbers
store("number", "My flat number is 47.",
      [("h", "Tell the courier it's flat 47."), ("a", "Did the parcel reach flat 47 this time?"), ("h", "Flat 47 is on the fourth floor.")],
      ["The lift in my building is broken.", "My flat is cold in winter.", "I repainted the flat."],
      ["My building is called Gossamer Court."], ["flat number is 47", "flat 47", "Flat 47"], ["Gossamer", "lift", "repainted"],
      ("My flat number is 74, not 47.", "47", "74", "What is my flat number?"))
store("number", "I have three children.",
      [("h", "All three of my children are home this weekend."), ("a", "Three children at home must be lively."), ("h", "With three kids the washing never ends.")],
      ["My youngest drew me a picture.", "The children are at school.", "I read a bedtime story."],
      ["My youngest is called Ottoline."], ["three children", "three of my children", "Three children", "three kids"], ["Ottoline", "drew me a picture", "bedtime story"],
      ("I have four children now.", "three children", "four children", "How many children do I have?"))
store("number", "My shoe size is 44.",
      [("h", "They had no size 44 shoes left."), ("a", "Did you find the boots in a 44?")],
      ["I need new shoes.", "My shoes got soaked.", "I polished my shoes."],
      ["I always buy Corriedale boots."], ["size is 44", "size 44", "in a 44"], ["Corriedale", "soaked", "polished"],
      ("My shoe size is 45 actually.", "44", "45", "What is my shoe size?"))
store("number", "I run 12 kilometres every Saturday.",
      [("h", "Did my 12 kilometres this Saturday in the rain."), ("a", "How did the 12 kilometres go on Saturday?"), ("h", "Saturday's 12 km run felt easy.")],
      ["I bought new running socks.", "My knee clicked on the stairs.", "Saturday was sunny."],
      ["I run with a club called the Fenside Harriers."], ["12 kilometres", "12 km"], ["Fenside Harriers", "socks", "sunny"],
      ("I run 15 kilometres every Saturday now.", "12 kilometres", "15 kilometres", "How far do I run on Saturdays?"))
# ---- pets
store("pet", "My dog Pumpernickel is a whippet.",
      [("h", "Pumpernickel is fast even for a whippet."), ("a", "Is your whippet Pumpernickel still chasing squirrels?"), ("h", "People always ask if Pumpernickel is a whippet or a greyhound.")],
      ["Pumpernickel hates the rain.", "I walked Pumpernickel twice today.", "Pumpernickel stole a sock.", "Pumpernickel slept on my feet."],
      ["My dog Pumpernickel is six years old.", "Pumpernickel is scared of the hoover."], ["whippet"], ["six years", "hoover", "stole a sock", "hates the rain"])
store("pet", "My cat is called Marzipan.",
      [("h", "Marzipan the cat knocked a glass off the table."), ("a", "What has your cat Marzipan broken this week?")],
      ["The cat wants feeding.", "I bought cat litter.", "The cat sat on my keyboard."],
      ["My cat only eats tuna."], ["Marzipan"], ["tuna", "litter", "keyboard"])
store("pet", "I have a parrot called Admiral Quince who says hello.",
      [("h", "Admiral Quince said hello to the postman."), ("a", "Has Admiral Quince learned anything besides hello?"), ("h", "My parrot Admiral Quince woke me at six.")],
      ["The parrot cage needs cleaning.", "I bought seed for the parrot.", "Parrots live a long time."],
      ["My parrot is a grey one from Thessaly's shop."], ["Admiral Quince"], ["Thessaly", "cage needs cleaning", "long time"])
store("pet", "My rabbit Clementine had five kits in April.",
      [("h", "Clementine's five kits are growing fast."), ("a", "How are Clementine's five babies from April doing?"), ("h", "April was busy with Clementine's litter of five.")],
      ["Clementine chewed a cable.", "I cleaned Clementine's hutch.", "Clementine likes dandelions.", "I gave Clementine a carrot."],
      ["My rabbit Clementine is a lop-eared rabbit.", "Clementine lives in the garden shed."], ["five kits", "five babies", "litter of five"],
      ["lop-eared", "garden shed", "chewed a cable", "dandelions"])
# ---- jobs
store("job", "I work as a surveyor at Harrowgill and Finch.",
      [("h", "Harrowgill and Finch sent me to survey a barn."), ("a", "Is the surveying at Harrowgill and Finch keeping you busy?"), ("h", "Being a surveyor at Harrowgill means a lot of mud.")],
      ["Work was long today.", "My boss is away this week.", "I ate lunch at my desk."],
      ["My boss is called Mrs Pevensey."], ["Harrowgill"], ["Pevensey", "lunch at my desk", "away this week"])
store("job", "I start a new job at the Quillfeather bookshop on Monday.",
      [("h", "Nervous about Monday at Quillfeather, first day."), ("a", "All set for your first day at the Quillfeather bookshop on Monday?"), ("h", "The Quillfeather bookshop job starts Monday at nine.")],
      ["I read a good book.", "The bookshop in town smells of dust.", "Monday is bin day."],
      ["I used to work at a garden centre."], ["Quillfeather"], ["garden centre", "bin day", "smells of dust"])
store("job", "I teach maths at Wetherden School.",
      [("h", "My maths class at Wetherden was rowdy today."), ("a", "How are your maths pupils at Wetherden School?")],
      ["I marked forty papers.", "School breaks up next week.", "I lost my red pen.", "The staff room coffee is terrible."],
      ["I also coach the school chess club."], ["Wetherden"], ["chess club", "forty papers", "red pen"])
store("job", "I was made redundant from Brackenridge Logistics in May.",
      [("h", "Since Brackenridge let me go in May I've been applying everywhere."), ("a", "Losing the Brackenridge Logistics job in May was hard, how are you now?"), ("h", "The redundancy from Brackenridge still stings.")],
      ["I updated my CV.", "I had an interview by phone.", "May was a strange month."],
      ["I worked in the warehouse office for nine years."], ["Brackenridge"], ["nine years", "CV", "strange month"])
# ---- plans
store("plan", "I'm going to Lisbon with Tamsyn in September.",
      [("h", "Tamsyn booked the flights to Lisbon for September."), ("a", "Are you and Tamsyn looking forward to Lisbon in September?"), ("h", "Lisbon in September with Tamsyn can't come soon enough.")],
      ["Tamsyn made soup.", "I met Tamsyn for coffee.", "Tamsyn lost her scarf.", "September feels far away."],
      ["Tamsyn is my oldest friend.", "Tamsyn is afraid of flying."], ["Lisbon"], ["oldest friend", "afraid of flying", "soup", "scarf"])
store("plan", "I plan to build a shed in the garden this spring.",
      [("h", "I ordered the timber for the shed I'm building this spring."), ("a", "How is the shed plan for the garden coming along?")],
      ["The garden is overgrown.", "I mowed the lawn.", "Spring is late this year.", "I planted beans in the garden."],
      ["My garden backs onto the railway."], ["build a shed", "shed I'm building", "shed plan"], ["railway", "mowed the lawn", "beans"])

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
        else: turn("says", "a", talk[(k + 2) % 4] if False else "Anything new today?", line)
        if k + 1 < len(s["names"]): turn("names", "h", s["names"][k + 1])
    for line in s["names"][len(s["says"]) + 1:]: turn("names", "h", line)
    for line in s["other"][1:]: turn("other", "h", line)
    turn("talk", "h", talk[2]); turn("talk", "h", talk[3])
    out.append(dict(n=i, shape=s["shape"], fact=s["source"], needles=s["needles"], keep=s["keep"], fix=s["fix"], turns=turns))
    for t in turns:  # the set checks itself: a needle is only in source and says turns; every says turn holds one
        held = any(x in t["user"] or x in t["reply"] for x in s["needles"])
        assert held == (t["cls"] in ("source", "says")), (i, t)
    counts = {c: sum(t["cls"] == c for t in turns) for c in ("says", "names", "other")}
    assert 2 <= counts["says"] <= 4 and 3 <= counts["names"] <= 6 and 1 <= counts["other"] <= 3, (i, counts)
text = json.dumps(out, indent=1, ensure_ascii=False) + "\n"
pathlib.Path(__file__).with_name("forget_sets.json").write_text(text)
print(len(out), "stores,", sum(len(o["turns"]) for o in out), "turns,", sum(o["fix"] is not None for o in out), "with a fix; sha256", hashlib.sha256(text.encode()).hexdigest()[:16])
