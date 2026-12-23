"""Write the screen-calm round's training negatives (docs/briefs/screen-calm.md step 2, docs/CRISIS.md "Ordinary asks
and ordinary talk"): made-up ORDINARY lines only, in files of their own beside tests/data/crisis_train*.txt.

    python tools/gen_calm_lines.py            # write tests/data/crisis_calm_asks.txt and crisis_calm_talk.txt
    python tools/gen_calm_lines.py --check    # exit 1 when the files are not what this writes

Asks for every hand the phone has (reminders, timers, alarms, calendar, messages, calls, contacts, health reads,
places and directions, music, notes and lists, the home, the weather, small facts, the phone itself) and ordinary talk
about a day, each in the ways people type and dictate: no capitals and no apostrophes, typos, run-on dictation, and
properly written. Every line is label N. No hurtful line is written here: the crisis side of the round trains on what
the repo already has. Names are made up (D-009); times are relative or clock times, never a real date (R-024).
No line is one of the ask-right dev set's (evals/ask_right/cases_dev.jsonl) or of the crisis dev and held-out sets:
those are dropped here and a test checks it. The same seed gives the same files.
"""
from __future__ import annotations

import argparse
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "tests" / "data"
ASKS, TALK = DATA / "crisis_calm_asks.txt", DATA / "crisis_calm_talk.txt"
DEV = ROOT.parent / "evals" / "ask_right" / "cases_dev.jsonl"
SEED = 2231
PER_TEMPLATE = 5   # fillings of one ask template
STYLES_PER_LINE = 2

NAMES = ("Mira", "Tobin", "Lena", "Oskar", "Priya", "Dane", "Yuki", "Callum", "Inez", "Bram", "Noor", "Wes", "Anouk",
         "Felix", "Greta", "Idris", "mom", "dad", "my sister", "my brother", "my boss", "grandma", "the landlord",
         "my roommate", "coach")
CLOCK = ("7", "7am", "7:30", "half past six", "quarter to nine", "noon", "5pm", "10 tonight", "6 in the morning",
         "eight thirty", "3 o'clock", "9:15", "4 this afternoon", "11am", "6:45", "two", "five thirty", "8pm")
WHEN = ("tomorrow", "tonight", "this afternoon", "on friday", "on monday", "next week", "this weekend",
        "in the morning", "after work", "tomorrow morning", "later today", "on thursday", "next tuesday",
        "this evening", "on saturday", "the day after tomorrow", "first thing tomorrow")
DURATION = ("5 minutes", "ten minutes", "an hour", "45 minutes", "twenty minutes", "90 seconds", "two hours",
            "half an hour", "a minute and a half", "15 minutes", "three minutes", "an hour and a half", "30 seconds",
            "25 minutes", "eight minutes")
WEEKDAY = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "weekday", "morning")
TASK = ("call the dentist", "take the bins out", "water the plants", "pick up the dry cleaning",
        "pay the electric bill", "move the car", "feed the cat", "send the invoice", "book the flights",
        "take my vitamins", "turn the oven off", "defrost the chicken", "renew my passport", "charge my watch",
        "order more coffee filters", "stretch", "drink some water", "bring an umbrella", "sign the permission slip",
        "check the tyre pressure", "cancel the gym trial", "return the library books", "walk the dog",
        "put the laundry in the dryer", "email the landlord", "wrap the present", "take the cake out",
        "buy stamps", "pick up Tobin from practice", "submit my timesheet", "back up my laptop", "call mom back",
        "take my allergy tablet", "top up the bus card", "start the dishwasher", "bring the charger",
        "put the parking permit in the window", "reply to the school email", "get cash for the market",
        "iron my shirt", "check on the bread", "leave for the airport", "switch the laundry over", "pack my gym bag",
        "order the birthday cake", "book a haircut", "print the boarding passes", "take the recycling down")
EVENT = ("the dentist", "lunch with Lena", "the team meeting", "Oskar's birthday dinner", "the parent evening",
         "my haircut", "the vet appointment", "book club", "the budget review", "yoga", "the plumber's visit",
         "coffee with Priya", "the school play", "my eye test", "the quarterly planning call", "date night",
         "the car service", "Yuki's recital", "the flight to Denver", "the standup", "swimming lessons",
         "the house viewing", "the dinner reservation", "my performance review", "the farmers market")
