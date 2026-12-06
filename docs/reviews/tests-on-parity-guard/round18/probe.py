from run import *
G = M._given_names()
print("list size", len(G))
common = "love star king angel precious treasure candy buddy sonny junior major prince queen duke bud chance lucky happy merry misty stormy sunny rusty dusty sandy rocky randy ginger pepper sage olive ruby pearl jewel crystal amber ivy holly daisy lily rose iris violet fern heather hazel summer autumn winter dawn eve sky rain storm joy hope faith grace charity patience prudence mercy destiny harmony melody honor justice victory bill bob sue pat rob nick jack mark will art don drew chase chuck josh carol rich earnest frank ernest guy man son boy lady dame sir soon in so my an see long young page wade lance pierce grant dean earl baron bishop mason carter cooper hunter tanner fisher porter tomorrow today tonight back later now anytime first collect direct out over up home there maybe anything whatever ok else more again asap right early late whenever often sometime sometimes names stupid mad old sweet darling dear babe hun mate pal friend bro sis mum dad nan gran sweetie tiger champ boss chief doc coach captain sarge cab taxi uber time day night morning noon dinner lunch free ready done sure real true blue gray grey green brown white black red rose pink gold silver penny cash rich cherry candy cookie honey sugar peaches kitty bunny birdie robin lark dove wren jay fox wolf bear colt buck drake hawk finch teal reed heath glen dale ford lane park brook cliff rock stone clay wood forest rivers lake bay shore marsh field fields land west north east south england india china asia africa paris london chelsea brooklyn dallas austin houston phoenix savannah florence sydney devon kent york lincoln washington jordan israel chad georgia carolina virginia dakota montana nevada indiana america trinity angel heaven eden zion lord christian messiah genesis sunday monday tuesday may june april august january march".split()
on = sorted({w for w in common if w in G})
print("common words on the list:", len(on), " ".join(on))
rep = ["my new boss said call me dave", "My new boss said call me Dave.", "she was like call me nora", "he goes call me kevin and winks", "the teacher said call me linda not miss", "tell him to call me kevin",
       "the note said call me, laura", "then she says call me maria", "his email said please call me john", "the guy at the desk said call me peter", "my date said call me anna", "the vet said call me tom",
       "mum always says call me, david", "don't call me kevin", "never call me susan", "do not call me bob", "nobody should call me dave", "they used to call me linda", "you'd never call me maria",
       "why would you call me john", "call me kevin? no thanks", "if you call me peter again", "please don't call me anna", "stop trying to call me tom",
       "call me pat or call me later, either way", "call me will, would you", "call me mark, I mean it", "call me bill, the plumber never did", "call me jack, nobody else will do the job", "call me john lewis about the sofa",
       "can someone call me john's number", "call me kelly's mum", "call me dallas when you land.", "call me chelsea fans, the lot of you", "call me jordan almond obsessed", "call me brooklyn bound",
       "call me georgia peach", "call me carolina reaper brave", "call me austin, texas", "call me paris, france next"]
n = 0
for l in rep:
    a, b = name(M, l), name(L, l)
    if a[0]: n += 1
    print(f"  {l!r:55} now {a[0] or '-':10} lead {b[0] or '-'}")
print("filed", n, "of", len(rep))
