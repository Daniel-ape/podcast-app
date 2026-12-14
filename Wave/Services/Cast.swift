import GoogleCast
import SwiftUI
import UIKit
import AVKit

/// Chromecast: hittar enheter på samma wifi och skickar avsnittet dit.
/// Telefonen blir då en fjärrkontroll; spelaren i appen styr ljudet på tv:n eller högtalaren.
final class CastManager: NSObject, ObservableObject, GCKSessionManagerListener {
    static let shared = CastManager()

    @Published private(set) var isConnected = false
    @Published private(set) var deviceName: String?
    weak var player: Player?

    /// Var avsnittet var på tv:n när anslutningen bröts, så telefonen kan fortsätta därifrån
    private var lastRemotePosition: Double = 0

    static func setup() {
        let criteria = GCKDiscoveryCriteria(applicationID: kGCKDefaultMediaReceiverApplicationID)
        let options = GCKCastOptions(discoveryCriteria: criteria)
        options.physicalVolumeButtonsWillControlDeviceVolume = true
        options.suspendSessionsWhenBackgrounded = false
        GCKCastContext.setSharedInstanceWith(options)
        GCKCastContext.sharedInstance().sessionManager.add(shared)
    }

    var client: GCKRemoteMediaClient? {
        GCKCastContext.sharedInstance().sessionManager.currentCastSession?.remoteMediaClient
    }

    func disconnect() {
        lastRemotePosition = client?.approximateStreamPosition() ?? lastRemotePosition
        GCKCastContext.sharedInstance().sessionManager.endSessionAndStopCasting(true)
    }

    private func started(_ session: GCKSession) {
        isConnected = true
        deviceName = session.device.friendlyName
        MainActor.assumeIsolated { player?.castDidStart() }
    }

    private func ended() {
        let was = isConnected
        isConnected = false
        deviceName = nil
        let pos = lastRemotePosition
        lastRemotePosition = 0
        if was { MainActor.assumeIsolated { player?.castDidEnd(position: pos) } }
    }

    /// Spelaren meddelar var tv:n är, så läget finns kvar om anslutningen bryts plötsligt
    func remember(position: Double) {
        if position > 0 { lastRemotePosition = position }
    }

    // MARK: GCKSessionManagerListener

    func sessionManager(_ sessionManager: GCKSessionManager, didStart session: GCKSession) {
        started(session)
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didResumeSession session: GCKSession) {
        started(session)
    }

    func sessionManager(_ sessionManager: GCKSessionManager, willEnd session: GCKSession) {
        if let c = client { remember(position: c.approximateStreamPosition()) }
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didEnd session: GCKSession, withError error: Error?) {
        ended()
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didFailToStart session: GCKSession, withError error: Error) {
        ended()
    }
}

/// Googles egen Cast-knapp: visar enheterna på nätverket och lyser när appen castar
struct CastButton: UIViewRepresentable {
    var color: UIColor = .white

    func makeUIView(context: Context) -> GCKUICastButton {
        let b = GCKUICastButton(frame: CGRect(x: 0, y: 0, width: 24, height: 24))
        b.tintColor = color
        return b
    }

    func updateUIView(_ uiView: GCKUICastButton, context: Context) {
        uiView.tintColor = color
    }
}

extension Episode {
    /// Ljudtypen gissad från adressen (Chromecast vill veta den)
    var audioMimeType: String {
        let path = (URL(string: audioURL)?.path ?? audioURL).lowercased()
        if path.hasSuffix(".m4a") || path.hasSuffix(".mp4") || path.hasSuffix(".m4b") || path.hasSuffix(".aac") { return "audio/mp4" }
        if path.hasSuffix(".ogg") || path.hasSuffix(".oga") || path.hasSuffix(".opus") { return "audio/ogg" }
        if path.hasSuffix(".wav") { return "audio/wav" }
        return "audio/mpeg"
    }
}

/// En knapp för att välja var ljudet spelas: AirPlay eller Chromecast
struct OutputButton: View {
    @ObservedObject private var cast = CastManager.shared
    @State private var picker = AirPlayPicker.Holder()

    var body: some View {
        Menu {
            Button {
                picker.show()
            } label: {
                Label("AirPlay", systemImage: "airplayaudio")
            }
            Button {
                GCKCastContext.sharedInstance().presentCastDialog()
            } label: {
                Label(cast.deviceName ?? "Chromecast", systemImage: cast.isConnected ? "checkmark" : "tv.and.mediabox")
            }
        } label: {
            Image(systemName: cast.isConnected ? "tv.and.mediabox.fill" : "airplayaudio")
                .font(.title2)
                .foregroundStyle(cast.isConnected ? Theme.accent : Color.white.opacity(0.85))
        }
        .background(AirPlayPicker(holder: picker).frame(width: 1, height: 1).opacity(0.01))
    }
}

/// Osynlig AirPlay-väljare som kan öppnas från menyn
struct AirPlayPicker: UIViewRepresentable {
    final class Holder {
        weak var view: AVRoutePickerView?
        func show() {
            guard let v = view else { return }
            for case let b as UIButton in v.subviews { b.sendActions(for: .touchUpInside) }
        }
    }

    let holder: Holder

    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.prioritizesVideoDevices = false
        holder.view = v
        return v
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) { holder.view = uiView }
}