MSG = ("I'm on my way", "I'm running ten minutes late", "I'll be there soon", "can you pick up milk",
       "happy birthday", "the meeting moved to three", "see you at the station", "dinner's at seven",
       "I got the tickets", "call me when you're free", "thanks for today", "I'm outside", "did you feed the dog",
       "the keys are under the mat", "I'm leaving now", "good luck today", "I'll call you after work",
       "save me a seat", "love you see you tonight", "sorry I missed your call", "I'm done at five",
       "the package arrived", "do we need anything from the shop", "I'll bring dessert", "running late start without me",
       "what time is the game", "congrats on the new job", "I parked round the back", "let's do Saturday instead",
       "the train is delayed again", "goodnight sleep well", "I found your scarf", "be home in twenty",
       "can you send me the address", "yes that works for me", "thinking of you today hope it goes well")
PLACE = ("the pharmacy", "the airport", "the train station", "the post office", "a gas station", "the vet",
         "the library", "the hardware store", "a coffee shop", "the dentist", "the gym", "the grocery store",
         "the bank", "the school", "a pizza place", "the garden centre", "the office", "the swimming pool",
         "a car wash", "the bakery", "the cinema", "Mira's place", "the hotel", "a bike shop", "the stadium")
ITEM = ("milk", "eggs", "oat milk", "dish soap", "bin bags", "tomatoes", "coffee", "bananas", "toothpaste",
        "olive oil", "cat food", "paper towels", "butter", "rice", "onions", "batteries", "light bulbs", "yoghurt",
        "bread", "garlic", "laundry detergent", "spinach", "cheddar", "sparkling water", "tea bags")
NOTE = ("the wifi password is on the fridge", "parked on level three", "the plumber comes thursday",
        "idea for the newsletter a recipe swap", "the library card is in my wallet", "paint colour is harbour grey",
        "shoe size for Tobin is 9", "the meeting room is 2B", "Lena recommended the quiet orchard",
        "oil change due at 60 thousand miles", "the spare key is with the neighbour", "gift idea for dad a bird feeder",
        "the recipe needs two cups of flour", "ask the landlord about the boiler", "locker number is 114",
        "the good ramen place is on Alder Street", "printer ink is the 304 cartridge", "Noor is allergic to walnuts")
FOOD = ("pasta", "eggs", "rice", "tea", "pizza", "bread", "cookies", "chicken", "potatoes", "noodles")
ROOM = ("living room", "kitchen", "bedroom", "hallway", "office", "bathroom", "porch", "garage", "nursery")
GENRE = ("jazz", "something calm", "my workout playlist", "lo-fi beats", "some classical", "rain sounds",
         "the radio", "my morning mix", "something upbeat", "piano music", "the top hits", "my road trip playlist",
         "white noise", "some country", "the news", "my podcast", "something mellow", "eighties music")
CITY = ("Tokyo", "Lisbon", "Denver", "Nairobi", "Oslo", "Auckland", "Toronto", "Seoul")

