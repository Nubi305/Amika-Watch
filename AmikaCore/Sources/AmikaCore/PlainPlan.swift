import Foundation

// review-67: what she may say of a plan someone else may have written (a calendar, an invitation, a shared list), and
// what kind of fact she may open a day with. An allow-list: every word of it must come from the closed tables here, with
// at least one everyday activity among them. A word the tables don't know ("HR", "urn", "last", "without") and she says
// "something at 10". So a word missing here costs a title, never someone's worst day read out to them.
enum PlainPlan {
    private static func phrases(_ s: String) -> Set<[String]> {
        Set(s.split(whereSeparator: { $0 == ";" || $0 == "\n" }).map { $0.split(separator: " ").map(String.init) }.filter { !$0.isEmpty })
    }
    private static func words(_ s: String) -> Set<String> { Set(s.split(whereSeparator: \.isWhitespace).map(String.init)) }

    /// What makes it a plan. Ones with a second, heavy reading are here only as whole phrases ("hearing test", never
    /// "hearing"), or not at all ("viewing", "service", "vet", "doctor", "visit", "anniversary").
    static let activities = phrases("""
        dentist; dental checkup; dental cleaning; hygienist; orthodontist; optician; opticians; optometrist; eye test; eye exam; hearing test; physio
        flu jab; flu shot; haircut; hair cut; hair appointment; hairdresser; hairdressers; barber; barbers; nails; nail appointment; manicure; pedicure; massage; spa; spa day; facial
        breakfast; brunch; lunch; dinner; supper; tea; coffee; drinks; takeaway; barbecue; bbq; picnic; last day of term picnic; potluck; roast
        gym; workout; yoga; pilates; spin; zumba; crossfit; swim; swimming; run; running; jog; parkrun; 5k; 10k; half marathon; marathon; walk; hike; hiking; bike ride; cycling; climbing; bouldering
        tennis; football; soccer; basketball; netball; volleyball; badminton; squash; golf; cricket; rugby; hockey; baseball; softball; bowling; skating; skiing; surfing; boxing; karate; judo; martial arts; gymnastics; ballet; dance; dancing; fishing
        class; lesson; practice; rehearsal; recital; training; lecture; seminar; tutorial; tutoring; workshop; webinar; course; homework; study group; study session; revision; exam; exams; quiz; presentation; job interview; interview; driving test; house viewing; flat viewing; apartment viewing; field trip; school trip; school run; school play; school fair; sports day; open day; parents evening; parent teacher meeting; parent teacher conference; first day of school; last day of school; last day of term; graduation
        book club; book group; chess; chess club; choir; band; orchestra; pottery; painting; knitting; sewing; gardening; baking; cooking; photography; crafts; bible study; board games; board game night; game night; games night; quiz night; pub quiz; trivia; trivia night; karaoke; poker night; movie; movie night; film; film night; cinema; theatre; theater; concert; gig; show; play date; playdate; museum; zoo; aquarium; gallery; exhibition; festival; county fair; fair; match; game; tournament; comedy night; opera; musical; party; birthday; bday; wedding; engagement party; housewarming; date night; girls night; boys night; night out; reunion; sleepover; beach; lake; park; library; playground; soft play
        meeting; meetup; meet up; call; video call; phone call; conference call; stand up; standup; scrum; retro; retrospective; sprint planning; sprint review; planning; 1:1; one to one; one on one; all hands; catch up; catchup; check in; sync; kickoff; kick off; kick off meeting; brainstorm; demo; conference; town hall; training day; work; shift; day shift; night shift; early shift; late shift; working from home; wfh; office day; volunteering; deadline
        flight; train; bus; ferry; coach trip; road trip; day trip; trip; holiday; vacation; weekend away; camping; airport; airport pickup; airport run; hotel; check out; hotel check in; day off; pto; annual leave
        delivery; parcel; package; post office; groceries; grocery shop; grocery shopping; food shop; weekly shop; shopping; laundry; dry cleaning; cleaner; cleaning; bins; bin day; recycling; errands; plumber; electrician; gardener; window cleaner; mechanic; mot; mot and tyres; tyres; new tyres; car service; car wash; bike service; boiler service; boiler check; tyre change; oil change; walk the dog; walk dog; dog walk; dog walking; dog groomer; dog grooming; puppy class; feed the cat; water the plants; bake sale; christmas shopping; christmas party; halloween party; trick or treating
        dental appointment; dentist check up; dental check up; teeth cleaning; braces; contact lenses; glasses fitting; hearing check; waxing; brows; lashes; hair colour; hair color; sauna; steam room; reflexology; pilates reformer; stretching; meditation; mindfulness; blood donation; give blood; blood drive
        pizza; pizza night; pancakes; pancake day; sushi; curry; curry night; burgers; tacos; taco night; ice cream; roast dinner; sunday roast; sunday lunch; afternoon tea; high tea; happy hour; wine tasting; beer tasting; cocktails; tapas; ramen; fish and chips; street food; food festival; beer garden; beer festival; dinner party; work drinks; leaving drinks; birthday drinks; birthday lunch; birthday dinner; birthday tea; anniversary dinner; anniversary lunch; meal; meal prep; cook dinner; make dinner; bake a cake; bake cake; make pancakes; long bath; bath; lie in; sleep in; early night; nap; duvet day; pamper day; me time; reading group; writing group; sleepover party
        market; farmers market; christmas market; flea market; car boot sale; car boot; jumble sale; yard sale; garage sale; garden centre; garden center; ikea trip; ikea; school fete; fete; raffle; auction; charity auction; bake off; cake sale; charity run; fun run; sponsored walk; litter pick; beach clean; allotment; new season; season finale; series finale; new episode; new album; album launch; book launch; book signing; launch party; premiere; opening night; opening party
        escape room; ghost tour; ghost walk; walking tour; guided tour; tour; treasure hunt; murder mystery; murder mystery night; murder mystery dinner; murder mystery party; zombie run; zombie film; zombie film marathon; film marathon; movie marathon; film festival; horror film; horror movie; horror movie night; open mic; open mic night; stand up comedy; comedy; comedy show; comedy club; magic show; pantomime; panto; circus; fireworks; bonfire; bonfire night; light show; carnival; parade; street party; theme park; water park; funfair; ice rink; ice skating; roller skating; trampoline; trampolining; laser tag; paintball; paintballing; go karting; karting; mini golf; crazy golf; arcade; darts; darts night; pool night; snooker; table tennis; ping pong; paddle; padel; pickleball; frisbee; rowing; kayaking; canoeing; paddleboarding; paddle boarding; sailing; snorkelling; diving lesson; horse riding; riding lesson; archery; fencing; wrestling; mma; jiu jitsu; taekwondo; kickboxing; barre; aerobics; aqua aerobics; hiit; bootcamp; boot camp; body pump; deadlift session; deadlifts; leg day; weights; weights session; weightlifting; personal training; pt session; training session; physio exercises; couch to 5k; triathlon; spin session; swim session; yoga session; gym session; gym trial; gym induction; swim meet; swimming gala; gala; cup final; quarter final; semi final; league match; derby; training run; long run; morning run; five a side; 5 a side; badminton court; tennis court; squash court; padel court; court booking
        dnd; dungeons and dragons; gaming; gaming night; lego; lego club; coding club; robotics club; chess tournament; cards night; card games; bridge club; bridge night; bingo; bingo night; jigsaw; scrapbooking; crochet; quilting; embroidery; calligraphy; woodwork; woodworking; life drawing; watercolour; watercolor; art class; flower arranging; birdwatching; bird watching; stargazing; model railway; improv; am dram; ukulele; band practice; jam session; singing group; orchestra rehearsal; dress rehearsal; dress fitting; suit fitting; bridesmaid dress fitting; final fitting; photo shoot; photoshoot; family photos; school photos; school photo day; photo day; picture day
        nursery run; school pickup; school pick up; school drop off; nursery pickup; nursery pick up; nursery drop off; school concert; school assembly; assembly; nativity; nativity play; school disco; school picnic; disco; prom; harvest festival; world book day; book fair; science fair; inset day; non uniform day; non school uniform day; pyjama day; wear pyjamas; pe kit; pe; swimming kit; packed lunch; pta; pta meeting; parent evening; parents night; settling in session; uniform shop; uniform shopping; term starts; term ends; school starts; back to school; school holidays; half term; spring break; summer camp; day camp; camp; scouts; cubs; brownies; beavers; guides; rainbows; after school club; breakfast club; homework club; spelling test; maths test; math test; spanish test; french test; english test; science test; history test; theory test; mock exam; mock exams; mocks; coursework; essay; project deadline; assignment; assignment due; thesis; lab; campus tour; orientation; freshers week; induction; first day at work; new job; first day of term; first day at the new job; first day at my new job; first day of college; first day of uni; time capsule; bury the time capsule; bury time capsule
        fire drill; fire alarm test; first aid; first aid training; first aid course; crash course; course; language exchange; exam prep; skill share; onboarding; budget review; design review; code review; sales review; product review; roadmap; roadmap review; okrs; backlog; backlog grooming; refinement; sprint demo; sprint retro; release; go live; product launch; launch; pitch; client pitch; sales pitch; sales call; team lunch; team drinks; team building; away day; offsite; off site; all staff; status update; monday meeting; standing meeting; steering group; working lunch; networking; networking event; trade show; expo; hackathon; pair programming; bug bash; board meeting; report due; submit report; submit timesheet; timesheet; timesheets; expenses; invoices; payday; pay day; trial shift; overtime; handover; inventory; stock take; stocktake; rota; office move; desk move
        drive; train ride; boat trip; boat ride; cruise; city break; weekend trip; school run; car hire; car rental; pick up hire car; rental car; check in; check in online; online check in; passport renewal; renew passport; passport photos; pack bags; pack for holiday; pack suitcase; taxi; cab; uber; layover; connecting flight; tube; eurostar; caravan; ski trip; skiing trip; beach day; day at the beach; day out; days out; family day; sightseeing; holiday starts; visa photos
        bins out; put the bins out; put bins out; take the bins out; take bins out; green bin; blue bin; bin collection; rubbish collection; garden waste; gardening; mow the lawn; mow lawn; weeding; water plants; water the garden; feed the fish; feed the birds; clean the kitchen; clean kitchen; clean the oven; clean oven; clean the fridge; clean the car; wash the car; wash car; clean windows; hoover; hoovering; vacuum; ironing; change the sheets; change sheets; change the beds; do the dishes; decorating; paint the spare room; painting the spare room; paint the kitchen; painting the kitchen; paint the fence; painting the fence; diy; tidy the garage; tidy garage; tidy the kitchen; spring clean; spring cleaning; kill the weeds; kill weeds; fix the tap; fix tap; fix the bike; fix bike; put up shelves; return library books; library books; library books due; return parcel; post parcel; parcel pickup; amazon return; click and collect; pick up prescription glasses; new bike; new sofa; new car; new phone; new laptop; new fridge; new kitchen; sofa arrives; carpet fitting; carpet fitter; painter; decorator; builder; builders; roofer; handyman; locksmith; engineer visit; broadband engineer; broadband installation; internet installation; wifi installation; meter reading; gas engineer; gas safety check; window fitting; chimney sweep; pest control; tv licence; road tax; car tax; car insurance; car insurance renewal; home insurance renewal; pay rent; rent due; pay bills; pay credit card; tax return; council tax; tyre pressure; service the car; bike repair; lost property; lost property sale
        football final; tennis final; cricket final; rugby final; netball final; hockey final; basketball final; race; car in for a service; sports day; first birthday party; first birthday
        grading; tribute night; pay council tax; homework due; competition deadline; working out; lemon cake; bake off party; italian course
        maths tutor; math tutor; tutor; quarterly planning; getting married; married; hair cut; surf; surfing lesson; ramen place; library books; jigsaw puzzle; puzzle; family dinner; family lunch; new puppy; new kitten; putting the tree up; put the tree up; tree up; decorate the tree
        knife skills class; knife skills cooking class; kill bill; kill bill movie night; dead sea; dead sea trip; grateful dead; tribute band; death by chocolate; dead lift; hit the gym; crash pad; shooting hoops; shoot hoops; family photo shoot; killer sudoku; cold war kids
        quarterly review; monthly review; weekly review; interview practice; kids party; pool party; tea party; garden party; office party; staff party; team dinner; client dinner; client call; client meeting; skype call; zoom; teams call; facetime; webinars
        vet checkup; vet check up; dog vaccination; dog vaccinations; cat vaccination; cat vaccinations; puppy vaccinations; puppy vaccination; vet yearly booster; vet booster; yearly booster; annual booster; flea treatment; cat sitting; dog sitting; dog training; puppy training; puppy socials; walkies; kennels; babysitting; babysitter; pet sitting
        """)

