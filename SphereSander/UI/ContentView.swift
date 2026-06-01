import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = SandingViewModel()

    var body: some View {
        ZStack {
            SandpaperSurfaceView(
                intensity: viewModel.signal.intensity,
                roughness: viewModel.signal.roughness,
                isActive: viewModel.signal.isContacting
            )
            .ignoresSafeArea()

            WoodDustParticleField(
                intensity: viewModel.signal.intensity,
                roughness: viewModel.signal.roughness,
                directionX: viewModel.signal.dustDirectionX,
                directionY: viewModel.signal.dustDirectionY,
                isActive: viewModel.signal.isContacting
            )
            .allowsHitTesting(false)

            VStack(spacing: 18) {
                header

                Spacer(minLength: 0)

                bottomPanel
            }
            .padding(20)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Sphere Sander")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.32), radius: 6, x: 0, y: 2)

                Text(statusText)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(2)
                    .shadow(color: .black.opacity(0.26), radius: 5, x: 0, y: 2)
            }

            Spacer(minLength: 8)

            Button {
                viewModel.toggleSanding()
            } label: {
                Image(systemName: viewModel.isSanding ? "stop.fill" : "play.fill")
                    .font(.title3.weight(.bold))
                    .frame(width: 54, height: 54)
                    .foregroundStyle(viewModel.isSanding ? Color(red: 0.32, green: 0.11, blue: 0.06) : Color(red: 0.16, green: 0.12, blue: 0.08))
                    .background(viewModel.isSanding ? Color(red: 0.94, green: 0.62, blue: 0.34) : Color(red: 0.96, green: 0.83, blue: 0.55))
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.34), radius: 14, x: 0, y: 9)
            }
            .accessibilityLabel(viewModel.isSanding ? "Stop sanding" : "Start sanding")
        }
    }

    private var bottomPanel: some View {
        VStack(spacing: 14) {
            VStack(spacing: 12) {
                MeterRow(
                    title: "Pressure",
                    value: viewModel.signal.intensity,
                    tint: Color(red: 0.92, green: 0.68, blue: 0.35)
                )
                MeterRow(
                    title: "Grain",
                    value: viewModel.signal.roughness,
                    tint: Color(red: 0.72, green: 0.84, blue: 0.64)
                )
            }

            controls

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(Color(red: 1.0, green: 0.58, blue: 0.46))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(.black.opacity(0.26), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Toggle(isOn: Binding(
                get: { viewModel.hapticsEnabled },
                set: { viewModel.setHapticsEnabled($0) }
            )) {
                Label("Haptics", systemImage: "waveform.path")
            }
            .disabled(!viewModel.hapticsAvailable)

            Toggle(isOn: Binding(
                get: { viewModel.audioEnabled },
                set: { viewModel.setAudioEnabled($0) }
            )) {
                Label("Sound", systemImage: "speaker.wave.2.fill")
            }
        }
        .toggleStyle(.switch)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white.opacity(0.88))
    }

    private var statusText: String {
        guard viewModel.hapticsAvailable else {
            return "Haptics are unavailable on this device."
        }

        if viewModel.signal.isContacting {
            return "Sanding"
        }

        return viewModel.isSanding ? "Ready" : "Tap play"
    }
}

private struct SandpaperSurfaceView: View {
    let intensity: Double
    let roughness: Double
    let isActive: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)

                context.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 0.42, green: 0.36, blue: 0.29),
                            Color(red: 0.28, green: 0.26, blue: 0.22),
                            Color(red: 0.52, green: 0.44, blue: 0.34)
                        ]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )

                drawFiberLines(in: context, size: size)
                drawGrit(in: context, size: size)
            }
        }
    }

    private func drawFiberLines(in context: GraphicsContext, size: CGSize) {
        let count = 95

        for index in 0..<count {
            let seed = CGFloat(index)
            let y = unitHash(seed * 2.1 + 0.7) * size.height
            let xOffset = unitHash(seed * 3.7 + 1.2) * size.width * 0.28
            let length = size.width * (0.24 + unitHash(seed * 1.8) * 0.42)
            let opacity = 0.055 + unitHash(seed * 4.6) * 0.075
            var path = Path()

            path.move(to: CGPoint(x: -length * 0.25 + xOffset, y: y))
            path.addLine(to: CGPoint(x: length + xOffset, y: y + length * 0.18))

            context.stroke(
                path,
                with: .color(.white.opacity(opacity)),
                lineWidth: 0.6 + unitHash(seed) * 1.2
            )
        }
    }

    private func drawGrit(in context: GraphicsContext, size: CGSize) {
        let count = 760

        for index in 0..<count {
            let seed = CGFloat(index)
            let x = unitHash(seed * 12.91 + 4.2) * size.width
            let y = unitHash(seed * 7.31 + 9.4) * size.height
            let radius = 0.45 + unitHash(seed * 5.53) * 1.65
            let darkness = unitHash(seed * 8.23)
            let opacity = 0.18 + unitHash(seed * 2.37) * 0.35
            let color = darkness > 0.52
                ? Color.black.opacity(opacity)
                : Color(red: 0.82, green: 0.72, blue: 0.56).opacity(opacity * 0.85)

            context.fill(
                Path(ellipseIn: CGRect(x: x, y: y, width: radius, height: radius)),
                with: .color(color)
            )
        }
    }

    private func unitHash(_ value: CGFloat) -> CGFloat {
        let hashed = sin(value * 12.9898) * 43758.5453
        return hashed - floor(hashed)
    }
}

