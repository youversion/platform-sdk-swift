import Foundation

// MARK: - API Protocol for Dependency Injection

@MainActor
public protocol BibleHighlightsAPIProtocol {
    func highlights(bibleId: Int, passageId: String) async throws -> [HighlightResponse]
    func createHighlight(bibleId: Int, passageId: String, color: String) async throws -> Bool
    func updateHighlight(bibleId: Int, passageId: String, color: String) async throws -> Bool
    func deleteHighlight(bibleId: Int, passageId: String) async throws -> Bool
}

// MARK: - Default API Implementation

@MainActor
public struct BibleHighlightsAPI: BibleHighlightsAPIProtocol {
    public init() {}
    
    public func highlights(bibleId: Int, passageId: String) async throws -> [HighlightResponse] {
        let accessToken = try await YouVersionAPI.sessionAccessToken()
        guard let highlights = try await YouVersionAPI.Highlights.chapterHighlights(
            bibleId: bibleId, passageId: passageId, accessToken: accessToken
        ) else {
            throw URLError(.badServerResponse)
        }
        return highlights
    }
    
    public func createHighlight(bibleId: Int, passageId: String, color: String) async throws -> Bool {
        let accessToken = try await YouVersionAPI.sessionAccessToken()
        return try await YouVersionAPI.Highlights.createHighlight(
            bibleId: bibleId, passageId: passageId, color: color, accessToken: accessToken
        )
    }
    
    public func updateHighlight(bibleId: Int, passageId: String, color: String) async throws -> Bool {
        let accessToken = try await YouVersionAPI.sessionAccessToken()
        return try await YouVersionAPI.Highlights.updateHighlight(
            bibleId: bibleId, passageId: passageId, color: color, accessToken: accessToken
        )
    }
    
    public func deleteHighlight(bibleId: Int, passageId: String) async throws -> Bool {
        let accessToken = try await YouVersionAPI.sessionAccessToken()
        return try await YouVersionAPI.Highlights.deleteHighlight(bibleId: bibleId, passageId: passageId, accessToken: accessToken)
    }
}

// MARK: - Protocols for Dependency Injection

public protocol BibleHighlightsRepositoryProtocol {
    @MainActor func highlights(for references: [BibleReference]) async throws -> [String: [BibleHighlight]]
    @MainActor func queueOperation(_ operation: PendingHighlightOperation)
}

public protocol BibleHighlightsPendingOperationsReporting: BibleHighlightsRepositoryProtocol {
    @MainActor var hasPendingOperations: Bool { get }
}

public protocol BibleHighlightsPendingOperationsClearing: BibleHighlightsRepositoryProtocol {
    @MainActor func clearPendingOperations()
}

public struct OperationResult {
    public let operationId: UUID
    public let success: Bool
    public let error: Error?
    public let retryCount: Int
    
    public init(operationId: UUID, success: Bool, error: Error? = nil, retryCount: Int = 0) {
        self.operationId = operationId
        self.success = success
        self.error = error
        self.retryCount = retryCount
    }
}

@MainActor
public class BibleHighlightsRepository: BibleHighlightsPendingOperationsReporting, BibleHighlightsPendingOperationsClearing {
    
    // MARK: - Private Properties
    
    private let api: BibleHighlightsAPIProtocol
    private let retryDelayNanoseconds: UInt64
    private let shouldProcessQueueAutomatically: Bool
    private var pendingServerOperations: [PendingHighlightOperation] = []
    private var operationResults: [UUID: OperationResult] = [:]
    private var processingGeneration: Int?
    private var operationGeneration = 0
    
    // MARK: - Initialization
    
    public init(api: BibleHighlightsAPIProtocol = BibleHighlightsAPI()) {
        self.api = api
        self.retryDelayNanoseconds = 2_000_000_000
        self.shouldProcessQueueAutomatically = true
    }

    init(api: BibleHighlightsAPIProtocol, retryDelayNanoseconds: UInt64) {
        self.api = api
        self.retryDelayNanoseconds = retryDelayNanoseconds
        self.shouldProcessQueueAutomatically = true
    }

    init(api: BibleHighlightsAPIProtocol, shouldProcessQueueAutomatically: Bool) {
        self.api = api
        self.retryDelayNanoseconds = 2_000_000_000
        self.shouldProcessQueueAutomatically = shouldProcessQueueAutomatically
    }
    
    // MARK: - Public Methods
    
