import PhotosUI
import SwiftUI

struct EditProfileView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var username: String
    @State private var photo: Data?
    @State private var pickedItem: PhotosPickerItem?
    @State private var photoFailed = false

    init(me: Person) {
        _name = State(initialValue: me.name)
        _username = State(initialValue: me.username)
        _photo = State(initialValue: me.photo)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let usernameProblem = store.usernameProblem(username)
        NavigationStack {
            Form {
                Section {
                    PhotosPicker(selection: $pickedItem, matching: .images) {
                        VStack(spacing: 12) {
                            Avatar(name: name, photo: photo, size: 96)
                            Text(photo == nil ? "Add Photo" : "Change Photo")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .listRowSeparator(.hidden)
                    if photo != nil {
                        Button("Remove Photo", role: .destructive) {
                            photo = nil
                            pickedItem = nil
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                Section {
                    LabeledContent("Name") {
                        TextField("Name", text: $name)
                            .textContentType(.name)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Username") {
                        TextField("Username", text: $username)
                            .textContentType(.username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .multilineTextAlignment(.trailing)
                    }
                } footer: {
                    if let usernameProblem {
                        Text(usernameProblem).foregroundStyle(.red)
                    } else {
                        Text("People can find you by your username.")
                    }
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateProfile(name: name, username: username, photo: photo)
                        dismiss()
                    }
                    .disabled(trimmedName.isEmpty || usernameProblem != nil)
                }
            }
            .task(id: pickedItem) { await loadPhoto() }
            .alert("Couldn't Use That Photo", isPresented: $photoFailed) {} message: {
                Text("Try a different one.")
            }
        }
    }

    private func loadPhoto() async {
        guard let pickedItem else { return }
        let loaded = try? await pickedItem.loadTransferable(type: Data.self)
        guard !Task.isCancelled else { return }
        if let loaded, let small = Self.squareJPEG(from: loaded) {
            photo = small
        } else {
            photoFailed = true
        }
    }

    /// Crops to a centered square and shrinks it, so photos stay small to store and send.
    private static func squareJPEG(from data: Data, side: CGFloat = 256) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = side / min(image.size.width, image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
            .jpegData(withCompressionQuality: 0.8) { _ in
                image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2,
                                      width: size.width, height: size.height))
            }
    }
}

/// Shown once, before the rest of the app.
struct ChooseUsernameView: View {
    @Environment(Store.self) private var store
    @State private var username = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        let problem = store.usernameProblem(username)
        NavigationStack {
            Form {
                Section {
                    TextField("Username", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isTyping)
                        .submitLabel(.continue)
                        .onSubmit { store.chooseUsername(username) }
                } header: {
                    Text("People can find you by it. You can change it later.").fontWeight(.regular)
                } footer: {
                    if let problem, !username.isEmpty {
                        Text(problem).foregroundStyle(.red)
                    } else {
                        Text("3 to 20 letters, numbers, periods or underscores.")
                    }
                }
            }
            .navigationTitle("Pick a Username")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Continue") { store.chooseUsername(username) }.disabled(problem != nil)
                }
            }
            .onAppear { isTyping = true }
        }
    }
}