private struct WoodDustParticleField: View {
    let intensity: Double
    let roughness: Double
    let directionX: Double
    let directionY: Double
    let isActive: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                guard isActive else { return }

                let time = timeline.date.timeIntervalSinceReferenceDate
                let particleCount = 330
                let activeIntensity = CGFloat(intensity.clamped(to: 0...1))
                let activeRoughness = CGFloat(roughness.clamped(to: 0...1))
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.48)
                let trail = normalizedDirection()
                let perpendicular = CGPoint(x: -trail.y, y: trail.x)
                let diagonal = sqrt(size.width * size.width + size.height * size.height)
                let burstPeriod = 1.18 - Double(activeIntensity) * 0.38
                let burstProgress = burstPhase(time / max(0.62, burstPeriod))
                let burstDuration: CGFloat = 0.42

                guard burstProgress <= burstDuration else { return }

                for index in 0..<particleCount {
                    let seed = CGFloat(index)
                    let stagger = unitHash(seed * 1.97 + 0.3) * burstDuration * 0.52
                    let age = (burstProgress - stagger) / burstDuration

                    guard age >= 0, age <= 1 else {
                        continue
                    }

                    let progress = easeOut(age)
                    let fade = pow(max(0, 1 - age), 1.85)
                    let bandOffset = (unitHash(seed * 6.71) - 0.5) * diagonal * 0.82
                    let launchOffset = (unitHash(seed * 5.43) - 0.5) * diagonal * 0.06
                    let startDistance = diagonal * (0.62 + unitHash(seed * 4.31) * 0.24)
                    let travelDistance = diagonal * (1.10 + unitHash(seed * 3.11) * 0.45) * progress
                    let jitter = (unitHash(seed * 2.29 + CGFloat(Int(time * 11))) - 0.5) * size.width * 0.010 * (1 - age)
                    let originX = center.x + perpendicular.x * bandOffset - trail.x * startDistance + trail.x * launchOffset
                    let originY = center.y + perpendicular.y * bandOffset - trail.y * startDistance + trail.y * launchOffset
                    let x = originX + trail.x * travelDistance + perpendicular.x * jitter
                    let y = originY + trail.y * travelDistance + perpendicular.y * jitter

                    guard x > -36, x < size.width + 36, y > -36, y < size.height + 36 else {
                        continue
                    }

                    let dustSize = 1.30 + unitHash(seed * 8.89) * (2.45 + activeRoughness * 1.10)
                    let opacity = fade * (0.34 + activeIntensity * 0.58)
                    let rect = CGRect(
                        x: x,
                        y: y,
                        width: dustSize * (0.85 + unitHash(seed * 4.77) * 0.7),
                        height: dustSize
                    )

                    let color = Color(
                        red: 0.72 + Double(unitHash(seed * 2.71)) * 0.22,
                        green: 0.48 + Double(unitHash(seed * 3.93)) * 0.18,
                        blue: 0.22 + Double(unitHash(seed * 4.81)) * 0.10
                    )

                    context.fill(Path(ellipseIn: rect), with: .color(color.opacity(opacity)))
                }
            }
            .animation(.easeOut(duration: 0.18), value: isActive)
        }
    }

    private func burstPhase(_ value: Double) -> CGFloat {
        let wrapped = value - floor(value)
        return CGFloat(wrapped)
    }

    private func easeOut(_ value: CGFloat) -> CGFloat {
        1 - pow(1 - value, 2.25)
    }

    private func normalizedDirection() -> CGPoint {
        let x = CGFloat(directionX)
        let y = CGFloat(directionY)
        let magnitude = sqrt(x * x + y * y)

        guard magnitude > 0.001 else {
            return CGPoint(x: -1, y: 0)
        }

        return CGPoint(x: x / magnitude, y: y / magnitude)
    }

    private func unitHash(_ value: CGFloat) -> CGFloat {
        let hashed = sin(value * 12.9898) * 43758.5453
        return hashed - floor(hashed)
    }
}

private struct MeterRow: View {
    let title: String
    let value: Double
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
                .frame(width: 76, alignment: .leading)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.black.opacity(0.26))

                    Capsule()
                        .fill(tint)
                        .frame(width: max(8, proxy.size.width * value))
                }
            }
            .frame(height: 10)

            Text(value.formatted(.percent.precision(.fractionLength(0))))
                .font(.footnote.monospacedDigit().weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.horizontal, 4)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
