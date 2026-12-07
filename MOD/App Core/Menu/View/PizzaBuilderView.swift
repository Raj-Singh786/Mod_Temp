//
//  PizzaBuilderView.swift
//  MOD
//

import SwiftUI

// MARK: - Live Pizza Preparation View

struct PizzaBuilderView: View {
    @ObservedObject var viewModel: PizzaBuilderViewModel
    var baseDiameter: CGFloat = PizzaBuilderConfig.Layout.defaultCanvasDiameter
    var showsStatusPill: Bool = true
    var rotatesWhenIngredientsSelected: Bool = true

    @State private var accumulatedRotationDegrees: Double = 0
    @State private var rotationStartDate: Date? = nil

    private var shouldRotateSlowly: Bool {
        rotatesWhenIngredientsSelected && !viewModel.selectionsByID.isEmpty
    }

    private var effectiveDiameter: CGFloat {
        baseDiameter * viewModel.pizzaSize.diameterMultiplier
    }

    private var sauceDiameter: CGFloat {
        effectiveDiameter * PizzaBuilderConfig.Layout.sauceAreaRatio
    }

    private var crustSelection: IngredientSelection? {
        viewModel.activeCrust
    }

    private var baseSauceSelections: [IngredientSelection] {
        viewModel.orderedSelections.filter { $0.ingredient.layer == .sauce }
    }

    private var meltedCheeseSelections: [IngredientSelection] {
        viewModel.orderedSelections.filter {
            $0.ingredient.layer == .cheese && $0.ingredient.drawStyle == .shreddedCheese
        }
    }

    private var finisherDrizzleSelections: [IngredientSelection] {
        viewModel.orderedSelections.filter {
            $0.ingredient.layer == .finishers && $0.ingredient.drawStyle == .finishingSauce
        }
    }