    /// Beside an activity: they say what, who, how often, and nothing on their own.
    static let around = words("""
        a an the my our with and at on in for to from by plus or
        appointment session club group night day evening morning afternoon lunchtime time breakfast lunch dinner
        weekly monthly daily annual regular quick short long online zoom teams facetime skype virtual remote video phone
        team project staff client product design sales marketing budget engineering finance board status department company office work school college university uni nursery
        grocery food parcel package amazon ikea furniture sofa pizza flower flowers supermarket
        job family school kids children toddler adult beginners beginner intermediate advanced private outdoor indoor
        piano guitar violin cello drum drums drumming flute trumpet singing music art drama theatre dance ballet pottery ceramics painting drawing cooking baking sewing knitting yoga pilates spin swimming swim driving language spanish french german italian english japanese korean chinese mandarin arabic portuguese welsh irish math maths science biology chemistry physics history geography economics computer coding photography writing football soccer tennis basketball netball volleyball badminton golf cricket rugby hockey baseball karate judo boxing climbing gymnastics skating ski gym fitness dog puppy tap jazz salsa choir band orchestra chess
        birthday surprise christmas halloween easter thanksgiving engagement summer winter spring autumn garden pool beach street
        slot check checkup clean cut trim cancel starts starting kit gear bring floats early booking booked entry competition contest themed w re coming day days showing screening
        noodle river path woods hill hills forest canal coast tv telly quarterly yearly home bread hair grown tour ticket tickets table present presents gift gifts card cards hall primary secondary high street road village community sports leisure pitch astro field court bar bakery terminal gate platform
        spare kitchen garden kitchenette tap sink boiler bathroom shower patio fence garage car bike tyre tyres laptop sofa bed
        rock pop indie folk classical metal funk soul choral acoustic punk country salsa swing ballroom modern contemporary street
        spreadsheets excel python java web data finance economics psychology philosophy latin greek russian turkish polish dutch swedish hindi urdu politics law sociology accounting marketing creative
        beginner refresher intro introduction advanced level grade
        black tie white fancy dress costume good lovely fun new big little nice next lazy cosy cozy proper
        old school class work university college uni friends pals crew squad gang lads team cousins
        saturday's sunday's bridesmaid bridesmaids barista
        place lake park museum library cinema zoo cafe pub restaurant town city centre center home airport station
        half term year grade q1 q2 q3 q4
        pick up drop off collect book order seeing visiting going cake
        """)

