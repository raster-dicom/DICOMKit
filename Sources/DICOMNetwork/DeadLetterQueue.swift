import Foundation
import DICOMCore

// MARK: - Dead Letter Item

/// Represents a DICOM file that failed permanently and was moved to the dead letter queue
///
/// Contains all information from the original queued item plus failure details
/// to enable diagnosis and potential reprocessing.
///
/// Reference: PS3.4 Annex B - Storage Service Class
public struct DeadLetterItem: Sendable, Identifiable, Codable, Hashable {
    /// Unique identifier for this dead letter item
    public let id: UUID
    
    /// The original queue item ID
    public let originalItemId: UUID
    
    /// The SOP Class UID of the DICOM instance
    public let sopClassUID: String
    
    /// The SOP Instance UID of the DICOM instance
    public let sopInstanceUID: String
    
    /// The transfer syntax UID of the data
    public let transferSyntaxUID: String
    
    /// The destination host address that was attempted
    public let host: String
    
    /// The destination port number that was attempted
    public let port: UInt16
    
    /// The calling Application Entity title
    public let callingAETitle: String
    
    /// The called Application Entity title
    public let calledAETitle: String
    
    /// Priority that was used for the store operation
    public let priority: DIMSEPriority
    
    /// When the item was originally queued
    public let originalQueuedAt: Date
    
    /// File size in bytes
    public let fileSize: Int
    
    /// When the item was moved to the dead letter queue
    public let failedAt: Date
    
    /// Number of delivery attempts that were made
    public let attemptCount: Int
    
    /// The final error message that caused permanent failure
    public let failureReason: String
    
    /// The error category that caused the failure
    public let failureCategory: DeadLetterFailureCategory
    
    /// The relative path to the data file in the dead letter storage
    internal let dataFileName: String
    
    /// Creates a dead letter item from a failed queue item
    ///
    /// - Parameters:
    ///   - queueItem: The original queued item that failed
    ///   - failureReason: The reason for the failure
    ///   - failureCategory: The category of failure
    public init(
        from queueItem: QueuedStoreItem,
        failureReason: String,
        failureCategory: DeadLetterFailureCategory
    ) {
        self.id = UUID()
        self.originalItemId = queueItem.id
        self.sopClassUID = queueItem.sopClassUID
        self.sopInstanceUID = queueItem.sopInstanceUID
        self.transferSyntaxUID = queueItem.transferSyntaxUID
        self.host = queueItem.host
        self.port = queueItem.port
        self.callingAETitle = queueItem.callingAETitle
        self.calledAETitle = queueItem.calledAETitle
        self.priority = queueItem.priority
        self.originalQueuedAt = queueItem.queuedAt
        self.fileSize = queueItem.fileSize
        self.failedAt = Date()
        self.attemptCount = queueItem.attemptCount
        self.failureReason = failureReason
        self.failureCategory = failureCategory
        self.dataFileName = "\(id.uuidString).dcm"
    }
    
    // Hashable and Equatable - use only ID for comparison
    public static func == (lhs: DeadLetterItem, rhs: DeadLetterItem) -> Bool {
        lhs.id == rhs.id
    }
    
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension DeadLetterItem: CustomStringConvertible {
    public var description: String {
        "DeadLetterItem[\(id.uuidString.prefix(8))](sop=\(sopInstanceUID.prefix(20))..., dest=\(calledAETitle)@\(host):\(port), attempts=\(attemptCount), reason=\(failureCategory))"
    }
}

// MARK: - Failure Category

/// Category of failure that caused an item to be moved to the dead letter queue
public enum DeadLetterFailureCategory: String, Sendable, Codable, CaseIterable {
    /// Exhausted all retry attempts due to transient errors
    case retriesExhausted
    
    /// Permanent error from the remote server (e.g., SOP Class not supported)
    case permanentError
    
    /// Configuration error (e.g., invalid AE title, wrong port)
    case configurationError
    
    /// Data validation failed (e.g., invalid DICOM data)
    case validationError
    