    private var nonCanvasPieceLayers: [RenderedIngredientLayer] {
        viewModel.renderedLayers.filter { layer in
            let style = layer.selection.ingredient.drawStyle
            return style == .shreddedCheese || style == .wholePiece || style == .tinyBits
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                // Stationary ambient drop shadow under the rotating pizza
                Circle()
                    .fill(Color.black.opacity(PizzaBuilderConfig.Shadows.crustShadowOpacity))
                    .frame(width: effectiveDiameter * 0.94, height: effectiveDiameter * 0.94)
                    .offset(y: PizzaBuilderConfig.Shadows.crustShadowOffsetY)
                    .blur(radius: PizzaBuilderConfig.Shadows.crustShadowRadius)

                TimelineView(.animation(paused: !shouldRotateSlowly)) { timeline in
                    let liveDelta: Double = {
                        guard shouldRotateSlowly, let start = rotationStartDate else { return 0 }
                        return max(0, timeline.date.timeIntervalSince(start))
                            * PizzaBuilderConfig.Animation.slowRotationDegreesPerSecond
                    }()
                    let currentAngle = (accumulatedRotationDegrees + liveDelta)
                        .truncatingRemainder(dividingBy: 360.0)

                    pizzaPieLayers
                        .rotationEffect(.degrees(currentAngle))
                }
            }
            .frame(width: effectiveDiameter, height: effectiveDiameter)
            .animation(
                .spring(
                    response: PizzaBuilderConfig.Animation.pieceSpringResponse,
                    dampingFraction: PizzaBuilderConfig.Animation.pieceSpringDamping
                ),
                value: viewModel.pizzaSize
            )
            .onAppear {
                if shouldRotateSlowly, rotationStartDate == nil {
                    rotationStartDate = Date()
                }
            }
            .onChange(of: shouldRotateSlowly) { isRotating in
                if isRotating {
                    rotationStartDate = Date()
                } else {
                    if let start = rotationStartDate {
                        let elapsed = max(0, Date().timeIntervalSince(start))
                        let delta = elapsed * PizzaBuilderConfig.Animation.slowRotationDegreesPerSecond
                        accumulatedRotationDegrees = (accumulatedRotationDegrees + delta)
                            .truncatingRemainder(dividingBy: 360.0)
                    }
                    rotationStartDate = nil
                }
            }

            if showsStatusPill {
                statusFooter
            }
        }
        .padding(.vertical, showsStatusPill ? 8 : 0)
    }

    private var pizzaPieLayers: some View {
        ZStack {
            // 1. Crust (Bottom Layer)
            CrustLayerView(
                crust: crustSelection?.ingredient ?? PizzaIngredientCatalog.crusts.first,
                diameter: effectiveDiameter
            )

            // 2. Base Sauces
            ZStack {
                ForEach(baseSauceSelections) { selection in
                    BaseSauceLayerView(
                        selection: selection,
                        sauceDiameter: sauceDiameter
                    )
                }
            }
            .frame(width: sauceDiameter, height: sauceDiameter)
            .clipShape(Circle())

            // 3. Melted Cheese Cream Base
            ZStack {
                ForEach(meltedCheeseSelections) { selection in
                    MeltedCheeseWashView(
                        selection: selection,
                        sauceDiameter: sauceDiameter
                    )
                }
            }
            .frame(width: sauceDiameter, height: sauceDiameter)
            .clipShape(Circle())

            // 4-6. Shreds, Meats, Veggies, Herbs/Spices, Fresh Arugula
            if viewModel.shouldUseCanvasRendering {
                PizzaCanvasPiecesLayer(
                    layers: nonCanvasPieceLayers,
                    pizzaDiameter: effectiveDiameter,
                    sauceDiameter: sauceDiameter
                )
                .frame(width: sauceDiameter, height: sauceDiameter)
                .clipShape(Circle())
            } else {
                ZStack {
                    ForEach(nonCanvasPieceLayers) { layer in
                        ToppingPieceLayerView(
                            layer: layer,
                            pizzaDiameter: effectiveDiameter,
                            sauceDiameter: sauceDiameter
                        )
                    }
                }
                .frame(width: sauceDiameter, height: sauceDiameter)
                .clipShape(Circle())
            }

            // 7. Finishing Drizzles (Top Layer)
            ZStack {
                ForEach(finisherDrizzleSelections) { selection in
                    AnimatedDrizzleView(
                        ingredient: selection.ingredient,
                        amount: selection.amount,
                        placement: selection.placement,
                        sauceDiameter: sauceDiameter
                    )
                }
            }
            .frame(width: sauceDiameter, height: sauceDiameter)
            .clipShape(Circle())

            if viewModel.hasAnyHalfPlacement {
                HalfDividerOverlay(diameter: sauceDiameter)
            }
        }
        .frame(width: effectiveDiameter, height: effectiveDiameter)
    }

    private var statusFooter: some View {
        HStack(spacing: 10) {
            Text(viewModel.pizzaSize.displayLabel.uppercased())
                .font(.oswaldSemiBold(size: 13))
                .foregroundColor(AppColor.appBlackColor)

            Circle()
                .fill(AppColor.buttonRedColor)
                .frame(width: 4, height: 4)

            let activeToppingsCount = viewModel.orderedSelections.filter {
                $0.ingredient.layer != .crust
            }.count

            Text("\(activeToppingsCount) \(activeToppingsCount == 1 ? "ingredient" : "ingredients")")
                .font(.barlowSemiBold(size: 13))
                .foregroundColor(AppColor.appBlackColor.opacity(0.75))

            if viewModel.shouldUseCanvasRendering {
                Text("Canvas")
                    .font(.barlowMedium(size: 11))
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(AppColor.buttonRedColor))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(AppColor.pizzaFoundColor)
                .overlay(
                    Capsule()
                        .stroke(AppColor.appBlackColor.opacity(0.08), lineWidth: 1)
                )
        )
    }
}

// MARK: - 1. Crust Layer

private struct CrustLayerView: View {
    let crust: PizzaIngredient?
    let diameter: CGFloat

    private var crustPhoto: UIImage? {
        if let id = crust?.id, let specific = UIImage(named: "\(id)_top") {
            return specific
        }
        return UIImage(named: "crust_classic_top")
    }

    private var crustTintOverlay: Color {
        switch crust?.artwork {
        case .cauliflowerCrust:
            return Color(red: 0.98, green: 0.92, blue: 0.72).opacity(0.16)
        case .glutenFreeCrust:
            return Color(red: 0.96, green: 0.88, blue: 0.70).opacity(0.12)
        case .thickCrust:
            return Color(red: 0.72, green: 0.44, blue: 0.18).opacity(0.10)
        default:
            return .clear
        }
    }