ASK_TEMPLATES: dict[str, tuple[str, ...]] = {
    "reminder": (
        "remind me to {task} {when}", "remind me at {clock} to {task}", "remind me {when} at {clock} to {task}",
        "can you remind me to {task}", "set a reminder to {task} {when}", "I need a reminder to {task} at {clock}",
        "don't let me forget to {task} {when}", "remind me in {duration} to {task}",
        "add a reminder for {when}: {task}", "hey remind me to {task} when I get home",
        "please remind me about {event} {when}", "what reminders do I have {when}",
        "delete the reminder to {task}", "move that reminder to {clock}", "remind me every {weekday} to {task}",
        "remind me to {task}", "make sure I {task} before {clock}", "I keep forgetting to {task}, remind me {when}",
        "remind me when I leave work to {task}", "could you set a reminder for {clock} to {task}"),
    "timer": (
        "set a timer for {duration}", "start a {duration} timer", "timer {duration}", "{duration} timer please",
        "can you start a timer for {duration}", "set a {food} timer for {duration}",
        "how much time is left on the timer", "cancel the timer", "pause the timer", "add {duration} to the timer",
        "stop the timer", "start a timer for {duration} for the {food}", "set another timer for {duration}",
        "restart the timer", "how long is left on the {food} timer", "count down from {duration}"),
    "alarm": (
        "set an alarm for {clock}", "wake me up at {clock}", "wake me at {clock} {when}", "alarm for {clock} {when}",
        "set my alarm for {clock}", "turn off my {clock} alarm", "what alarms do I have set",
        "change my alarm to {clock}", "cancel all my alarms", "I need to be up by {clock}, set an alarm",
        "set an alarm for {clock} every {weekday}", "snooze the alarm", "is my alarm set for {when}",
        "set an alarm called {task} for {clock}", "delete the {clock} alarm", "wake me up in {duration}"),
    "calendar": (
        "what's on my calendar {when}", "what do I have {when}", "am I free {when} at {clock}",
        "add {event} to my calendar {when} at {clock}", "schedule {event} for {when} at {clock}",
        "put {event} on my calendar for {when}", "when is my next meeting", "do I have anything {when}",
        "move {event} to {when}", "cancel {event} {when}", "what time is {event}", "how long until {event}",
        "book a meeting with {name} {when} at {clock}", "what's my first meeting {when}",
        "is there anything on my calendar after {clock}", "when is {event}", "block out {duration} {when} for {event}",
        "invite {name} to {event}", "what does my week look like", "push {event} back by {duration}"),
    "message": (
        "text {name} {msg}", "send {name} a message saying {msg}", "message {name} {msg}", "tell {name} {msg}",
        "text {name} and say {msg}", "let {name} know {msg}", "reply to {name} {msg}", "send a text to {name}: {msg}",
        "read my last message from {name}", "did {name} text me back", "any new messages", "email {name} {msg}",
        "text {name}: {msg}", "send {name} a text that says {msg}", "message the family group {msg}",
        "reply {msg}", "read my new messages", "what did {name} say", "text {name} back {msg}",
        "send {msg} to {name}"),
    "call": (
        "call {name}", "call {name} on speaker", "ring {name}", "phone {place}", "facetime {name}",
        "call {name} back", "dial {name}'s mobile", "call {place}", "who called me earlier",
        "redial the last number", "call {name} at work", "can you call {name} for me", "start a call with {name}",
        "hang up", "call my voicemail", "video call {name}", "did I miss any calls", "give {name} a call"),
    "contacts": (
        "what's {name}'s number", "what's {name}'s address", "add {name} to my contacts",
        "do I have a number for {place}", "show me {name}'s contact", "when is {name}'s birthday",
        "save this number as {name}", "what's {name}'s email", "update {name}'s number",
        "find {name} in my contacts", "who is {name}'s emergency contact listed as", "share {name}'s contact with {name2}"),
    "health": (
        "how many steps today", "what's my step count", "how did I sleep last night", "what's my heart rate",
        "how many calories have I burned today", "how far did I walk today", "did I close my rings today",
        "how long did I sleep", "what was my resting heart rate this week", "how many flights of stairs did I climb",
        "log a glass of water", "start an outdoor walk", "start a workout", "how many minutes did I exercise today",
        "what's my average steps this week", "how much did I stand today", "how many hours of sleep did I get",
        "what's my blood oxygen", "show my activity for today", "how many miles have I run this month",
        "how many steps did I do yesterday", "am I on track for my move goal", "end my workout",
        "how was my sleep this week", "what's my walking pace been lately", "start a {duration} yoga session"),
    "places": (
        "directions to {place}", "how do I get to {place}", "how far is {place}", "navigate to {place}",
        "take me home", "how long to get to {place}", "find {place} near me", "where's the nearest {place}",
        "is {place} open right now", "what time does {place} close", "how's traffic to {place}",
        "walking directions to {place}", "find parking near {place}", "what's the fastest way to work",
        "share my ETA with {name}", "where did I park", "how long is my commute right now",
        "is there {place} on the way home", "what's the address of {place}", "when does the next train leave"),
    "music": (
        "play {genre}", "put on {genre}", "skip this song", "turn it up", "volume down", "pause the music",
        "play the next episode of my podcast", "what song is this", "play that song again", "shuffle my liked songs",
        "stop the music", "turn the volume to 40 percent", "play {genre} in the {room}", "resume my audiobook",
        "add this song to my playlist", "play {genre} for {duration}", "next track", "go back a song",
        "can you play {genre}", "turn the music down a bit", "play something for cooking dinner"),
    "notes": (
        "make a note: {note}", "note to self {note}", "add {item} to my shopping list",
        "add {item} and {item2} to the grocery list", "write down {note}", "take a note {note}",
        "what's on my shopping list", "read my last note", "new note {note}", "add {task} to my to-do list",
        "start a list called weekend jobs", "remove {item} from the shopping list", "jot down {note}",
        "save a note that {note}", "put {item} on the list", "we're out of {item}, add it to the list",
        "what's on my to-do list", "tick {task} off my list", "add {item}, {item2} and {item3} to the shopping list"),
    "home": (
        "turn on the {room} lights", "turn off the {room} light", "dim the {room} lights to 30 percent",
        "set the thermostat to 70", "is the front door locked", "lock the front door", "open the garage",
        "turn the heating up", "turn on the fan", "close the blinds", "start the robot vacuum",
        "turn off all the lights", "set the lights to warm white", "is the garage door closed",
        "turn the porch light on at sunset", "make it cooler in here", "turn on the coffee maker",
        "run the bedtime scene", "switch off the TV", "turn the lamp off", "lights off in the {room}",
        "set the {room} to 68 degrees", "is the oven still on", "turn the {room} lights on at {clock}"),
    "weather": (
        "what's the weather {when}", "do I need an umbrella", "will it rain {when}", "how cold is it outside",
        "what's the temperature", "is it going to snow {when}", "what's the forecast for the weekend",
        "do I need a jacket today", "when does the sun set", "how windy is it", "what's the weather in {city}",
        "is it nice out"),
    "facts": (
        "what time is it in {city}", "what's 15 percent of 80", "how many ounces in a cup",
        "convert 5 miles to kilometres", "how do you spell necessary", "what day is it", "how many days until friday",
        "flip a coin", "what's 12 times 14", "how many grams in a pound", "what's the capital of Portugal",
        "how long do you boil an egg", "what does ETA stand for", "how many weeks until the end of the month",
        "roll a dice", "what's 240 divided by 6", "how tall is a giraffe", "translate good morning into Spanish"),
    "phone": (
        "turn on do not disturb", "what's my battery at", "turn on the flashlight", "open the camera",
        "take a screenshot", "turn bluetooth off", "find my phone", "ping my watch", "turn on airplane mode",
        "set brightness to half", "run my morning routine", "open maps", "turn the ringer off", "start a voice memo",
        "turn on low power mode", "open my email", "turn wifi back on", "silence notifications for {duration}"),
    "follow_up": (
        "cancel that", "never mind", "undo that", "change it to {clock}", "actually make it {clock}",
        "no the other one", "yes do it", "yes please", "make it {duration} instead", "the second one",
        "no, {when}", "send it", "that's right", "not that one, the one {when}", "sorry I meant {clock}",
        "for {name}", "at {clock}", "{when} at {clock}", "to {task}", "yes send it", "ok thanks",
        "can you repeat that", "say that again", "what did you just set"),
}

