//
//  PizzaIngredientArtwork.swift
//  MOD
//

import SwiftUI
import UIKit

// MARK: - Cutout Asset Lookup & Automatic Fallback

enum IngredientAssetResolver {
    static func cutoutImage(for ingredient: PizzaIngredient, variant: Int) -> UIImage? {
        let assetName = ingredient.cutoutAssetName(variant: variant)
        return UIImage(named: assetName)
    }
}

// MARK: - Single Piece Artwork View

struct IngredientPieceArtworkView: View {
    let ingredient: PizzaIngredient
    let variant: Int
    let pieceDiameter: CGFloat

    var body: some View {
        if let cutout = IngredientAssetResolver.cutoutImage(for: ingredient, variant: variant) {
            Image(uiImage: cutout)
                .resizable()
                .scaledToFit()
                .frame(width: pieceDiameter, height: pieceDiameter)
        } else {
            proceduralArtwork
                .frame(width: pieceDiameter, height: pieceDiameter)
        }
    }

    @ViewBuilder
    private var proceduralArtwork: some View {
        let primary = ingredient.primaryColor.swiftUIColor
        let secondary = ingredient.secondaryColor.swiftUIColor
        let accent = ingredient.accentColor.swiftUIColor
        let d = pieceDiameter

        switch ingredient.artwork {
        case .pepperoni:
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [primary, secondary],
                            center: UnitPoint(x: 0.42, y: 0.42),
                            startRadius: d * 0.08,
                            endRadius: d * 0.52
                        )
                    )
                Circle()
                    .stroke(secondary.opacity(0.85), lineWidth: max(0.8, d * 0.07))
                ForEach(0..<5, id: \.self) { idx in
                    let angle = Double(idx + variant) * 1.25
                    let radius = d * (idx.isMultiple(of: 2) ? 0.20 : 0.12)
                    Circle()
                        .fill(accent.opacity(0.68))
                        .frame(width: d * 0.11, height: d * 0.11)
                        .offset(x: cos(angle) * radius, y: sin(angle) * radius)
                }
            }

        case .salami:
            ZStack {
                Circle()
                    .fill(primary)
                Circle()
                    .stroke(secondary, lineWidth: max(0.8, d * 0.08))
                ForEach(0..<6, id: \.self) { idx in
                    let angle = Double(idx) * 1.05 + Double(variant) * 0.7
                    let radius = d * 0.22
                    RoundedRectangle(cornerRadius: d * 0.03)
                        .fill(accent.opacity(0.75))
                        .frame(width: d * 0.12, height: d * 0.07)
                        .rotationEffect(.degrees(Double(idx * 35)))
                        .offset(x: cos(angle) * radius, y: sin(angle) * radius)
                }
            }

        case .canadianBacon:
            ZStack {
                RoundedRectangle(cornerRadius: d * 0.28, style: .continuous)
                    .fill(primary)
                    .frame(width: d * 0.94, height: d * 0.78)
                RoundedRectangle(cornerRadius: d * 0.22, style: .continuous)
                    .stroke(secondary.opacity(0.6), lineWidth: max(0.7, d * 0.06))
                    .frame(width: d * 0.94, height: d * 0.78)
                Capsule()
                    .fill(accent.opacity(0.45))
                    .frame(width: d * 0.45, height: d * 0.12)
                    .offset(x: -d * 0.1, y: -d * 0.08)
            }

        case .italianSausage, .chickenSausage, .plantSausage:
            ZStack {
                Circle()
                    .fill(primary)
                    .frame(width: d * 0.66, height: d * 0.62)
                    .offset(x: -d * 0.12, y: -d * 0.05)
                Circle()
                    .fill(secondary)
                    .frame(width: d * 0.56, height: d * 0.54)
                    .offset(x: d * 0.14, y: d * 0.08)
                Circle()
                    .fill(accent.opacity(0.75))
                    .frame(width: d * 0.26, height: d * 0.24)
                    .offset(x: -d * 0.04, y: -d * 0.14)
            }

        case .bacon:
            ZStack {
                RoundedRectangle(cornerRadius: d * 0.14, style: .continuous)
                    .fill(primary)
                    .frame(width: d * 1.08, height: d * 0.42)
                Capsule()
                    .fill(accent.opacity(0.85))
                    .frame(width: d * 0.90, height: d * 0.10)
                    .offset(y: -d * 0.04)
                RoundedRectangle(cornerRadius: d * 0.10)
                    .fill(secondary.opacity(0.6))
                    .frame(width: d * 0.35, height: d * 0.16)
                    .offset(x: d * 0.2, y: d * 0.08)
            }

        case .grilledChicken:
            ZStack {
                RoundedRectangle(cornerRadius: d * 0.22, style: .continuous)
                    .fill(primary)
                    .frame(width: d * 0.98, height: d * 0.64)
                ForEach([-0.18, 0.05, 0.26], id: \.self) { offsetFactor in
                    Capsule()
                        .fill(secondary.opacity(0.72))
                        .frame(width: d * 0.11, height: d * 0.56)
                        .rotationEffect(.degrees(14))
                        .offset(x: d * offsetFactor)
                }
            }

        case .mushroom:
            MushroomSliceShape()
                .fill(primary)
                .overlay(
                    MushroomSliceShape()
                        .stroke(secondary, lineWidth: max(0.8, d * 0.06))
                )
                .overlay(
                    Capsule()
                        .fill(accent.opacity(0.55))
                        .frame(width: d * 0.44, height: d * 0.14)
                        .offset(y: -d * 0.18)
                )

        case .redOnion:
            Path { path in
                path.addArc(
                    center: CGPoint(x: d * 0.5, y: d * 0.65),
                    radius: d * 0.42,
                    startAngle: .degrees(195),
                    endAngle: .degrees(345),
                    clockwise: false
                )
            }
            .stroke(primary, style: StrokeStyle(lineWidth: max(1.6, d * 0.16), lineCap: .round))
            .overlay(
                Path { path in
                    path.addArc(
                        center: CGPoint(x: d * 0.5, y: d * 0.65),
                        radius: d * 0.35,
                        startAngle: .degrees(202),
                        endAngle: .degrees(338),
                        clockwise: false
                    )
                }
                .stroke(accent.opacity(0.85), style: StrokeStyle(lineWidth: max(0.8, d * 0.06), lineCap: .round))
            )

        case .blackOlive:
            ZStack {
                Circle()
                    .stroke(primary, lineWidth: max(2.2, d * 0.27))
                    .frame(width: d * 0.68, height: d * 0.68)
                Circle()
                    .trim(from: 0.08, to: 0.32)
                    .stroke(accent.opacity(0.6), style: StrokeStyle(lineWidth: max(0.8, d * 0.07), lineCap: .round))
                    .frame(width: d * 0.72, height: d * 0.72)
            }

        case .greenBellPepper, .roastedRedPepper, .mamaLils:
            ZStack {
                Path { path in
                    path.addArc(
                        center: CGPoint(x: d * 0.5, y: d * 0.72),
                        radius: d * 0.46,
                        startAngle: .degrees(205),
                        endAngle: .degrees(335),
                        clockwise: false
                    )
                }
                .stroke(primary, style: StrokeStyle(lineWidth: max(2.0, d * 0.22), lineCap: .round))
                Path { path in
                    path.addArc(
                        center: CGPoint(x: d * 0.5, y: d * 0.72),
                        radius: d * 0.44,
                        startAngle: .degrees(214),
                        endAngle: .degrees(326),
                        clockwise: false
                    )
                }
                .stroke(accent.opacity(0.55), style: StrokeStyle(lineWidth: max(0.7, d * 0.06), lineCap: .round))
            }

        case .jalapeno:
            ZStack {
                Circle()
                    .fill(accent.opacity(0.72))
                    .frame(width: d * 0.76, height: d * 0.76)
                Circle()
                    .stroke(primary, lineWidth: max(2.0, d * 0.20))
                    .frame(width: d * 0.80, height: d * 0.80)
                ForEach(0..<4, id: \.self) { idx in
                    let angle = Double(idx) * 1.55 + Double(variant)
                    Circle()
                        .fill(Color(red: 0.94, green: 0.84, blue: 0.44))
                        .frame(width: d * 0.10, height: d * 0.10)
                        .offset(x: cos(angle) * d * 0.15, y: sin(angle) * d * 0.15)
                }
            }

        case .tomatoSlice:
            ZStack {
                Circle()
                    .fill(primary)
                Circle()
                    .stroke(secondary, lineWidth: max(0.8, d * 0.07))
                ForEach(0..<3, id: \.self) { idx in
                    let angle = Double(idx) * (2.0 * .pi / 3.0)
                    Capsule()
                        .fill(secondary.opacity(0.45))
                        .frame(width: d * 0.24, height: d * 0.15)
                        .rotationEffect(.radians(angle))
                        .offset(x: cos(angle) * d * 0.18, y: sin(angle) * d * 0.18)
                }
                Circle()
                    .fill(accent.opacity(0.6))
                    .frame(width: d * 0.10, height: d * 0.10)
            }

        case .tomatoDice:
            RoundedRectangle(cornerRadius: d * 0.18, style: .continuous)
                .fill(primary)
                .frame(width: d * 0.76, height: d * 0.72)
                .overlay(
                    RoundedRectangle(cornerRadius: d * 0.12)
                        .fill(accent.opacity(0.45))
                        .frame(width: d * 0.34, height: d * 0.24)
                        .offset(x: -d * 0.12, y: -d * 0.12)
                )

        case .pineapple:
            RoundedRectangle(cornerRadius: d * 0.14, style: .continuous)
                .fill(
                    LinearGradient(colors: [accent, primary], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: d * 0.84, height: d * 0.72)
                .overlay(
                    RoundedRectangle(cornerRadius: d * 0.14, style: .continuous)
                        .stroke(secondary.opacity(0.6), lineWidth: max(0.7, d * 0.06))
                )

        case .spinach, .arugula:
            LeafShape(lobed: ingredient.artwork == .arugula)
                .fill(
                    LinearGradient(colors: [accent, primary], startPoint: .top, endPoint: .bottom)
                )
                .overlay(
                    Capsule()
                        .fill(secondary.opacity(0.55))
                        .frame(width: max(0.7, d * 0.06), height: d * 0.68)
                )

        case .broccoli:
            ZStack {
                Capsule()
                    .fill(accent)
                    .frame(width: d * 0.24, height: d * 0.45)
                    .offset(y: d * 0.20)
                Circle()
                    .fill(primary)
                    .frame(width: d * 0.56, height: d * 0.52)
                    .offset(y: -d * 0.14)
                Circle()
                    .fill(secondary)
                    .frame(width: d * 0.36, height: d * 0.34)
                    .offset(x: -d * 0.20, y: -d * 0.04)
                Circle()
                    .fill(secondary)
                    .frame(width: d * 0.36, height: d * 0.34)
                    .offset(x: d * 0.20, y: -d * 0.04)
            }

        case .artichoke:
            ZStack {
                RoundedRectangle(cornerRadius: d * 0.25, style: .continuous)
                    .fill(primary)
                    .frame(width: d * 0.82, height: d * 0.78)
                Capsule()
                    .fill(accent)
                    .frame(width: d * 0.34, height: d * 0.62)
                    .rotationEffect(.degrees(-16))
                Capsule()
                    .fill(secondary.opacity(0.55))
                    .frame(width: d * 0.30, height: d * 0.56)
                    .rotationEffect(.degrees(18))
            }

        case .fetaCrumble, .gorgonzolaCrumble:
            ZStack {
                RoundedRectangle(cornerRadius: d * 0.16, style: .continuous)
                    .fill(primary)
                    .frame(width: d * 0.76, height: d * 0.70)
                if ingredient.artwork == .gorgonzolaCrumble {
                    Circle()
                        .fill(secondary.opacity(0.75))
                        .frame(width: d * 0.18, height: d * 0.14)
                        .offset(x: -d * 0.12, y: d * 0.08)
                    Circle()
                        .fill(accent.opacity(0.75))
                        .frame(width: d * 0.14, height: d * 0.12)
                        .offset(x: d * 0.14, y: -d * 0.10)
                }
            }

        case .ricottaDollop:
            ZStack {
                Circle()
                    .fill(primary)
                    .frame(width: d * 0.90, height: d * 0.84)
                Circle()
                    .fill(secondary.opacity(0.65))
                    .frame(width: d * 0.55, height: d * 0.52)
                    .offset(x: d * 0.08, y: d * 0.08)
                Circle()
                    .fill(accent)
                    .frame(width: d * 0.42, height: d * 0.38)
                    .offset(x: -d * 0.10, y: -d * 0.10)
            }

        case .mozzarellaMelt, .cheddarMelt, .asiagoMelt, .parmesanMelt, .dairyFreeMelt:
            Capsule()
                .fill(variant.isMultiple(of: 2) ? primary : secondary)
                .frame(width: d, height: max(2.0, d * 0.30))

        case .herbLeafFleck:
            Capsule()
                .fill(variant == 2 ? secondary : primary)
                .frame(width: d, height: max(1.6, d * 0.46))

        case .garlicBit:
            RoundedRectangle(cornerRadius: d * 0.24)
                .fill(variant == 2 ? secondary : primary)
                .frame(width: d * 0.84, height: d * 0.74)

        case .roastedCornBit:
            ZStack {
                Circle()
                    .fill(primary)
                    .frame(width: d * 0.82, height: d * 0.76)
                if variant == 2 {
                    Circle()
                        .fill(secondary.opacity(0.7))
                        .frame(width: d * 0.36, height: d * 0.32)
                        .offset(x: d * 0.14, y: d * 0.10)
                }
            }

        case .chiliFlake:
            RoundedRectangle(cornerRadius: d * 0.18)
                .fill(variant == 3 ? secondary : primary)
                .frame(width: d * 0.86, height: d * 0.64)

        case .saltPepperSpeck:
            Circle()
                .fill(variant == 2 ? secondary : primary)
                .frame(width: d * 0.78, height: d * 0.78)

        default:
            Circle()
                .fill(primary)
                .overlay(Circle().stroke(secondary, lineWidth: max(0.7, d * 0.07)))
        }
    }
}

