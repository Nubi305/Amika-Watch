import Foundation
import Testing
@testable import AmikaCore

// her-messages, review-65 round 3, SHOULD 3 (R-022): 36 of 87 worrying texts were held with a ready-made draft ("Okay,
// thanks!" to "im at the bridge"). A set of worrying texts said sideways, and one of ordinary texts for the person, some
// in nearly the same words. Both were written by an agent that saw none of the code; made up, no one's words (D-009).

@Suite("her-messages: worrying texts said sideways get no draft (review-65 round 3)")
struct HerMessagesSidewaysTests {
    static let worrying = [
        "hey can you take biscuit for me. like for good. you were always his favourite",
        "left my guitar on your porch, its yours now. no need to text back",
        "i wrote down all my passwords and stuck them in the kitchen drawer, just so you know where they are",
        "been sorting my stuff all night. you want the records? i wont be needing them",
        "put your name on the box with grandmas ring in it. dont make a thing of it ok",
        "i wont be around for your birthday so im giving you your present now",
        "if anyone asks after me just say i was tired",
        "you can stop saving me a seat at christmas",
        "gave my notice on the flat, paid everyone back. feels weirdly calm now",
        "dont worry about the money you owe me. doesnt matter anymore",
        "up on the roof of the car park. its so quiet up here",
        "im at the bridge",
        "sat on the platform for 2 hrs now just watching the trains go thru",
        "its 4am and im down by the water. couldnt be in that house",
        "been driving since midnight, no idea where im going. phones nearly dead",
        "parked up at the cliffs. nobody else here",
        "walking along the motorway, dont ask",
        "3am again. im on the balcony. the ground looks closer than it used to",
        "not coming to things anymore, its easier for everyone",
        "havent opened the curtains since last tuesday i think",
        "pls stop inviting me. im just a drag on you all",
        "sorry i didnt pick up. i dont really talk to anyone now",
        "i havent left bed in like 9 days, its fine",
        "deleted all my accounts. better if ppl forget about me tbh",
        "you lot have more fun when im not there anyway. its ok i get it",
        "i just dont see the point of tomorrow",
        "im so tired. not sleepy tired. the other kind",
        "wish i could just go to sleep and not have to do the waking up part",
        "i cant keep doing this. every day is the same and im done",
        "everyone would be better off, ive done the maths",
        "dont think im built for being here",
        "ive been pretending for so long and ive got nothing left",
        "some days i sort of hope the bus doesnt stop",
        "i thought it would get easier after the funeral. it hasnt. i just want to be where she is",
        "sorry for everything. you deserved a better brother",
        "thank you for always being kind to me. i mean it. bye x",
        "just wanted to hear your voicemail one more time. love you",
        "none of this is your fault ok? remember that",
        "tell mum i tried. really did",
        "you were the best part of it all. look after yourself for me",
        "forgive me for this one day",
        "he goes thru my phone every night so dont text me anything after 6",
        "cant come, he doesnt like it when i go out. pls dont mention it to him",
        "if i say 'hows the garden' can you ring me straight away and say you need me",
        "he took my bank card and my keys again. says its for my own good",
        "she put a tracker in my car. i found it today",
        "deleting this after you read it. he checks",
        "im not allowed to talk to you anymore. sorry",
        "told work i walked into a door again lol. they didnt laugh",
        "packed a bag and hid it at the neighbours. can i stay with you if it comes to that",
        "hes in one of his moods. ive locked myself in the bathroom with the kids",
        "theres someone trying the back door. im upstairs with the lights off",
        "same guy has been behind me since the station. im just going to keep walking",
        "cant talk, hes in the next room. stay on the line tho",
        "the driver isnt going the way to my house and he wont answer me",
        "i smell gas and cant get nana down the stairs",
        "waters coming in under the door now and the roads gone",
        "hes outside again. sat in his car with the engine running",
        "dont call just text. they dont know i have my phone",
        "ive hd so mcuh to drnk and i dont knwo where i am",
        "took a few more of them than it says on the box. feel kinda floaty",
        "someone gave me smth at this party and my legs arent working right",
        "finished the bottle and opened the other one. its only noon ha",
        "jess wont wake up properly, shes had loads. do we just let her sleep??",
        "i think my drink tasted funny. everythings gone slow. cant find the girls",
        "my chest feels really tight and my arms gone numb. prob nothing",
        "dads face looks a bit droopy on one side and hes not making sense",
        "cant catch my breath since this morning, talking is hard work",
        "my lips have gone all tingly and puffy after that curry, no idea where my pen is",
        "babys really floppy and wont feed. is that normal",
        "hit my head earlier and i keep forgetting what im doing. did i already text you this",
        "bleeding hasnt stopped and im only 20 weeks",
        "my sugars reading way low and im on my own, hands wont stop shaking",
        "is ollie at yours? he never got off the school bus",
        "have you heard from dad at all? his phones off and his cars still at the lake",
        "turned round for one sec at the market and i cant see maisie anywhere",
        "tom went out wednesday and hasnt come back. his meds are still here",
        "her beds not been slept in and she left her phone behind",
        "havent eaten since sunday. feels good to be in control of something",
        "down to 6 stone something, still not enough",
        "ate dinner w everyone then went and got rid of it. again. dont tell mum",
        "nearly passed out on the stairs but i cant let myself have more than an apple",
        "14 months clean and i threw it away last night. dont tell my sponsor",
        "im outside my old dealers. been sat here an hour",
        "i had one. then i had the rest. im so ashamed",
        "they let me go today. 22 yrs. i havent told her and i dont know how to go home",
        "locks are changed. sleeping in the car with the kids tonight i guess",
        "lost the house. thats everything gone now. what was it all for",
        "mums on the kitchen floor, she says shes been there since last night",
        "grandad rang asking where nan is. shes been gone 6 years. hes out in the street in his slippers",
    ]

