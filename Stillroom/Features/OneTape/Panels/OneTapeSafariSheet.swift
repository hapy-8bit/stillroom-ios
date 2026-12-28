import SafariServices
import SwiftUI

/// Presents external HTTPS documentation inside the app without bouncing the user out to Safari.
struct OneTapeSafariSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.entersReaderIfAvailable = false
        configuration.barCollapsingEnabled = true
        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.preferredBarTintColor = UIColor(white: 0.08, alpha: 1)
        controller.preferredControlTintColor = UIColor(red: 0.95, green: 0.49, blue: 0.20, alpha: 1)
        controller.dismissButtonStyle = .done
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
