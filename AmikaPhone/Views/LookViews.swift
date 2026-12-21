// phone-look (docs/briefs/phone-look.md) steps 2 and 5: Chat's camera and Photos buttons, the picture waiting to be
// sent, "Looking…" with Stop, and the plain line of who looks or what is missing (AmikaCore LookEyes, tested on Linux).
// The picture is pixels in memory only: never a file, never in Chat's history, gone when the turn ends.
// NOT COMPILED on Linux; judged by the macOS CI.
import PhotosUI
import SwiftUI
import AmikaCore

/// Above Chat's field, only while there is something to show: "Looking…" with Stop, and the picture waiting.
struct LookComposerRow: View {
    let model: PhoneModel
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        if model.lookingHere {
            HStack(spacing: AmikaSpacing.s) {
                Label("Looking at your photo", systemImage: "eye")
                    .font(.footnote)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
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
                Label(Self.chip(attachment, eyes: model.lookEyes), systemImage: "photo")
                    .font(.footnote)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("chatLookAttachment")
                Spacer(minLength: AmikaSpacing.s)
                Button("Remove") { model.lookAttachment = nil }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Remove the photo")
                    .accessibilityIdentifier("chatLookRemove")
            }
        }
    }

    /// The chip names where the photo came from and, when the Mac will look, says so before Send.
    static func chip(_ attachment: LookAttachment, eyes: LookEyes) -> String {
        let from = attachment.from == .camera ? "Photo from the camera" : "Photo from your library"
        if case .mac = eyes { return from + ". Your Mac will look at it." }
        return from
    }
}

/// Camera and Photos beside Talk: 44-point icons. Each carries who looks or what is missing as its accessibility
/// value; a tap when nobody can look (or there is no camera) says it in an alert, with the way to fix it.
struct LookButtons: View {
    let model: PhoneModel
    @State private var photoItem: PhotosPickerItem?
    @State private var trouble: String?
    @State private var opensSettings = false

    var body: some View {
        @Bindable var model = model
        let eyes = model.lookEyes
        HStack(spacing: AmikaSpacing.xs) {
            Button {
                if !eyes.canLook {
                    tell(eyes)
                } else if !LookCameraSheet.available {
                    trouble = LookOnPhone.noCameraLine
                    opensSettings = false
                } else {
                    model.lookCameraOpen = true
                }
            } label: {
                Image(systemName: "camera").frame(minWidth: 44, minHeight: 44)
            }
            .disabled(model.lookingHere)
            .accessibilityLabel("Show Amika with the camera")
            .accessibilityValue(eyes.line)
            .accessibilityIdentifier("chatCamera")
            if eyes.canLook {
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    Image(systemName: "photo.on.rectangle").frame(minWidth: 44, minHeight: 44)
                }
                .disabled(model.lookingHere)
                .accessibilityLabel("Show Amika a photo")
                .accessibilityValue(eyes.line)
                .accessibilityIdentifier("chatPhotos")
            } else {
                Button { tell(eyes) } label: {
                    Image(systemName: "photo.on.rectangle").frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Show Amika a photo")
                .accessibilityValue(eyes.line)
                .accessibilityIdentifier("chatPhotos")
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
        .alert("Amika can't look yet", isPresented: Binding(get: { trouble != nil }, set: { if !$0 { trouble = nil } })) {
            if opensSettings {
                Button("Open Settings > Her Mind") { AppNavigator.shared.openHerMind() }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text(trouble ?? "")
        }
    }

    private func tell(_ eyes: LookEyes) {
        if case .cannot(let why) = eyes { opensSettings = why.opensDownload } else { opensSettings = false }
        trouble = eyes.line
    }
}
