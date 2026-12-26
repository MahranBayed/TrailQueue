import SwiftUI

struct ObservationEditor: View {
    @Bindable var journal: Journal
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New observation")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            TextField("What did you notice?", text: $journal.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .focused($focused)
                .lineLimit(3...6)
                .padding()
                .background(Ink.card, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Observation")
            Text("\(journal.draft.count) / 240 characters")
                .font(.callout)
                .foregroundStyle(journal.draft.count > 240 ? Ink.amber : Ink.muted)
            if journal.problem == .save {
                Text("Couldn’t save. Your draft is still here.").foregroundStyle(Ink.amber)
            }
            HStack {
                Button("Cancel") {
                    journal.draft = ""
                    dismiss()
                }
                .padding(.horizontal)
                .frame(minHeight: 44)
                Spacer()
                Button {
                    Task {
                        await journal.addNote()
                        if journal.draft.isEmpty { dismiss() }
                    }
                } label: {
                    Text("Save")
                        .bold()
                        .padding(.horizontal, 24)
                        .frame(minHeight: 44)
                        .foregroundStyle(Ink.canvas)
                        .background(Ink.accent, in: Capsule())
                }
                .disabled(!journal.canAdd)
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        #if os(macOS)
        .frame(width: 360)
        #endif
        .disabled(journal.isBusy)
        .interactiveDismissDisabled(journal.isBusy)
        .presentationDetents([.medium, .large])
        .presentationBackground(Ink.canvas)
        .foregroundStyle(.white)
        .tint(Ink.accent)
        .environment(\.colorScheme, .dark)
        .onAppear { focused = true }
    }
}