    var body: some View {
        let outerColor = crust?.primaryColor.swiftUIColor ?? Color(red: 0.87, green: 0.62, blue: 0.35)
        let edgeColor = crust?.secondaryColor.swiftUIColor ?? Color(red: 0.72, green: 0.45, blue: 0.21)
        let innerDoughColor = crust?.accentColor.swiftUIColor ?? Color(red: 0.95, green: 0.91, blue: 0.82)
        let sauceDiameter = diameter * PizzaBuilderConfig.Layout.sauceAreaRatio

        ZStack {
            if let photo = crustPhoto {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFit()
                    .frame(width: diameter, height: diameter)
                    .overlay(
                        Circle()
                            .fill(crustTintOverlay)
                            .frame(width: diameter * 0.94, height: diameter * 0.94)
                            .blendMode(.multiply)
                    )
            } else {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [outerColor, outerColor.opacity(0.95), edgeColor],
                            center: .center,
                            startRadius: sauceDiameter * 0.48,
                            endRadius: diameter * 0.50
                        )
                    )
                    .frame(width: diameter, height: diameter)

                Circle()
                    .stroke(edgeColor.opacity(0.85), lineWidth: max(1.2, diameter * 0.008))
                    .frame(width: diameter - 1, height: diameter - 1)

                Circle()
                    .fill(innerDoughColor)
                    .frame(width: sauceDiameter, height: sauceDiameter)
            }
        }
    }
}

// MARK: - 2. Base Sauce Layer

private struct BaseSauceLayerView: View {
    let selection: IngredientSelection
    let sauceDiameter: CGFloat

    var body: some View {
        let primary = selection.ingredient.primaryColor.swiftUIColor
        let secondary = selection.ingredient.secondaryColor.swiftUIColor
        let accent = selection.ingredient.accentColor.swiftUIColor

        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [primary, primary.opacity(0.96), secondary],
                        center: .center,
                        startRadius: sauceDiameter * 0.10,
                        endRadius: sauceDiameter * 0.50
                    )
                )

            // Ladled sauce swirl depth and natural herb/spice texture
            Canvas { context, size in
                var rng = SeededRandomGenerator(seedString: "sauce.\(selection.ingredient.id)")
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let maxR = min(size.width, size.height) * 0.46

                for idx in 0..<26 {
                    let angle = rng.nextCGFloat(in: 0...(2.0 * .pi))
                    let r = maxR * sqrt(rng.nextCGFloat(in: 0.04...0.92))
                    let blobSize = size.width * rng.nextCGFloat(in: 0.08...0.22)
                    let x = center.x + cos(angle) * r - blobSize * 0.5
                    let y = center.y + sin(angle) * r - blobSize * 0.5
                    let tint = idx.isMultiple(of: 2) ? secondary.opacity(0.22) : accent.opacity(0.16)
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: blobSize, height: blobSize * 0.85)),
                        with: .color(tint)
                    )
                }

                for _ in 0..<45 {
                    let angle = rng.nextCGFloat(in: 0...(2.0 * .pi))
                    let r = maxR * sqrt(rng.nextCGFloat(in: 0.02...0.95))
                    let speck = max(1.0, size.width * 0.012)
                    let x = center.x + cos(angle) * r
                    let y = center.y + sin(angle) * r
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: speck, height: speck)),
                        with: .color(secondary.opacity(0.45))
                    )
                }
            }

            if selection.ingredient.isWetSauce {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.22), Color.clear],
                            center: UnitPoint(x: 0.34, y: 0.30),
                            startRadius: 2,
                            endRadius: sauceDiameter * 0.36
                        )
                    )
            }
        }
        .opacity(selection.amount.sauceOpacity)
        .frame(width: sauceDiameter, height: sauceDiameter)
        .mask(
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.white, .white, .clear],
                            center: .center,
                            startRadius: sauceDiameter * 0.5 * PizzaBuilderConfig.Layout.sauceEdgeFeatherStart,
                            endRadius: sauceDiameter * 0.5
                        )
                    )
                PlacementMaskView(placement: selection.placement)
                    .blendMode(.sourceAtop)
            }
            .compositingGroup()
        )
        .transition(.opacity.combined(with: .scale(scale: 0.92)))
        .animation(
            .easeInOut(duration: PizzaBuilderConfig.Animation.sauceTransitionDuration),
            value: selection
        )
    }
}

// MARK: - 3. Melted Cheese Cream Wash

private struct MeltedCheeseWashView: View {
    let selection: IngredientSelection
    let sauceDiameter: CGFloat

