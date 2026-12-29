import Foundation

@main
enum PetTests {
    static func main() {
        let quotes = PetQuotes.all
        precondition(quotes.count == 100, "Expected 100 pet quotes, got \(quotes.count)")
        let trimmed = quotes.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        precondition(trimmed.allSatisfy { !$0.isEmpty }, "Pet quotes must be non-empty")
        precondition(Set(trimmed).count == 100, "Pet quotes must all be unique")

        let suite = "PetTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let cal = Calendar(identifier: .gregorian)
        let day1 = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 9))!
        let day2 = cal.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 8))!

        var store = PetStateStore(defaults: defaults, now: day1)
        var seen: [String] = []
        for i in 1...6 {
            let result = store.recordOpen(now: day1)
            if i < 5 {
                precondition(result.fed && !result.justFull && !result.isFull && result.fedCount == i)
            } else if i == 5 {
                precondition(result.fed && result.justFull && result.isFull && result.fedCount == 5)
            } else {
                precondition(!result.fed && !result.justFull && result.isFull && result.fedCount == 5)
            }
            seen.append(result.quote)
        }
        precondition(Set(seen).count == 6)

        // Restart persistence preserves fullness and quote deck.
        store = PetStateStore(defaults: defaults, now: day1)
        precondition(store.fedCount == 5 && store.isFull)
        for _ in 7...100 {
            seen.append(store.interact(now: day1))
        }
        precondition(seen.count == 100 && Set(seen).count == 100, "All 100 quotes must appear without repeats")

        // Next draw after full deck exhaustion must not equal the immediately previous quote.
        let quote101 = store.interact(now: day1)
        precondition(quote101 != seen.last, "Deck refill must not repeat back-to-back")

        // New day resets fullness back to 0 and accepts 5 fresh meals.
        let nextDayOpen = store.recordOpen(now: day2)
        precondition(nextDayOpen.fed && nextDayOpen.fedCount == 1 && !nextDayOpen.isFull)

        // Corrupted persisted state recovers safely.
        defaults.set(Data(#"{"dayKey":"2026-12-22","fedCount":99,"deck":[999,-1,0,0,1],"lastQuoteIndex":500,"totalVisits":-3,"petsCount":-1}"#.utf8), forKey: "drawer.pet.v1")
        store = PetStateStore(defaults: defaults, now: day2)
        precondition(store.fedCount == 5 && store.isFull && store.totalVisits == 0 && store.petsCount == 0)
        precondition(!store.interact(now: day2).isEmpty)

        print("Pet tests passed (100 unique quotes, 5 meals/day, deck rollover)")
    }
}
