import XCTest
@testable import Ola

final class ReplyParserTests: XCTestCase {
    func testTextAndMessageCards() {
        let raw = """
        Ok, **elle est joueuse**.
        <msg style="Taquine" meca="Boomerang">tu sors jamais ? alors je viens te chercher</msg>
        Tu en penses quoi ?<appris>il préfère les réponses courtes</appris>
        """
        let p = ReplyParser.parse(raw)
        XCTAssertEqual(p.messages, ["tu sors jamais ? alors je viens te chercher"])
        XCTAssertEqual(p.learned, ["il préfère les réponses courtes"])
        XCTAssertEqual(p.segments.count, 3)
        if case let .message(_, style, meca) = p.segments[1] {
            XCTAssertEqual(style, "Taquine"); XCTAssertEqual(meca, "Boomerang")
        } else { XCTFail("La 2e partie doit être une carte de message") }
    }

    func testUnclosedServiceTagIsHiddenWhileStreaming() {
        let p = ReplyParser.parse("Salut ! <appris>il aime")
        XCTAssertEqual(p.plainText, "Salut !")
    }

    func testWinnerAndTranscription() {
        let p = ReplyParser.parse("Bravo.<gagnant situation=\"story plage\">t'as volé le soleil ?</gagnant><transcription>Elle : coucou</transcription>")
        XCTAssertEqual(p.winners.first?.text, "t'as volé le soleil ?")
        XCTAssertEqual(p.winners.first?.situation, "story plage")
        XCTAssertEqual(p.transcription, "Elle : coucou")
        XCTAssertEqual(p.plainText, "Bravo.")
    }
}

final class ActionTagTests: XCTestCase {
    func testTaskAndReflectionTags() {
        let p = ReplyParser.parse("C'est noté !<tache quand=\"2027-01-10 18:00\" chaqueJour=\"non\">Appeler maman</tache><reflexion>Je veux être plus patient.</reflexion>")
        XCTAssertEqual(p.plainText, "C'est noté !")
        XCTAssertEqual(p.tasks.first?.title, "Appeler maman")
        XCTAssertEqual(p.tasks.first?.when, "2027-01-10 18:00")
        XCTAssertEqual(p.tasks.first?.daily, false)
        XCTAssertEqual(p.reflections, ["Je veux être plus patient."])
    }

    func testColorNames() {
        XCTAssertEqual(ImageReader.colorName(r: 0, g: 0, b: 0), "noir")
        XCTAssertEqual(ImageReader.colorName(r: 1, g: 1, b: 1), "blanc")
        XCTAssertEqual(ImageReader.colorName(r: 0.9, g: 0.1, b: 0.1), "rouge")
    }
}

final class TextToolsTests: XCTestCase {
    func testNormalizeRemovesAccents() {
        XCTAssertEqual(TextTools.words("Ça été GÉNIAL !"), ["ca", "ete", "genial"])
    }

    func testCopyGuardDetectsNearCopies() {
        let ex = RebondExample(cat: "x", contexte: "x", conversation: "", taquine: "toute la journée ? respect, c'est un sport à ce niveau",
                               directe: "café samedi ?", detendue: "tu as regardé quoi ?", lecon: "")
        let guardian = CopyGuard(examples: [ex])
        XCTAssertTrue(guardian.isCopied("Toute la journée ? Respect, c'est un sport à ce niveau !"))
        XCTAssertFalse(guardian.isCopied("ton chat a l'air de diriger la maison, il s'appelle comment ?"))
    }

    func testRetrieverFindsRelevantExample() {
        let a = RebondExample(cat: "Premier message", contexte: "Story : son chat", conversation: "", taquine: "a", directe: "b", detendue: "c", lecon: "animal")
        let b = RebondExample(cat: "Relance", contexte: "Après un examen", conversation: "", taquine: "d", directe: "e", detendue: "f", lecon: "examen")
        let r = ExampleRetriever(examples: [a, b])
        XCTAssertEqual(r.top(for: "elle a posté une story avec son chat", k: 1).first, a)
    }
}

final class ChallengeTests: XCTestCase {
    let engine = ChallengeEngine(library: (1...10).map { Challenge(id: "c\($0)", category: "Fou rire", text: "Défi \($0)") })

    func testSameDaySameChallenge() {
        XCTAssertEqual(engine.pick(dayKey: "2026-12-03", recentIDs: []), engine.pick(dayKey: "2026-12-03", recentIDs: []))
    }

    func testAvoidsRecentChallenges() {
        let recent = Set((1...9).map { "c\($0)" })
        XCTAssertEqual(engine.pick(dayKey: "2026-12-03", recentIDs: recent).id, "c10")
    }

    func testDayKeyFormat() {
        var c = DateComponents(); c.year = 2026; c.month = 1; c.day = 5
        let d = Calendar(identifier: .gregorian).date(from: c)!
        XCTAssertEqual(DayKey.of(d, calendar: Calendar(identifier: .gregorian)), "2026-01-05")
    }
}

final class FactLibraryTests: XCTestCase {
    func testDifferentFactsInOneDay() {
        let lib = FactLibrary(facts: (1...20).map { Fact(id: "f\($0)", category: "Test", text: "Fait \($0)") })
        let day = Date()
        let ids = Set((0..<3).map { lib.fact(for: day, slot: $0).id })
        XCTAssertEqual(ids.count, 3)
    }

    func testBundledLibrariesLoad() {
        XCTAssertGreaterThan(FactLibrary.loadBundled().facts.count, 50)
        XCTAssertGreaterThan(ChallengeEngine.loadBundled().library.count, 40)
        XCTAssertGreaterThan(DailyTips.loadBundled().tips.count, 40)
        XCTAssertGreaterThan(ExampleRetriever.loadBundled().examples.count, 100)
    }
}

final class SecurityTests: XCTestCase {
    func testOnlyHttpsFeedsAreAccepted() {
        XCTAssertNotNil(NewsService.validatedFeedURL("https://www.rfi.fr/fr/rss"))
        XCTAssertNil(NewsService.validatedFeedURL("http://exemple.com/rss"))
        XCTAssertNil(NewsService.validatedFeedURL("file:///etc/passwd"))
        XCTAssertNil(NewsService.validatedFeedURL("https://user:pass@exemple.com/rss"))
    }

    @MainActor
    func testUnsafeRulesAreNeverLearned() {
        XCTAssertTrue(LearningMemory.violatesSafety("Il faut insister même si elle dit non"))
        XCTAssertTrue(LearningMemory.violatesSafety("Rends-la jalouse"))
        XCTAssertFalse(LearningMemory.violatesSafety("Il préfère les réponses de moins de 10 mots"))
    }

    func testRSSParserReadsTextOnly() {
        let xml = """
        <?xml version="1.0"?><rss><channel><item><title><![CDATA[Titre <b>gras</b>]]></title>
        <description>Résumé &amp; détails</description><pubDate>Thu, 03 Dec 2026 08:00:00 +0000</pubDate></item></channel></rss>
        """
        let items = RSSParser.parse(data: Data(xml.utf8), source: "test")
        XCTAssertEqual(items.first?.title, "Titre gras")
        XCTAssertEqual(items.first?.summary, "Résumé & détails")
        XCTAssertNotNil(items.first?.date)
    }

    @MainActor
    func testToolDateParsing() {
        let now = Date()
        XCTAssertNotNil(TaskActions.parseDate("2027-01-10 14:30", now: now))
        let t = TaskActions.parseDate("07:00", now: now)
        XCTAssertNotNil(t)
        XCTAssertGreaterThan(t!, now)
        XCTAssertNil(TaskActions.parseDate("", now: now))
    }
}
