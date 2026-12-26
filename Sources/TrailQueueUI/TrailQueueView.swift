import SwiftUI
import TrailQueue

public struct TrailQueueView: View {
    @State private var journal = Journal()

    public init() {}

    public var body: some View {
        ScrollView {
            if let snapshot = journal.snapshot {
                JournalPage(journal: journal, snapshot: snapshot)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
            } else if journal.problem == .startup {
                ContentUnavailableView {
                    Label("Couldn’t start the notebook", systemImage: "exclamationmark.triangle")
                } actions: {
                    Button("Try again") { Task { await journal.start() } }
                }
            } else {
                ProgressView("Opening notebook").padding()
            }
        }
        .background(Ink.canvas.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .task { await journal.start() }
    }
}

struct JournalPage: View {
    @Bindable var journal: Journal
    let snapshot: NotebookSnapshot
    @State private var composing = false
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 34
    @ScaledMetric private var textSize = 16

    var body: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                Label("FIELD JOURNAL", systemImage: "mountain.2.fill")
                    .font(.footnote.weight(.bold))
                    .tracking(1.5)
                    .foregroundStyle(Ink.accent)
                Text("TrailQueue")
                    .font(.system(size: titleSize, weight: .bold, design: .rounded))
            }
            .padding(.top, 26)
            .padding(.bottom, 58)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            SyncStatus(journal: journal, snapshot: snapshot)
            entries
            networkControls
        }
        .disabled(journal.isBusy)
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
        .background(alignment: .top) { Ridgeline().frame(height: 180) }
        .background(Ink.canvas)
        .foregroundStyle(.white)
        .tint(Ink.accent)
        .font(.system(size: textSize))
        .sheet(isPresented: $composing) {
            ObservationEditor(journal: journal)
        }
    }

    private var entries: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Observations").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Button {
                composing = true
            } label: {
                Label("Add observation", systemImage: "plus")
                    .fontWeight(.semibold)
                    .foregroundStyle(Ink.canvas)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Ink.accent, in: RoundedRectangle(cornerRadius: 15))
            }
            .buttonStyle(.plain)

            ForEach(snapshot.notes) { note in
                let pending = snapshot.pendingIDs.contains(note.id)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: pending ? "clock" : "checkmark.circle.fill")
                        .foregroundStyle(pending ? Ink.amber : Ink.accent)
                        .accessibilityHidden(true)
                    Text(note.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 34)
                .accessibilityElement(children: .combine)
                .accessibilityValue(pending ? "Pending" : "Synced")
                Divider().overlay(Ink.rule)
            }
        }
    }

    private var networkControls: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Network simulator")
                .fontWeight(.semibold)
                .foregroundStyle(Ink.muted)
                .accessibilityAddTraits(.isHeader)
            Toggle(isOn: Binding(
                get: { journal.online },
                set: { value in Task { await journal.setOnline(value) } }
            )) {
                Label("Online", systemImage: "wifi")
            }
            Toggle(isOn: $journal.dropReply) {
                Label("Drop next reply", systemImage: "arrow.uturn.backward")
            }
            .accessibilityHint("Simulate a lost response after the server saves one note.")
        }
        .toggleStyle(NetworkSwitch())
    }
}

private struct NetworkSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                configuration.label.multilineTextAlignment(.leading)
                Spacer()
                Capsule()
                    .fill(configuration.isOn ? Ink.accent : Color.white.opacity(0.2))
                    .frame(width: 48, height: 28)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(configuration.isOn ? Ink.canvas : .white)
                            .frame(width: 22, height: 22).padding(3)
                    }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

#Preview("TrailQueue") {
    TrailQueueView()
}