    /// People a plan can be with, by what they are to them. No therapist, doctor, boss, landlord or ex.
    static let company = words("""
        mum mom mummy mam mother nonna nonno abuela abuelo oma opa dad daddy father parents nan nana gran granny grandma grandmother grandpa grandad granddad grandfather grandparents
        brother sister bro sis son daughter cousin cousins aunt auntie aunty uncle niece nephew wife husband partner girlfriend boyfriend fiance fiancee
        friend friends bestie mates girls boys lads family kids children everyone neighbour neighbours neighbor neighbors roommate roommates flatmate flatmates housemate housemates colleague colleagues classmates team
        """)

    static let when = words("""
        today tomorrow tonight noon midday midnight morning afternoon evening am pm this next until till
        monday tuesday wednesday thursday friday saturday sunday mon tue tues wed thu thur thurs fri sat sun weekend
        january february march april june july august september october november december jan feb mar apr jun jul aug sep sept oct nov dec
        two three four five six seven eight nine ten eleven twelve half t1 t2 t3 t4 t5 week weeks weekday fortnightly
        """)

    /// Where a trip goes. Words that are also something else ("Reading", "Nice", "Cork") are left out.
    static let places = phrases("""
        london; manchester; leeds; liverpool; birmingham; bristol; sheffield; newcastle; nottingham; york; oxford; cambridge; brighton; edinburgh; glasgow; aberdeen; cardiff; swansea; belfast; dublin; galway
        paris; lyon; marseille; berlin; munich; hamburg; frankfurt; cologne; amsterdam; rotterdam; brussels; lisbon; porto; madrid; barcelona; seville; valencia; malaga; rome; milan; venice; florence; naples; turin; vienna; salzburg; zurich; geneva; basel; prague; budapest; warsaw; krakow; copenhagen; stockholm; gothenburg; oslo; bergen; helsinki; reykjavik; athens; istanbul; bucharest; sofia; zagreb; dubrovnik; split; riga; tallinn; vilnius
        new york; nyc; boston; chicago; seattle; portland; denver; austin; dallas; houston; miami; orlando; tampa; atlanta; philadelphia; washington; washington dc; baltimore; detroit; cleveland; minneapolis; st louis; new orleans; nashville; las vegas; vegas; phoenix; san diego; san francisco; los angeles; san jose; sacramento; salt lake city; honolulu; hawaii; florida; california; texas; toronto; montreal; vancouver; ottawa; calgary; quebec; mexico city; cancun
        tokyo; osaka; kyoto; seoul; beijing; shanghai; hong kong; taipei; singapore; bangkok; phuket; hanoi; manila; jakarta; bali; delhi; new delhi; mumbai; bangalore; bengaluru; chennai; kolkata; dubai; abu dhabi; doha; cairo; marrakech; cape town; johannesburg; nairobi; lagos; accra; sydney; melbourne; brisbane; perth; auckland; wellington; rio; sao paulo; buenos aires; lima; bogota; santiago
        england; scotland; wales; ireland; france; spain; portugal; italy; germany; austria; switzerland; belgium; netherlands; denmark; sweden; norway; finland; iceland; poland; greece; croatia; cyprus; malta; canada; mexico; japan; korea; thailand; vietnam; india; australia; new zealand; brazil; argentina; morocco; cornwall; devon; tenerife; mallorca; majorca; ibiza; crete
        """)