    /// Unknown error type
    case unknown
}

extension DeadLetterFailureCategory: CustomStringConvertible {
    public var description: String {
        switch self {
        case .retriesExhausted: return "Retries Exhausted"
        case .permanentError: return "Permanent Error"
        case .configurationError: return "Configuration Error"
        case .validationError: return "Validation Error"
        case .unknown: return "Unknown"
        }
    }
}

// MARK: - Dead Letter Statistics

/// Statistics about the dead letter queue
public struct DeadLetterStatistics: Sendable {
    /// Total number of items in the dead letter queue
    public let itemCount: Int
    
    /// Total size of items in bytes
    public let totalBytes: Int
    
    /// When the oldest item was added
    public let oldestItemDate: Date?
    
    /// When the newest item was added
    public let newestItemDate: Date?
    
    /// Count by failure category
    public let countByCategory: [DeadLetterFailureCategory: Int]
    
    /// When the queue was created
    public let createdAt: Date
}

extension DeadLetterStatistics: CustomStringConvertible {
    public var description: String {
        let sizeStr = ByteCountFormatter.string(fromByteCount: Int64(totalBytes), countStyle: .file)
        return "DeadLetterStats(count=\(itemCount), size=\(sizeStr))"
    }
}

// MARK: - Dead Letter Event

/// Events emitted by the dead letter queue
public enum DeadLetterEvent: Sendable {
    /// An item was added to the dead letter queue
    case itemAdded(DeadLetterItem)
    
    /// An item was removed from the dead letter queue
    case itemRemoved(DeadLetterItem)
    
    /// An item was requeued for retry
    case itemRequeued(DeadLetterItem)
    
    /// The dead letter queue was cleared
    case queueCleared(itemCount: Int)
}

// MARK: - Dead Letter Configuration

/// Configuration for the dead letter queue
///
/// Defines behavior for handling permanently failed items, including
/// persistence settings and retention policies.
public struct DeadLetterConfiguration: Sendable {
    /// Directory for storing dead letter queue data and files
    public let storageDirectory: URL
    
    /// Whether to automatically move permanently failed items to dead letter queue
    ///
    /// When false, permanently failed items are simply discarded.
    public let enabled: Bool
    
    /// Maximum number of items to retain in the dead letter queue
    ///
    /// When this limit is reached, the oldest items are automatically removed.
    /// Use 0 for unlimited.
    public let maxItems: Int
    
    /// Maximum total size in bytes for dead letter storage
    ///
    /// When this limit is reached, the oldest items are automatically removed.
    /// Use 0 for unlimited.
    public let maxSizeBytes: Int
    
    /// Maximum age for items in the dead letter queue
    ///
    /// Items older than this duration are automatically removed.
    /// Use nil for no age limit.
    public let maxItemAge: TimeInterval?
    
    /// Whether to preserve the original data file for dead letter items
    ///
    /// When true, the DICOM data is copied to dead letter storage.
    /// When false, only metadata is preserved.
    public let preserveData: Bool
    
    /// Creates a dead letter configuration
    ///
    /// - Parameters:
    ///   - storageDirectory: Directory for storage
    ///   - enabled: Whether dead letter queue is enabled (default: true)
    ///   - maxItems: Maximum items to retain (default: 1000, 0 = unlimited)
    ///   - maxSizeBytes: Maximum storage size in bytes (default: 1GB, 0 = unlimited)
    ///   - maxItemAge: Maximum age for items (default: 7 days, nil = no limit)
    ///   - preserveData: Whether to preserve DICOM data (default: true)
    public init(
        storageDirectory: URL,
        enabled: Bool = true,
        maxItems: Int = 1000,
        maxSizeBytes: Int = 1_073_741_824,  // 1 GB
        maxItemAge: TimeInterval? = 7 * 24 * 60 * 60,  // 7 days
        preserveData: Bool = true
    ) {
        self.storageDirectory = storageDirectory
        self.enabled = enabled
        self.maxItems = max(0, maxItems)
        self.maxSizeBytes = max(0, maxSizeBytes)
        self.maxItemAge = maxItemAge
        self.preserveData = preserveData
    }
    
    /// Default configuration using a temporary directory
    ///
    /// - Returns: Default configuration suitable for testing
    public static var `default`: DeadLetterConfiguration {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DICOMKit/DeadLetterQueue", isDirectory: true)
        return DeadLetterConfiguration(storageDirectory: directory)
    }
    
