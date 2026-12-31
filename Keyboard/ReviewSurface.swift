import UIKit

extension ReviewPanel {
    // The reading surface can cover the toolbar without resizing the key grid.
    // It must be a sibling of the keyboard's root for the whole card to receive taps.
    func mount(_ surface: UIStackView, in host: UIView, above grid: UIView) {
        host.addSubview(surface)
        surface.axis = .vertical
        surface.spacing = 4
        surface.translatesAutoresizingMaskIntoConstraints = false
        let normal = surface.topAnchor.constraint(equalTo: grid.topAnchor)
        normal.priority = .init(999)
        NSLayoutConstraint.activate([
            normal, surface.leadingAnchor.constraint(equalTo: grid.leadingAnchor),
            surface.trailingAnchor.constraint(equalTo: grid.trailingAnchor),
            surface.bottomAnchor.constraint(equalTo: grid.bottomAnchor)
        ])
    }
}
