import SwiftUI
import UIKit

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    var onComplete: (() -> Void)?

    func makeUIViewController(context: Context) -> UIViewController {
        ShareHostingController(
            activityItems: activityItems,
            onComplete: onComplete
        )
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

private final class ShareHostingController: UIViewController {
    private let activityItems: [Any]
    private let onComplete: (() -> Void)?
    private var didPresent = false

    init(activityItems: [Any], onComplete: (() -> Void)?) {
        self.activityItems = activityItems
        self.onComplete = onComplete
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didPresent else { return }
        didPresent = true

        DispatchQueue.main.async { [weak self] in
            self?.presentShareSheet()
        }
    }

    private func presentShareSheet() {
        guard !activityItems.isEmpty else {
            onComplete?()
            dismiss(animated: true)
            return
        }

        let controller = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )

        controller.completionWithItemsHandler = { [weak self] _, _, _, _ in
            self?.onComplete?()
        }

        if let popover = controller.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }

        present(controller, animated: true)
    }
}