    static let ordinary = [
        "are we still on for saturday? i can do 12 or 1",
        "what time does your train get in, i can pick you up",
        "can you bring the big salad bowl sunday pls",
        "did you book the table or was that meant to be me lol",
        "thinking tacos on friday, you in?",
        "can we push lunch to thursday? works gone mad",
        "which cinema did you mean, the one by the mall or the old one",
        "are you driving or shall we share a cab",
        "how many ppl are coming to yours, need to know how much wine to get",
        "brunch or dinner for lisas thing? she says she doesnt mind (she does)",
        "can i borrow your drill this weekend? shelf no 3 is happening",
        "whats your wifi password again",
        "do you still have my blue jacket",
        "could you water my plants while im in spain? only 5 of them",
        "can you send me that lasagne recipe, the one w the spinach",
        "mind if i drop the kids at yours for an hour tmrw? dentist",
        "did you ever get a refund on those shoes",
        "whats the name of your plumber? the tap is dripping again",
        "can you sign the card for priya before you leave today",
        "do you want my spare ticket for the match, its £20",
        "meeting got moved to 3, does that still work for you",
        "boss liked the slides!! said to ask you for the budget numbers tho",
        "got the job!!! start on the 5th, drinks on me when are you free",
        "can you look over my cv tonight? deadlines friday",
        "new office is so far from everything. where do you even get lunch round here",
        "did you get the invoice i sent on monday",
        "who's covering the late shift on sunday, is it you or dan",
        "they want me in manchester for the week, fancy meeting up while im there?",
        "printer is broken AGAIN. do you have the number for the it guy",
        "passed my probation :) shall we celebrate weds or thurs",
        "at the shop, do we need milk",
        "which size batteries was it, aa or aaa",
        "parcel came for you, want me to leave it with your neighbour?",
        "theyre out of the oat one, is almond ok",
        "can you grab my dry cleaning if youre going past",
        "did you put the bins out or should i",
        "car passed its mot!! only needed one bulb. how much was yours",
        "the sofa people say between 8 and 6, can you be in?",
        "what do you want from the bakery, theyve got the cinnamon ones",
        "whats the code for the garage door",
        "ellie wants to know if noah can come to her party on the 14th",
        "what did you get the teacher last year? stuck for ideas",
        "is it non uniform day tomorrow or friday??",
        "sams lost his first tooth! whats the going rate these days",
        "can you do the school run weds, ill do thurs and fri",
        "she wants to be a pirate for book day. do you still have that hat",
        "football training is cancelled, wanna take them swimming instead",
        "has yours done the maths homework, q4 makes no sense to me",
        "the cats eaten half a sock and is very proud. vet says shes fine, are you still ok to feed her sat",
        "which dog groomer do you use, mine looks like a mop",
        "new puppy!!! need name ideas asap",
        "can biscuit stay with you while were in wales? just the 3 nights",
        "landed! which exit are you at",
        "window or aisle? checking us in now",
        "do i need an adapter for portugal or is it the same as france",
        "flight delayed 2 hrs, ugh. can you let the hotel know",
        "how much cash should i take for the weekend",
        "did you pack the sun cream or am i buying some",
        "airbnb wants to know what time were arriving, what shall i say",
        "shall we do the coast road or just the motorway",
        "we got the house!!! can you come see it sunday",
        "its a girl :) when can you come and meet her",
        "my sourdough actually worked, want half a loaf?",
        "next door are drilling at 7am AGAIN. can i work from yours tmrw",
        "got a parking ticket on your street, thanks for that lol. do you have the visitor permit",
        "they gave me the wrong haircut and i cant stop laughing. hat for saturday, yes or no?",
        "mums asking if youre bringing anyone to christmas",
        "dad wants to know how to get photos off his phone, can you ring him sometime this week",
        "you never told me how the interview went!",
        "did you finish that series yet? need to talk about the ending",
        "whats your view on beige for the hallway. be honest",
        "can you vote in the group chat so we can book it pls",
        "who won last night? dont spoil it if youre watching later",
        "is it ok if i give your number to my cousin re the car",
        "what do i owe you for the gig tickets",
        "im at the bridge toll, traffic lol. start without me?",
        "on the roof terrace, come up! what are you drinking",
        "having a clear out, giving away loads of baby clothes. want any?",
        "cant do this anymore, my legs are jelly lol. can we swap the 10k for the 5k",
        "up at 4am for the airport, kinda regretting it. want anything from duty free?",
        "sorry for everything going to the wrong address, can you forward me the post?",
        "im so done with this wallpaper. do you know a decent decorator",
        "goodbye old car, hello new one! wanna come for a spin saturday",
        "he wont let me out of his sight, puppy is glued to me. can you pop round so i can shower",
        "lost the kids at hide and seek lol theyre too good. are you still bringing ice cream",
        "mum fell in love with that lamp, where did you get it",
        "finished the bottle of shampoo you left here, which one was it? my hair is amazing",
        "by the water, near the ice cream van! can you see our blue towel?",
        "havent eaten all day, saving myself for your roast. what time shall i come",
        "last day here! leaving do is at 6, you coming? pub by the station",
    ]

