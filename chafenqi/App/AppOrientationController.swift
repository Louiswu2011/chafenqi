import UIKit

/// 控制 iPhone 能否横屏。默认只竖屏；中二谱面查看器打开期间临时放开。
/// iPad 始终返回 `.all`，与 Info.plist 的 iPad 设置一致。
@MainActor
final class AppOrientationController {
    static let shared = AppOrientationController()

    private let isPad: () -> Bool
    private(set) var allowsLandscape = false

    init(isPad: @escaping () -> Bool = { UIDevice.current.userInterfaceIdiom == .pad }) {
        self.isPad = isPad
    }

    var supportedMask: UIInterfaceOrientationMask {
        if isPad() { return .all }
        return allowsLandscape ? .allButUpsideDown : .portrait
    }

    /// 只改状态并通知系统重新询问支持的方向，不触发旋转。
    func setAllowsLandscape(_ allowed: Bool) {
        allowsLandscape = allowed
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                var controller = window.rootViewController
                while let current = controller {
                    current.setNeedsUpdateOfSupportedInterfaceOrientations()
                    controller = current.presentedViewController
                }
            }
        }
    }

    /// 请求旋转到 `mask` 内的方向，等到界面方向变化或超时（0.6s）后返回。
    func request(_ mask: UIInterfaceOrientationMask) async {
        guard let scene = Self.activeWindowScene() else { return }
        if mask.contains(Self.orientationMask(scene.effectiveGeometry.interfaceOrientation)) { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
        for _ in 0..<12 {
            guard (try? await Task.sleep(for: .milliseconds(50))) != nil else { return }
            if mask.contains(Self.orientationMask(scene.effectiveGeometry.interfaceOrientation)) { return }
        }
    }

    private static func activeWindowScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }

    private static func orientationMask(_ orientation: UIInterfaceOrientation) -> UIInterfaceOrientationMask {
        switch orientation {
        case .portrait: .portrait
        case .portraitUpsideDown: .portraitUpsideDown
        case .landscapeLeft: .landscapeLeft
        case .landscapeRight: .landscapeRight
        default: .portrait
        }
    }
}
