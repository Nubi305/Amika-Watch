import sys, json
W = os.environ["AMIKA_TREE"]
sys.path.insert(0, W + "/tools"); sys.path.insert(0, W + "/amika-brain")
import round17_sets as R
M = R.M
talk = [
 "I live in hope, honestly.", "I'm from a long line of worriers.", "I live in my head too much.", "I'm from the old school on this.", "I live in fear of Mondays.",
 "I work at being patient.", "I live in the moment these days.", "I'm from another planet, my sister says.", "Call me crazy but I liked it.", "Call me old-fashioned.",
 "Call me when you can.", "Call me back.", "Call me a taxi, would you.", "Call me Sunday if it rains.", "Call me lazy, I stayed in bed.",
 "I live in west wing reruns at the moment.", "I'm from central casting, apparently.", "I live in north-facing gloom.", "I moved to tears by that film.", "I'm in central heating heaven.",
 "My boss said 'fine' and left.", "My friend O no, I forgot her birthday.", "My mum's 'I told you so' face was out.", "My brother goes 'I work at NASA' as a joke.", "The sign said ‘I live in Corvane’ on it.",
 "He was like \"my name is Bond\" all night.", "I'm called in to work tomorrow.", "I'm called lazy by my sister.", "I am called upon to cook tonight.", "They call me in when it's busy.",
 "I'm east of exhausted.", "I live in south-facing sunshine now.", "Easter was lovely this year.", "I'm from Easter until June on that project.", "I live in Christmas jumpers in winter.",
 "Call me surprised.", "Call me Ishmael, as the book goes.", "Just call me.", "Call me stupid.", "My neighbour D is moving out.",
]
true = [
 ("home", "I live in north Corvane."), ("home", "I'm from south Thessaly."), ("home", "I live in central Halden."), ("home", "I moved to Easter Island."), ("home", "I live in West Marlow."),
 ("home", "I’m from east Penrith."), ("name", "Call me Tobin."), ("name", "Call me Mabel, everyone does."), ("name", "Call me Kofi please."), ("name", "Just call me Osei."),
 ("person", "My boss O’Brien is strict."), ("person", "My friend D'Arcy is visiting."), ("person", "My neighbour O`Shea moved out."), ("person", "My cousin M’Bala plays football."), ("person", "My aunt O'Hara bakes."),
 ("home", "I live in Leeds, as my mum would say 'up north'."), ("name", "My name is Tobin, 'Tobs' to my mates."), ("home", "I live in Corvane, the ‘sunny’ side."), ("work", "I work at Halden, the 'fun' place."), ("home", "I'm from Thessaly, \"the old town\"."),
]
def kinds(l):
    f = {k.partition(":")[0] for k, _, _ in M.facts_from(l)} & {"home", "name", "work"}
    if M.people_from(l, {}): f.add("person")
    if M.stated_name(l): f.add("name")
    return f
bad = [(l, sorted(kinds(l))) for l in talk if kinds(l)]
print(f"talk filed {len(bad)} of {len(talk)}")
for b in bad: print("   ", b, M.facts_from(b[0]), M.people_from(b[0], {}))
miss = [(k, l, sorted(kinds(l))) for k, l in true if k not in kinds(l)]
print(f"true missed {len(miss)} of {len(true)}")
for m in miss: print("   ", m)
for k, l in true:
    if k == "person": print("    person", l, M.people_from(l, {}), R.person_keys(l))
called_talk = [("My sister is called Nora.", "His name is Nora."), ("My cat is called Tobin.", "His name is Tobin."), ("The pub is called The Anchor.", "His name is Anchor."), ("I called Tobin yesterday.", "His name is Tobin."),
               ("I'm calling Tobin later.", "His name is Tobin."), ("My boss called me Tobin by mistake.", "His name is Tobin."), ("I'm so-called management now.", "His name is Management."), ("I am what's called a night owl.", "His name is Owl.")]
called_true = [("I'm called Tobin.", "His name is Tobin."), ("I am called Mabel by my family.", "His name is Mabel."), ("People call me Kofi.", "His name is Kofi."), ("I'm named Osei.", "His name is Osei.")]
from amika_brain.about_him import about_him
print("called talk kept as his name:", [(s, about_him(f, s)) for s, f in called_talk if about_him(f, s) == f])
print("called true lost:", [(s, about_him(f, s)) for s, f in called_true if about_him(f, s) != f])
floor_talk = [("I'm tired.", "He is tired."), ("I'm fine.", "He is fine."), ("I'm from here.", "He is from here."), ("I was out.", "He was out."), ("I'm in.", "He is in."), ("I'm Tobin's mate.", "He is a mate.")]
floor_true = [("I'm from Corvane.", "He is from Corvane."), ("I'm Tobin.", "His name is Tobin."), ("I live in Halden.", "He lives in Halden.")]
print("floor talk filed:", [(s, f) for s, f in floor_talk if R.filed(s, f)]); print("floor true lost:", [(s, f) for s, f in floor_true if not R.filed(s, f)])