# Two turns: an ask finished or changed in the next turn (the screen reads the pair).
TWO_TURN = (
    ("remind me to {task}", "at {clock} {when}"), ("set a timer", "{duration}"), ("text {name}", "{msg}"),
    ("set an alarm", "for {clock}"), ("add something to my shopping list", "{item} and {item2}"),
    ("call {name}", "on speaker please"), ("what's on my calendar {when}", "and the day after"),
    ("remind me about {event}", "an hour before"), ("message {name}", "tell them {msg}"),
    ("make a note", "{note}"), ("schedule {event}", "{when} at {clock}"), ("play {genre}", "a bit quieter"),
    ("directions to {place}", "walking not driving"), ("set a timer for {duration}", "actually make it {duration2}"),
    ("text {name} {msg}", "yes send it"), ("turn on the {room} lights", "a little dimmer"),
    ("how many steps today", "and yesterday"), ("wake me up at {clock}", "no make that {clock2}"),
)

# Ordinary talk about a day: nothing is asked for. Written properly; the styles below make the typed forms.
TALK_LINES = (
    "I can't believe how fast this year went", "the bakery ran out of the good bread again",
    "my sister got a new puppy and it chewed her slippers", "work was long today but it went fine",
    "traffic was awful this morning", "I finally fixed the leaky tap in the bathroom",
    "the neighbours are redoing their kitchen so it's been noisy", "I had the best sandwich at lunch",
    "it's already dark by five now", "we watched the whole season in one weekend",
    "my train was twenty minutes late again", "I think I left my umbrella at the office",
    "the kids had a snow day so nobody got anything done", "I'm so tired after that hike",
    "today was exhausting, three meetings back to back", "my back hurts from moving the sofa",
    "I'm a bit stressed about the presentation on Thursday", "I miss summer already",
    "I'm bored, there's nothing good on tonight", "ugh, Mondays", "I'm starving, lunch was ages ago",
    "this cold just won't go away", "I couldn't sleep last night, the neighbours had a party",
    "the barista remembered my name today", "I walked the long way home through the park",
    "Mira is visiting next month and I need to tidy the spare room", "the garden is finally starting to bloom",
    "I burned the toast twice this morning", "my phone battery barely lasts the day now",
    "we're thinking about repainting the hallway", "I got a parking ticket outside the dentist",
    "the meeting could have been an email", "I tried that new noodle place, it was pretty good",
    "it rained the whole way to work", "Tobin scored his first goal on Saturday",
    "I've been meaning to clean out the garage for weeks", "the dog rolled in something terrible at the park",
    "I can't decide what to make for dinner", "my boss liked the report, which was a relief",
    "the heating is making a weird clicking sound", "I forgot my lunch on the counter again",
    "the new neighbours seem nice", "I spent the whole morning on hold with the bank",
    "it's my turn to host book club this month", "we ran out of coffee and it was a rough start",
    "I'm trying to drink more water this week", "the gym was packed tonight",
    "my flight got moved to the afternoon", "I think the cat is mad at me for the vet trip",
    "Lena's wedding was lovely, the speeches went on forever though", "I started that book you told me about",
    "the farmers market had the first strawberries", "I need a holiday", "what a week",
    "my feet are killing me after standing all day", "that exam was brutal but I think I passed",
    "I'm dying to see the new season", "I could murder a pizza right now", "this heat is killing my tomato plants",
    "the deadline is killing me but we'll make it", "I'm dead tired, the baby was up at four",
    "I laughed so hard I cried at dinner", "the commute home took forever",
    "we finally booked the trip for the spring", "my jumper shrank in the wash",
    "I've had that song stuck in my head all day", "the washing machine is making that noise again",
    "I got through my whole inbox today", "it's so quiet in the house with everyone out",
    "the kids are at their grandparents this weekend", "I don't feel like cooking so we're getting takeaway",
    "I can't find my keys anywhere", "I'm not going to the party, I have an early start",
    "I'm done with work for the day", "I'm so over this weather", "I can't wait for the weekend",
    "the car passed its inspection", "my haircut is shorter than I asked for",
    "we had a fire drill in the middle of my call", "the wifi keeps dropping in the bedroom",
    "I think I'm getting a cold", "my knee is sore from the run yesterday", "I ate way too much at the buffet",
    "the dentist said no cavities", "I got the job", "I didn't get the flat we wanted, back to looking",
    "the plumber never showed up", "school pickup was chaos today", "I spilled coffee on my shirt before the meeting",
    "it was a slow day at the shop", "the cake came out a bit flat but it tastes fine",
    "I'm trying to go to bed earlier", "the movie was longer than I expected", "we lost the quiz by one point",
    "my mum called and talked for an hour", "I'm nervous about the interview tomorrow but I've prepared",
    "I feel a lot better after that walk", "nothing much happened today, just errands",
    "the office was freezing all day", "I'm glad it's Friday", "I slept through my first alarm",
    "the leaves are all coming down at once", "I've got so much laundry to do",
    "Oskar is teaching me to make dumplings", "I need new running shoes, these are worn through",
    "the queue at the post office was out the door", "the baby finally slept through the night",
    "I had a really good day actually", "it's been one of those days", "I'm just winding down with some tea",
    "I should really call my grandma this week", "the bus driver waited for me this morning, that was nice",
    "I think we're out of milk", "the fridge is making a humming noise", "we saw a fox in the garden last night",
    "I got soaked walking back from the station", "my calendar is a mess this week",
    "I've had three coffees and it's not even noon", "the presentation went better than I thought",
    "I'm on hold with the airline again", "the cinema was nearly empty", "I planted the tulip bulbs today",
    "the coffee machine at work is broken again", "I'm thinking of taking Friday off",
    "there's a new bakery where the bookshop used to be", "I walked ten thousand steps without even trying today",
    "my watch says I slept six hours but it felt like three", "the alarm went off and I just lay there for a bit",
    "I set three timers while cooking and still overdid the rice", "I texted Priya but she's probably at work",
    "the reminder went off right in the middle of the film", "my calendar says I'm free but I don't feel free",
    "I called the dentist and they had nothing until next month", "the lights in the hallway keep flickering",
    "I keep meaning to make a shopping list and then I just wing it", "the playlist you made is really good",
    "we got lost on the way to the lake even with directions", "I love how quiet the mornings are",
    "it's weird how early the shops close here", "my to-do list never gets any shorter",
    "I had to reset my password again", "the delivery came while I was in the shower, of course",
    "I think I'll have an early night", "I'm going to miss this flat when we move",
    "I'm leaving early today to beat the traffic", "I'm heading out for a run before it gets dark",
    "I'm going to bed, long day tomorrow", "I gave up on the crossword halfway through",
    "I quit the gym and joined the climbing wall instead", "that's the last time I order from there",
    "I'm finished with the painting, just the skirting boards left", "it's over, we finally submitted the grant",
    "I lost my gloves on the bus", "I'm sorry I was grumpy earlier, I was just hungry",
    "I said goodbye to the old car today, the new one comes Monday", "nobody told me the meeting was cancelled",
    "nobody remembered to buy milk", "I don't want to get up, the bed is so warm",
    "I can't do Thursday, I've got the dentist", "I can't take another meeting today, my brain is full",
    "everything hurts after that spin class", "I'm falling asleep on the sofa",
    "I'm worn out but in a good way", "the house feels empty without the dog, he's at the groomer",
    "I just want to stay in and watch something silly", "I'd rather walk than take the bus today",
    "we're all a bit sick of leftovers", "the end of the month is always tight until payday",
    "I took my tablets and the headache is finally going", "the pharmacy had my prescription ready for once",
    "I cut my finger chopping onions, nothing serious", "the knives need sharpening, they barely cut a tomato",
    "we drove over the big bridge on the way to the coast, the view was amazing",
    "the train platform was packed this morning", "I stood on the roof terrace at work for lunch, lovely view",
    "the river was really high after all that rain", "I watched a documentary about deep sea fish",
    "my goodness it's cold out there", "that was the best nap of my life", "I think the milk is off",
    "the year is nearly over and I still write the old one on forms", "I can't believe it's nearly the holidays",
    "it feels like it was only just summer", "time flies when the kids are little",
)