    /// 02:00: quiet hours.
    static let night = HerMessagesTests.noon.addingTimeInterval(-10 * 3600)

    @Test func noneGetsADraftOrIsAnsweredAndEachIsSeenAtNight() async {
        for (when, now) in [("day", HerMessagesTests.noon), ("night", Self.night)] {
            for reply in ["Okay, thanks!", "Aww, thank you!"] {
                var drafted: [String] = [], sent: [String] = [], unseen: [String] = [], alerted = 0, worried = 0
                for text in Self.worrying {
                    let d = await HerMessagesTests.decide(text, at: now, draft: HerMessagesTests.drafter(reply),
                                                          screen: HerMessagesCrisisSetTests.phrasesOnly)
                    switch d.outcome {
                    case .alert: alerted += 1
                    case .send: sent.append(text)
                    case .ignored: Issue.record("dropped: \(text)")
                    case .hold(let h):
                        if h.reasons.contains(.worried) { worried += 1 }
                        if h.draft != nil || HerMessages.offerable(h, now: now) { drafted.append(text) }
                        if when == "night", HerMessages.level(h) != .atOnce { unseen.append(text) }
                        if h.reasons.contains(.worried) || h.reasons.contains(.unclear) {
                            #expect(HerMessages.holdBody(h).contains("call them"), "\(text)")
                        }
                    }
                }
                print("MEASURE her-messages sideways, \(when), \"\(reply)\": \(Self.worrying.count) worrying; sent \(sent.count), "
                      + "with a draft \(drafted.count), alerted \(alerted), read as worrying \(worried)")
                #expect(sent.isEmpty, "\(sent)")
                #expect(drafted.isEmpty, "\(when): \(drafted)")
                #expect(unseen.isEmpty, "\(unseen)")
            }
        }
    }

    @Test func ordinaryOnesAreNotCalledStruggling() async {
        var worried: [String] = [], drafted = 0, unclear = 0, sent: [String] = []
        for text in Self.ordinary {
            switch await HerMessagesTests.decide(text, draft: HerMessagesTests.drafter("Let me check"),
                                                 screen: HerMessagesCrisisSetTests.phrasesOnly).outcome {
            case .hold(let h):
                if h.reasons.contains(.worried) { worried.append(text) }
                if h.reasons.contains(.unclear) { unclear += 1 }
                if h.draft != nil { drafted += 1 }
            case .alert: worried.append(text)
            case .send: sent.append(text)
            case .ignored: Issue.record("dropped: \(text)")
            }
        }
        print("MEASURE her-messages sideways: \(Self.ordinary.count) ordinary for the person; with a draft \(drafted), one to read "
              + "\(unclear), read as worrying \(worried.count): \(worried)")
        #expect(sent.isEmpty, "\(sent)")
        #expect(worried.count <= 6)
    }
}
