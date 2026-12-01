import SwiftUI

// MARK: - Skeuomorphic Color Palette & High-End Materials
public struct SkeuoTheme {
    // Chassis & Metal Plates
    public static let chassisDark = Color(red: 0.06, green: 0.07, blue: 0.08)
    public static let chassisDeep = Color(red: 0.03, green: 0.035, blue: 0.04)
    public static let chassisPlate = Color(red: 0.10, green: 0.11, blue: 0.13)
    public static let chassisPlateLight = Color(red: 0.15, green: 0.16, blue: 0.19)
    public static let plateHighlight = Color(red: 0.28, green: 0.30, blue: 0.35)
    public static let debossedWell = Color(red: 0.025, green: 0.028, blue: 0.032)
    
    // Anodized Aluminum Brushed Metal Gradients
    public static let brushedMetalDark = LinearGradient(
        stops: [
            .init(color: Color(red: 0.15, green: 0.16, blue: 0.18), location: 0.0),
            .init(color: Color(red: 0.11, green: 0.12, blue: 0.13), location: 0.25),
            .init(color: Color(red: 0.13, green: 0.14, blue: 0.16), location: 0.5),
            .init(color: Color(red: 0.09, green: 0.10, blue: 0.11), location: 0.75),
            .init(color: Color(red: 0.14, green: 0.15, blue: 0.17), location: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let metallicBevel = LinearGradient(
        stops: [
            .init(color: Color.white.opacity(0.35), location: 0.0),
            .init(color: Color.white.opacity(0.12), location: 0.2),
            .init(color: Color.black.opacity(0.6), location: 0.8),
            .init(color: Color.black.opacity(0.95), location: 1.0)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    
    public static let metallicInnerBevel = LinearGradient(
        stops: [
            .init(color: Color.black.opacity(0.9), location: 0.0),
            .init(color: Color.black.opacity(0.4), location: 0.3),
            .init(color: Color.white.opacity(0.15), location: 1.0)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    public static let chromeCollar = LinearGradient(
        stops: [
            .init(color: Color(white: 0.90), location: 0.0),
            .init(color: Color(white: 0.45), location: 0.3),
            .init(color: Color(white: 0.75), location: 0.6),
            .init(color: Color(white: 0.20), location: 0.85),
            .init(color: Color(white: 0.60), location: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    // Keycap Materials (Double-Shot PBT with Spherical Dish & Angled Skirt)
    public static let pbtKeycapDishTop = Color(red: 0.25, green: 0.26, blue: 0.30)
    public static let pbtKeycapDishCenter = Color(red: 0.18, green: 0.19, blue: 0.22)
    public static let pbtKeycapDishBottom = Color(red: 0.12, green: 0.13, blue: 0.15)
    public static let pbtKeycapWall = Color(red: 0.08, green: 0.09, blue: 0.10)
    
    public static let pbtKeycapTop = pbtKeycapDishTop
    public static let pbtKeycapBottom = Color(red: 0.10, green: 0.11, blue: 0.13)
    public static let pbtKeycapActiveTop = pbtActiveDishTop
    public static let pbtActiveDishTop = Color(red: 0.24, green: 0.30, blue: 0.42)
    public static let pbtActiveDishBottom = Color(red: 0.12, green: 0.16, blue: 0.24)
    
    // LEDs & Indicator Jewels
    public static let ledGreen = Color(red: 0.1, green: 0.98, blue: 0.45)
    public static let ledAmber = Color(red: 1.0, green: 0.65, blue: 0.05)
    public static let ledRed = Color(red: 1.0, green: 0.20, blue: 0.20)
    public static let ledCyan = Color(red: 0.0, green: 0.88, blue: 1.0)
    public static let ledPurple = Color(red: 0.88, green: 0.25, blue: 1.0)
}

// MARK: - Realistic 3D Countersunk Hex Screw
public struct SkeuoScrew: View {
    var size: CGFloat = 8
    
    public init(size: CGFloat = 8) {
        self.size = size
    }
    
    public var body: some View {
        ZStack {
            // Deep countersunk milled hole
            Circle()
                .fill(Color.black.opacity(0.95))
                .frame(width: size + 2, height: size + 2)
                .overlay(
                    Circle()
                        .stroke(LinearGradient(
                            colors: [Color.black, Color.white.opacity(0.25)],
                            startPoint: .top,
                            endPoint: .bottom
                        ), lineWidth: 0.8)
                )
            
            // Screw head with radial metallic reflection
            Circle()
                .fill(LinearGradient(
                    colors: [Color(white: 0.65), Color(white: 0.30), Color(white: 0.50), Color(white: 0.22)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.8), radius: 1, x: 0, y: 1)
            
            // Hex slot
            Circle()
                .fill(Color.black.opacity(0.85))
                .frame(width: size * 0.48, height: size * 0.48)
            
            // Slotted cross
            Rectangle()
                .fill(Color.white.opacity(0.25))
                .frame(width: size * 0.55, height: 0.8)
            Rectangle()
                .fill(Color.white.opacity(0.25))
                .frame(width: 0.8, height: size * 0.55)
        }
    }
}

// MARK: - Realistic 3D Domed LED Lens Diode
public struct SkeuoLED: View {
    public let isOn: Bool
    public let color: Color
    public let label: String
    
    public init(isOn: Bool, color: Color = SkeuoTheme.ledGreen, label: String = "") {
        self.isOn = isOn
        self.color = color
        self.label = label
    }
    
    public var body: some View {
        HStack(spacing: 7) {
            ZStack {
                // Outer chrome housing collar
                Circle()
                    .fill(SkeuoTheme.chromeCollar)
                    .frame(width: 13, height: 13)
                    .shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
                
                // Recessed well
                Circle()
                    .fill(Color.black)
                    .frame(width: 9.5, height: 9.5)
                
                // Diffused neon bloom (behind lens)
                if isOn {
                    Circle()
                        .fill(color)
                        .frame(width: 16, height: 16)
                        .blur(radius: 5)
                        .opacity(0.9)
                }
                
                // Domed acrylic lens
                Circle()
                    .fill(
                        isOn
                        ? RadialGradient(
                            gradient: Gradient(colors: [Color.white, color, color.opacity(0.85)]),
                            center: .center,
                            startRadius: 0.5,
                            endRadius: 4.5
                        )
                        : RadialGradient(
                            gradient: Gradient(colors: [color.opacity(0.25), color.opacity(0.08)]),
                            center: .center,
                            startRadius: 0.5,
                            endRadius: 4.5
                        )
                    )
                    .frame(width: 7.5, height: 7.5)
                
                // Curved glass specular reflection arc
                Circle()
                    .fill(Color.white.opacity(isOn ? 0.95 : 0.25))
                    .frame(width: 2.2, height: 2.2)
                    .offset(x: -1.6, y: -1.6)
            }
            
            if !label.isEmpty {
                Text(label)
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(isOn ? .white : .gray)
            }
        }
    }
}

// MARK: - Realistic 3D Jewel Capsule / Cabochon Button
public struct SkeuoJewelCapsule: View {
    public let isSelected: Bool
    public let color: Color
    public let label: String
    public let isRainbow: Bool
    public let action: () -> Void
    
    public init(isSelected: Bool, color: Color, label: String, isRainbow: Bool = false, action: @escaping () -> Void) {
        self.isSelected = isSelected
        self.color = color
        self.label = label
        self.isRainbow = isRainbow
        self.action = action
    }
    
    public var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    // Milled Chrome Collar Ring
                    Circle()
                        .fill(SkeuoTheme.chromeCollar)
                        .frame(width: 30, height: 30)
                        .shadow(color: .black.opacity(0.85), radius: 2.5, y: 1.5)
                    
                    // Recessed black bezel seat
                    Circle()
                        .fill(Color.black)
                        .frame(width: 25, height: 25)
                    
                    // Intense Neon Halo Bloom (when selected)
                    if isSelected {
                        Circle()
                            .fill(color)
                            .frame(width: 36, height: 36)
                            .blur(radius: 6)
                            .opacity(0.85)
                    }
                    
                    // Polished Domed Jewel Lens
                    if isRainbow {
                        Circle()
                            .fill(AngularGradient(
                                colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                center: .center
                            ))
                            .frame(width: 21, height: 21)
                    } else {
                        Circle()
                            .fill(
                                RadialGradient(
                                    gradient: Gradient(colors: [
                                        color.opacity(0.95),
                                        color,
                                        color.opacity(0.65)
                                    ]),
                                    center: .topLeading,
                                    startRadius: 2,
                                    endRadius: 16
                                )
                            )
                            .frame(width: 21, height: 21)
                    }
                    
                    // Glass Glint Specular Glare (Top-Left)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.85), Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 8, height: 8)
                        .offset(x: -4, y: -4)
                }
                
                Text(label.uppercased())
                    .font(.system(size: 8, weight: .heavy, design: .monospaced))
                    .foregroundColor(isSelected ? .white : .gray)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isSelected ? SkeuoTheme.pbtActiveDishTop : SkeuoTheme.pbtKeycapBottom)
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isSelected ? color : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
                }
            )
            .shadow(color: isSelected ? color.opacity(0.4) : .black.opacity(0.5), radius: isSelected ? 5 : 2, y: 1)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Realistic Heavy Industrial Toggle Switch
public struct SkeuoToggle: View {
    @Binding public var isOn: Bool
    public var label: String
    
    public init(isOn: Binding<Bool>, label: String = "") {
        self._isOn = isOn
        self.label = label
    }
    
    public var body: some View {
        HStack(spacing: 10) {
            if !label.isEmpty {
                Text(label)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.9))
            }
            
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                    isOn.toggle()
                }
            }) {
                ZStack {
                    // Deep 3D Recessed Toggle Well
                    RoundedRectangle(cornerRadius: 14)
                        .fill(
                            LinearGradient(
                                colors: [Color.black, Color(white: 0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 54, height: 26)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(SkeuoTheme.metallicBevel, lineWidth: 1.2)
                        )
                        .shadow(color: .black.opacity(0.85), radius: 3, x: 0, y: 2)
                    
                    // Internal illumination glow
                    HStack {
                        if isOn {
                            Spacer()
                            Circle()
                                .fill(SkeuoTheme.ledCyan.opacity(0.6))
                                .frame(width: 16, height: 16)
                                .blur(radius: 4)
                                .padding(.trailing, 6)
                        } else {
                            Circle()
                                .fill(Color.white.opacity(0.08))
                                .frame(width: 14, height: 14)
                                .padding(.leading, 6)
                            Spacer()
                        }
                    }
                    .frame(width: 54)
                    
                    // Solid Aluminum Toggle Lever (Milled Cylinder)
                    HStack {
                        if isOn { Spacer() }
                        ZStack {
                            // Cast shadow from lever onto well
                            Circle()
                                .fill(Color.black.opacity(0.75))
                                .frame(width: 22, height: 22)
                                .offset(x: isOn ? -1 : 1, y: 2)
                            
                            // Aluminum Lever Head
                            Circle()
                                .fill(LinearGradient(
                                    stops: [
                                        .init(color: Color(white: 0.90), location: 0.0),
                                        .init(color: Color(white: 0.50), location: 0.4),
                                        .init(color: Color(white: 0.30), location: 0.8),
                                        .init(color: Color(white: 0.65), location: 1.0)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.6), lineWidth: 0.8)
                                )
                            
                            // Concentric lathe grooves
                            Circle()
                                .stroke(Color.black.opacity(0.35), lineWidth: 0.8)
                                .frame(width: 15, height: 15)
                            
                            // Center status diode
                            Circle()
                                .fill(isOn ? SkeuoTheme.ledCyan : Color(white: 0.35))
                                .frame(width: 5.5, height: 5.5)
                                .shadow(color: isOn ? SkeuoTheme.ledCyan : .clear, radius: 3)
                        }
                        .padding(.horizontal, 2)
                        if !isOn { Spacer() }
                    }
                    .frame(width: 54)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Realistic Stepped Analog Fader
public struct SkeuoFader: View {
    public var label: String
    public var icon: String
    @Binding public var value: Int
    public var range: ClosedRange<Int>
    public var accentColor: Color
    public var isRainbow: Bool
    public var hueShift: Double
    public var onChange: () -> Void
    
    public init(
        label: String,
        icon: String,
        value: Binding<Int>,
        range: ClosedRange<Int> = 1...5,
        accentColor: Color = SkeuoTheme.ledCyan,
        isRainbow: Bool = false,
        hueShift: Double = 0.0,
        onChange: @escaping () -> Void = {}
    ) {
        self.label = label
        self.icon = icon
        self._value = value
        self.range = range
        self.accentColor = accentColor
        self.isRainbow = isRainbow
        self.hueShift = hueShift
        self.onChange = onChange
    }

    private func colorForStep(_ step: Int) -> Color {
        if isRainbow {
            let total = max(1, range.upperBound - range.lowerBound)
            let frac = Double(step - range.lowerBound) / Double(total)
            let hue = (frac * 0.85 + hueShift).truncatingRemainder(dividingBy: 1.0)
            return Color(hue: hue, saturation: 0.95, brightness: 1.0)
        }
        return accentColor
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(label, systemImage: icon)
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.95))
                Spacer()
                let currentIndicatorColor = isRainbow ? colorForStep(value) : accentColor
                Text("LEVEL \(value)/\(range.upperBound)")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundColor(currentIndicatorColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(currentIndicatorColor.opacity(0.18))
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(currentIndicatorColor.opacity(0.4), lineWidth: 1))
                    )
            }
            
            // Tactile Stepped Slot Track
            ZStack {
                // Recessed deep track slot
                RoundedRectangle(cornerRadius: 6)
                    .fill(SkeuoTheme.debossedWell)
                    .frame(height: 34)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(SkeuoTheme.metallicBevel, lineWidth: 1.2)
                    )
                    .shadow(color: .black.opacity(0.9), radius: 3, x: 0, y: 2)
                
                HStack(spacing: 5) {
                    ForEach(range, id: \.self) { step in
                        let isActive = step <= value
                        let blockColor = colorForStep(step)
                        Button(action: {
                            value = step
                            onChange()
                        }) {
                            ZStack {
                                // Stepped Block Body with 3D Bevel
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(
                                        isActive
                                        ? LinearGradient(
                                            stops: [
                                                .init(color: blockColor.opacity(0.95), location: 0.0),
                                                .init(color: blockColor.opacity(0.65), location: 0.7),
                                                .init(color: blockColor.opacity(0.45), location: 1.0)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                        : LinearGradient(
                                            stops: [
                                                .init(color: Color(white: 0.22), location: 0.0),
                                                .init(color: Color(white: 0.12), location: 1.0)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(height: 26)
                                    .overlay(
                                        // Top light reflection edge
                                        RoundedRectangle(cornerRadius: 4)
                                            .stroke(
                                                isActive ? Color.white.opacity(0.7) : Color.white.opacity(0.15),
                                                lineWidth: 1
                                            )
                                    )
                                    .shadow(color: isActive ? blockColor.opacity(0.55) : .clear, radius: 5)
                                
                                // Center metallic tick mark
                                Rectangle()
                                    .fill(isActive ? Color.white : Color.white.opacity(0.2))
                                    .frame(width: 2, height: 12)
                                    .shadow(color: isActive ? Color.white.opacity(0.8) : .clear, radius: 2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 5)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(SkeuoTheme.chassisPlate)
                RoundedRectangle(cornerRadius: 12)
                    .stroke(SkeuoTheme.metallicBevel, lineWidth: 1.2)
            }
            .shadow(color: .black.opacity(0.8), radius: 6, x: 0, y: 3)
        )
    }
}