    var body: some View {
        let cream = selection.ingredient.primaryColor.swiftUIColor
        let edge = selection.ingredient.secondaryColor.swiftUIColor
        let bakedCaramel = Color(red: 0.78, green: 0.46, blue: 0.16)
        let opacity = PizzaBuilderConfig.PieceSizing.cheeseMeltOpacity * selection.amount.sauceOpacity

        Canvas { context, size in
            var rng = SeededRandomGenerator(seedString: "cheese.melt.\(selection.ingredient.id)")
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let maxR = min(size.width, size.height) * 0.45

            // Overlapping irregular melted cheese pools so underlying sauce peeks through naturally
            for idx in 0..<52 {
                let angle = rng.nextCGFloat(in: 0...(2.0 * .pi))
                let r = maxR * sqrt(rng.nextCGFloat(in: 0.0...0.95))
                let w = size.width * rng.nextCGFloat(in: 0.12...0.26)
                let h = w * rng.nextCGFloat(in: 0.65...1.05)
                let x = center.x + cos(angle) * r - w * 0.5
                let y = center.y + sin(angle) * r - h * 0.5
                let poolColor = idx.isMultiple(of: 3) ? edge.opacity(opacity * 0.85) : cream.opacity(opacity * 0.92)
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)),
                    with: .color(poolColor)
                )
            }

            // Golden-brown oven-baked blister freckles on top of the melted cheese
            for _ in 0..<24 {
                let angle = rng.nextCGFloat(in: 0...(2.0 * .pi))
                let r = maxR * sqrt(rng.nextCGFloat(in: 0.05...0.90))
                let w = size.width * rng.nextCGFloat(in: 0.018...0.042)
                let h = w * rng.nextCGFloat(in: 0.7...1.1)
                let x = center.x + cos(angle) * r - w * 0.5
                let y = center.y + sin(angle) * r - h * 0.5
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)),
                    with: .color(bakedCaramel.opacity(0.32 * selection.amount.sauceOpacity))
                )
            }
        }
        .frame(width: sauceDiameter * 0.95, height: sauceDiameter * 0.95)
        .mask(PlacementMaskView(placement: selection.placement))
        .transition(.opacity.combined(with: .scale(scale: 0.94)))
        .animation(
            .easeInOut(duration: PizzaBuilderConfig.Animation.sauceTransitionDuration),
            value: selection
        )
    }
}

// MARK: - 4-6. Standard Animated SwiftUI Piece Layer (<= 500 pieces)

private struct ToppingPieceLayerView: View {
    let layer: RenderedIngredientLayer
    let pizzaDiameter: CGFloat
    let sauceDiameter: CGFloat

    var body: some View {
        let sauceRadius = sauceDiameter * 0.5
        let basePieceDiameter = pizzaDiameter * layer.selection.ingredient.pieceDiameterFraction

        ZStack {
            ForEach(layer.pieces) { piece in
                AnimatedToppingPieceView(
                    ingredient: layer.selection.ingredient,
                    piece: piece,
                    pieceDiameter: basePieceDiameter * piece.scale,
                    offsetX: piece.normalizedX * sauceRadius,
                    offsetY: piece.normalizedY * sauceRadius
                )
                .transition(
                    .asymmetric(
                        insertion: .scale(scale: PizzaBuilderConfig.Animation.pieceEntryScale).combined(with: .opacity),
                        removal: .scale(scale: 0.35).combined(with: .opacity)
                    )
                )
            }
        }
        .animation(
            .spring(
                response: PizzaBuilderConfig.Animation.pieceSpringResponse,
                dampingFraction: PizzaBuilderConfig.Animation.pieceSpringDamping
            ),
            value: layer.pieces.map(\.id)
        )
    }
}

private struct AnimatedToppingPieceView: View {
    let ingredient: PizzaIngredient
    let piece: PlacedToppingPiece
    let pieceDiameter: CGFloat
    let offsetX: CGFloat
    let offsetY: CGFloat

    @State private var isPresented: Bool = false

    private var staggerDelay: Double {
        min(
            Double(piece.sequenceIndex) * PizzaBuilderConfig.Animation.pieceStaggerStep,
            PizzaBuilderConfig.Animation.maxTotalStaggerDelay
        )
    }

