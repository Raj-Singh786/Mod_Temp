//
//  DrizzlePathShape.swift
//  MOD
//

import SwiftUI

// MARK: - Animatable Zig-Zag Drizzle Shape

struct DrizzlePathShape: Shape {
    var waveCount: Int
    var amplitudeFraction: CGFloat
    var rotationDegrees: Double
    var phaseSeed: Double

    init(
        waveCount: Int = PizzaBuilderConfig.Drizzle.waveCount,
        amplitudeFraction: CGFloat = PizzaBuilderConfig.Drizzle.amplitudeFraction,
        rotationDegrees: Double = -28,
        phaseSeed: Double = 0
    ) {
        self.waveCount = max(2, waveCount)
        self.amplitudeFraction = amplitudeFraction
        self.rotationDegrees = rotationDegrees
        self.phaseSeed = phaseSeed
    }

    func path(in rect: CGRect) -> Path {
        let minSide = min(rect.width, rect.height)
        guard minSide > 0 else { return Path() }

        let insetX = rect.width * PizzaBuilderConfig.Drizzle.horizontalInsetFraction
        let insetY = rect.height * PizzaBuilderConfig.Drizzle.verticalInsetFraction
        let startX = rect.minX + insetX
        let endX = rect.maxX - insetX
        let spanX = max(1, endX - startX)

        let topY = rect.minY + insetY
        let bottomY = rect.maxY - insetY
        let centerY = rect.midY
        let amplitude = minSide * amplitudeFraction

        var rawPath = Path()
        let totalSegments = waveCount
        let stepX = spanX / CGFloat(totalSegments)

        let firstY = (phaseSeed.truncatingRemainder(dividingBy: 2) == 0) ? topY + amplitude : bottomY - amplitude
        rawPath.move(to: CGPoint(x: startX, y: firstY))

        for index in 0..<totalSegments {
            let x0 = startX + CGFloat(index) * stepX
            let x1 = startX + CGFloat(index + 1) * stepX
            let midX = (x0 + x1) * 0.5
            let goingDown = (index % 2 == 0)
            let targetY = goingDown ? (bottomY - amplitude * 0.4) : (topY + amplitude * 0.4)
            let prevY = goingDown ? (topY + amplitude * 0.4) : (bottomY - amplitude * 0.4)
            let overshoot = goingDown ? amplitude * 0.65 : -amplitude * 0.65

            rawPath.addCurve(
                to: CGPoint(x: x1, y: targetY),
                control1: CGPoint(x: midX, y: prevY - overshoot * 0.3),
                control2: CGPoint(x: midX, y: targetY + overshoot * 0.3)
            )
        }

        // Rotate gently around center so multiple drizzles cross naturally like hand-poured ribbons.
        let radians = CGFloat(rotationDegrees * .pi / 180.0)
        var transform = CGAffineTransform.identity
        transform = transform.translatedBy(x: rect.midX, y: centerY)
        transform = transform.rotated(by: radians)
        transform = transform.translatedBy(x: -rect.midX, y: -centerY)

        return rawPath.applying(transform)
    }
}

// MARK: - Animated Drizzle Overlay

struct AnimatedDrizzleView: View {
    let ingredient: PizzaIngredient
    let amount: IngredientAmount
    let placement: IngredientPlacement
    let sauceDiameter: CGFloat

    @State private var drawProgress: CGFloat = 0

    private var strokeWidth: CGFloat {
        sauceDiameter
            * PizzaBuilderConfig.Drizzle.baseLineWidthFraction
            * amount.drizzleStrokeScale
    }

    private var drizzleAngle: Double {
        let hash = SeededRandomGenerator.fnv1aHash(ingredient.id)
        let offset = Double(hash % 5) * 14.0
        return -34.0 + offset
    }

    var body: some View {
        let shape = DrizzlePathShape(
            waveCount: PizzaBuilderConfig.Drizzle.waveCount,
            amplitudeFraction: PizzaBuilderConfig.Drizzle.amplitudeFraction,
            rotationDegrees: drizzleAngle
        )

        ZStack {
            shape
                .trim(from: 0, to: drawProgress)
                .stroke(
                    ingredient.primaryColor.swiftUIColor,
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
                )
                .shadow(
                    color: Color.black.opacity(PizzaBuilderConfig.Shadows.pieceShadowOpacity),
                    radius: PizzaBuilderConfig.Shadows.pieceShadowRadius,
                    x: 0,
                    y: PizzaBuilderConfig.Shadows.pieceShadowOffsetY
                )

            if ingredient.isWetSauce {
                shape
                    .trim(from: 0, to: drawProgress)
                    .stroke(
                        Color.white.opacity(PizzaBuilderConfig.Drizzle.highlightOpacity),
                        style: StrokeStyle(
                            lineWidth: strokeWidth * PizzaBuilderConfig.Drizzle.highlightLineWidthRatio,
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
                    .offset(x: -strokeWidth * 0.14, y: -strokeWidth * 0.16)
            }
        }
        .frame(width: sauceDiameter, height: sauceDiameter)
        .mask(PlacementMaskView(placement: placement))
        .onAppear {
            drawProgress = 0
            withAnimation(.easeOut(duration: PizzaBuilderConfig.Animation.drizzleDrawDuration)) {
                drawProgress = 1
            }
        }
        .onChange(of: placement) { _ in
            drawProgress = 0
            withAnimation(.easeOut(duration: PizzaBuilderConfig.Animation.drizzleDrawDuration)) {
                drawProgress = 1
            }
        }
    }
}

// MARK: - Placement Mask Helper

struct PlacementMaskView: View {
    let placement: IngredientPlacement

    var body: some View {
        switch placement {
        case .whole:
            Rectangle()
        case .left:
            HStack(spacing: 0) {
                Rectangle()
                Color.clear
            }
        case .right:
            HStack(spacing: 0) {
                Color.clear
                Rectangle()
            }
        }
    }
}
