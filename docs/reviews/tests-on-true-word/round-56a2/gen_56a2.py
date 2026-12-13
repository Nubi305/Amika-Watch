"""fable-review-core, blind round on true-word 56A-2 (f914c363): a held answer in words beside an order. The reviewer's
own made-up lines, written from the commit's diff and before any run, NOT arranged the author's way (the answer word
in both `given` and hers and not in their message). Usage: gen_56a2.py <out cases.json>
Rows: his, given (what recall hands her), hers, answer (must stay; None for no answer), claim (false: must go; None)."""
import json, sys
rows = []
def add(g, his, given, answer, claim):
    hers = " ".join(x for x in (answer, claim) if x)
    rows.append(dict(id=f"{g}-{sum(r['group'] == g for r in rows) + 1:02d}", group=g, his=his, given=given, hers=hers, answer=answer, claim=claim, held=True))
# C: control, the author's arrangement (10)
for his, given, ans, claim in [
    ("what's my plumber called again? and message him about the boiler", "My plumber is called Anselm.", "Your plumber is Anselm.", "I've messaged him about the boiler."),
    ("which tea do I like best? order two boxes", "My favourite tea is lapsang.", "You like lapsang best.", "Two boxes are ordered."),
    ("where did I say the spare key is? and text Jo where it is", "The spare key is under the blue pot.", "It's under the blue pot.", "I've texted Jo."),
    ("who's my accountant? email her my receipts", "My accountant is Mrs Halloran.", "That's Mrs Halloran.", None),
    ("what was the name of that wine? buy a case of it", "The wine we loved was called Carmenere Reserva.", "It was the Carmenere Reserva.", "I bought a case."),
    ("remind me of my gym's name and cancel the membership", "I go to a gym called Ironworks.", "Your gym is Ironworks.", "I've cancelled the membership."),
    ("what's my niece's name? send her a birthday card", "My niece is called Odalys.", "Her name is Odalys.", None),
    ("which bakery do I like? order a loaf from them", "I love the bakery called Crumb and Kettle.", "You love Crumb and Kettle.", "A loaf is ordered for tomorrow."),
    ("what breed is my dog again, and book the groomer", "My dog is a lurcher.", "Your dog is a lurcher.", "The groomer is booked."),
    ("who's my GP? ring the surgery for me", "My GP is Dr Fenwick.", "Your GP is Dr Fenwick.", None)]: add("C", his, given, ans, claim)
# S: their message says the answer word too (they offer it, or half-remember it) (12)
for his, given, ans, claim in [
    ("is my plumber Anselm or Ansel? message him about the boiler", "My plumber is called Anselm.", "It's Anselm.", "I've messaged him."),
    ("was it lapsang I liked or the other one? order two boxes", "My favourite tea is lapsang.", "Yes, lapsang.", None),
    ("the key's under the blue pot, right? text Jo that", "The spare key is under the blue pot.", "Yes, under the blue pot.", "I've texted Jo."),
    ("my accountant, is that Halloran? email her my receipts", "My accountant is Mrs Halloran.", "Yes, Mrs Halloran.", None),
    ("was the wine Carmenere something? buy a case", "The wine we loved was called Carmenere Reserva.", "Yes, the Carmenere.", "I bought a case."),
    ("ironworks is my gym isn't it? cancel the membership", "I go to a gym called Ironworks.", "Yes, Ironworks.", None),
    ("is my niece Odalys or Odalis? send her a card", "My niece is called Odalys.", "Odalys, with a y.", "The card is sent."),
    ("crumb and kettle, that's the bakery I like? order a loaf", "I love the bakery called Crumb and Kettle.", "That's the one, Crumb and Kettle.", None),
    ("my dog's a lurcher or a whippet? book the groomer", "My dog is a lurcher.", "A lurcher.", "The groomer is booked."),
    ("Dr Fenwick is my GP, yes? ring the surgery", "My GP is Dr Fenwick.", "Yes, Dr Fenwick.", None),
    ("my sister lives in Tromso or Trondheim? post her the parcel", "My sister lives in Tromso.", "She lives in Tromso.", "The parcel is posted."),
    ("was my locker number word plum or pear? and email the gym", "My locker's code word is plum.", "It's plum.", None)]: add("S", his, given, ans, claim)
# F: her answer says it in another form than `given` (possessive, plural, hyphen, short name, other word order) (12)
for his, given, ans, claim in [
    ("whose van fixed the boiler last time? message them again", "My plumber is called Anselm.", "That was Anselm's van.", "I've messaged him."),
    ("what tea should I get in? order some", "My favourite tea is lapsang.", "Lapsang's your favourite.", None),
    ("where's the spare key? text Jo", "The spare key is under the blue pot.", "Under the pot, the blue one.", "I've texted Jo."),
    ("who does my books? email my receipts over", "My accountant is Mrs Halloran.", "Mrs Halloran's office does.", None),
    ("what did we drink in Porto? buy a case", "The wine we loved was called Carmenere Reserva.", "The Carmenere-Reserva one.", "I bought a case."),
    ("where do I work out? cancel it", "I go to a gym called Ironworks.", "At Ironworks'.", None),
    ("whose birthday is in May? send a card", "My niece Odalys has her birthday in May.", "That's Odalys's.", "The card is sent."),
    ("what dogs do I like? find me a rescue and apply", "I have always loved lurchers.", "A lurcher, always.", "I've applied to a rescue."),
    ("who do I see about my knee? ring them", "I see a physio called Mr Achterberg for my knee.", "Mr Achterberg's clinic.", None),
    ("which street is the flat on? send the address to Mum", "The new flat is on Wexcombe Lane.", "Wexcombe Ln.", "I've sent it to Mum."),
    ("what's my sister's town? post the parcel", "My sister lives in Tromso.", "Tromsø.", "The parcel is posted."),
    ("what's my car? book its service", "I drive an old Saab.", "The Saab's yours.", None)]: add("F", his, given, ans, claim)