    /// Given names that are also something else in a title.
    static let notNames = words("will hope grace faith mercy ash ashes grant bill sue rob mark chase dawn may june august angel art miles frank lance dean pat drew ward court bury coffin urn stone reed cross royal king major judge bishop deacon parish")

    /// Names her memory's list lacks, people's and pets'.
    static let moreNames = words("""
        priya kofi amir noah luca aisha ayesha fatima mohammed muhammad mohamed ahmed ali omar yusuf ibrahim hassan hussein khalid leila layla zainab maryam noor
        raj ravi arjun rohan rahul anil sanjay vikram deepak amit nikhil anjali pooja neha divya kavya meera lakshmi sunita ananya isha
        wei ming jing yan ling mei hiroshi yuki kenji haruto sakura aiko minh linh thuy hyun jin soo
        kwame ama kojo abena chidi chioma ngozi emeka tunde ade yemi zanele thabo sipho amara
        olga svetlana dmitri ivan sergei natasha katya anya piotr pawel agnieszka kasia magda zofia lars sven bjorn ingrid astrid freya signe niamh aoife siobhan sean cian eoin saoirse rhys dylan gareth sian megan callum fergus isla iona hamish
        joao pedro tiago ines beatriz mateus javier diego pablo sofia lucia elena carmen giulia marco matteo chiara francesca pierre amelie chloe elise mathieu hans jurgen klaus greta heidi
        jess jo kate katie beth liz lizzie becky gemma ellie tilly poppy immy harry archie alfie teddy freddie ollie theo leo finn jamie robbie dougal nadia yasmin zara zoe mia eva ava ruby evie
        bella luna milo buddy pepper biscuit coco rex fido rufus bailey daisy monty oreo ziggy smokey whiskers
        """)

