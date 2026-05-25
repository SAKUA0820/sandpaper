import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = SandingViewModel()

    var body: some View {
        VStack(spacing: 22) {
            header

            WoodSphereView(
                intensity: viewModel.signal.intensity,
                roughness: viewModel.signal.roughness,
                isActive: viewModel.signal.isContacting
            )
            .frame(maxWidth: 380)
            .aspectRatio(1, contentMode: .fit)
            .padding(.vertical, 8)

            VStack(spacing: 12) {
                MeterRow(
                    title: "Pressure",
                    value: viewModel.signal.intensity,
                    tint: .teal
                )
                MeterRow(
                    title: "Grain",
                    value: viewModel.signal.roughness,
                    tint: .orange
                )
            }

            controls

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(24)
        .background {
            LinearGradient(
                colors: [
                    Color(red: 0.96, green: 0.98, blue: 0.97),
                    Color(red: 0.88, green: 0.93, blue: 0.94)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Sphere Sander")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)

                Text(statusText)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Button {
                viewModel.toggleSanding()
            } label: {
                Image(systemName: viewModel.isSanding ? "stop.fill" : "play.fill")
                    .font(.title3.weight(.bold))
                    .frame(width: 54, height: 54)
                    .foregroundStyle(.white)
                    .background(viewModel.isSanding ? Color.red : Color.teal)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.16), radius: 12, x: 0, y: 8)
            }
            .accessibilityLabel(viewModel.isSanding ? "Stop sanding" : "Start sanding")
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
        .padding(16)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(.black.opacity(0.07), lineWidth: 1)
        }
    }

    private var statusText: String {
        guard viewModel.hapticsAvailable else {
            return "Haptics are unavailable on this device."
        }

        if viewModel.signal.isContacting {
            return "Sanding the virtual 20 cm wood sphere"
        }

        return viewModel.isSanding ? "Ready for contact" : "Tap play to begin"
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
                .foregroundStyle(.secondary)
                .frame(width: 76, alignment: .leading)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.black.opacity(0.08))

                    Capsule()
                        .fill(tint)
                        .frame(width: max(8, proxy.size.width * value))
                }
            }
            .frame(height: 10)

            Text(value.formatted(.percent.precision(.fractionLength(0))))
                .font(.footnote.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.horizontal, 4)
    }
}

#Preview {
    ContentView()
}
