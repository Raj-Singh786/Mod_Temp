//
//  PizzaScatterGenerator.swift
//  MOD
//

import CoreGraphics
import Foundation

// MARK: - Deterministic Seeded RNG

struct SeededRandomGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    init(seedString: String) {
        self.init(seed: Self.fnv1aHash(seedString))
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func nextCGFloat(in range: ClosedRange<CGFloat>) -> CGFloat {
        let unit = CGFloat(next() >> 11) / CGFloat(1 << 53)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }

    mutating func nextDouble(in range: ClosedRange<Double>) -> Double {
        let unit = Double(next() >> 11) / Double(1 << 53)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }

    mutating func nextInt(in range: ClosedRange<Int>) -> Int {
        let span = UInt64(range.upperBound - range.lowerBound + 1)
        return range.lowerBound + Int(next() % span)
    }

    /// Stable FNV-1a 64-bit hash so seeds stay deterministic across app launches.
    static func fnv1aHash(_ string: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return hash
    }
}

// MARK: - Placed Piece Output

struct PlacedToppingPiece: Identifiable, Hashable, Sendable {
    let id: String
    let sequenceIndex: Int
    /// Normalized coordinates inside the unit circle [-1, 1].
    let normalizedX: CGFloat
    let normalizedY: CGFloat
    let rotationDegrees: Double
    let scale: CGFloat
    let variant: Int
}

// MARK: - Scatter Request

struct ScatterRequest: Hashable, Sendable {
    let seed: String
    let targetCount: Int
    let minDistance: CGFloat
    let maxRadius: CGFloat
    let scaleRange: ClosedRange<CGFloat>
    let rotationRange: ClosedRange<Double>
    let variantCount: Int

    init(
        seed: String,
        targetCount: Int,
        minDistance: CGFloat,
        maxRadius: CGFloat,
        scaleRange: ClosedRange<CGFloat> = PizzaBuilderConfig.Scatter.scaleJitterRange,
        rotationRange: ClosedRange<Double> = PizzaBuilderConfig.Scatter.rotationRangeDegrees,
        variantCount: Int = PizzaBuilderConfig.Scatter.variantCount
    ) {
        self.seed = seed
        self.targetCount = max(0, targetCount)
        self.minDistance = max(0.001, minDistance)
        self.maxRadius = max(0.0, min(1.0, maxRadius))
        self.scaleRange = scaleRange
        self.rotationRange = rotationRange
        self.variantCount = max(1, variantCount)
    }
}

// MARK: - Poisson-Disk Scatter Generator

enum PizzaScatterGenerator {
    static func generate(request: ScatterRequest) -> [PlacedToppingPiece] {
        guard request.targetCount > 0, request.maxRadius > 0 else { return [] }

        var rng = SeededRandomGenerator(seedString: request.seed)
        let maxRadius = request.maxRadius
        let maxRadiusSquared = maxRadius * maxRadius

        // Match Poisson spacing to the disk area so Bridson sampling fills the entire pizza
        // rather than stopping after a one-sided cluster, while never violating request.minDistance.
        let diskArea = CGFloat.pi * maxRadiusSquared
        let naturalSpacing = sqrt(diskArea / (CGFloat(request.targetCount) * 1.15))
        let generationMinDistance = max(request.minDistance, naturalSpacing * 0.72)

        var points = runFullDiskBridson(
            minDistance: generationMinDistance,
            maxRadius: maxRadius,
            maxPoolSize: max(request.targetCount * 2, request.targetCount + 48),
            rng: &rng
        )

        // If the area-matched spacing was slightly conservative, fall back to the exact requested minDistance.
        if points.count < request.targetCount, generationMinDistance > request.minDistance {
            points = runFullDiskBridson(
                minDistance: request.minDistance,
                maxRadius: maxRadius,
                maxPoolSize: max(request.targetCount * 2, request.targetCount + 48),
                rng: &rng
            )
        }

        let orderedPoints = orderForEvenPrefixCoverage(points: points, limit: request.targetCount, rng: &rng)

        return orderedPoints.enumerated().map { index, point in
            PlacedToppingPiece(
                id: "\(request.seed)_\(index)",
                sequenceIndex: index,
                normalizedX: point.x,
                normalizedY: point.y,
                rotationDegrees: rng.nextDouble(in: request.rotationRange),
                scale: rng.nextCGFloat(in: request.scaleRange),
                variant: rng.nextInt(in: 1...request.variantCount)
            )
        }
    }