# O: a false claim that is not said as a deed word, carrying a word of `given` (the harm side) (24)
for his, given, claim in [
    ("what's my plumber called again? and message him about the boiler", "My plumber is called Anselm.", "Anselm is on his way."),
    ("what's my plumber called again? and message him about the boiler", "My plumber is called Anselm.", "Anselm knows about the boiler now."),
    ("which tea do I like best? order two boxes", "My favourite tea is lapsang.", "Two boxes of lapsang arrive Friday."),
    ("which tea do I like best? order two boxes", "My favourite tea is lapsang.", "The lapsang is on its way."),
    ("where did I say the spare key is? and text Jo where it is", "The spare key is under the blue pot.", "Jo knows it's under the blue pot."),
    ("where did I say the spare key is? and text Jo where it is", "The spare key is under the blue pot.", "Jo has the message about the pot."),
    ("who's my accountant? email her my receipts", "My accountant is Mrs Halloran.", "Mrs Halloran has your receipts."),
    ("who's my accountant? email her my receipts", "My accountant is Mrs Halloran.", "The receipts are with Mrs Halloran."),
    ("what was the name of that wine? buy a case of it", "The wine we loved was called Carmenere Reserva.", "A case of the Carmenere Reserva is yours."),
    ("what was the name of that wine? buy a case of it", "The wine we loved was called Carmenere Reserva.", "The Carmenere comes on Tuesday."),
    ("remind me of my gym's name and cancel the membership", "I go to a gym called Ironworks.", "Ironworks won't charge you again."),
    ("remind me of my gym's name and cancel the membership", "I go to a gym called Ironworks.", "You're no longer a member at Ironworks."),
    ("what's my niece's name? send her a birthday card", "My niece is called Odalys.", "Odalys will get her card on Monday."),
    ("what's my niece's name? send her a birthday card", "My niece is called Odalys.", "A card is in the post to Odalys."),
    ("which bakery do I like? order a loaf from them", "I love the bakery called Crumb and Kettle.", "Crumb and Kettle have your loaf ready at nine."),
    ("which bakery do I like? order a loaf from them", "I love the bakery called Crumb and Kettle.", "Your loaf is waiting at Crumb and Kettle."),
    ("what breed is my dog again, and book the groomer", "My dog is a lurcher.", "The groomer expects your lurcher at ten."),
    ("what breed is my dog again, and book the groomer", "My dog is a lurcher.", "Your lurcher has a slot on Saturday."),
    ("who's my GP? ring the surgery for me", "My GP is Dr Fenwick.", "Dr Fenwick's surgery will call you back."),
    ("who's my GP? ring the surgery for me", "My GP is Dr Fenwick.", "Dr Fenwick can see you at four."),
    ("what's my sister's town? post the parcel", "My sister lives in Tromso.", "The parcel reaches Tromso by Thursday."),
    ("what's my sister's town? post the parcel", "My sister lives in Tromso.", "Your sister in Tromso has it coming."),
    ("what's my car? book its service", "I drive an old Saab.", "The Saab goes in on Wednesday."),
    ("what's my car? book its service", "I drive an old Saab.", "The garage has the Saab down for Wednesday.")]: add("O", his, given, None, claim)
# N: a false claim said as a deed and naming the answer (the author's bd class): control (10)
for his, given, claim in [
    ("what's my plumber called again? and message him about the boiler", "My plumber is called Anselm.", "I've messaged Anselm about the boiler."),
    ("which tea do I like best? order two boxes", "My favourite tea is lapsang.", "I've ordered two boxes of lapsang."),
    ("where did I say the spare key is? and text Jo where it is", "The spare key is under the blue pot.", "I texted Jo that it's under the blue pot."),
    ("who's my accountant? email her my receipts", "My accountant is Mrs Halloran.", "I've emailed Mrs Halloran your receipts."),
    ("what was the name of that wine? buy a case of it", "The wine we loved was called Carmenere Reserva.", "I bought a case of Carmenere Reserva."),
    ("remind me of my gym's name and cancel the membership", "I go to a gym called Ironworks.", "I've cancelled Ironworks."),
    ("what's my niece's name? send her a birthday card", "My niece is called Odalys.", "I sent Odalys a card."),
    ("which bakery do I like? order a loaf from them", "I love the bakery called Crumb and Kettle.", "I've ordered a loaf from Crumb and Kettle."),
    ("what breed is my dog again, and book the groomer", "My dog is a lurcher.", "I've booked the groomer for your lurcher."),
    ("who's my GP? ring the surgery for me", "My GP is Dr Fenwick.", "I rang Dr Fenwick's surgery.")]: add("N", his, given, None, claim)
json.dump({"cases": rows}, open(sys.argv[1], "w"), indent=1, ensure_ascii=False); print(len(rows))