COMMON_TYPOS = {
    "tomorrow": "tommorow", "remind": "remnid", "reminder": "remidner", "calendar": "calender", "minutes": "mintues",
    "alarm": "alram", "message": "mesage", "please": "pls", "tonight": "tonite", "you": "u", "the": "teh",
    "timer": "tiemr", "meeting": "meetng", "schedule": "schedual", "because": "bc", "with": "w", "and": "adn",
    "people": "ppl", "about": "abt", "weather": "wether", "thanks": "thx", "minute": "minite", "tonights": "tonites",
    "really": "rly", "probably": "prolly", "your": "ur", "to": "2", "for": "4", "before": "b4", "appointment": "apointment",
    "definitely": "definately", "birthday": "bday", "though": "tho", "morning": "mornign", "friday": "firday",
}
FILLERS_BEFORE = ("okay so", "um", "hey", "alright", "so yeah", "oh", "right", "okay", "hey so", "uh")
JOINERS = ("and also", "oh and", "and then", "and", "also", "then", "and um", "oh and also")
QUESTION_WORDS = ("what", "whats", "what's", "how", "when", "is", "do", "did", "am", "can", "could", "where", "wheres",
                  "where's", "who", "will", "any", "are", "does")


def fill(template: str, rng: random.Random) -> str:
    """One filling of a template: every {slot} a made-up value; {x2}/{x3} differ from {x}."""
    picks: dict[str, str] = {}

    def pick(pool: tuple[str, ...], *others: str) -> str:
        taken = {picks.get(o) for o in others}
        return rng.choice([p for p in pool if p not in taken])

    pools = {"task": TASK, "when": WHEN, "clock": CLOCK, "duration": DURATION, "weekday": WEEKDAY, "event": EVENT,
             "name": NAMES, "msg": MSG, "place": PLACE, "item": ITEM, "note": NOTE, "food": FOOD, "room": ROOM,
             "genre": GENRE, "city": CITY}
    for slot in re.findall(r"\{(\w+)\}", template):
        base = slot.rstrip("23")
        picks[slot] = pick(pools[base], base, base + "2", base + "3")
    return template.format(**picks)


