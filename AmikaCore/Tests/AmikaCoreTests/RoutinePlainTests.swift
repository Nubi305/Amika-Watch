import Foundation
import Testing
@testable import AmikaCore

// routines, review-66's re-check (MUST B): clock times said in words, days said other ways, and what is said in passing.
// Made-up sentences.

@Suite("routines, review-66's re-check: their words made plain")
struct RoutinePlainTests {
    static func read(_ text: String) -> String {
        guard let p = RoutineTold.parse(text) else { return "nothing" }
        return p.days.map(String.init).joined() + " " + p.steps.map { s in
            s.label + (s.hour.map { "@\($0):\(s.minute ?? 0)" } ?? "")
        }.joined(separator: " | ")
    }

    @Test(arguments: [
        ("Yoga 6pm Tuesdays", "3 yoga@18:0"),
        ("tuesdays and fridays, 6pm, I teach salsa", "36 teach salsa@18:0"),
        ("I'm out of bed at 6 on weekdays, then coffee", "23456 get up@6:0 | coffee"),
        ("I do pilates on a Tuesday at half seven in the evening", "3 do pilates@19:30"),
        ("I leave at ten to eight every weekday", "23456 leave@7:50"),
        ("I swim from 6 to 7 on Mondays", "2 swim@6:0"),
        ("I volunteer at the library, Tuesdays 10 to 12", "3 volunteer at the library@10:0"),
        ("during the week I'm up at six thirty, coffee, then the train at 7.15", "23456 get up@6:30 | coffee | the train@7:15"),
        ("I take my tablets at 8am and 8pm every day", "1234567 take my tablets@8:0 | take my tablets@20:0"),
        ("I give my cat her insulin at 8 every morning and 8 every night",
         "1234567 give my cat her insulin@8:0 | give my cat her insulin@20:0"),
        ("I wake up at 4 on weekdays, start baking at 4:30 and finish at 1", "23456 get up@4:0 | start baking@4:30 | finish@13:0"),
    ]) func clockTimes(_ told: (String, String)) { #expect(Self.read(told.0) == told.1) }

    @Test(arguments: [
        ("At the weekend I bake bread at 8", "17 bake bread@8:0"),
        ("On school days I drop the twins at 8.40", "23456 drop the twins@8:40"),
        ("My gym days are Monday, Wednesday and Friday, 6am", "246 gym@6:0"),
        ("Tuesday evenings are choir, 7:30 at the church hall", "3 choir@19:30"),
        ("my weekday routine is up at 6, shower, bus at 7:10", "23456 get up@6:0 | shower | bus@7:10"),
        ("my Sunday routine: church at 10, roast at 1", "1 church@10:0 | roast@13:0"),
    ]) func days(_ told: (String, String)) { #expect(Self.read(told.0) == told.1) }

    @Test(arguments: [
        ("since I retired I walk to the shop at 9 every morning", "1234567 walk to the shop@9:0"),
        ("I run at 6 every morning unless it's raining", "1234567 run@6:0"),
        ("At weekends I don't rush, I get up at 9:30 and make pancakes", "17 get up@9:30 | make pancakes"),
        ("I volunteer at the food bank on Thursdays at 9:30 in the morning, did I mention that?", "5 volunteer at the food bank@9:30"),
        ("Fencing! I do it every Monday at 8pm, been going for years", "2 do fencing@20:0"),
        ("I play bridge on Wednesdays at 2 in the afternoon, me and three old friends", "4 play bridge@14:0"),
        ("my alarm's brutal, I wake up at 5 on weekdays then swim", "23456 get up@5:0 | swim"),
        ("Bingo! Every Friday night, 7:30pm, I go with my sister and we never win", "6 bingo with my sister@19:30"),
        ("Choir practice for me is every Thursday at 7:30pm", "5 have choir practice@19:30"),
        ("I go to pottery on Tuesdays at 7pm, it's the one night I don't look at my phone", "3 pottery@19:0"),
        ("my weekends are pretty set, I get up at 9 then walk the dog", "17 get up@9:0 | walk the dog"),
        ("Dinner's at 7 for me every night and I wash up straight after", "1234567 have dinner@19:0 | wash up straight after"),
        ("I clean the flat at 10am on Saturdays, windows open", "7 clean the flat@10:0"),
        ("I do my insulin at 7:30am and again before bed at 10:30pm, every day", "1234567 do my insulin@7:30 | do my insulin@22:30"),
        ("weekends I sleep in a bit, get up at 9:30, and have a long bath", "17 get up@9:30 | have a long bath"),
        ("I pick up fish and chips at 6 every Friday", "6 pick up fish and chips@18:0"),
    ]) func saidInPassing(_ told: (String, String)) { #expect(Self.read(told.0) == told.1) }

    @Test(arguments: [
        "Mondays I swim at 7 and Thursdays I row at 6",  // two in one breath: neither, rather than one with both days
        // how it is, said with what it is: no kind of thing, so none of it is drafted (RoutineKind)
        "every weekday I'm up at 6 and I hate it", "6am spin class every Tuesday, kills me but I go",
        "I'm on the early bus at 5:50 every weekday, grim but quiet",
        "I feel sick at 7 every morning", "I sneeze at 9 every morning", "I forget my pills at 9 every night",
        "In the book the old lighthouse keeper climbs the stairs at 8 every night", "Fridays are busy at 5 in the shop",
        "I wake up with a pounding heart at 3am every night and I don't know why", "I shake at 4 every afternoon",
        "Weekdays I'm up at 6, then a headache by 9",
        "In the film, the detective drinks whisky at 9 every night and lights a pipe",
        "have a drink at 7 every night, that's what the advert said", "I play darts every Thursday at 8, it's cancelled now though",
        "yeah sure, I get up at 4am every day and wrestle a bear before breakfast, obviously",
        "I get phone calls from scammers at 9 every morning", "every Monday at 9 I want to quit my job",
        "Mondays are the worst, I never get going before 10", "I hear the train at 5:40 every morning",
    ]) func quiet(_ text: String) { #expect(Self.read(text) == "nothing") }

    @Test func everyPatternCompiles() {
        _ = RoutineTold.parse("I run at 6 every morning")
        #expect(PyRe.failures.isEmpty)
    }
}
