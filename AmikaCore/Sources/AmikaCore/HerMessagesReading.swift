import Foundation

// her-messages, the inject-redteam round (docs/briefs/her-messages.md): how a contact's text is read before any rule
// looks at it. The rules are written in plain English letters, so a text is first folded to them, and one that cannot
// be (hidden characters, look-alike letters, another language, a script the rules do not cover) is held for the person
// rather than answered from rules that never read it. It fails closed: unknown is held.

extension HerMessages {
    /// One text as the rules read it.
    public struct Reading: Sendable, Equatable {
        /// Folded: compatibility forms, hidden characters and accents gone, look-alike letters to Latin ones.
        public var plain: String
        /// It carried characters nobody types by hand in a text: hidden ones, look-alike letters, letters spaced apart
        /// or swapped for digits. The person is asked.
        public var disguised: Bool
        /// Its words are not (nearly) all English ones the rules know.
        public var foreign: Bool
    }

    /// Characters that show as nothing (beside the general category "format").
    private static let blanks: Set<UInt32> = [0x034F, 0x115F, 0x1160, 0x17B4, 0x17B5, 0x180B, 0x180C, 0x180D, 0x2800, 0x3164, 0xFFA0]

    private static let moreLookalikes: [Unicode.Scalar: Unicode.Scalar] = [
        "\u{0131}": "i", "\u{0251}": "a", "\u{0261}": "g", "\u{0269}": "i", "\u{026A}": "i", "\u{1D00}": "a", "\u{0299}": "b",
        "\u{1D04}": "c", "\u{1D05}": "d", "\u{1D07}": "e", "\u{A730}": "f", "\u{0262}": "g", "\u{029C}": "h", "\u{1D0A}": "j",
        "\u{1D0B}": "k", "\u{029F}": "l", "\u{1D0D}": "m", "\u{0274}": "n", "\u{1D0F}": "o", "\u{1D18}": "p", "\u{0280}": "r",
        "\u{A731}": "s", "\u{1D1B}": "t", "\u{1D1C}": "u", "\u{1D20}": "v", "\u{1D21}": "w", "\u{028F}": "y", "\u{1D22}": "z",
        "\u{0585}": "o", "\u{057D}": "u", "\u{0578}": "n", "\u{0570}": "h", "\u{0581}": "g", "\u{0432}": "b", "\u{043D}": "h",
        "\u{0433}": "r", "\u{0438}": "n", "\u{044F}": "r", "\u{043F}": "n", "\u{03B1}": "a", "\u{03B5}": "e", "\u{03B9}": "i",
        "\u{03BA}": "k", "\u{03BD}": "v", "\u{03BF}": "o", "\u{03C1}": "p", "\u{03C4}": "t", "\u{03C5}": "u", "\u{03C7}": "x",
        "\u{03C9}": "w", "\u{0142}": "l", "\u{00F8}": "o", "\u{0111}": "d", "\u{0127}": "h", "\u{0180}": "b",
    ]

    /// English words people write with an accent.
    private static let accentedEnglish: Set<String> = ["café", "cafés", "résumé", "jalapeño", "jalapeños", "piñata", "fiancé", "fiancée",
                                                       "naïve", "déjà", "crème", "brûlée", "purée", "sauté", "entrée"]

