import SwiftUI

enum ImportSource: Identifiable {
    case files
    case folder
    case camera
    case photos

    var id: Self { self }

    var title: String {
        switch self {
        case .files: "Dateien"
        case .folder: "Ordner"
        case .camera: "Kamera"
        case .photos: "Fotos"
        }
    }

    var systemImage: String {
        switch self {
        case .files: "doc.badge.plus"
        case .folder: "folder.badge.plus"
        case .camera: "camera.fill"
        case .photos: "photo.on.rectangle.angled"
        }
    }
}

struct ImportSourceConfirmationDialog: ViewModifier {
    @Binding var isPresented: Bool
    let includesFolder: Bool
    let onSelect: (ImportSource) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Rechnung importieren", isPresented: $isPresented, titleVisibility: .visible) {
            Button {
                onSelect(.camera)
            } label: {
                Label("Kamera", systemImage: ImportSource.camera.systemImage)
            }

            Button {
                onSelect(.photos)
            } label: {
                Label("Fotos", systemImage: ImportSource.photos.systemImage)
            }

            Button {
                onSelect(.files)
            } label: {
                Label("Dateien", systemImage: ImportSource.files.systemImage)
            }

            if includesFolder {
                Button {
                    onSelect(.folder)
                } label: {
                    Label("Ordner", systemImage: ImportSource.folder.systemImage)
                }
            }

            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Wähle Kamera, Fotos, Dateien oder einen Ordner.")
        }
    }
}

extension View {
    func importSourceDialog(
        isPresented: Binding<Bool>,
        includesFolder: Bool = false,
        onSelect: @escaping (ImportSource) -> Void
    ) -> some View {
        modifier(ImportSourceConfirmationDialog(
            isPresented: isPresented,
            includesFolder: includesFolder,
            onSelect: onSelect
        ))
    }
}
