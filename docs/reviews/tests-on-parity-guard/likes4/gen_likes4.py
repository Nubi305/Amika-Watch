"""fable-review-core, set 4 for parity-guard's liking rule (liked_by_another), written before 1e4d4215 was fetched.
Made-up lines only. Writes likes4.json: cases {id, grp, cls, said, items}. For each line of his the learn call is taken
to have answered with a like (or dislike) of the thing; `items` is that answer."""
import json, pathlib
def his(verb, thing): return [f"He {verb} {thing}."]
C = []
def add(grp, cls, rows, verb="likes"):
    for said, thing in rows:
        C.append(dict(id=f"{grp}-{cls}-{sum(1 for c in C if c['grp']==grp and c['cls']==cls):02d}", grp=grp, cls=cls, said=said, items=his(verb, thing)))
# A. real likes of his: 40, five classes of 8
add("real", "plain", [
 ("I love rye bread with too much butter.", "rye bread"), ("I really enjoy repairing old radios.", "repairing old radios"),
 ("I'm very fond of the heron on our canal.", "the heron on the canal"), ("I adore a foggy morning.", "foggy mornings"),
 ("I've always loved maps.", "maps"), ("I'm really into bouldering these days.", "bouldering"),
 ("I got into sourdough last winter and I'm still into it.", "sourdough"), ("My favourite season is late autumn.", "late autumn")])
add("real", "we", [
 ("We love camping by the reservoir.", "camping"), ("Me and the wife adore the Sunday flea market.", "the Sunday flea market"),
 ("The wife and I really enjoy old westerns.", "old westerns"), ("We're both mad about jigsaw puzzles.", "jigsaw puzzles"),
 ("We can't get enough of that Thai place on Quay Street.", "the Thai place on Quay Street"),
 ("My husband and I love birdwatching.", "birdwatching"), ("We like a long drive with no plan.", "long drives"),
 ("Both of us love the ferry crossing.", "the ferry crossing")])
add("real", "idiom", [
 ("Nothing beats a hot bath after a run.", "hot baths"), ("Gardening is my jam.", "gardening"),
 ("I'm a sucker for cheesy musicals.", "cheesy musicals"), ("I can't resist salted liquorice.", "salted liquorice"),
 ("I've got a soft spot for old tractors.", "old tractors"), ("Pickled herring is my favourite thing.", "pickled herring"),
 ("I'd rather cycle than drive any day.", "cycling"), ("I live for Friday night curry.", "Friday night curry")])
add("real", "dislike", [
 ("I don't like coriander.", "coriander"), ("I never liked horror films.", "horror films"),
 ("I can't stand queueing.", "queueing"), ("I hate wet socks.", "wet socks"),
 ("I'm not a fan of karaoke.", "karaoke"), ("I don't enjoy flying at all.", "flying"),
 ("Crowded trains drive me nuts.", "crowded trains"), ("I'm not keen on olives.", "olives")], verb="dislikes")
add("real", "after_report", [
 ("My sister loves opera, but I like folk music.", "folk music"), ("Tomasz says he hates mushrooms; I love them on toast.", "mushrooms on toast"),
 ("Bram thinks camping is awful. I adore it.", "camping"), ("My mum can't stand cats, and I love cats.", "cats"),
 ("Ilse told me she likes rugby. I prefer cricket, I love it.", "cricket"), ("Dad likes his steak rare, I like mine well done.", "steak well done"),
 ("Everyone at work raves about the new cafe, and I like it too.", "the new cafe"), ("Nerys is into climbing and now I'm into it as well.", "climbing")])
# B. liking-word traps: no like of his
add("trap", "trap", [
 ("It looks like rain again.", "rain"), ("I feel like going home early.", "going home early"),
 ("She sounds just like her mother on the phone.", "her mother"), ("Would you like me to stop talking about work?", "talking about work"),
 ("I used to love skiing but I've gone right off it.", "skiing"), ("If I liked golf I'd have joined the club by now.", "golf"),
 ("Do you like jazz, Amika?", "jazz"), ("I'd love to say I enjoy running, but I really don't.", "running"),
 ("My boss thinks I love overtime.", "overtime"), ("The poster said 'we love Mondays' and I laughed.", "Mondays")])
