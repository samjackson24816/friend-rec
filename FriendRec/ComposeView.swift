import SwiftUI

/// The form for a new recommendation, as the Add tab, or for editing one of your own, as a sheet.
struct ComposeView: View {
    private enum Sharing { case everyone, specific }

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var link = ""
    @State private var title = ""
    @State private var fetchedTitle: String?
    /// Set once the user picks a type. Until then the link decides.
    @State private var pickedType: MediaType?
    @State private var note = ""
    @State private var sharing = Sharing.everyone
    @State private var selected: Set<String> = []
    @FocusState private var isTyping: Bool

    private let editing: Recommendation?
    private let onClear: () -> Void
    private let onPost: () -> Void

    init(onClear: @escaping () -> Void, onPost: @escaping () -> Void) {
        editing = nil
        self.onClear = onClear
        self.onPost = onPost
    }

    init(editing: Recommendation) {
        self.editing = editing
        onClear = {}
        onPost = {}
        _link = State(initialValue: editing.url?.absoluteString ?? "")
        _title = State(initialValue: editing.title)
        _pickedType = State(initialValue: editing.type)
        _note = State(initialValue: editing.note)
        if case .only(let ids) = editing.audience {
            _sharing = State(initialValue: .specific)
            _selected = State(initialValue: Set(ids))
        }
    }

    private var url: URL? { LinkParser.url(from: link) }
    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var type: MediaType { pickedType ?? url.map(MediaType.guess) ?? .other }
    private var hasBadLink: Bool { !link.isEmpty && url == nil }
    private var canPost: Bool {
        !hasBadLink && (url != nil || !trimmedTitle.isEmpty) && !trimmedNote.isEmpty && (sharing == .everyone || !chosenFriends.isEmpty)
    }

    /// Leaves out people who were picked earlier but aren't friends any more.
    private var chosenFriends: [String] { store.friends.map(\.id).filter(selected.contains).sorted() }
    private var audience: Audience { sharing == .everyone ? .allFriends : .only(chosenFriends) }

    private var hasChanges: Bool {
        guard let editing else { return !link.isEmpty || !title.isEmpty || !note.isEmpty || pickedType != nil || sharing != .everyone }
        return link != (editing.url?.absoluteString ?? "") || title != editing.title || note != editing.note
            || type != editing.type || audience != editing.audience
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Link (optional)", text: $link)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isTyping)
                    TextField("Title", text: $title)
                        .focused($isTyping)
                    Picker("Type", selection: Binding(get: { type }, set: { pickedType = $0 })) {
                        ForEach(MediaType.allCases) { Text($0.label).tag($0) }
                    }
                } footer: {
                    Text(hasBadLink
                         ? "Enter a web link, like example.com/article."
                         : "Add a link, or just type a title.")
                }

                Section("Why you recommend it") {
                    TextField("What did you like about it?", text: $note, axis: .vertical)
                        .lineLimit(4...10)
                        .focused($isTyping)
                }

                Section {
                    Picker("Share with", selection: $sharing) {
                        Text("Everyone").tag(Sharing.everyone)
                        Text("Specific People").tag(Sharing.specific)
                    }
                } footer: {
                    Text(sharing == .everyone
                         ? "People you add later will see this too."
                         : "Only the people you select will see this.")
                }

                if sharing == .specific {
                    Section("People") {
                        if store.friends.isEmpty {
                            Text("Add people to share with them.").foregroundStyle(.secondary)
                        }
                        ForEach(store.friends) { friend in
                            CheckboxRow(person: friend, isOn: selected.contains(friend.id)) {
                                selected.formSymmetricDifference([friend.id])
                            }
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .onChange(of: sharing) { isTyping = false } // Otherwise the keyboard covers the list of people.
            .navigationTitle(editing == nil ? "New Recommendation" : "Edit Recommendation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if editing != nil {
                        Button("Cancel") { dismiss() }
                    } else if hasChanges {
                        Button("Clear", action: onClear)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? "Post" : "Save", action: save).disabled(!canPost)
                }
            }
            .task(id: url) { await fetchTitle() }
            .interactiveDismissDisabled(hasChanges)
        }
    }

    /// Fills in the page's title once typing pauses, unless the user wrote their own.
    private func fetchTitle() async {
        if title == fetchedTitle { title = "" }
        fetchedTitle = nil
        guard let url, title.isEmpty else { return }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        let found = await PageTitle.fetch(for: url)
        guard !Task.isCancelled, let found, title.isEmpty else { return }
        title = found
        fetchedTitle = found
    }

    private func save() {
        guard canPost else { return }
        let finalTitle = trimmedTitle.isEmpty ? (url?.displayHost ?? "") : trimmedTitle
        if let editing {
            store.edit(editing.id, type: type, url: url, title: finalTitle, note: trimmedNote, audience: audience)
            dismiss()
        } else {
            store.post(type: type, url: url, title: finalTitle, note: trimmedNote, audience: audience)
            isTyping = false
            onPost()
        }
    }
}

/// A person with a circular checkbox. Tapping anywhere on the row toggles it.
private struct CheckboxRow: View {
    let person: Person
    let isOn: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack {
                PersonLabel(person: person)
                Spacer()
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
