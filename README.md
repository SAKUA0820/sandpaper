# Sphere Sander

SwiftUI, Core Motion, Core Haptics, and AVAudioEngine base project for an iPhone app that treats the phone like sandpaper rubbing a virtual 20 cm wooden sphere.

## Open

Open `SphereSander.xcodeproj` in Xcode, select the `SphereSander` target, set your signing team, and run on a physical iPhone.

The simulator can show the UI, but Core Haptics and real motion response need a device.

## Structure

- `SphereSander/App`: SwiftUI app entry point.
- `SphereSander/UI`: Main interface and wooden sphere visualization.
- `SphereSander/Features/Sanding`: Motion signal model, detector, and view model.
- `SphereSander/Services`: Core Haptics texture loop and procedural sanding audio.

## Next tuning points

- Adjust the thresholds in `SandingMotionDetector` after testing with real hand motion.
- Replace the procedural audio with recorded sanding samples if the desired texture is more realistic.
- Add calibration so the virtual sphere can remember a rough position in front of the user.