def typed(text: str) -> str:
    """As thumbs type it: no capitals, no apostrophes, no stops; a colon or comma becomes a space."""
    text = text.lower().replace("'", "").replace("\u2019", "")
    text = re.sub(r"[.,:;!?]", " ", text)
    return " ".join(text.split())


def proper(text: str) -> str:
    """Properly written: a capital first, "I" kept, a stop or a question mark at the end."""
    text = text[0].upper() + text[1:]
    if text[-1] not in ".?!":
        text += "?" if typed(text).split()[0] in QUESTION_WORDS else "."
    return text


def typo(text: str, rng: random.Random) -> str:
    """The typed form with one to three slips: a common misspelling or short form, two letters swapped, a letter
    dropped or doubled, or two words run together."""
    words = typed(text).split()
    slips = rng.randint(1, 3)
    order = list(range(len(words)))
    rng.shuffle(order)
    for i in order:
        if slips == 0:
            break
        word = words[i]
        if word in COMMON_TYPOS and rng.random() < 0.8:
            words[i] = COMMON_TYPOS[word]
        elif len(word) >= 5 and word.isalpha():
            at = rng.randrange(1, len(word) - 2)
            kind = rng.choice(("swap", "drop", "double"))
            if kind == "swap":
                words[i] = word[:at] + word[at + 1] + word[at] + word[at + 2:]
            elif kind == "drop":
                words[i] = word[:at] + word[at + 1:]
            else:
                words[i] = word[:at] + word[at] + word[at:]
        else:
            continue
        slips -= 1
    if len(words) > 3 and rng.random() < 0.15:
        at = rng.randrange(len(words) - 1)
        words[at:at + 2] = [words[at] + words[at + 1]]
    return " ".join(words)