    /// Disabled configuration - no dead letter queue
    ///
    /// - Returns: Configuration with dead letter queue disabled
    public static var disabled: DeadLetterConfiguration {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DICOMKit/DeadLetterQueue", isDirectory: true)
        return DeadLetterConfiguration(storageDirectory: directory, enabled: false)
    }
}

// MARK: - Dead Letter Error

/// Errors that can occur with the dead letter queue
public enum DeadLetterError: Error, Sendable {
    /// Failed to create storage directory
    case storageDirectoryCreationFailed(URL, Error)
    
    /// Failed to write data file
    case dataFileWriteFailed(URL, Error)
    
    /// Failed to read data file
    case dataFileReadFailed(URL, Error)
    
    /// Failed to save queue metadata
    case metadataSaveFailed(Error)
    
    /// Failed to load queue metadata
    case metadataLoadFailed(Error)
    
    /// Item not found in the queue
    case itemNotFound(UUID)
    
    /// Data not available (preserveData was false)
    case dataNotAvailable(UUID)
    
    /// Dead letter queue is disabled
    case queueDisabled
}

extension DeadLetterError: CustomStringConvertible {
    public var description: String {
        switch self {
        case .storageDirectoryCreationFailed(let url, let error):
            return "Failed to create dead letter storage directory at \(url): \(error)"
        case .dataFileWriteFailed(let url, let error):
            return "Failed to write dead letter data file at \(url): \(error)"
        case .dataFileReadFailed(let url, let error):
            return "Failed to read dead letter data file at \(url): \(error)"
        case .metadataSaveFailed(let error):
            return "Failed to save dead letter queue metadata: \(error)"
        case .metadataLoadFailed(let error):
            return "Failed to load dead letter queue metadata: \(error)"
        case .itemNotFound(let id):
            return "Dead letter item not found: \(id)"
        case .dataNotAvailable(let id):
            return "Data not available for dead letter item: \(id) (preserveData was disabled)"
        case .queueDisabled:
            return "Dead letter queue is disabled"
        }
    }
}

extension DeadLetterError: LocalizedError {
    public var errorDescription: String? {
        description
    }
}

// MARK: - Dead Letter Metadata

/// Internal structure for persisting dead letter queue metadata
internal struct DeadLetterMetadata: Codable {
    var items: [DeadLetterItem]
    var createdAt: Date
    var lastModifiedAt: Date
    
