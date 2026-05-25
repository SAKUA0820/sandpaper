import SwiftUI

struct WoodSphereView: View {
    let intensity: Double
    let roughness: Double
    let isActive: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.94, green: 0.72, blue: 0.42),
                                Color(red: 0.58, green: 0.34, blue: 0.15),
                                Color(red: 0.27, green: 0.19, blue: 0.13)
                            ],
                            center: .topLeading,
                            startRadius: 8,
                            endRadius: 280
                        )
                    )
                    .shadow(color: .black.opacity(0.24), radius: 24, x: 0, y: 18)

                Canvas { context, size in
                    drawWoodGrain(in: context, size: size, time: time)
                    drawSandingContact(in: context, size: size, time: time)
                }
                .clipShape(Circle())

                Circle()
                    .stroke(.white.opacity(0.42), lineWidth: 2)
                    .padding(5)
            }
            .scaleEffect(isActive ? 1.0 + intensity * 0.018 : 1)
            .animation(.easeOut(duration: 0.16), value: intensity)
        }
    }

    private func drawWoodGrain(in context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let lineCount = 22
        let baseOpacity = 0.14 + roughness * 0.12

        for index in 0..<lineCount {
            let fraction = CGFloat(index) / CGFloat(max(1, lineCount - 1))
            let y = size.height * (0.16 + fraction * 0.7)
            let amplitude = size.height * (0.012 + CGFloat(roughness) * 0.018)
            let drift = CGFloat(sin(time * 0.8 + Double(index))) * CGFloat(intensity) * 5
            var path = Path()

            path.move(to: CGPoint(x: size.width * 0.14, y: y + drift))
            for step in 0...44 {
                let t = CGFloat(step) / 44
                let x = size.width * (0.14 + t * 0.72)
                let wave = sin(t * .pi * 3.0 + CGFloat(index) * 0.74) * amplitude
                let taper = sin(t * .pi)
                path.addLine(to: CGPoint(x: x, y: y + wave * taper + drift))
            }

            context.stroke(
                path,
                with: .color(.black.opacity(baseOpacity)),
                lineWidth: 1.0 + CGFloat(roughness) * 1.4
            )
        }
    }

    private func drawSandingContact(in context: GraphicsContext, size: CGSize, time: TimeInterval) {
        guard isActive else { return }

        let contactWidth = size.width * (0.16 + CGFloat(intensity) * 0.12)
        let travel = CGFloat(sin(time * 12)) * size.width * 0.16
        let center = CGPoint(x: size.width * 0.5 + travel, y: size.height * 0.44)
        let rect = CGRect(
            x: center.x - contactWidth / 2,
            y: center.y - size.height * 0.03,
            width: contactWidth,
            height: size.height * 0.06
        )

        var mark = RoundedRectangle(cornerRadius: rect.height / 2).path(in: rect)
        let angle = Angle(degrees: -18)
        mark = mark.applying(CGAffineTransform(translationX: -center.x, y: -center.y))
        mark = mark.applying(CGAffineTransform(rotationAngle: CGFloat(angle.radians)))
        mark = mark.applying(CGAffineTransform(translationX: center.x, y: center.y))

        context.fill(mark, with: .color(.white.opacity(0.22 + intensity * 0.22)))
        context.stroke(mark, with: .color(.black.opacity(0.12)), lineWidth: 1)
    }
}

#Preview {
    WoodSphereView(intensity: 0.7, roughness: 0.8, isActive: true)
        .padding(40)
        .background(Color(red: 0.9, green: 0.95, blue: 0.95))
}
