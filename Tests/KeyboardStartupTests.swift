import XCTest
import UIKit

final class KeyboardStartupTests: XCTestCase {
    @MainActor
    func testKeyboardLoadsBeforeAHostTextFieldIsAttached() {
        let keyboard = KeyboardViewController()
        keyboard.loadViewIfNeeded()
        let view = keyboard.view!
        view.frame = CGRect(x: 0, y: 0, width: 375, height: 310)
        view.layoutIfNeeded()
        func visible(_ view: UIView) -> [String] {
            if view.isHidden { return [] }
            if let button = view as? UIButton {
                XCTAssertGreaterThan(button.bounds.height, 10)
                return [button.accessibilityLabel ?? ""]
            }
            return view.subviews.flatMap { visible($0) }
        }
        let controls = visible(view)
        for label in ["Nuance", "Contexte", "Clavier", "a", "z", "espace", "Changer de clavier"] {
            XCTAssertTrue(controls.contains(label), label)
        }
    }
}
