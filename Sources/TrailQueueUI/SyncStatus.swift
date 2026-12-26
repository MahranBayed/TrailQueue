import SwiftUI
import TrailQueue

struct SyncStatus: View {
    let journal: Journal
    let snapshot: NotebookSnapshot
    @ScaledMetric private var textSize = 14

    private var pending: Int { snapshot.pendingIDs.count }
    private var needsRetry: Bool {
        journal.online && (journal.problem == .lostReply || journal.problem == .sync)
    }

    private var message: (title: String, detail: String, icon: String) {
        if journal.isBusy {
            return ("Updating", "Saving your latest changes.", "arrow.triangle.2.circlepath")
        }
        if !journal.online {
            return ("Offline", "New notes sync when you go online.", "wifi.slash")
        }
        if journal.problem == .lostReply {
            return ("Reply lost", "The server saved the note. Retry to confirm.", "icloud.slash")
        }
        if journal.problem == .sync || pending > 0 {
            return ("Sync paused", "Your notes are still on this device.", "exclamationmark.icloud")
        }
        return ("All synced", "Every note is confirmed by the server.", "checkmark.icloud.fill")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack { title.fixedSize(); Spacer(); action.fixedSize() }
                VStack(alignment: .leading, spacing: 10) { title; action }
            }
            Text(message.detail)
                .font(.system(size: textSize))
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Ink.rule)
            HStack(alignment: .top, spacing: 6) {
                count("On device", snapshot.notes.count)
                count("Pending", pending, color: pending > 0 ? Ink.amber : .white)
                count("On server", journal.serverCount)
            }
        }
        .padding(16)
        .background(Ink.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Ink.rule))
    }

    private var title: some View {
        Label(message.title, systemImage: message.icon)
            .font(.system(.title2, design: .rounded, weight: .bold))
            .foregroundStyle(needsRetry ? Ink.amber : Ink.accent)
            .accessibilityAddTraits(.isHeader)
    }

    private var action: some View {
        Button {
            Task { await journal.sync() }
        } label: {
            Text(needsRetry ? "Retry sync" : "Sync now")
                .font(.system(size: textSize, weight: .bold))
                .padding(.horizontal, 13)
                .frame(minHeight: 44)
                .foregroundStyle(needsRetry ? Ink.canvas : Ink.accent)
                .background(needsRetry ? Ink.accent : Ink.accent.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!journal.online)
    }

    private func count(_ name: String, _ number: Int, color: Color = .white) -> some View {
        VStack(spacing: 3) {
            Text(number, format: .number)
                .font(.system(.title, design: .rounded, weight: .bold))
                .foregroundStyle(color)
            Text(name).font(.callout).foregroundStyle(Ink.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(Text(number, format: .number))
    }
}
