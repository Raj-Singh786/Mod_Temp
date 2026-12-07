//
//  PizzaScatterGeneratorTests.swift
//  MODTests
//

import XCTest
@testable import MOD

@MainActor
final class PizzaScatterGeneratorTests: XCTestCase {

    func testScatterRespectsMinimumDistance() {
        let minDistance: CGFloat = 0.16
        let request = ScatterRequest(
            seed: "test.pepperoni.medium",
            targetCount: 24,
            minDistance: minDistance,
            maxRadius: 0.84
        )

        let pieces = PizzaScatterGenerator.generate(request: request)
        XCTAssertFalse(pieces.isEmpty)

        let tolerance: CGFloat = 0.0001
        for i in 0..<pieces.count {
            for j in (i + 1)..<pieces.count {
                let dx = pieces[i].normalizedX - pieces[j].normalizedX
                let dy = pieces[i].normalizedY - pieces[j].normalizedY
                let distance = hypot(dx, dy)
                XCTAssertGreaterThanOrEqual(
                    distance + tolerance,
                    minDistance,
                    "Pieces \(i) and \(j) violated minimum Poisson distance."
                )
            }
        }
    }

    func testAllGeneratedPointsStayInsideCrustBoundary() {
        let maxRadius: CGFloat = 0.82
        let request = ScatterRequest(
            seed: "test.oregano.large",
            targetCount: 120,
            minDistance: 0.04,
            maxRadius: maxRadius
        )

        let pieces = PizzaScatterGenerator.generate(request: request)
        XCTAssertEqual(pieces.count, 120)

        let tolerance: CGFloat = 0.0001
        for piece in pieces {
            let radialDistance = hypot(piece.normalizedX, piece.normalizedY)
            XCTAssertLessThanOrEqual(
                radialDistance,
                maxRadius + tolerance,
                "Piece \(piece.id) escaped crust boundary."
            )
            XCTAssertGreaterThanOrEqual(piece.scale, PizzaBuilderConfig.Scatter.scaleJitterRange.lowerBound)
            XCTAssertLessThanOrEqual(piece.scale, PizzaBuilderConfig.Scatter.scaleJitterRange.upperBound)
            XCTAssertGreaterThanOrEqual(piece.variant, 1)
            XCTAssertLessThanOrEqual(piece.variant, PizzaBuilderConfig.Scatter.variantCount)
        }
    }

    func testSameSeedProducesIdenticalResultAndDifferentSeedDiffers() {
        let requestA = ScatterRequest(
            seed: "mod.pizza.m_pepperoni.Medium",
            targetCount: 20,
            minDistance: 0.15,
            maxRadius: 0.83
        )
        let requestB = ScatterRequest(
            seed: "mod.pizza.m_pepperoni.Medium",
            targetCount: 20,
            minDistance: 0.15,
            maxRadius: 0.83
        )
        let requestDifferent = ScatterRequest(
            seed: "mod.pizza.v_mushroom.Medium",
            targetCount: 20,
            minDistance: 0.15,
            maxRadius: 0.83
        )

        let first = PizzaScatterGenerator.generate(request: requestA)
        let second = PizzaScatterGenerator.generate(request: requestB)
        let different = PizzaScatterGenerator.generate(request: requestDifferent)

        XCTAssertEqual(first, second)
        XCTAssertNotEqual(first, different)
    }

