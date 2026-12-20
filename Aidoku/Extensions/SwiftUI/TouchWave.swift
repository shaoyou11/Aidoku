import SwiftUI
import UIKit

@available(iOS 17, *)
private enum WaveShader {
    static let library: ShaderLibrary? = {
        #if targetEnvironment(simulator)
        let name = "WaterWaveiphonesimulator"
        #else
        let name = "WaterWaveiphoneos"
        #endif
        guard let asset = NSDataAsset(name: name) else { return nil }
        return ShaderLibrary(data: asset.data)
    }()
}

struct WaterWaveToggle: View {
    @AppStorage("waterWaveEnabled") private var enabled = true
    var body: some View {
        if #available(iOS 17, *) {
            Toggle(isOn: $enabled) { Label("水波动效", systemImage: "water.waves") }
        }
    }
}

extension View {
    func waterWave(enabled: Bool = true, trigger: Int? = nil, origin: UnitPoint = .center, duration: Double = 0.46) -> some View {
        modifier(TouchWave(enabled: enabled, trigger: trigger, origin: origin, duration: duration))
    }
}

private struct TouchWave: ViewModifier {
    let enabled: Bool
    let trigger: Int?
    let origin: UnitPoint
    let duration: Double
    @AppStorage("waterWaveEnabled") private var allowed = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tap = 0
    @State private var point = CGPoint.zero

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 17, *), allowed, enabled, !reduceMotion, let library = WaveShader.library {
            let center = trigger == nil ? point : CGPoint(x: -1 - origin.x, y: -1 - origin.y)
            let refracted = content.keyframeAnimator(initialValue: 0.0, trigger: trigger ?? tap) { view, progress in
                view.layerEffect(library.touchWave(.boundingRect, .float2(center), .float(Float(progress))),
                                 maxSampleOffset: CGSize(width: 7, height: 7),
                                 isEnabled: progress > 0 && progress < 1)
            } keyframes: { _ in
                MoveKeyframe(0.0)
                LinearKeyframe(1.0, duration: duration)
            }
            if trigger == nil {
                refracted.simultaneousGesture(SpatialTapGesture().onEnded { event in
                    point = event.location
                    tap &+= 1
                })
            } else {
                refracted
            }
        } else { content }
    }
}
