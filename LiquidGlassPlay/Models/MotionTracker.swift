import SwiftUI
import CoreMotion

final class MotionTracker {
    private let manager = CMMotionManager()
    private(set) var tilt: CGSize = .zero       // x: right tilt positive, y: down tilt positive
    private(set) var lastShake: Date = .distantPast
    private(set) var isRunning: Bool = false

    func start() {
        guard !isRunning else { return }
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 40.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let m = motion else { return }
            // gravity.x: device tilt left/right (-1...1)
            // gravity.y: device tilt forward/back (-1...1)
            // Map to a downward-pulling screen vector: positive x = right, positive y = down
            self.tilt = CGSize(width: CGFloat(m.gravity.x), height: CGFloat(-m.gravity.y))

            let a = m.userAcceleration
            let mag = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()
            if mag > 1.6 {
                self.lastShake = Date()
            }
        }
        isRunning = true
    }

    func stop() {
        guard isRunning else { return }
        manager.stopDeviceMotionUpdates()
        isRunning = false
    }
}
