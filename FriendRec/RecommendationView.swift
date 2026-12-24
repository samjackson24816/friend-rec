import SwiftUI

/// One recommendation with its reactions and comments.
struct RecommendationView: View {
    @Environment(Store.self) private var store
    let recID: UUID
    @State private var draft = ""
    @State private var isEditing = false
    @FocusState private var isTyping: Bool

    private var hasDraft: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        if let rec = store.recommendation(recID, visibleTo: Store.myID) {
            ScrollViewReader { proxy in
                List {
                    Section { RecommendationRow(rec: rec, showsFullText: true) }

                    let used = Reaction.allCases.filter { !rec[keyPath: $0.people].isEmpty }
                    if !used.isEmpty {
                        Section {
                            ForEach(used, id: \.self) { reaction in
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Text(reaction.emoji).accessibilityLabel(reaction.spokenName)
                                    Text(store.people(rec[keyPath: reaction.people]).map(\.name).formatted())
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }

                    Section("Comments") {
                        if rec.comments.isEmpty {
                            Text("No comments yet")
                                .foregroundStyle(.secondary)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                        }
                        ForEach(rec.comments) { comment in
                            HStack(alignment: .top) {
                                CommentRow(comment: comment)
                                Spacer(minLength: 0)
                                if store.canDelete(comment, on: rec) {
                                    Menu {
                                        deleteButton(comment)
                                    } label: {
                                        Image(systemName: "ellipsis")
                                            .frame(width: 32, height: 32)
                                            .contentShape(.rect)
                                    }
                                    .tint(.secondary)
                                    .padding(.top, -6) // Lines the dots up with the name.
                                    .accessibilityLabel("Comment options")
                                }
                            }
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                                .swipeActions {
                                    if store.canDelete(comment, on: rec) { deleteButton(comment) }
                                }
                                .contextMenu {
                                    if store.canDelete(comment, on: rec) { deleteButton(comment) }
                                }
                        }
                    }
                }
                .onChange(of: rec.comments.count) { old, new in
                    guard new > old, let last = rec.comments.last else { return }
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { commentField }
            .navigationTitle(rec.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
            .toolbar {
                if rec.authorID == Store.myID {
                    Button("Edit") { isEditing = true }
                } else {
                    ArchiveButton(rec: rec)
                }
            }
            .sheet(isPresented: $isEditing) { ComposeView(editing: rec) }
        } else {
            ContentUnavailableView("Recommendation Unavailable", systemImage: "tray",
                                   description: Text("It was deleted or is no longer shared with you."))
        }
    }

    private func deleteButton(_ comment: Comment) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) { store.delete(comment, from: recID) }
    }

    private var commentField: some View {
        HStack(alignment: .bottom) {
            TextField("Add a comment", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($isTyping)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.fill.tertiary, in: .rect(cornerRadius: 18))
            Button("Send", systemImage: "arrow.up.circle.fill") {
                store.addComment(draft, to: recID)
                draft = ""
                isTyping = false
            }
            .labelStyle(.iconOnly)
            .font(.title)
            .disabled(!hasDraft)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

private struct CommentRow: View {
    @Environment(Store.self) private var store
    let comment: Comment

    var body: some View {
        let author = store.person(comment.authorID)
        let name = author?.name ?? "Unknown"
        HStack(alignment: .top, spacing: 12) {
            Avatar(name: name, photo: author?.photo)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(name).fontWeight(.semibold)
                    Text(comment.date, format: .relative(presentation: .named, unitsStyle: .narrow))
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
                Text(comment.text)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