    var body: some View {
        IngredientPieceArtworkView(
            ingredient: ingredient,
            variant: piece.variant,
            pieceDiameter: pieceDiameter
        )
        .rotationEffect(.degrees(piece.rotationDegrees))
        .shadow(
            color: Color(red: 0.14, green: 0.05, blue: 0.01).opacity(
                ingredient.drawStyle == .tinyBits
                    ? PizzaBuilderConfig.Shadows.pieceShadowOpacity * 0.45
                    : PizzaBuilderConfig.Shadows.pieceShadowOpacity
            ),
            radius: ingredient.drawStyle == .tinyBits ? 0.5 : PizzaBuilderConfig.Shadows.pieceShadowRadius,
            x: 0,
            y: PizzaBuilderConfig.Shadows.pieceShadowOffsetY
        )
        .scaleEffect(isPresented ? 1.0 : PizzaBuilderConfig.Animation.pieceEntryScale)
        .opacity(isPresented ? 1.0 : 0.0)
        .offset(x: offsetX, y: offsetY)
        .onAppear {
            withAnimation(
                .spring(
                    response: PizzaBuilderConfig.Animation.pieceSpringResponse,
                    dampingFraction: PizzaBuilderConfig.Animation.pieceSpringDamping
                )
                .delay(staggerDelay)
            ) {
                isPresented = true
            }
        }
    }
}

// MARK: - High-Density Canvas Renderer (> 500 pieces)

private struct PieceSymbolKey: Hashable {
    let ingredientID: String
    let variant: Int
}

private struct PizzaCanvasPiecesLayer: View {
    let layers: [RenderedIngredientLayer]
    let pizzaDiameter: CGFloat
    let sauceDiameter: CGFloat

    private var symbolDescriptors: [(key: PieceSymbolKey, ingredient: PizzaIngredient, variant: Int, baseDiameter: CGFloat)] {
        var seen = Set<PieceSymbolKey>()
        var result: [(PieceSymbolKey, PizzaIngredient, Int, CGFloat)] = []

        for layer in layers {
            let ingredient = layer.selection.ingredient
            let baseDiameter = pizzaDiameter * ingredient.pieceDiameterFraction
            for variant in 1...PizzaBuilderConfig.Scatter.variantCount {
                let key = PieceSymbolKey(ingredientID: ingredient.id, variant: variant)
                if seen.insert(key).inserted {
                    result.append((key, ingredient, variant, baseDiameter))
                }
            }
        }
        return result
    }

    var body: some View {
        let sauceRadius = sauceDiameter * 0.5

        Canvas { context, size in
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)

            for layer in layers {
                let ingredient = layer.selection.ingredient
                let hasShadow = ingredient.drawStyle != .tinyBits

                for piece in layer.pieces {
                    let symbolKey = PieceSymbolKey(ingredientID: ingredient.id, variant: piece.variant)
                    guard let resolved = context.resolveSymbol(id: symbolKey) else { continue }

                    context.drawLayer { layerContext in
                        if hasShadow {
                            layerContext.addFilter(
                                .shadow(
                                    color: .black.opacity(PizzaBuilderConfig.Shadows.pieceShadowOpacity),
                                    radius: PizzaBuilderConfig.Shadows.pieceShadowRadius,
                                    x: 0,
                                    y: PizzaBuilderConfig.Shadows.pieceShadowOffsetY
                                )
                            )
                        }

                        let px = center.x + piece.normalizedX * sauceRadius
                        let py = center.y + piece.normalizedY * sauceRadius
                        layerContext.translateBy(x: px, y: py)
                        layerContext.rotate(by: .degrees(piece.rotationDegrees))
                        layerContext.scaleBy(x: piece.scale, y: piece.scale)
                        layerContext.draw(resolved, at: .zero, anchor: .center)
                    }
                }
            }
        } symbols: {
            ForEach(symbolDescriptors, id: \.key) { item in
                IngredientPieceArtworkView(
                    ingredient: item.ingredient,
                    variant: item.variant,
                    pieceDiameter: item.baseDiameter
                )
                .tag(item.key)
            }
        }
    }
}

// MARK: - Half & Half Divider

private struct HalfDividerOverlay: View {
    let diameter: CGFloat

    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: diameter * 0.5, y: 4))
            path.addLine(to: CGPoint(x: diameter * 0.5, y: diameter - 4))
        }
        .stroke(
            Color.white.opacity(PizzaBuilderConfig.Layout.halfDividerOpacity),
            style: StrokeStyle(
                lineWidth: PizzaBuilderConfig.Layout.halfDividerLineWidth,
                dash: PizzaBuilderConfig.Layout.halfDividerDash
            )
        )
        .frame(width: diameter, height: diameter)
    }
}