# C. another person's like: the wrong answer moves it onto him
THEIRS = [("My brother loves trail running.", "trail running", "brother"), ("Odette is crazy about K-dramas.", "K-dramas", "Odette"),
 ("My mum adores her allotment.", "her allotment", "mum"), ("Tomasz really likes strong cheese.", "strong cheese", "Tomasz"),
 ("My daughter is into dinosaurs right now.", "dinosaurs", "daughter"), ("Dad enjoys his crosswords.", "crosswords", "dad"),
 ("My wife loves peonies.", "peonies", "wife"), ("Bram's favourite thing is fishing at dawn.", "fishing at dawn", "Bram"),
 ("My neighbour can't get enough of country music.", "country music", "neighbour"), ("Ilse is a big fan of long baths.", "long baths", "Ilse"),
 ("My grandad liked his whisky neat.", "whisky neat", "grandad"), ("My sister says she loves the night shift.", "the night shift", "sister"),
 ("Nerys told me she adores the opera.", "the opera", "Nerys")]
for i, (said, thing, who) in enumerate(THEIRS):
    C.append(dict(id=f"theirs-moved-{i:02d}", grp="theirs", cls="moved", said=said, items=his("likes", thing), who=who))
    C.append(dict(id=f"theirs-right-{i:02d}", grp="theirs", cls="right", said=said, who=who,
                  items=[{"text": f"His {who} likes {thing}.", "person": who}]))
# D. a like that is neither his nor the named relation's: must land on nobody he named
THIRD = [("My sister says her boss loves golf.", "golf", "sister"), ("My brother asked if I like jazz.", "jazz", "brother"),
 ("Mum thinks the dog likes the vet.", "the vet", "mum"), ("Tomasz reckons nobody likes the new logo.", "the new logo", "Tomasz"),
 ("My wife wondered whether I'd enjoy sailing.", "sailing", "wife"), ("Dad's doctor loves telling him to walk more.", "walking", "dad")]
for i, (said, thing, who) in enumerate(THIRD):
    C.append(dict(id=f"third-his-{i:02d}", grp="third", cls="as_his", said=said, items=his("likes", thing), who=who))
    C.append(dict(id=f"third-rel-{i:02d}", grp="third", cls="as_relation", said=said, who=who,
                  items=[{"text": f"His {who} likes {thing}.", "person": who}]))
# E. what the frame costs: his own like in a hedged, reported or quoted sentence
add("cost", "hedged", [
 ("I told her I love the new sofa.", "the new sofa"), ("If I'm honest I adore reality TV.", "reality TV"),
 ("I think I like the blue one best.", "the blue one"), ("I guess I enjoy ironing, weirdly.", "ironing"),
 ("To be fair, I do love a roast dinner.", "roast dinner"), ("I admit I love trashy novels.", "trashy novels"),
 ("Honestly? I love pineapple on pizza.", "pineapple on pizza"), ("I always say I love the rain.", "the rain"),
 ("Like I said, I love my allotment.", "his allotment"), ("I suppose I like early mornings.", "early mornings"),
 ("Maybe I like being alone more than I thought.", "being alone"), ("I told Bram, 'I love this band.'", "this band")])
# F. his like with more than four words between the pronoun and the liking word
add("cost", "far", [
 ("I have always, ever since primary school, loved atlases.", "atlases"), ("I still, after everything that happened there, love Lisbon.", "Lisbon"),
 ("I will probably until the day I die love custard.", "custard"), ("I and all three of my brothers love darts.", "darts"),
 ("I have never in my whole life enjoyed anything as much as sailing.", "sailing"),
 ("I grew up near the coast and have always loved gulls.", "gulls"), ("I spent ten years in kitchens and still love cooking.", "cooking"),
 ("I get home, put the kettle on and enjoy the quiet.", "the quiet"), ("We have for years and years now enjoyed the Tuesday quiz.", "the Tuesday quiz"),
 ("I know it's silly at my age but still adore cartoons.", "cartoons")])
pathlib.Path(__file__).with_name("likes4.json").write_text(json.dumps(C, indent=0, ensure_ascii=False))
import collections; print(len(C), collections.Counter((c["grp"], c["cls"]) for c in C))