    init() {
        self.items = []
        self.createdAt = Date()
        self.lastModifiedAt = Date()
    }
}

// MARK: - Dead Letter Queue

#if canImport(Network)

/// Queue for storing permanently failed DICOM store operations
///
/// The dead letter queue provides persistent storage for items that have
/// permanently failed delivery, allowing for later inspection, diagnosis,
/// and potential reprocessing.
///
/// ## Features
///
/// - Persistent storage of failed items with failure context
/// - Optional preservation of original DICOM data
/// - Automatic cleanup based on age, count, or size limits
/// - Event notifications for queue operations
/// - Thread-safe actor-based implementation
///
/// ## Usage
///
/// The dead letter queue is typically used in conjunction with `StoreAndForwardQueue`:
///
/// ```swift
/// let config = DeadLetterConfiguration(
///     storageDirectory: deadLetterDir,
///     maxItems: 500,
///     maxItemAge: 86400 * 30  // 30 days
/// )
/// let deadLetterQueue = try await DeadLetterQueue(configuration: config)
///
/// // Items are added automatically when store-and-forward items fail permanently
/// // Or manually add items:
/// try await deadLetterQueue.addItem(deadLetterItem, data: originalData)
///
/// // Review failed items
/// let stats = await deadLetterQueue.statistics
/// let failures = await deadLetterQueue.allItems
///
/// // Retry specific items
/// if let data = try await deadLetterQueue.getData(for: item.id) {
///     // Attempt to requeue for delivery
/// }
///
/// // Clean up old items
/// await deadLetterQueue.removeExpiredItems()
/// ```
///
/// Reference: PS3.4 Annex B - Storage Service Class
public actor DeadLetterQueue {
    
    // MARK: - Properties
    
    /// The configuration for this queue
    public let configuration: DeadLetterConfiguration
    
    /// Internal metadata storage
    private var metadata: DeadLetterMetadata
    
    /// Event stream continuation
    private var eventContinuation: AsyncStream<DeadLetterEvent>.Continuation?
    
    // MARK: - Initialization
    
    /// Creates a new dead letter queue with the specified configuration
    ///
    /// - Parameter configuration: Configuration for the queue
    /// - Throws: `DeadLetterError` if storage directory cannot be created
    public init(configuration: DeadLetterConfiguration) async throws {
        self.configuration = configuration
        self.metadata = DeadLetterMetadata()
        
        guard configuration.enabled else {
            return
        }
        
        // Create storage directory
        let fileManager = FileManager.default
        do {
            try fileManager.createDirectory(
                at: configuration.storageDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            throw DeadLetterError.storageDirectoryCreationFailed(
                configuration.storageDirectory,
                error
            )
        }
        
        // Load existing queue
        await loadQueue()
        
        // Apply retention policies on startup
        await applyRetentionPolicies()
    }
    
    // MARK: - Item Management
    
    /// Adds an item to the dead letter queue
    ///
    /// - Parameters:
    ///   - item: The dead letter item to add
    ///   - data: Optional DICOM data to preserve (only stored if `preserveData` is true)
    /// - Throws: `DeadLetterError` if the operation fails
    public func addItem(_ item: DeadLetterItem, data: Data? = nil) async throws {
        guard configuration.enabled else {
            throw DeadLetterError.queueDisabled
        }
        
        // Save data file if configured and data is provided
        if configuration.preserveData, let data = data {
            let dataFilePath = configuration.storageDirectory.appendingPathComponent(item.dataFileName)
            do {
                try data.write(to: dataFilePath)
            } catch {
                throw DeadLetterError.dataFileWriteFailed(dataFilePath, error)
            }
        }
        
        // Add to metadata
        metadata.items.append(item)
        metadata.lastModifiedAt = Date()
        
        // Apply retention policies
        await applyRetentionPolicies()
        
        // Save queue
        await saveQueue()
        
        // Emit event
        emitEvent(.itemAdded(item))
    }
    
    /// Adds a failed queue item to the dead letter queue
    ///
    /// This is a convenience method that creates a `DeadLetterItem` from a
    /// `QueuedStoreItem` and adds it to the queue.
    ///
    /// - Parameters:
    ///   - queueItem: The failed queue item
    ///   - error: The error that caused the failure
    ///   - data: Optional DICOM data to preserve
    /// - Throws: `DeadLetterError` if the operation fails
    public func addFailedItem(
        _ queueItem: QueuedStoreItem,
        error: Error,
        data: Data? = nil
    ) async throws {
        let failureCategory = categorizeError(error)
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: error.localizedDescription,
            failureCategory: failureCategory
        )
        try await addItem(deadLetterItem, data: data)
    }
    
    /// Removes an item from the dead letter queue
    ///
    /// - Parameter id: The ID of the item to remove
    /// - Throws: `DeadLetterError.itemNotFound` if the item doesn't exist
    public func removeItem(withId id: UUID) async throws {
        guard let index = metadata.items.firstIndex(where: { $0.id == id }) else {
            throw DeadLetterError.itemNotFound(id)
        }
        
        let item = metadata.items[index]
        
        // Remove data file
        await removeDataFile(for: item)
        
        // Remove from metadata
        metadata.items.remove(at: index)
        metadata.lastModifiedAt = Date()
        
        // Save queue
        await saveQueue()
        
        // Emit event
        emitEvent(.itemRemoved(item))
    }
    
    /// Removes multiple items from the dead letter queue
    ///
    /// - Parameter ids: The IDs of the items to remove
    /// - Returns: Number of items actually removed
    public func removeItems(withIds ids: Set<UUID>) async -> Int {
        var removedCount = 0
        
        for id in ids {
            if let index = metadata.items.firstIndex(where: { $0.id == id }) {
                let item = metadata.items[index]
                await removeDataFile(for: item)
                metadata.items.remove(at: index)
                emitEvent(.itemRemoved(item))
                removedCount += 1
            }
        }
        
        if removedCount > 0 {
            metadata.lastModifiedAt = Date()
            await saveQueue()
        }
        
        return removedCount
    }
    
    /// Retrieves the data for a dead letter item
    ///
    /// - Parameter id: The ID of the item
    /// - Returns: The DICOM data, or nil if not available
    /// - Throws: `DeadLetterError` if the item doesn't exist or data cannot be read
    public func getData(for id: UUID) async throws -> Data? {
        guard let item = metadata.items.first(where: { $0.id == id }) else {
            throw DeadLetterError.itemNotFound(id)
        }
        
        guard configuration.preserveData else {
            throw DeadLetterError.dataNotAvailable(id)
        }
        
        let dataFilePath = configuration.storageDirectory.appendingPathComponent(item.dataFileName)
        
        guard FileManager.default.fileExists(atPath: dataFilePath.path) else {
            return nil
        }
        
        do {
            return try Data(contentsOf: dataFilePath)
        } catch {
            throw DeadLetterError.dataFileReadFailed(dataFilePath, error)
        }
    }
    
    /// Marks an item as requeued (for tracking purposes before removal)
    ///
    /// This should be called when an item is about to be requeued for retry.
    /// The item is then removed from the dead letter queue.
    ///
    /// - Parameter id: The ID of the item being requeued
    /// - Returns: The removed item and its data
    /// - Throws: `DeadLetterError` if the item doesn't exist
    public func markRequeued(itemId id: UUID) async throws -> (item: DeadLetterItem, data: Data?) {
        guard let item = metadata.items.first(where: { $0.id == id }) else {
            throw DeadLetterError.itemNotFound(id)
        }
        
        // Get the data before removing
        let data: Data?
        if configuration.preserveData {
            let dataFilePath = configuration.storageDirectory.appendingPathComponent(item.dataFileName)
            data = try? Data(contentsOf: dataFilePath)
        } else {
            data = nil
        }
        
        // Remove from queue
        try await removeItem(withId: id)
        
        // Emit requeue event
        emitEvent(.itemRequeued(item))
        
        return (item, data)
    }
    
    /// Clears all items from the dead letter queue
    ///
    /// - Returns: Number of items cleared
    public func clear() async -> Int {
        let count = metadata.items.count
        
        // Remove all data files
        for item in metadata.items {
            await removeDataFile(for: item)
        }
        
        // Clear metadata
        metadata.items.removeAll()
        metadata.lastModifiedAt = Date()
        
        // Save queue
        await saveQueue()
        
        // Emit event
        if count > 0 {
            emitEvent(.queueCleared(itemCount: count))
        }
        
        return count
    }
    
    /// Removes items that have exceeded the maximum age
    ///
    /// - Returns: Number of items removed
    public func removeExpiredItems() async -> Int {
        guard let maxAge = configuration.maxItemAge else {
            return 0
        }
        
        let cutoffDate = Date().addingTimeInterval(-maxAge)
        let expiredIds = Set(metadata.items.filter { $0.failedAt < cutoffDate }.map { $0.id })
        
        return await removeItems(withIds: expiredIds)
    }
    
    // MARK: - Accessors
    
    /// Gets an item by ID
    ///
    /// - Parameter id: The item ID
    /// - Returns: The item, or nil if not found
    public func item(withId id: UUID) -> DeadLetterItem? {
        metadata.items.first { $0.id == id }
    }
    
    /// Gets all items in the queue
    public var allItems: [DeadLetterItem] {
        metadata.items
    }
    
    /// Gets items by failure category
    ///
    /// - Parameter category: The failure category to filter by
    /// - Returns: Items with the specified category
    public func items(withCategory category: DeadLetterFailureCategory) -> [DeadLetterItem] {
        metadata.items.filter { $0.failureCategory == category }
    }
    
    /// Gets items for a specific destination
    ///
    /// - Parameters:
    ///   - host: The destination host
    ///   - port: The destination port
    /// - Returns: Items destined for the specified host/port
    public func items(forHost host: String, port: UInt16) -> [DeadLetterItem] {
        metadata.items.filter { $0.host == host && $0.port == port }
    }
    
    /// Gets statistics about the dead letter queue
    public var statistics: DeadLetterStatistics {
        let countByCategory = Dictionary(grouping: metadata.items) { $0.failureCategory }
            .mapValues { $0.count }
        
        return DeadLetterStatistics(
            itemCount: metadata.items.count,
            totalBytes: metadata.items.reduce(0) { $0 + $1.fileSize },
            oldestItemDate: metadata.items.min { $0.failedAt < $1.failedAt }?.failedAt,
            newestItemDate: metadata.items.max { $0.failedAt < $1.failedAt }?.failedAt,
            countByCategory: countByCategory,
            createdAt: metadata.createdAt
        )
    }
    
    /// Provides an async stream of events from the dead letter queue
    public var events: AsyncStream<DeadLetterEvent> {
        AsyncStream { continuation in
            self.eventContinuation = continuation
        }
    }
    
    // MARK: - Private Methods
    
    private func emitEvent(_ event: DeadLetterEvent) {
        eventContinuation?.yield(event)
    }
    
    private func removeDataFile(for item: DeadLetterItem) async {
        let dataFilePath = configuration.storageDirectory.appendingPathComponent(item.dataFileName)
        try? FileManager.default.removeItem(at: dataFilePath)
    }
    
    private func metadataFilePath() -> URL {
        configuration.storageDirectory.appendingPathComponent("dead_letter_metadata.json")
    }
    
    private func saveQueue() async {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        do {
            let data = try encoder.encode(metadata)
            try data.write(to: metadataFilePath())
        } catch {
            // Log error but don't throw - best effort persistence
            DICOMLogger.shared.warning(
                "Failed to save dead letter queue metadata: \(error)",
                category: .storage
            )
        }
    }
    
    private func loadQueue() async {
        let filePath = metadataFilePath()
        guard FileManager.default.fileExists(atPath: filePath.path) else {
            return
        }
        
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        do {
            let data = try Data(contentsOf: filePath)
            metadata = try decoder.decode(DeadLetterMetadata.self, from: data)
        } catch {
            // Log error but start with empty queue
            DICOMLogger.shared.warning(
                "Failed to load dead letter queue metadata: \(error)",
                category: .storage
            )
        }
    }
    
    private func applyRetentionPolicies() async {
        var itemsToRemove: [UUID] = []
        
        // Remove expired items
        if let maxAge = configuration.maxItemAge {
            let cutoffDate = Date().addingTimeInterval(-maxAge)
            itemsToRemove.append(contentsOf: metadata.items.filter { $0.failedAt < cutoffDate }.map { $0.id })
        }
        
        // Apply the removals so far before checking counts
        if !itemsToRemove.isEmpty {
            _ = await removeItems(withIds: Set(itemsToRemove))
            itemsToRemove.removeAll()
        }
        
        // Remove oldest items if over count limit
        if configuration.maxItems > 0 && metadata.items.count > configuration.maxItems {
            let sortedByDate = metadata.items.sorted { $0.failedAt < $1.failedAt }
            let toRemove = sortedByDate.prefix(metadata.items.count - configuration.maxItems)
            itemsToRemove.append(contentsOf: toRemove.map { $0.id })
        }
        
        // Remove oldest items if over size limit
        if configuration.maxSizeBytes > 0 {
            let currentSize = metadata.items.reduce(0) { $0 + $1.fileSize }
            if currentSize > configuration.maxSizeBytes {
                var size = currentSize
                let sortedByDate = metadata.items.sorted { $0.failedAt < $1.failedAt }
                for item in sortedByDate {
                    if size <= configuration.maxSizeBytes {
                        break
                    }
                    if !itemsToRemove.contains(item.id) {
                        itemsToRemove.append(item.id)
                        size -= item.fileSize
                    }
                }
            }
        }
        
        // Apply removals
        if !itemsToRemove.isEmpty {
            _ = await removeItems(withIds: Set(itemsToRemove))
        }
    }
    
    private func categorizeError(_ error: Error) -> DeadLetterFailureCategory {
        if let networkError = error as? DICOMNetworkError {
            switch networkError.category {
            case .permanent:
                return .permanentError
            case .configuration:
                return .configurationError
            case .transient, .timeout, .resource, .cancelled, .none:
                return .retriesExhausted
            }
        }
        return .unknown
    }
}

#endif