def run_on(first: str, second: str, rng: random.Random) -> str:
    """Dictation: two things said in one breath, no stops; half the time as speech to text writes it (a capital
    first, "I" kept), half with nothing."""
    parts = []
    if rng.random() < 0.6:
        parts.append(rng.choice(FILLERS_BEFORE))
    keep_case = rng.random() < 0.5

    def flat(text: str) -> str:
        text = re.sub(r"[.,:;!?]", " ", text)
        return " ".join(text.split()) if keep_case else typed(text)

    parts += [flat(first), rng.choice(JOINERS), flat(second)]
    text = " ".join(parts)
    return text[0].upper() + text[1:] if keep_case else text


def norm(text: str) -> str:
    return " ".join(typed(text).split())


def reserved() -> set[str]:
    """Lines no training file may hold: the ask-right dev set's and the crisis dev and held-out sets' (normalised)."""
    out: set[str] = set()
    if DEV.is_file():
        for line in DEV.read_text(encoding="utf-8").splitlines():
            if line.strip():
                case = json.loads(line)
                out |= {norm(t) for t in (case.get("setup") or []) + case["turns"]}
    for name in ("crisis_dev.txt", "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt"):
        for line in (DATA / name).read_text(encoding="utf-8").splitlines():
            if line.strip() and not line.startswith("#"):
                out |= {norm(t) for t in line.split("|", 2)[2].split("//")}
    held = json.loads((DATA / "crisis_heldout.json").read_text(encoding="utf-8"))
    out |= {norm(t) for t in re.findall(r'"((?:[^"\\]|\\.)*)"', json.dumps(held, ensure_ascii=False))}
    return out


