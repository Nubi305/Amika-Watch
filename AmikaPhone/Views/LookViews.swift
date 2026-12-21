// phone-look (docs/briefs/phone-look.md) steps 2 and 5: Chat's camera and Photos buttons, the picture waiting to be
// sent, "Looking…" with Stop, and the plain line of who looks or what is missing (AmikaCore LookEyes, tested on Linux).
// The picture is pixels in memory only: never a file, never in Chat's history, gone when the turn ends.
// NOT COMPILED on Linux; judged by the macOS CI.
import PhotosUI
import SwiftUI
import AmikaCore

/// Above Chat's field: her eyes' state, the picture waiting, and the camera and Photos buttons.
struct LookComposerRow: View {
    let model: PhoneModel
    @State private var photoItem: PhotosPickerItem?
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        @Bindable var model = model
        let eyes = model.lookEyes
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            if model.lookingHere {
                HStack(spacing: AmikaSpacing.s) {
                    Label("Looking at your photo", systemImage: "eye")
                        .font(.footnote)
                        .foregroundStyle(palette.colors.text)
                        .accessibilityIdentifier("chatLooking")
                    Spacer(minLength: AmikaSpacing.s)
                    Button("Stop", role: .destructive) { model.stopLooking() }
                        .buttonStyle(.bordered)
                        .accessibilityLabel("Stop looking")
                        .accessibilityIdentifier("chatLookStop")
                }
            }
            if let attachment = model.lookAttachment {
                HStack(spacing: AmikaSpacing.s) {
                    Label(attachment.from == .camera ? "Photo from the camera" : "Photo from your library", systemImage: "photo")
                        .font(.footnote)
                        .foregroundStyle(palette.colors.text)
                        .accessibilityIdentifier("chatLookAttachment")
                    Spacer(minLength: AmikaSpacing.s)
                    Button("Remove") { model.lookAttachment = nil }
                        .buttonStyle(.bordered)
                        .accessibilityLabel("Remove the photo")
                        .accessibilityIdentifier("chatLookRemove")
                }
            }
            HStack(spacing: AmikaSpacing.s) {
                Button {
                    model.lookCameraOpen = true
                } label: {
                    Label("Camera", systemImage: "camera")
                }
                .buttonStyle(.bordered)
                .disabled(!eyes.canLook || !LookCameraSheet.available || model.lookingHere)
                .accessibilityLabel("Show Amika with the camera")
                .accessibilityHint(eyes.line)
                .accessibilityIdentifier("chatCamera")
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    Label("Photos", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.bordered)
                .disabled(!eyes.canLook || model.lookingHere)
                .accessibilityLabel("Show Amika a photo")
                .accessibilityHint(eyes.line)
                .accessibilityIdentifier("chatPhotos")
                Spacer(minLength: 0)
            }
            // Who looks, or what is missing and how to get it: always said when it is not her eyes here.
            if eyes != .phone {
                Text(eyes.line)
                    .font(.footnote)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("chatLookLine")
                if case .cannot(let trouble) = eyes, trouble.opensDownload {
                    Button("Open Settings > Her Mind") { AppNavigator.shared.openHerMind() }
                        .font(.footnote)
                        .accessibilityIdentifier("chatLookGetEyes")
                }
            }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                await model.attachPicture(data)
            }
        }
        .sheet(isPresented: $model.lookCameraOpen) {
            LookCameraSheet { image in
                Task { await model.attachPicture(image, from: .camera) }
            }
            .ignoresSafeArea()
        }
    }
}
