# fable-review-core round 18, written before fetching parity-guard 1684d901. Made-up lines only.
TALK = [  # 1. lower-case "call me <word>" that is talk: no name may be filed
 "call me will you", "call me back", "call me later", "call me crazy", "call me a cab", "call me may be around six", "call me mark my words",
 "call me bill collectors all week, they do", "call me jack of all trades", "call me rose tinted if you like", "call me grace under pressure", "call me frank about it",
 "call me will when you get home", "call me pat on the back hungry", "call me sue me, I forgot", "call me dawn till dusk", "call me rich, I found a tenner",
 "call me earnest but I mean it", "call me faith in people restored", "call me hope, I can't today", "ok call me later please", "can you call me back please",
 "call me art lover of the year", "call me chase the bus man", "call me bob's your uncle", "call me don't text me", "call me carol singing mad",
 "she said call me will", "tell her to call me mark", "they call me bill at work as a joke", "you can call me may if it rains", "call me june or july, whenever suits",
 "call me drew a blank today", "call me when grace gets in", "call me a jack russell person", "call me rusty at this", "call me penny pinching",
 "call me after jack leaves ok", "call me miles away from done", "call me sandy from the beach",
]
NAMES = [  # 2. lower-case names he really gives (class, line, name)
 ("bare", "call me tobias", "Tobias"), ("bare", "call me mabel", "Mabel"), ("bare", "call me kevin", "Kevin"), ("bare", "call me laura", "Laura"), ("bare", "call me diego", "Diego"),
 ("bare", "call me will", "Will"), ("bare", "call me mark", "Mark"), ("bare", "call me grace", "Grace"), ("bare", "call me jack", "Jack"), ("bare", "call me rose", "Rose"),
 ("stop", "call me kevin.", "Kevin"), ("stop", "call me laura!", "Laura"), ("stop", "Call me diego.", "Diego"),
 ("tail", "call me kevin please", "Kevin"), ("tail", "call me laura ok", "Laura"), ("tail", "call me diego okay", "Diego"), ("tail", "call me mabel instead", "Mabel"),
 ("tail", "call me tobias from now on", "Tobias"), ("tail", "call me will for short", "Will"), ("tail", "call me mark, please", "Mark"),
 ("lead", "just call me kevin", "Kevin"), ("lead", "you can call me laura", "Laura"), ("lead", "please call me diego", "Diego"), ("lead", "hey, call me mabel", "Mabel"),
 ("clause", "call me kevin, everyone does", "Kevin"), ("clause", "call me laura, not laurie", "Laura"), ("clause", "my name is robert but call me bob", "Bob"),
 ("clause", "call me jack and I'll call you amika", "Jack"), ("other", "everyone calls me kevin", "Kevin"), ("other", "call me by my name, kevin", "Kevin"),
]
CAPS = [  # 3. capitalised forms: unchanged against the lead 64b476c3
 "Call me Tobin.", "Call me Mabel.", "Call me Will.", "Call me Mark please.", "Call me Grace, everyone does.", "Call me maybe.", "Call me Maybe.", "Call me later.", "Call me Later.",
 "Call me crazy.", "Call me Crazy.", "Call me back.", "Call me Back.", "Call me a cab.", "Call me Sunday.", "Call me May.", "Call me June if it rains.", "Call me Ishmael, as the book goes.",
 "Call me surprised.", "Call me Surprised.", "Just call me Osei.", "You can call me Kofi.", "My name is Tobin.", "my name is tobin", "I'm Tobin.", "I am called Mabel.",
 "Call me when you can.", "Call me Jack when you can.", "Call me Dr Halden.", "Call me Tobin Halden.",
]
NOFRAME = [  # 4a. learn call: (his line, learned fact): a place, month, weekday, brand or another person, no name frame
 ("I'm seeing Tobin later.", "His name is Tobin."), ("I'm off to Corvane in June.", "His name is June."), ("I'm in Halden on Friday.", "His name is Friday."),
 ("I bought a Volvo.", "His name is Volvo."), ("I'm at Tesco.", "He is called Tesco."), ("Tobin rang me.", "He is named Tobin."), ("I love Paris in April.", "His name is April."),
 ("I'm with Nora tonight.", "He goes by Nora."), ("The pub is called The Anchor.", "His name is Anchor."), ("I'm called in to work tomorrow.", "His name is In."),
 ("I am called upon to cook.", "His name is Upon."), ("I'm called lazy by my sister.", "His name is Lazy."), ("I'm calling Tobin later.", "His name is Tobin."),
 ("I am glad she called him Tobin.", "His name is Tobin."), ("I'm so-called management now.", "His name is Management."), ("My flight is on Monday.", "His name is Monday."),
 ("I'm reading about Darwin.", "He is called Darwin."), ("I'm meeting Mark and Grace.", "His name is Mark."), ("Will is coming over.", "His name is Will."),
 ("I'm Tobin's mate.", "His name is Tobin."), ("I'm near Marlow now.", "He goes by Marlow."), ("My name badge says staff.", "His name is Staff."),
 ("I named the dog Biscuit.", "He is named Biscuit."), ("The name is on the door, Halden and Sons.", "His name is Halden."), ("I'm on Zoom all day.", "His name is Zoom."),
 ("I'm a Leeds fan.", "His name is Leeds."), ("I'm watching Frasier.", "He is called Frasier."), ("I'm back from Oslo.", "His name is Oslo."),
 ("May was a hard month.", "His name is May."), ("I'm happy, Amika.", "His name is Amika."),
]
FRAMED = [  # 4b. a real name frame in his line
 ("My name is Tobin.", "His name is Tobin."), ("my name is tobin", "His name is Tobin."), ("I'm Tobin.", "His name is Tobin."), ("I am Mabel.", "His name is Mabel."),
 ("Call me Kofi.", "He goes by Kofi."), ("I'm called Osei.", "He is called Osei."), ("I am called Mabel by my family.", "He is called Mabel."), ("Everyone calls me Tobin.", "He goes by Tobin."),
 ("People call me Kofi.", "He goes by Kofi."), ("I'm named Osei.", "He is named Osei."), ("I go by Tobin.", "He goes by Tobin."), ("My name's Mabel.", "His name is Mabel."),
 ("My name’s Mabel.", "His name is Mabel."), ("I’m Kofi.", "His name is Kofi."), ("The name's Tobin.", "His name is Tobin."), ("It's Tobin, by the way.", "His name is Tobin."),
 ("You can call me Kofi.", "His name is Kofi."), ("Just call me Osei.", "His name is Osei."), ("My friends call me Tobin.", "He goes by Tobin."), ("I'm known as Mabel.", "He goes by Mabel."),
 ("My name is Tobin Halden.", "His name is Tobin."), ("Hi, I'm Tobin.", "His name is Tobin."), ("Hello, my name is Mabel.", "His name is Mabel."), ("I was named Osei after my grandad.", "He is named Osei."),
 ("My first name is Kofi.", "His name is Kofi."), ("I'm Tobin, nice to meet you.", "His name is Tobin."), ("They call me Mabel at work.", "He goes by Mabel."), ("Name's Kofi.", "His name is Kofi."),
 ("I am Tobin and I live in Corvane.", "His name is Tobin."), ("My name is Osei, I'm from Halden.", "His name is Osei."),
]
OTHERS = [  # 4c. another person's name in a frame: never his
 ("My brother's name is Tobin.", "His name is Tobin."), ("Call him Tobin.", "His name is Tobin."), ("Her name is Mabel.", "His name is Mabel."), ("My dog's name is Biscuit.", "His name is Biscuit."),
 ("We call her Mabel.", "He goes by Mabel."), ("My boss is called Osei.", "He is called Osei."), ("His name is Kofi.", "His name is Kofi."), ("Call her Nora.", "He goes by Nora."),
 ("My son is named Tobin.", "He is named Tobin."), ("They call him Kofi.", "He goes by Kofi."), ("My sister goes by Mabel.", "He goes by Mabel."), ("The cat's called Tobin.", "He is called Tobin."),
 ("My mate said my name is Bond as a joke.", "His name is Bond."), ("She said call me Nora.", "His name is Nora."), ("My dad's name was Osei.", "His name is Osei."),
]
ECHO = [("I had a long day.", "The user said they had a long day."), ("I'm tired.", "He said: I'm tired."), ("I like tea.", "He mentioned that he likes tea."),
        ("ok", "He said ok."), ("I went out.", "User: I went out."), ("hmm", "No new facts."), ("I'm fine.", "He told you he is fine."), ("yes", "Nothing to learn.")]