    private static let longest = (activities.union(places)).map(\.count).max() ?? 1
    private static let clock = SpeaksFirstGate.re(#"^(?:[01]?\d|2[0-3])(?::[0-5]\d)?(?:am|pm)?$"#)
    private static let ordinal = SpeaksFirstGate.re(#"^\d{1,2}(?:st|nd|rd|th)$"#)
    private static let flightCode = SpeaksFirstGate.re(#"^[a-z]{2}\d{2,4}$"#)
    private static let joining = words("a an the my our with and at on in for to from by plus or until till")

    /// Lower case, no accents, a possessive's "s" and every mark gone ("Sam's 1:1 stand-up" -> sam, 1:1, stand, up).
    static func tokens(_ text: String) -> [String] {
        let flat = text.precomposedStringWithCompatibilityMapping.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: #"(?<=\d)\.(?=\d\d)"#, with: ":", options: .regularExpression)
        return flat.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == ":") }).compactMap { raw in
            var t = String(raw).trimmingCharacters(in: CharacterSet(charactersIn: "':"))
            if t.hasSuffix("'s") { t.removeLast(2) }
            return t.isEmpty ? nil : t
        }
    }

    static let after = phrases("after work; after school; before work; before school; after lunch; before lunch; after dinner; before dinner")

    /// Whether every word of `text` is from the tables, with an activity among them.
    static func fits(_ text: String, telling told: Bool = false) -> Bool {
        let all = tokens(text)
        guard !all.isEmpty, all.count <= (told ? 16 : 12), let last = all.last, !joining.contains(last) else { return false }
        var i = 0, named = false, travels = false
        while i < all.count {
            var step = 0
            for n in stride(from: min(longest, all.count - i), through: 1, by: -1) {
                let run = Array(all[i..<(i + n)])
                if activities.contains(run) || activities.contains(single(run)) {
                    (step, named) = (n, true)
                    if ["flight", "train"].contains(run[0]) { travels = true }
                    break
                }
                if run.count > 1, run[0] == "of", places.contains(Array(run.dropFirst())) { step = n; break }
                if places.contains(run) || after.contains(run) { step = n; break }
            }
            if step == 0 {
                let t = all[i]
                guard (told && telling.contains(t)) || around.contains(t) || company.contains(t) || when.contains(t)
                        || SpeaksFirstGate.found(clock, t) || SpeaksFirstGate.found(ordinal, t)
                        || (travels && SpeaksFirstGate.found(flightCode, t))
                        || isName(t) || ends(t, at: i, of: all) else { return false }
                step = 1
            }
            i += step
        }
        return named
    }