    /// Returns successful chapter snapshots. A failed chapter is omitted, and an empty successful chapter has an empty array.
    public func highlights(for references: [BibleReference]) async throws -> [String: [BibleHighlight]] {
        var result: [String: [BibleHighlight]] = [:]

        for reference in references {
            let passageId = "\(reference.bookId).\(reference.chapter)"
            let chapterKey = "\(reference.versionId)_\(reference.bookId)_\(reference.chapter)"
            do {
                let apiHighlights = try await api.highlights(bibleId: reference.versionId, passageId: passageId)

                let bibleHighlights = apiHighlights.compactMap { apiHighlight in
                    convertToBibleHighlight(from: apiHighlight)
                }
                result[chapterKey] = bibleHighlights
            } catch {
                YouVersionPlatformLogger.error(
                    "Failed to fetch highlights for chapter \(chapterKey): \(error)",
                    category: "Highlights"
                )
            }
        }

        return result
    }
    
    public func saveOperations(_ operations: [PendingHighlightOperation]) async throws -> [UUID: Bool] {
        var results: [UUID: Bool] = [:]
        let generation = operationGeneration

        for operation in operations {
            guard operationGeneration == generation else {
                break
            }
            do {
                let success = try await processOperation(operation, generation: generation)
                results[operation.id] = success
            } catch {
                YouVersionPlatformLogger.error(
                    "Failed to process operation \(operation.id): \(error)",
                    category: "Highlights"
                )
                results[operation.id] = false
            }
        }
        
        return results
    }
    
    // MARK: - Private Helper Methods
    
    func convertToBibleHighlight(from apiHighlight: HighlightResponse) -> BibleHighlight? {
        // Parse passageId to extract book, chapter, and verse
        // Expected format: "BOOK.CHAPTER.VERSE" (e.g., "JHN.5.1")
        let components = apiHighlight.passageId.split(separator: ".")
        guard components.count >= 3,
              let chapter = Int(components[1]),
              let verse = Int(components[2]) else {
            YouVersionPlatformLogger.error(
                "Invalid passage ID format: \(apiHighlight.passageId)",
                category: "Highlights"
            )
            return nil
        }

        let book = String(components[0])
        let color = "#\(apiHighlight.color)" // Convert hex color to include #

        return BibleHighlight(
            BibleReference(
                versionId: apiHighlight.bibleId,
                bookId: book,
                chapter: chapter,
                verse: verse
            ),
            color: color
        )
    }
    
    private func processOperation(_ operation: PendingHighlightOperation, generation: Int) async throws -> Bool {
        switch operation.operationType {
        case .add:
            return try await processAddOperation(operation, generation: generation)
        case .remove:
            return try await processRemoveOperation(operation, generation: generation)
        case .update:
            return try await processUpdateOperation(operation, generation: generation)
        }
    }
    
    private func processAddOperation(_ operation: PendingHighlightOperation, generation: Int) async throws -> Bool {
        guard let color = operation.color else {
            throw NSError(domain: "BibleHighlights", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Color is required for add operation"
            ])
        }
        
        var success = true
        for reference in operation.references {
            guard operationGeneration == generation else {
                return false
            }
            let passageId = "\(reference.bookId).\(reference.chapter).\(reference.verseStart ?? 1)"
            let hexColor = color.hasPrefix("#") ? String(color.dropFirst()) : color
            
            do {
                let result = try await api.createHighlight(
                    bibleId: reference.versionId,
                    passageId: passageId,
                    color: hexColor
                )
                if !result {
                    success = false
                }
            } catch {
                YouVersionPlatformLogger.error(
                    "Failed to create highlight for \(passageId): \(error)",
                    category: "Highlights"
                )
                success = false
            }
        }
        