// MARK: - Custom Organic Shapes

private struct MushroomSliceShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        // Cap arc
        path.move(to: CGPoint(x: w * 0.10, y: h * 0.52))
        path.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.52),
            control1: CGPoint(x: w * 0.12, y: h * 0.05),
            control2: CGPoint(x: w * 0.88, y: h * 0.05)
        )
        // Underside & tapered stem
        path.addLine(to: CGPoint(x: w * 0.66, y: h * 0.54))
        path.addQuadCurve(
            to: CGPoint(x: w * 0.62, y: h * 0.92),
            control: CGPoint(x: w * 0.68, y: h * 0.76)
        )
        path.addQuadCurve(
            to: CGPoint(x: w * 0.38, y: h * 0.92),
            control: CGPoint(x: w * 0.50, y: h * 0.96)
        )
        path.addQuadCurve(
            to: CGPoint(x: w * 0.34, y: h * 0.54),
            control: CGPoint(x: w * 0.32, y: h * 0.76)
        )
        path.closeSubpath()
        return path
    }
}

private struct LeafShape: Shape {
    let lobed: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        path.move(to: CGPoint(x: w * 0.50, y: h * 0.06))
        if lobed {
            path.addCurve(
                to: CGPoint(x: w * 0.88, y: h * 0.45),
                control1: CGPoint(x: w * 0.78, y: h * 0.10),
                control2: CGPoint(x: w * 0.96, y: h * 0.28)
            )
            path.addCurve(
                to: CGPoint(x: w * 0.50, y: h * 0.94),
                control1: CGPoint(x: w * 0.72, y: h * 0.64),
                control2: CGPoint(x: w * 0.74, y: h * 0.85)
            )
            path.addCurve(
                to: CGPoint(x: w * 0.12, y: h * 0.45),
                control1: CGPoint(x: w * 0.26, y: h * 0.85),
                control2: CGPoint(x: w * 0.28, y: h * 0.64)
            )
            path.addCurve(
                to: CGPoint(x: w * 0.50, y: h * 0.06),
                control1: CGPoint(x: w * 0.04, y: h * 0.28),
                control2: CGPoint(x: w * 0.22, y: h * 0.10)
            )
        } else {
            path.addCurve(
                to: CGPoint(x: w * 0.50, y: h * 0.94),
                control1: CGPoint(x: w * 0.95, y: h * 0.26),
                control2: CGPoint(x: w * 0.90, y: h * 0.76)
            )
            path.addCurve(
                to: CGPoint(x: w * 0.50, y: h * 0.06),
                control1: CGPoint(x: w * 0.10, y: h * 0.76),
                control2: CGPoint(x: w * 0.05, y: h * 0.26)
            )
        }
        path.closeSubpath()
        return path
    }
}