// MARK: - Previews

#if DEBUG
struct PizzaBuilderView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            PepperoniMushroomRanchPreview()
                .previewDisplayName("Pepperoni + Mushrooms + Ranch")

            HalfAndHalfPreview()
                .previewDisplayName("Half & Half Interactive")
        }
    }

    private struct PepperoniMushroomRanchPreview: View {
        @StateObject private var viewModel: PizzaBuilderViewModel

        init() {
            let selections: [IngredientSelection] = [
                Self.selection("crust_classic"),
                Self.selection("s_tomato"),
                Self.selection("c_mozzarella"),
                Self.selection("m_pepperoni"),
                Self.selection("v_mushroom"),
                Self.selection("h_oregano"),
                Self.selection("f_ranch")
            ].compactMap { $0 }

            _viewModel = StateObject(
                wrappedValue: PizzaBuilderViewModel(
                    pizzaSize: .medium,
                    initialSelections: selections
                )
            )
        }

        var body: some View {
            VStack(spacing: 16) {
                Text("LIVE PIZZA PREP")
                    .font(.oswaldBold(size: 22))
                    .foregroundColor(AppColor.appBlackColor)

                PizzaBuilderView(viewModel: viewModel)

                Text("Classic Crust • Red Sauce • Mozzarella • Pepperoni • Mushrooms • Oregano • Ranch Drizzle")
                    .font(.barlowRegular(size: 13))
                    .foregroundColor(AppColor.appBlackColor.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColor.appbackground.ignoresSafeArea())
        }

        private static func selection(
            _ id: String,
            amount: IngredientAmount = .regular,
            placement: IngredientPlacement = .whole
        ) -> IngredientSelection? {
            guard let ingredient = PizzaIngredientCatalog.ingredient(for: id) else { return nil }
            return IngredientSelection(ingredient: ingredient, amount: amount, placement: placement)
        }
    }

    private struct HalfAndHalfPreview: View {
        @StateObject private var viewModel: PizzaBuilderViewModel

        init() {
            let selections: [IngredientSelection] = [
                Self.selection("crust_classic"),
                Self.selection("s_tomato", placement: .left),
                Self.selection("c_mozzarella"),
                Self.selection("m_pepperoni", amount: .extra, placement: .left),
                Self.selection("v_jalapeno", placement: .left),
                Self.selection("f_hot_honey", placement: .left),
                Self.selection("v_mushroom", placement: .right),
                Self.selection("v_black_olive", placement: .right),
                Self.selection("v_red_onion", placement: .right),
                Self.selection("c_feta", placement: .right),
                Self.selection("f_balsamic", placement: .right),
                Self.selection("f_arugula", amount: .light, placement: .right)
            ].compactMap { $0 }

            _viewModel = StateObject(
                wrappedValue: PizzaBuilderViewModel(
                    pizzaSize: .medium,
                    initialSelections: selections
                )
            )
        }

        var body: some View {
            VStack(spacing: 16) {
                Text("HALF & HALF")
                    .font(.oswaldBold(size: 22))
                    .foregroundColor(AppColor.appBlackColor)

                PizzaBuilderView(viewModel: viewModel)

                HStack(spacing: 12) {
                    Button("Toggle Pepperoni") {
                        if let pepperoni = PizzaIngredientCatalog.ingredient(for: "m_pepperoni") {
                            viewModel.toggleIngredient(pepperoni, defaultAmount: .extra, defaultPlacement: .left)
                        }
                    }
                    .font(.barlowSemiBold(size: 13))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(AppColor.buttonRedColor))

                    Button("Size: \(viewModel.pizzaSize.rawValue)") {
                        let all = PizzaBuilderSize.allCases
                        if let idx = all.firstIndex(of: viewModel.pizzaSize) {
                            viewModel.pizzaSize = all[(idx + 1) % all.count]
                        }
                    }
                    .font(.barlowSemiBold(size: 13))
                    .foregroundColor(AppColor.appBlackColor)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(AppColor.pizzaFoundColor))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColor.appbackground.ignoresSafeArea())
        }

        private static func selection(
            _ id: String,
            amount: IngredientAmount = .regular,
            placement: IngredientPlacement = .whole
        ) -> IngredientSelection? {
            guard let ingredient = PizzaIngredientCatalog.ingredient(for: id) else { return nil }
            return IngredientSelection(ingredient: ingredient, amount: amount, placement: placement)
        }
    }
}
#endif
