import SwiftUI

/// A row that opens the recommendation's own page. Swipe or long-press to edit or delete
/// your own posts, or to archive someone else's.
struct RecommendationLink: View {
    @Environment(Store.self) private var store
    @State private var isEditing = false
    let rec: Recommendation
    var showsAuthor = true

    var body: some View {
        NavigationLink(value: rec.id) { RecommendationRow(rec: rec, showsAuthor: showsAuthor) }
            .navigationLinkIndicatorVisibility(.hidden)
            .swipeActions {
                if isMine {
                    deleteButton
                    editButton
                } else {
                    ArchiveButton(rec: rec).tint(.indigo)
                }
            }
            .contextMenu {
                if isMine {
                    editButton
                    deleteButton
                } else {
                    ArchiveButton(rec: rec)
                }
            }
            .sheet(isPresented: $isEditing) { ComposeView(editing: rec) }
    }

    private var isMine: Bool { rec.authorID == Store.myID }
    private var editButton: some View { Button("Edit", systemImage: "pencil") { isEditing = true } }
    private var deleteButton: some View {
        Button("Delete", systemImage: "trash", role: .destructive) { store.delete(rec) }
    }
}

struct ArchiveButton: View {
    @Environment(Store.self) private var store
    let rec: Recommendation

    var body: some View {
        let isArchived = store.isArchived(rec.id)
        Button(isArchived ? "Unarchive" : "Archive",
               systemImage: isArchived ? "tray.and.arrow.up" : "archivebox") {
            withAnimation { store.toggleArchived(rec) }
        }
    }
}

extension EnvironmentValues {
    /// Opens someone's profile in the current tab.
    @Entry var openPerson: (String) -> Void = { _ in }
}

extension View {
    /// Pages every tab can open.
    func appDestinations() -> some View {
        navigationDestination(for: UUID.self) { RecommendationView(recID: $0) }
            .navigationDestination(for: String.self) { PersonView(personID: $0) }
    }
}

struct RecommendationRow: View {
    @Environment(Store.self) private var store
    @Environment(\.openPerson) private var openPerson
    let rec: Recommendation
    var showsAuthor = true
    /// Lists show the start of a long note. The recommendation's own page shows all of it.
    var showsFullText = false

    private var isMine: Bool { rec.authorID == Store.myID }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if showsAuthor, let author = store.person(rec.authorID) {
                    let label = HStack {
                        Avatar(name: author.name, photo: author.photo, size: 24)
                        Text(author.name)
                    }
                    if showsFullText && !isMine {
                        // Not a NavigationLink: in a list, that makes the whole row a link.
                        Button { openPerson(author.id) } label: { label }
                            .buttonStyle(.borderless)
                            .tint(.secondary)
                    } else {
                        label
                    }
                }
                Spacer(minLength: 0)
                Text(rec.date, format: .relative(presentation: .named))
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(rec.title).font(.headline).lineLimit(showsFullText ? nil : 2)
            iconText(rec.type.label, systemImage: rec.type.icon)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(rec.note).lineLimit(showsFullText ? nil : 2)

            if let url = rec.url {
                Link(destination: url) {
                    iconText(url.displayHost, systemImage: "link").lineLimit(1)
                }
                .font(.subheadline)
                .buttonStyle(.borderless)
            }

            if let audienceText {
                iconText(audienceText, systemImage: rec.audience == .allFriends ? "person.2" : "lock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                ForEach(Reaction.allCases, id: \.self) { reaction($0) }
                iconText(rec.comments.isEmpty ? "Comment" : "\(rec.comments.count)", systemImage: "bubble")
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Comments: \(rec.comments.count)")
            }
            .font(.subheadline)
            .padding(.top, 4)
        }
        .padding(.vertical, 4)
    }

    /// Authors see counts. Everyone else gets a button, dimmed until tapped.
    @ViewBuilder private func reaction(_ reaction: Reaction) -> some View {
        let people = rec[keyPath: reaction.people]
        let isOn = people.contains(Store.myID)
        if !isMine {
            Button { store.toggle(reaction, on: rec.id) } label: {
                HStack(spacing: 6) {
                    Text(reaction.emoji)
                        .grayscale(isOn ? 0 : 1)
                        // Red turns almost black in grayscale, so lift the heart to match the eyes.
                        .brightness(!isOn && reaction == .heart ? 0.4 : 0)
                        .opacity(isOn ? 1 : 0.5)
                    if !people.isEmpty { Text("\(people.count)") }
                }
                .padding(.vertical, 6)
                .padding(.trailing, 12)
                .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .tint(isOn ? .accentColor : .secondary)
            .accessibilityLabel(reaction.spokenName)
            .accessibilityValue("\(people.count)")
            .accessibilityAddTraits(isOn ? .isSelected : [])
        } else if !people.isEmpty {
            Text("\(reaction.emoji) \(people.count)")
                .foregroundStyle(.secondary)
                .accessibilityLabel("\(reaction.spokenName): \(people.count)")
        }
    }

    /// A tighter Label: lists reserve a wide icon column and shift the row separator to match.
    private func iconText(_ text: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(text)
        }
    }

    /// Authors see the full audience. Recipients only learn that a post was limited, not who else got it.
    private var audienceText: String? {
        switch rec.audience {
        case .allFriends:
            return isMine ? "Everyone" : nil
        case .only(let ids):
            return isMine ? store.people(ids).map(\.name).formatted() : "Shared with specific people"
        }
    }
}