    func testAmountAndPlacementChangesDoNotReshuffleExistingPieces() throws {
        let pepperoni = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "m_pepperoni"))
        let viewModel = PizzaBuilderViewModel(pizzaSize: .medium)

        viewModel.toggleIngredient(pepperoni, defaultAmount: .regular, defaultPlacement: .whole)
        let regularPieces = viewModel.pieces(for: pepperoni.id)
        XCTAssertGreaterThan(regularPieces.count, 4)

        // Increasing to Extra must preserve every Regular piece in exact place.
        viewModel.setAmount(.extra, for: pepperoni.id)
        let extraPieces = viewModel.pieces(for: pepperoni.id)
        XCTAssertGreaterThan(extraPieces.count, regularPieces.count)
        XCTAssertEqual(Array(extraPieces.prefix(regularPieces.count)), regularPieces)

        // Decreasing to Light must keep the leading prefix of Regular pieces untouched.
        viewModel.setAmount(.light, for: pepperoni.id)
        let lightPieces = viewModel.pieces(for: pepperoni.id)
        XCTAssertLessThan(lightPieces.count, regularPieces.count)
        XCTAssertEqual(lightPieces, Array(regularPieces.prefix(lightPieces.count)))

        // Switching from Whole Regular to Left Half must keep already-placed left pieces in place.
        viewModel.setAmount(.regular, for: pepperoni.id)
        let wholeBeforeHalf = viewModel.pieces(for: pepperoni.id)
        let wholeByID = Dictionary(uniqueKeysWithValues: wholeBeforeHalf.map { ($0.id, $0) })

        viewModel.setPlacement(.left, for: pepperoni.id)
        let leftPieces = viewModel.pieces(for: pepperoni.id)
        XCTAssertFalse(leftPieces.isEmpty)
        for piece in leftPieces {
            XCTAssertLessThanOrEqual(piece.normalizedX, -PizzaBuilderConfig.Scatter.halfBoundaryInset)
            if let prior = wholeByID[piece.id] {
                XCTAssertEqual(piece, prior)
            }
        }
    }

    func testLayerOrderAndConfigurableSelectionRules() throws {
        let crust = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "crust_classic"))
        let tomato = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "s_tomato"))
        let pesto = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "s_pesto"))
        let mozzarella = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "c_mozzarella"))
        let pepperoni = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "m_pepperoni"))
        let mushroom = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "v_mushroom"))
        let oregano = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "h_oregano"))
        let ranch = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "f_ranch"))

        // Default rule limits base sauces to 1.
        let singleSauceVM = PizzaBuilderViewModel(selectionRules: PizzaSelectionRules(maxBaseSauces: 1))
        singleSauceVM.toggleIngredient(ranch)
        singleSauceVM.toggleIngredient(oregano)
        singleSauceVM.toggleIngredient(mushroom)
        singleSauceVM.toggleIngredient(pepperoni)
        singleSauceVM.toggleIngredient(mozzarella)
        singleSauceVM.toggleIngredient(tomato)
        singleSauceVM.toggleIngredient(pesto)
        singleSauceVM.toggleIngredient(crust)

        let orderedLayers = singleSauceVM.orderedSelections.map(\.ingredient.layer)
        XCTAssertEqual(orderedLayers, [.crust, .sauce, .cheese, .meats, .veggies, .herbsAndSpices, .finishers])
        XCTAssertNil(singleSauceVM.selection(for: tomato.id))
        XCTAssertNotNil(singleSauceVM.selection(for: pesto.id))

        // Configurable rule can allow 2 base sauces without changing code.
        let multiSauceVM = PizzaBuilderViewModel(selectionRules: PizzaSelectionRules(maxBaseSauces: 2))
        multiSauceVM.toggleIngredient(tomato)
        multiSauceVM.toggleIngredient(pesto)
        XCTAssertNotNil(multiSauceVM.selection(for: tomato.id))
        XCTAssertNotNil(multiSauceVM.selection(for: pesto.id))
    }

    func testAreaScalingAndCanvasThreshold() throws {
        let pepperoni = try XCTUnwrap(PizzaIngredientCatalog.ingredient(for: "m_pepperoni"))
        let vm = PizzaBuilderViewModel(pizzaSize: .small)
        vm.toggleIngredient(pepperoni)
        let smallCount = vm.pieces(for: pepperoni.id).count

        vm.pizzaSize = .medium
        let mediumCount = vm.pieces(for: pepperoni.id).count

        vm.pizzaSize = .large
        let largeCount = vm.pieces(for: pepperoni.id).count

        XCTAssertLessThan(smallCount, mediumCount)
        XCTAssertLessThan(mediumCount, largeCount)

        // Adding many tiny-bit & cheese layers at Extra on Large exceeds the 500-piece Canvas threshold.
        for ingredient in PizzaIngredientCatalog.herbsAndSpices + PizzaIngredientCatalog.cheeses {
            vm.selectIngredient(ingredient, amount: .extra, placement: .whole)
        }
        XCTAssertGreaterThan(vm.totalPieceCount, PizzaBuilderConfig.Performance.canvasRenderingThreshold)
        XCTAssertTrue(vm.shouldUseCanvasRendering)
    }
}
