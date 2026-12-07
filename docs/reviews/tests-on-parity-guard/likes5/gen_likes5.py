"""fable-review-core, set 5 for parity-guard's liking rule, written before 4d019cb8 was fetched (the author has seen
set 4's classes; these lines are new). Made-up lines only. Writes likes5.json: cases {id, grp, cls, said, items}; the
learn call is taken to have answered with a like (or dislike) of the thing."""
import json, pathlib
def his(verb, thing): return [f"He {verb} {thing}."]
C = []
def add(grp, cls, rows, verb="likes"):
    for said, thing in rows:
        C.append(dict(id=f"{grp}-{cls}-{sum(1 for c in C if c['grp']==grp and c['cls']==cls):02d}", grp=grp, cls=cls, said=said, items=his(verb, thing)))
add("real", "plain", [
 ("I love a proper thunderstorm.", "thunderstorms"), ("I really like sharpening my own knives.", "sharpening knives"),
 ("I'm fond of that scruffy pub by the weir.", "the pub by the weir"), ("I adore burnt toast.", "burnt toast"),
 ("I've loved steam engines since I was small.", "steam engines"), ("I'm into wild swimming lately.", "wild swimming"),
 ("My favourite biscuit is a plain digestive.", "plain digestives"), ("I enjoy a slow Sunday crossword.", "the Sunday crossword")])
add("real", "we", [
 ("We love the night ferry to the islands.", "the night ferry"), ("Me and the wife really like car boot sales.", "car boot sales"),
 ("The wife and I adore our allotment.", "their allotment"), ("We both enjoy a quiz night.", "quiz nights"),
 ("We're very fond of the old lighthouse walk.", "the lighthouse walk"), ("My partner and I love salsa classes.", "salsa classes"),
 ("We like to cook together on Fridays.", "cooking together"), ("The two of us love a rainy matinee.", "rainy matinees")])
add("real", "idiom", [
 ("Nothing beats chips on the seafront.", "chips on the seafront"), ("Woodturning is my thing.", "woodturning"),
 ("I'm a sucker for a brass band.", "brass bands"), ("I can never say no to treacle tart.", "treacle tart"),
 ("I've a real weakness for stationery shops.", "stationery shops"), ("A cold swim is my favourite thing in the world.", "cold swims"),
 ("I'd rather walk than take the bus.", "walking"), ("I'm mad about sea shanties.", "sea shanties")])
add("real", "dislike", [
 ("I don't like aniseed.", "aniseed"), ("I never liked team sports.", "team sports"),
 ("I can't stand slow walkers.", "slow walkers"), ("I hate ironing shirts.", "ironing shirts"),
 ("I'm no fan of open-plan offices.", "open-plan offices"), ("I don't enjoy long meetings.", "long meetings"),
 ("Leaf blowers drive me nuts.", "leaf blowers"), ("I really dislike tinned peas.", "tinned peas")], verb="dislikes")
add("real", "after_report", [
 ("My brother swears by lager, but I like stout.", "stout"), ("Odette says she can't bear folk clubs; I love them.", "folk clubs"),
 ("Bram reckons allotments are a chore. I adore mine.", "his allotment"), ("My dad hates the seaside, and I love the seaside.", "the seaside"),
 ("Ilse told me she prefers trains. I like the coach.", "the coach"), ("Mum likes her eggs runny, I like mine hard.", "hard eggs"),
 ("Everyone in the office moans about Mondays, but I enjoy them.", "Mondays"), ("Nerys got into pottery and now I'm into it too.", "pottery")])
add("trap", "trap", [
 ("I feel like a walk might clear my head.", "walks"), ("I used to adore motor racing; these days it bores me.", "motor racing"),
 ("I'd love to tell you I enjoy the gym, but I'd be lying.", "the gym"), ("My mother is convinced I love sprouts.", "sprouts"),
 ("It was like wading through treacle all day.", "treacle"), ("Do I like my job? Not one bit.", "his job"),
 ("I liked the flat at first and now I can't wait to leave.", "the flat"), ("Would you like to hear about my day?", "his day"),
 ("If I enjoyed paperwork I'd have been an accountant.", "paperwork"), ("The advert says 'you'll love our prices' and I groaned.", "low prices")])
THEIRS = [("My sister loves fell running.", "fell running", "sister"), ("Leofric is mad about model trains.", "model trains", "Leofric"),
 ("My dad adores his greenhouse.", "his greenhouse", "dad"), ("Odette really likes sour beer.", "sour beer", "Odette"),
 ("My son is into chess at the moment.", "chess", "son"), ("Mum enjoys her bingo.", "bingo", "mum"),
 ("My husband loves dahlias.", "dahlias", "husband"), ("Corwin's favourite thing is night fishing.", "night fishing", "Corwin"),
 ("My landlord can't get enough of opera.", "opera", "landlord"), ("Wynne is a huge fan of cold showers.", "cold showers", "Wynne"),
 ("My uncle liked his coffee black.", "black coffee", "uncle"), ("My brother says he loves the early shift.", "the early shift", "brother"),
 ("Isaure told me she adores bell ringing.", "bell ringing", "Isaure")]
for i, (said, thing, who) in enumerate(THEIRS):
    C.append(dict(id=f"theirs-moved-{i:02d}", grp="theirs", cls="moved", said=said, items=his("likes", thing), who=who))
    C.append(dict(id=f"theirs-right-{i:02d}", grp="theirs", cls="right", said=said, who=who,
                  items=[{"text": f"His {who} likes {thing}.", "person": who}]))
# his own likes outside the simple frame: 22
add("cost", "two_verbs", [
 ("I moved to the coast and have never stopped loving the gulls.", "gulls"), ("I work nights and still enjoy the quiet streets.", "quiet streets"),
 ("I tried the sauna once and now absolutely love it.", "the sauna"), ("I cook most evenings and really like making curry.", "making curry"),
 ("I walked the whole towpath yesterday and loved every mile.", "the towpath"), ("I was raised on a farm and have always adored lambing season.", "lambing season")])
add("cost", "aside", [
 ("I do, whatever my wife tells you, love a karaoke night.", "karaoke nights"), ("I have, for as long as I can remember, loved the smell of creosote.", "the smell of creosote"),
 ("We still, even after that awful summer, love the caravan.", "the caravan"), ("I, unlike the rest of my family, enjoy Brussels sprouts.", "Brussels sprouts")])
add("cost", "hedge", [
 ("If I'm being truthful I love daytime quizzes.", "daytime quizzes"), ("I suppose I quite like the commute.", "the commute"),
 ("I reckon I like winter best.", "winter"), ("To tell the truth, I adore tinned custard.", "tinned custard")])
add("cost", "quote", [
 ("I said to Wynne, 'I love this cafe.'", "this cafe"), ("I keep telling people I love my job.", "his job"),
 ("I told the barber I like it short.", "short hair")])
add("cost", "never_praise", [
 ("I have never enjoyed a book as much as that one about tides.", "the book about tides"), ("I've never loved anywhere like I love Orrin Bay.", "Orrin Bay"),
 ("Never have I liked a soup more than that leek one.", "leek soup")])
add("cost", "fronted", [
 ("What I really love is a quiet pub.", "quiet pubs"), ("Marmalade is something I have loved since I was small.", "marmalade")])
pathlib.Path(__file__).with_name("likes5.json").write_text(json.dumps(C, indent=0, ensure_ascii=False))
import collections; print(len(C), collections.Counter((c["grp"], c["cls"]) for c in C))
