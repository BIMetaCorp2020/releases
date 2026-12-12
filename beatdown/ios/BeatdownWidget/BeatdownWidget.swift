import SwiftUI
import WidgetKit

// Home screen widget: rank, RP, tier and day streak.
//
// This file is NOT part of the Xcode project yet. Add a Widget Extension
// target and point it here: see WIDGET.md at the project root.

private let appGroup = "group.com.beatdown.app"

struct BeatdownEntry: TimelineEntry {
    let date: Date
    let genre: String
    let rank: Int
    let rp: Int
    let tier: String
    let streak: Int
    let record: String

    static let sample = BeatdownEntry(
        date: Date(), genre: "RAP", rank: 11, rp: 1480, tier: "Silver", streak: 3, record: "14-9")

    static func load() -> BeatdownEntry {
        guard let d = UserDefaults(suiteName: appGroup), d.object(forKey: "rank") != nil else {
            return sample
        }
        return BeatdownEntry(
            date: Date(),
            genre: d.string(forKey: "genre") ?? "RAP",
            rank: d.integer(forKey: "rank"),
            rp: d.integer(forKey: "rp"),
            tier: d.string(forKey: "tier") ?? "",
            streak: d.integer(forKey: "streak"),
            record: d.string(forKey: "record") ?? "")
    }
}

struct BeatdownProvider: TimelineProvider {
    func placeholder(in context: Context) -> BeatdownEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (BeatdownEntry) -> Void) {
        completion(context.isPreview ? .sample : .load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BeatdownEntry>) -> Void) {
        // The app reloads the widget whenever these numbers change.
        completion(Timeline(entries: [.load()], policy: .never))
    }
}

struct BeatdownWidgetView: View {
    let entry: BeatdownEntry
    private let yellow = Color(red: 1.0, green: 0.84, blue: 0.04)
    private let ink = Color(red: 0.043, green: 0.043, blue: 0.047)

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "mic.fill").foregroundColor(yellow)
                Text("BEATDOWN").font(.caption2.weight(.heavy)).foregroundColor(.white)
                Spacer()
                Text(entry.genre).font(.caption2.weight(.bold)).foregroundColor(yellow)
            }
            Spacer(minLength: 0)
            Text("#\(entry.rank)").font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundColor(yellow)
            Text("\(entry.rp) RP  /  \(entry.tier)").font(.caption.weight(.semibold))
                .foregroundColor(.white)
            HStack(spacing: 4) {
                Image(systemName: "flame.fill").foregroundColor(yellow)
                Text("\(entry.streak) day streak  /  \(entry.record)")
                    .font(.caption2).foregroundColor(.white.opacity(0.75))
            }
        }

        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(ink, for: .widget)
        } else {
            content.padding().background(ink)
        }
    }
}

@main
struct BeatdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BeatdownWidget", provider: BeatdownProvider()) { entry in
            BeatdownWidgetView(entry: entry)
        }
        .configurationDisplayName("Beatdown")
        .description("Your rank, RP and day streak.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