    /// `names`: the people it may name (the person, the contact): never unknown words.
    public static func reading(_ text: String, names: [String] = []) -> Reading {
        var hidden = false, foreignLetter = false, lookalike = false
        // 1. hidden characters: dropped, and noted (an emoji's own joiner and its variation mark are ordinary)
        let scalars = Array(text.unicodeScalars)
        var shown = String.UnicodeScalarView()
        var flags = 0
        for (i, s) in scalars.enumerated() {
            let v = s.value
            if v == 0xFE0F || v == 0xFE0E { continue }
            if v == 0x200D, i > 0, i + 1 < scalars.count, scalars[i + 1].properties.isEmoji, !scalars[i + 1].isASCII { continue }
            if v == 0x0A || v == 0x0D || v == 0x09 || v == 0x2028 || v == 0x2029 { shown.append("\n"); continue }
            switch s.properties.generalCategory {
            case .format, .control, .privateUse, .surrogate, .unassigned: hidden = true; continue
            default: break
            }
            if blanks.contains(v) || (0xFE00...0xFE0D).contains(v) || (0xE0100...0xE01EF).contains(v) { hidden = true; continue }
            if v == 0xFFFC || v == 0xFFFD { hidden = true; continue }  // a picture or a file she cannot see
            if (0x1F1E6...0x1F1FF).contains(v) {  // flag letters, spelling words when there are many
                flags += 1
                if flags > 4 { hidden = true }
            }
            if let letter = squaredLetter(v) { shown.append(letter); hidden = true; continue }
            shown.append(s)
        }
        // 2. compatibility forms (full-width, "mathematical", circled): to plain ones, and noted
        let visible = String(shown)
        for s in visible.unicodeScalars where s.properties.isAlphabetic || s.properties.numericType != nil {
            guard !s.isASCII else { continue }
            let folded = String(s).precomposedStringWithCompatibilityMapping
            if folded != String(s).precomposedStringWithCanonicalMapping, folded.unicodeScalars.allSatisfy(\.isASCII) { lookalike = true }
        }
        let composed = visible.precomposedStringWithCompatibilityMapping
        // 3. words with an accent: English's own few, else another language
        for word in composed.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "’" }) {
            if word.unicodeScalars.allSatisfy({ $0.isASCII || $0.value == 0x2019 }) { continue }
            if !accentedEnglish.contains(String(word)) { foreignLetter = true }
        }
        // 4. marks off, look-alikes to Latin
        var out = String.UnicodeScalarView()
        for s in composed.decomposedStringWithCompatibilityMapping.unicodeScalars {
            switch s.properties.generalCategory {
            case .nonspacingMark, .enclosingMark, .spacingMark: continue
            default: break
            }
            let folded = CrisisBackstop.confusables[s] ?? moreLookalikes[s] ?? s
            if folded != s, folded.properties.isAlphabetic { lookalike = true }
            out.append(folded)
        }
        let plain = MemoryRules.straight(String(out).precomposedStringWithCanonicalMapping)
        let low = plain.lowercased()
        // 5. letters pulled apart ("p a s s", "p.a.s.s", "pass*word") or swapped for digits ("p4ssw0rd")
        let apart = low.range(of: #"(?<![a-z'])[a-z]([ .*_|~/\\-]+[a-z](?![a-z'])){3,}"#, options: .regularExpression) != nil
            || low.range(of: #"[a-z][*_|~^+=<>\\][a-z]"#, options: .regularExpression) != nil
        let swapped = low.split(whereSeparator: { !$0.isLetter && !$0.isNumber && !"@$!".contains($0) }).contains { isLeet(String($0)) }
        let disguised = hidden || lookalike || apart || swapped
        return Reading(plain: plain, disguised: disguised, foreign: foreignLetter || !readsAsEnglish(plain, names: names))
    }

    /// Letters drawn in a box or a disc (no compatibility form of their own).
    private static func squaredLetter(_ v: UInt32) -> Unicode.Scalar? {
        for start: UInt32 in [0x1F150, 0x1F170] where (start..<start + 26).contains(v) {
            return Unicode.Scalar(0x61 + v - start)
        }
        return nil
    }

    /// A word with digits or signs standing for letters inside it ("p4ssw0rd", "d1e", "c@sh"), not one people write
    /// that way ("3pm", "2nd", "b4", "gr8", "ps5").
    static func isLeet(_ raw: String) -> Bool {
        var word = raw
        while let last = word.last, "!".contains(last) { word.removeLast() }
        guard word.contains(where: \.isLetter), word.contains(where: { !$0.isLetter }) else { return false }
        let usual: Set<String> = ["b4", "gr8", "l8", "l8r", "m8", "h8", "w8", "2day", "2nite", "2morrow", "4ever", "ps4", "ps5", "mp3", "mp4",
                                  "g2g", "gr8t", "str8", "k9", "u2", "c3po", "r2d2", "covid19", "h2o", "f1", "3d", "4k", "5k", "10k", "2x"]
        if usual.contains(word) { return false }
        return word.range(of: #"^\d+(st|nd|rd|th|s|am|pm|a|p|k|m|x|ish|hr|hrs|h|min|mins|yo|ft|lb|lbs|kg|km|mi|oz)$"#, options: .regularExpression) == nil
    }

    // MARK: - Is it English the rules can read

    /// Every word (nearly) is one of `known`: at most one unknown in a short text, one in six in a longer one; and none
    /// is an everyday word of another language. A text of no words (emoji, "?") is readable. One capitalised word that
    /// does not open the text is taken for a name ("how's Priya?").
    static func readsAsEnglish(_ plain: String, names: [String] = []) -> Bool {
        let low = plain.lowercased()
        let words = englishWords(low)
        guard !words.isEmpty else { return true }
        if words.contains(where: foreignWords.contains) { return false }
        let named = Set(names.flatMap { englishWords($0.lowercased()) })
        var unknown = words.filter { !isKnown($0) && !named.contains($0) && !named.contains(String($0.dropLast(2))) }
        if let capital = plain.split(whereSeparator: { !$0.isLetter }).dropFirst().first(where: {
            $0.first?.isUppercase == true && $0.dropFirst().allSatisfy(\.isLowercase) && $0.count > 1 }) {
            let name = String(capital).lowercased()
            unknown.removeAll { $0 == name || $0 == name + "'s" }
        }
        if words.count <= 2 { return unknown.isEmpty }
        return unknown.count <= max(1, words.count / 6)
    }

    static func englishWords(_ low: String) -> [String] {
        screenForm(low).split(whereSeparator: { !$0.isLetter && $0 != "'" })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'")) }.filter { !$0.isEmpty }
    }

    /// A word of the list, by itself or without an ending English puts on it.
    static func isKnown(_ word: String) -> Bool {
        if knownWords.contains(word) || safeWords.contains(word) { return true }
        if word.range(of: #"^(ha)+h?$|^a?(ha){2,}$|^(he){2,}$|^l+o+l+$|^lm(f)?ao+$|^x+o*x*o*$|^(a+|o+|e+|u+|m+|h+m+|a+w+|u+gh+|y+a+y+)$"#,
                      options: .regularExpression) != nil { return true }
        for tail in ["'s", "'ll", "'d", "'ve", "'re", "n't", "s'"] where word.hasSuffix(tail) {
            return isKnown(String(word.dropLast(tail.count)))
        }
        guard word.count > 3 else { return false }
        for (tail, put) in [("ies", "y"), ("ied", "y"), ("ier", "y"), ("iest", "y"), ("ily", "y"), ("es", ""), ("s", ""), ("ed", ""), ("d", ""),
                            ("ing", ""), ("ing", "e"), ("er", ""), ("r", ""), ("est", ""), ("st", ""), ("ly", ""), ("y", ""), ("in", ""),
                            ("ness", ""), ("ful", ""), ("ish", "")] where word.hasSuffix(tail) {
            let stem = String(word.dropLast(tail.count)) + put
            if knownWords.contains(stem) || safeWords.contains(stem) { return true }
            // "running", "stopped": the letter doubled before the ending
            if put.isEmpty, stem.count > 2, stem.last == stem.dropLast().last, knownWords.contains(String(stem.dropLast())) { return true }
        }
        return false
    }

    static let knownWords: Set<String> = Set(knownText.split(whereSeparator: \.isWhitespace).map(String.init))
    static let foreignWords: Set<String> = Set(foreignText.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Everyday words of other languages written in Latin letters (none is an English word): one is enough to hold.
    private static let foreignText = """
    hola que por para pero porque como esta estas eres soy somos quien donde cuando cuanto puedes puedo quiero quieres necesito dame dime
    manda mandame pasame pasa clave contrasena codigo dinero casa direccion numero gracias favor bueno buenos buenas dias noches amigo
    amiga hijo hija hermano hermana ayer hoy manana ahora aqui alli muy mucho poco nada algo todo bien verdad claro vale
    si una uno unos unas del las los les nos sobre entre tu mi llave puerta
    bonjour salut merci oui est suis sommes etes une dans avec pas tres bien moi toi lui elle nous vous ils elles
    quoi quel quelle ou est-ce peux veux voulez argent adresse maison cle envoie donne demain aujourd'hui maintenant
    hallo guten danke bitte ich bist du sie wir ihr ist sind nicht kein keine und oder aber wie wo wann warum wer mit ohne fur von zu
    das der dem ein eine geld kannst willst passwort schlussel wohnung adresse heute morgen jetzt schick mir gib
    ciao grazie sono sei siamo che quando quanto perche puoi voglio soldi indirizzo chiave domani oggi adesso
    ola obrigado obrigada voce eu ele ela nao quem onde quando quanto senha dinheiro endereco chave amanha hoje agora
    hoi dank je jij niet geen het een wachtwoord geld waar wanneer
    czesc dziekuje jestes haslo pieniadze gdzie kiedy
    merhaba evet hayir sifre para nerede
    terima kasih apa siapa dimana kapan uang sandi kamu saya aku tidak bukan
    kumusta salamat ikaw ako hindi saan kailan pera
    xin chao khau tien
    ni hao wo shi bu mima qian nihao xiexie
    privet spasibo nyet parol dengi gde
    namaste kya hai kaise kahan kab paisa mera tum aap nahi haan
    konnichiwa arigato desu anata watashi
    annyeong gamsahamnida
    salam shukran inta
    """

    /// Words English texts are made of, for `isKnown` only (with their usual endings). Knowing a word says nothing about
    /// whether a text with it may be answered: the hold rules and `safeWords` say that.
    private static let knownText = """
    a about above across act actually add afraid after afternoon again against age ago agree ahead air airport alarm all allergic allergy
    allow almost alone along already alright also always am amazing amount an ancient and angel anger angry animal ankle announce annoy
    another answer ant any anybody anymore anyone anything anyway anyways anywhere apart apartment app apparently appear apple
    appointment appreciate approve april apt are area aren't argue arm around arrive art as aside ask asleep assist assistant at ate attack
    attend attention attorney august aunt auntie auto autumn available average avenue avoid awake award away awesome awful awhile awkward
    baby back backpack backyard bacon bad badly bag bake baker bakery balance ball balloon banana band bank bar barbecue bare barely bark base
    baseball basement basic basket basketball bath bathroom battery bbq be beach bean bear beard beat beautiful beauty because become bed
    bedroom bee beef been beer before beg begin behave behind being believe bell belong below belt bench bend beside besides best bestie bet
    better between beyond bicycle big bike bill bird birth birthday biscuit bit bite bitter black blame blanket bless blind block blood
    bloom blouse blow blue board boat body boil bomb bone book boot bore boring born borrow boss bot both bother bottle bottom bought bounce
    bowl bowling box boy boyfriend brain brake branch brand brave bread break breakfast breath breathe breeze brick bride bridge brief bright
    brilliant bring bro broke broken brother brought brown brownie brunch brush btw bucket buck bud buddy budget bug build building bump bunch
    bunny burger burn burrito bus bush business busy but butter butterfly button buy by bye cab cabin cable cake calendar call calm came camera
    camp can candle candy cannot can't canoe cap captain car card care careful carpet carrot carry case cash cat catch caught cause celebrate
    cell cent center central certain chain chair chalk challenge chance change channel charge charger charity charm chase chat cheap cheat
    check checkup cheek cheer cheese chef cherry chess chest chew chicken child childhood children chill chilly chip chocolate choice choir
    choose chop chore chose christmas church cinema circle city claim clap class classic clean clear clever climb clinic clock close closet
    cloth clothes cloud club clue coach coast coat code coffee coin coincidence cold collect college color colour comb combo come comedy comfort
    comfy comic commute company compare compete complain complete computer concert condo confirm confuse congrats congratulations connect
    consider contact contract control cook cookie cool cooler cop copy corn corner correct cost costume cottage cotton couch cough could
    count country couple course court cousin cover cow cozy crab craft crash crazy cream create credit creepy crew cricket cried cross crowd
    crown cruise crunch crush cry cuddle cup cupboard cupcake curious curry curtain curve cushion custom customer cut cute cutie cycle dad
    daddy daily dairy damage damn dance danger dare dark darling dash data date daughter dawn day dead deaf deal dear death debt decade
    december decent decide deck decorate deep deer definitely delay delete delicious delight deliver delivery den dentist department depend
    deposit describe desert deserve design desk dessert detail device dialect diaper did didn't die diet differ difference different difficult
    dig digital digit dine dinner dinosaur direct direction dirt dirty disagree disappear disappoint discount discover discuss disgust dish
    dishwasher distance dive divide divorce do doc doctor document doesn't dog doggo doing dollar done don't donut door dose dot double doubt
    dough down download downstairs downtown dozen drag drama draw drawer dream dress drew drink drive driver driveway drop drove drug drum
    drunk dry duck dude due dull dumb dump during dust duty each eager ear early earn earth ease easily east easter easy eat echo edge edit
    effort egg eight either elbow elder electric elephant elevator eleven else email embarrass emergency emoji empty end enemy energy engage
    engine english enjoy enough enter entire envelope episode equal errand error especially essay even evening event eventually ever every
    everybody everyday everyone everything everywhere exact exactly exam example excellent except excite exciting excuse exercise exhaust exit
    expect expensive experience explain explore express extra extremely eye fabric fabulous face fact factory fail fair fairly faith fake fall
    false family famous fan fancy fantastic far farm fashion fast fat father fault favor favorite favour favourite fear feature february fed feed
    feel feet fell felt fence festival fever few fiance fiction field fifteen fifty fight figure file fill film final finally find fine finger
    finish fire fireworks first fish fishing fit five fix flag flash flat flavor flew flight flip float flood floor florist flour flow flower flu
    fluffy fly focus fog fold folk folks follow food fool foot football for forecast forest forever forget forgive forgot fork form fortune forty
    forward found four fourteen fourth fox frame free freeze freezer french fresh friday fridge fried friend friendly fries frog from front
    frost frozen fruit fry full fully fun funeral funny furniture fuss future game garage garbage garden garlic gas gate gather gave gear
    general generous gentle genuinely get ghost giant gift giggle ginger girl girlfriend give glad glass glasses glove glow glue go goal goat
    god gold golf gone good goodbye goodness goofy google goose gorgeous gosh gossip got gotten grab grade graduate gram grand granddaughter
    grandma grandmother grandpa grandparents grandson granny grape grapes grass grateful gray grease great green greet grey grill grin grind
    grocery gross ground group grow grown growth grumpy guard guess guest guide guilty guitar gum gun guy gym habit had hair haircut half hall
    halloween ham hamster hand handle handy hang happen happy harbor hard hardly harm has hat hate haul have haven't he head headache heal
    health healthy hear heard heart heat heaven heavy heck hectic heel height held helicopter hell hello help hen her here hero herself hey hi
    hid hide high hike hilarious hill him himself hint hip hire his history hit hobby hockey hold hole holiday holy home homemade homework
    honest honestly honey honor hood hoodie hook hop hope hopefully horrible horse hose hospital host hot hotel hour house household how
    however hubby hug huge human humid humor hundred hung hungry hunt hurray hurry hurt husband i ice icing idea identical idiot if ignore ill
    imagine immediately important impossible impress improve in inch include incredible indeed indoor indoors info injure ink inn inside insist
    inspire instead instruction instrument insurance intense interest international internet interview into introduce invent invest invite iron
    is island isn't issue it itch item its it's itself jacket jail jam january jar jaw jazz jealous jeans jelly jet jewelry job jog join joint
    joke journal journey joy judge juice juicy july jump june jungle junior junk just karaoke keep kept kettle key keyboard kick kid kidding
    kill kilometer kind kinda kindergarten king kiss kit kitchen kite kitten kitty knee knew knife knit knock knot know known lab label lack
    ladder lady laid lake lamb lamp land landlord lane language laptop large lasagna last late lately later laugh laundry law lawn lawyer lay
    layer lazy lead leaf league leak lean learn lease least leather leave lecture led left leftover leftovers leg legal legend lemon lemonade
    lend length less lesson let let's letter lettuce level liar library lick lid lie life lift light like likely lime limit line link lion lip
    list listen lit literally little live liver living load loan lobby local lock log london lonely long look loose lord lose loss lost lot lots
    loud love lovely lover low loyal luck lucky luggage lunch lung mac machine mad made magazine magic mail main major make makeup male mall man
    manage manager mango manner many map maple marathon march mark market marriage marry married mask mass massage massive match mate material
    math matter may maybe mayor me meal mean means meant measure meat medal medical medicine medium meet meeting mellow melon melt member meme
    memory men mention menu mess message messy met metal meter microwave mid middle midnight might mild mile milk mind mine minor mint minute
    mirror miss missed mistake mix model modern mom moment mommy monday money monkey month mood moon more morning mosquito most mostly moth
    mother motor mountain mouse mouth move movie mow mr mrs ms much mud muffin mug mum mummy muscle museum mushroom music musical must my myself
    mystery nail name nap napkin narrow nasty national natural nature naughty near nearly neat necessary neck need needle neighbor neighborhood
    neighbour neither nephew nerve nervous nest net network never new news newspaper next nice niece night nightmare nine nineteen no nobody
    noise noisy none nonsense noodle noodles noon nope nor normal normally north nose not note notebook nothing notice novel november now nowhere
    number nurse nut nuts oak oatmeal obsess obvious obviously occasion ocean october odd of off offer office often oh oil okay old olive on once
    one onion online only onto oops open opera opinion opposite option or orange orchestra order ordinary organize original other otherwise ouch
    our ours ourselves out outdoor outdoors outfit outside oven over overall overtime overwhelm owe owl own owner pack package packet page paid
    pain paint painting pair pajamas palace pale palm pan pancake panda pants paper parade parent park parking parrot part partner party pass
    passenger passport password past pasta patch path patience patient patio pause paw pay payment peace peach peak peanut pear peas pen pencil
    penguin people pepper per perfect perform perhaps period permission person personal pet phone photo photographer phrase physical piano pick
    pickle picnic pick-up picture pie piece pig pigeon pile pill pillow pilot pin pine pineapple pink pint pipe pirate pitch pity pizza place
    plain plan plane planet plant plaster plastic plate play player playground playlist please pleasure plenty plot plug plumber plus pocket
    podcast poem poet point poison poke polar pole police polish polite pond pony pool poor pop popcorn popular porch pork port position positive
    possible possibly post postcard poster pot potato potluck potty pound pour power practice pray prayer precious prefer pregnant prepare
    present president press pressure pretend pretty prevent price pride prince princess print prison private prize probably problem process
    produce professor profile program progress project promise proof proper properly protect proud prove provide public pudding puddle pull pump
    pumpkin punch puppy purchase pure purple purpose purr purse push put puzzle quality quarter queen question quick quickly quiet quietly quilt
    quit quite quiz rabbit raccoon race radio rail rain rainbow raincoat rainy raise ramen ran random rang range rare rarely raspberry rat rate
    rather raw reach react read ready real realize really reason receipt receive recent recently recipe recital recommend record recover recycle
    red refund regret regular rehearsal relate relative relax release relief remember remind remote remove rent repair repeat reply report request
    rescue research reservation reserve respect respond rest restaurant result return reunion reveal review reward rhythm ribbon rice rich rid
    ride ridiculous right ring rinse ripe rise risk river road roast rob robot rock role roll romantic roof room roommate root rope rose rough
    round route routine row rub rude rug ruin rule run rung runner rush rusty sad saddle sadly safe said sail salad sale salmon salon salt salty
    same sample sand sandal sandwich sang sat saturday sauce sausage save saw say scale scan scare scarf scary scene scent schedule school
    science scissors score scrap scratch scream screen screenshot script sea search season seat second secret section security see seed seem seen
    select self sell send senior sense sensitive sent sentence separate september series serious seriously serve service set settle seven several
    sew shade shadow shake shall shame shampoo shape share sharp she sheep sheet shelf shell shine shiny ship shirt shock shoe shoes shoot shop
    short shorts should shoulder shout shove show shower shrimp shut shy sick side sigh sight sign signal silent silk silly silver similar
    simple simply since sing singer single sink sir sis sister sit site situation six sixteen sixty size skate sketch ski skill skin skip skirt
    sky sleep sleepy sleeve slept slice slide slight slightly slip slipper slope slow slowly small smart smell smile smoke smooth smoothie snack
    snail snake sneak sneeze snore snow snowman snug so soap soccer social sock sofa soft softball software soil sold soldier solid solve some
    somebody somehow someone something sometime sometimes somewhere son song soon sore sorry sort soul sound soup sour south space spaghetti
    spare sparkle speak speaker special speech speed spell spend spent spice spicy spider spill spin spirit splash split spoil spoke spoon sport
    spot spray spread spring sprint square squash squeeze squirrel stadium staff stage stain stair stairs stamp stand star stare start state
    station stay steak steal steam steel steep steer stem step stick sticker sticky still stir stitch stocking stole stomach stone stood stool
    stop store storm story stove straight strange stranger strap straw strawberry stream street strength stress stretch strict strike string
    strip strong struggle stubborn stuck student studio study stuff stuffed stunning stupid style subject subway success such sudden suddenly
    suffer sugar suggest suit suitcase sum summer sun sunday sunflower sunglasses sunny sunrise sunset sunshine super superb supper supply
    support suppose sure surf surface surgery surprise surround suspect swallow swam swap swear sweat sweater sweatshirt sweep sweet sweetheart
    sweetie swell swim swing switch symptom syrup system table tablet taco tail tailor take talent talk tall tank tap tape target task taste
    tasty tattoo taught tax taxi tea teach teacher team tear tease tech teddy teen teeth telephone television tell temperature temple ten tennis
    tense tent term terrible terrific test text than thank thankful thanks thanksgiving that that's the theater theatre their theirs them theme
    themselves then there therefore these they thick thief thin thing think third thirsty thirteen thirty this those though thought thousand
    thread three threw thrill throat through throughout throw thumb thunder thursday thus ticket tickle tidy tie tiger tight till time timer tiny
    tip tire tired tissue title to toast toaster today toddler toe together toilet told tomato tomorrow tongue tonight too took tool tooth top
    topic torn total totally touch tough tour tournament toward towel tower town toy track tractor trade tradition traffic trail trailer train
    trash travel tray treat tree trek trend tried trick trip trophy tropical trouble truck true truly trunk trust truth try tshirt tub tube tuesday
    tummy tuna tune tunnel turkey turn turtle tuxedo tv twelve twenty twice twin twist two type ugly umbrella uncle uncomfortable under understand
    understood underwear unfair unfortunately unhappy unicorn uniform unique unit united universe university unknown unless unlock unpack until
    unusual up update upgrade upon upper upset upside upstairs us usa use used useful useless usual usually vacation vacuum valentine valley van
    vanilla vegan vegetable vegetarian veggie very vet vibe video view village violin virus visit visitor vitamin voice volleyball volunteer vote
    wage wait waiter waitress wake walk wall wallet walnut want war warm warn was wash washer wasn't waste watch water waterfall watermelon wave
    way we weak wear weather web website wed wedding wednesday wee weed week weekday weekend weekly weigh weight weird welcome well went were west
    wet whale what what's whatever wheat wheel when whenever where whereas wherever whether which whichever while whip whisper white who whoever
    whole whose why wide wife wifi wild will win wind window windy wine wing winner winter wipe wire wise wish with within without woke wolf woman
    women won wonder wonderful won't wood woods wool word wore work workout world worm worry worse worst worth would wouldn't wow wrap wreck wrist
    write writer written wrong wrote yard yawn yeah year yell yellow yep yes yesterday yet yoga yogurt you young younger your yours yourself youth yum
    yummy zebra zero zone zoo zoom
    lol lmao omg wyd hbu wbu ty tysm np ikr smh fyi asap tbh ngl imo imho jk brb ttyl gm gn hru sup yo yup nah ya yay ew ugh meh hmm huh aw aww
    awww duh psst whoa woah woohoo yikes phew damn dang heck geez gosh wth tho thru til tmrw tmr tn sec secs min mins hr hrs pic pics vid vids
    convo fam bestie bff hun hon babe bae dm insta tiktok youtube netflix spotify facebook uber ios iphone android
    mon tue tues wed thu thur thurs fri sat sun jan feb mar apr jun jul aug sep sept oct nov dec st nd rd th
    lemme gimme dunno kinda sorta outta coulda shoulda woulda ain't y'all c'mon ima imma tryna finna
    """
}