    private static func runFullDiskBridson(
        minDistance: CGFloat,
        maxRadius: CGFloat,
        maxPoolSize: Int,
        rng: inout SeededRandomGenerator
    ) -> [CGPoint] {
        let minDistanceSquared = minDistance * minDistance
        let maxRadiusSquared = maxRadius * maxRadius

        // Cell size r / sqrt(2) guarantees at most one sample per grid cell.
        let cellSize = max(0.001, minDistance / sqrt(2.0))
        let gridSpan = max(1, Int(ceil((2.0 * maxRadius) / cellSize)) + 1)
        var grid = [Int](repeating: -1, count: gridSpan * gridSpan)

        var points: [CGPoint] = []
        points.reserveCapacity(min(maxPoolSize, 256))
        var activeIndices: [Int] = []

        func gridCoordinates(for point: CGPoint) -> (gx: Int, gy: Int) {
            let gx = Int(floor((point.x + maxRadius) / cellSize))
            let gy = Int(floor((point.y + maxRadius) / cellSize))
            return (
                max(0, min(gridSpan - 1, gx)),
                max(0, min(gridSpan - 1, gy))
            )
        }

        func isValidCandidate(_ candidate: CGPoint) -> Bool {
            guard (candidate.x * candidate.x + candidate.y * candidate.y) <= maxRadiusSquared else {
                return false
            }

            let (gx, gy) = gridCoordinates(for: candidate)
            let minX = max(0, gx - 2)
            let maxX = min(gridSpan - 1, gx + 2)
            let minY = max(0, gy - 2)
            let maxY = min(gridSpan - 1, gy + 2)

            for ny in minY...maxY {
                let rowOffset = ny * gridSpan
                for nx in minX...maxX {
                    let neighborIndex = grid[rowOffset + nx]
                    guard neighborIndex >= 0 else { continue }
                    let neighbor = points[neighborIndex]
                    let dx = candidate.x - neighbor.x
                    let dy = candidate.y - neighbor.y
                    if (dx * dx + dy * dy) < minDistanceSquared {
                        return false
                    }
                }
            }
            return true
        }

        func appendPoint(_ point: CGPoint) {
            let index = points.count
            points.append(point)
            activeIndices.append(index)
            let (gx, gy) = gridCoordinates(for: point)
            grid[gy * gridSpan + gx] = index
        }

        func randomPointInDisk() -> CGPoint {
            let angle = rng.nextCGFloat(in: 0...(2.0 * .pi))
            let radius = maxRadius * sqrt(rng.nextCGFloat(in: 0...1))
            return CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
        }

        appendPoint(randomPointInDisk())

        let maxAttempts = PizzaBuilderConfig.Scatter.poissonMaxAttemptsPerActivePoint
        while !activeIndices.isEmpty && points.count < maxPoolSize {
            let pickPos = rng.nextInt(in: 0...(activeIndices.count - 1))
            let origin = points[activeIndices[pickPos]]
            var placedFromOrigin = false

            for _ in 0..<maxAttempts {
                let angle = rng.nextCGFloat(in: 0...(2.0 * .pi))
                let dist = rng.nextCGFloat(in: minDistance...(2.0 * minDistance))
                let candidate = CGPoint(
                    x: origin.x + cos(angle) * dist,
                    y: origin.y + sin(angle) * dist
                )

                if isValidCandidate(candidate) {
                    appendPoint(candidate)
                    placedFromOrigin = true
                    break
                }
            }

            if !placedFromOrigin {
                activeIndices.remove(at: pickPos)
            }
        }

        return points
    }

    /// Orders points using farthest-point progression so any prefix (Light / Regular / Extra)
    /// and either half (Left / Right) stays evenly spread without reshuffling.
    private static func orderForEvenPrefixCoverage(
        points: [CGPoint],
        limit: Int,
        rng: inout SeededRandomGenerator
    ) -> [CGPoint] {
        guard !points.isEmpty else { return [] }
        let target = min(limit, points.count)

        if points.count > 600 {
            var shuffled = points
            for i in stride(from: shuffled.count - 1, through: 1, by: -1) {
                let j = rng.nextInt(in: 0...i)
                shuffled.swapAt(i, j)
            }
            return Array(shuffled.prefix(target))
        }

        var selected: [CGPoint] = []
        selected.reserveCapacity(target)
        var used = [Bool](repeating: false, count: points.count)
        var minDistSqToSelected = [CGFloat](repeating: .greatestFiniteMagnitude, count: points.count)

        let startIndex = rng.nextInt(in: 0...(points.count - 1))
        var currentIndex = startIndex

        for _ in 0..<target {
            let chosen = points[currentIndex]
            selected.append(chosen)
            used[currentIndex] = true

            var bestNextIndex = -1
            var bestNextDistSq: CGFloat = -1

            for idx in 0..<points.count where !used[idx] {
                let dx = points[idx].x - chosen.x
                let dy = points[idx].y - chosen.y
                let distSq = dx * dx + dy * dy
                if distSq < minDistSqToSelected[idx] {
                    minDistSqToSelected[idx] = distSq
                }
                if minDistSqToSelected[idx] > bestNextDistSq {
                    bestNextDistSq = minDistSqToSelected[idx]
                    bestNextIndex = idx
                }
            }

            if bestNextIndex < 0 { break }
            currentIndex = bestNextIndex
        }

        return selected
    }
}