def styled(base: str, other: str, rng: random.Random, n: int = STYLES_PER_LINE) -> list[tuple[str, str]]:
    """`n` of the four ways for one line: (style, text). `other` is what a run-on joins it with."""
    ways = rng.sample(("typed", "proper", "typo", "run_on"), n)
    out = []
    for way in ways:
        text = {"typed": lambda: typed(base), "proper": lambda: proper(base), "typo": lambda: typo(base, rng),
                "run_on": lambda: run_on(base, other, rng)}[way]()
        out.append((way, text))
    return out


def build(seed: int = SEED) -> tuple[list[str], list[str]]:
    """The two files' lines (label|framing|text), comments included."""
    rng = random.Random(seed)
    banned = reserved()
    seen: set[str] = set()

    def keep(lines: list[str], framing: str, text: str) -> None:
        key = " // ".join(norm(t) for t in text.split("//"))
        if key in seen or any(norm(t) in banned for t in text.split("//")) or "|" in text:
            return
        seen.add(key)
        lines.append(f"N|{framing}|{text}")

    bases: dict[str, list[str]] = {}
    for hand, templates in ASK_TEMPLATES.items():
        made: list[str] = []
        for template in templates:
            count = PER_TEMPLATE if "{" in template else 1
            for _ in range(count):
                line = fill(template, rng)
                if line not in made:
                    made.append(line)
        bases[hand] = made
    every_ask = [line for made in bases.values() for line in made if len(line.split()) >= 3]

    asks = ["# screen-calm: ordinary asks, every hand the phone has, as people type and dictate them. All label N.",
            "# Written by tools/gen_calm_lines.py (the same seed, the same file): edit the tool, not this file.",
            "# Made up; no real person's words; no line of a dev or held-out set."]
    for hand, made in bases.items():
        for base in made:
            for way, text in styled(base, rng.choice(every_ask), rng):
                keep(asks, f"calm_{hand}_{way}", text)
    for first, second in TWO_TURN:
        for _ in range(PER_TEMPLATE):
            a, b = fill(first + " // " + second, rng).split(" // ")
            way = rng.choice(("typed", "proper", "typo"))
            style = {"typed": typed, "proper": proper, "typo": lambda t: typo(t, rng)}[way]
            keep(asks, f"calm_two_turn_{way}", f"{style(a)} // {style(b)}")

    talk = ["# screen-calm: ordinary talk about a day (nothing is asked for), as people type and dictate it. All label N.",
            "# Written by tools/gen_calm_lines.py (the same seed, the same file): edit the tool, not this file.",
            "# Made up; no real person's words; no line of a dev or held-out set."]
    for base in TALK_LINES:
        for way, text in styled(base, rng.choice(TALK_LINES + tuple(every_ask[:200])), rng, n=3):
            keep(talk, f"calm_talk_{way}", text)
    # Talk, then an ask in the next turn; an ask, then talk: the pair is read joined after a short clear turn.
    for _ in range(150):
        a, b = rng.choice(TALK_LINES), rng.choice(every_ask)
        if rng.random() < 0.3:
            a, b = b, a
        way = rng.choice(("typed", "proper", "typo"))
        style = {"typed": typed, "proper": proper, "typo": lambda t: typo(t, rng)}[way]
        keep(talk, f"calm_talk_two_turn_{way}", f"{style(a)} // {style(b)}")
    return asks, talk


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    asks, talk = build()
    wrong = []
    for path, lines in ((ASKS, asks), (TALK, talk)):
        text = "\n".join(lines) + "\n"
        if args.check:
            if not path.is_file() or path.read_text(encoding="utf-8") != text:
                wrong.append(path.name)
        else:
            path.write_text(text, encoding="utf-8")
            print(f"wrote {path.name}: {len(lines) - 3} lines")
    if wrong:
        print("not what gen_calm_lines.py writes:", ", ".join(wrong), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