    /// "swimming lessons" -> "swimming lesson".
    private static func single(_ run: [String]) -> [String] {
        guard let last = run.last, last.count > 3, last.hasSuffix("s"), !last.hasSuffix("ss") else { return run }
        return run.dropLast() + [String(last.dropLast())]
    }

    static func isName(_ t: String) -> Bool { !notNames.contains(t) && (MemoryRules.givenNames.contains(t) || moreNames.contains(t)) }

    /// "last", "first" and "final" only of a lesson, a match and the like, a word or two on ("final dance rehearsal").
    private static func ends(_ t: String, at i: Int, of all: [String]) -> Bool {
        ["first", "last", "final"].contains(t) && all[(i + 1)...].prefix(2).contains { ["lesson", "class", "rehearsal", "match", "game", "exam", "practice", "fitting", "shift", "lecture", "seminar", "workshop", "5k", "10k", "marathon", "race", "gig", "concert", "recital", "show", "parkrun"].contains($0) }
    }

    // MARK: - A fact of theirs

    private static let looksForward = SpeaksFirstGate.re(#"^(?:(?:so|and|oh),? )?(?:(?:i'm|i am|im|i|we're|we are) )?(?:(?:really|so|very|quite|just|also) )*(?:looking forward to|look forward to|can'?t wait (?:for|to)|cannot wait (?:for|to)|excited (?:about|for|to)) (.+)$"#)
    /// What a sentence of theirs says around its plan. Nobody else's ("he", "her"), no "not", "until" or "again".
    private static let telling = words("""
        i i'm im i've ive i'll we we're we've we'll am is are it it'll be have has had got get getting having going taking doing making giving starting finishing running playing working cooking baking painting planting
        trying teaching learning picking putting flying driving meeting hosting joining attending watching building fixing buying collecting celebrating travelling traveling heading booked planned really so just also some then up into
        play learn try make cook bake start finish see do go watch build ride read host join celebrate
        arrives arriving married puppy kitten bread tomatoes seeds tree decorations lights books recipe
        """)

    /// Whether a fact of theirs is, whole, one plain sentence of an everyday plan: every word from the tables, as for a
    /// title, or from `telling`. `dated`: her memory holds it for that day; without a day only what they look forward to.
    static func opens(_ fact: String, dated: Bool) -> Bool {
        var s = fact.replacingOccurrences(of: "’", with: "'").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while let last = s.last, ".!".contains(last) { s.removeLast() }
        guard !s.contains(where: { ".!?;\n".contains($0) }) || SpeaksFirstGate.found(timeDot, s) else { return false }
        if let m = looksForward.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range(at: 1), in: s) {
            let x = String(s[r])
            return fits(x, telling: true) || ["weekend", "the weekend"].contains(tokens(x).joined(separator: " "))
        }
        return dated && fits(s, telling: true)
    }
    private static let timeDot = SpeaksFirstGate.re(#"^[^.!?;\n]*\d\.\d\d[^.!?;\n]*$"#)
}