        return success
    }
    
    private func processRemoveOperation(_ operation: PendingHighlightOperation, generation: Int) async throws -> Bool {
        var success = true
        for reference in operation.references {
            guard operationGeneration == generation else {
                return false
            }
            let passageId = "\(reference.bookId).\(reference.chapter).\(reference.verseStart ?? 1)"
            
            do {
                let result = try await api.deleteHighlight(
                    bibleId: reference.versionId,
                    passageId: passageId
                )
                if !result {
                    success = false
                }
            } catch {
                YouVersionPlatformLogger.error(
                    "Failed to delete highlight for \(passageId): \(error)",
                    category: "Highlights"
                )
                success = false
            }
        }
        
        return success
    }
    
    private func processUpdateOperation(_ operation: PendingHighlightOperation, generation: Int) async throws -> Bool {
        guard let color = operation.color else {
            throw NSError(domain: "BibleHighlights", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Color is required for update operation"
            ])
        }
        
        var success = true
        for reference in operation.references {
            guard operationGeneration == generation else {
                return false
            }
            let passageId = "\(reference.bookId).\(reference.chapter).\(reference.verseStart ?? 1)"
            let hexColor = color.hasPrefix("#") ? String(color.dropFirst()) : color
            
            do {
                let result = try await api.updateHighlight(
                    bibleId: reference.versionId,
                    passageId: passageId,
                    color: hexColor
                )
                if !result {
                    success = false
                }
            } catch {
                YouVersionPlatformLogger.error(
                    "Failed to update highlight for \(passageId): \(error)",
                    category: "Highlights"
                )
                success = false
            }
        }
        
        return success
    }
    
    // MARK: - Queue Management Methods
    
    public func queueOperation(_ operation: PendingHighlightOperation) {
        pendingServerOperations.append(operation)
        // Sort by timestamp to maintain order
        pendingServerOperations.sort { $0.timestamp < $1.timestamp }
        
        // Start processing if not already running
        if shouldProcessQueueAutomatically && processingGeneration != operationGeneration {
            Task {
                await processQueue()
            }
        }
    }
    
    public func processQueue() async {
        let generation = operationGeneration
        guard processingGeneration != generation && !pendingServerOperations.isEmpty else {
            return
        }
        
        processingGeneration = generation
        var nextProcessingDelayNanoseconds: UInt64?
        defer {
            if processingGeneration == generation {
                processingGeneration = nil
                if shouldProcessQueueAutomatically && operationGeneration == generation,
                   let nextProcessingDelayNanoseconds,
                   !pendingServerOperations.isEmpty {
                    scheduleQueueProcessing(after: nextProcessingDelayNanoseconds, generation: generation)
                }
            }
        }
        
        // Get current batch of operations
        let operationsToProcess = pendingServerOperations
        pendingServerOperations.removeAll()
        
        do {
            let results = try await saveOperations(operationsToProcess)
            guard operationGeneration == generation else {
                return
            }
            var failedOperationCount = 0
            
            // Update operation results
            for operation in operationsToProcess {
                let success = results[operation.id] ?? false
                let result = OperationResult(
                    operationId: operation.id,
                    success: success,
                    error: success ? nil : NSError(domain: "BibleHighlights", code: -1, userInfo: [NSLocalizedDescriptionKey: "Server operation failed"]),
                    retryCount: 0
                )
                operationResults[operation.id] = result
                
                if !success {
                    // Re-queue failed operations
                    pendingServerOperations.append(operation)
                    failedOperationCount += 1
                }
            }
            
            if !pendingServerOperations.isEmpty {
                nextProcessingDelayNanoseconds = failedOperationCount > 0 ? retryDelayNanoseconds : 0
            }
            
        } catch {
            guard operationGeneration == generation else {
                return
            }
            // Calculate the maximum retry count from all operations
            let maxRetryCount = operationsToProcess.compactMap { operation in
                operationResults[operation.id]?.retryCount
            }.max() ?? 0
            let newRetryCount = maxRetryCount + 1
            
            // Update operation results with error
            for operation in operationsToProcess {
                let existingResult = operationResults[operation.id]
                let retryCount = (existingResult?.retryCount ?? 0) + 1
                let result = OperationResult(
                    operationId: operation.id,
                    success: false,
                    error: error,
                    retryCount: retryCount
                )
                operationResults[operation.id] = result
            }

            // Re-queue all operations on error
            pendingServerOperations.insert(contentsOf: operationsToProcess, at: 0)

            if !pendingServerOperations.isEmpty {
                nextProcessingDelayNanoseconds = retryDelay(forRetryCount: newRetryCount)
            }
        }
    }
    
    public func retryFailedOperations() async {
        let failedOperations = pendingServerOperations.filter { operation in
            let result = operationResults[operation.id]
            return result?.success == false
        }
        
        if !failedOperations.isEmpty {
            await processQueue()
        }
    }
    
    public func getOperationResult(for operationId: UUID) -> OperationResult? {
        operationResults[operationId]
    }
    
    public func clearOperationResults() {
        operationResults.removeAll()
    }
    
    public var hasPendingOperations: Bool {
        processingGeneration == operationGeneration || !pendingServerOperations.isEmpty
    }

    public var pendingOperationCount: Int {
        pendingServerOperations.count
    }
    
    public func clearPendingOperations() {
        pendingServerOperations.removeAll()
        operationGeneration += 1
    }
    
    public var failedOperationCount: Int {
        pendingServerOperations.filter { operation in
            let result = operationResults[operation.id]
            return result?.success == false
        }.count
    }

    private func scheduleQueueProcessing(after delayNanoseconds: UInt64, generation: Int) {
        Task { [weak self] in
            if delayNanoseconds > 0 {
                // swiftlint:disable:next common_debug_statements
                try? await Task.sleep(nanoseconds: delayNanoseconds)
            }
            guard let self, operationGeneration == generation else {
                return
            }
            await processQueue()
        }
    }

    private func retryDelay(forRetryCount retryCount: Int) -> UInt64 {
        let cappedRetryCount = max(1, min(retryCount, 5))
        let retryMultiplier = UInt64(pow(2.0, Double(cappedRetryCount - 1)))
        return min(retryMultiplier * retryDelayNanoseconds, 30_000_000_000)
    }
} 
