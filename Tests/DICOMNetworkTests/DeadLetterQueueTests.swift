import XCTest
@testable import DICOMNetwork

// MARK: - Dead Letter Item Tests

final class DeadLetterItemTests: XCTestCase {
    
    func test_item_creationFromQueueItem() {
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            priority: .high,
            fileSize: 1024
        )
        
        let item = DeadLetterItem(
            from: queueItem,
            failureReason: "Connection refused",
            failureCategory: .retriesExhausted
        )
        
        XCTAssertNotNil(item.id)
        XCTAssertEqual(item.originalItemId, queueItem.id)
        XCTAssertEqual(item.sopClassUID, queueItem.sopClassUID)
        XCTAssertEqual(item.sopInstanceUID, queueItem.sopInstanceUID)
        XCTAssertEqual(item.transferSyntaxUID, queueItem.transferSyntaxUID)
        XCTAssertEqual(item.host, queueItem.host)
        XCTAssertEqual(item.port, queueItem.port)
        XCTAssertEqual(item.callingAETitle, queueItem.callingAETitle)
        XCTAssertEqual(item.calledAETitle, queueItem.calledAETitle)
        XCTAssertEqual(item.priority, queueItem.priority)
        XCTAssertEqual(item.originalQueuedAt, queueItem.queuedAt)
        XCTAssertEqual(item.fileSize, queueItem.fileSize)
        XCTAssertEqual(item.attemptCount, queueItem.attemptCount)
        XCTAssertEqual(item.failureReason, "Connection refused")
        XCTAssertEqual(item.failureCategory, .retriesExhausted)
        XCTAssertNotNil(item.failedAt)
    }
    
    func test_item_codable() throws {
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 2048
        )
        
        let item = DeadLetterItem(
            from: queueItem,
            failureReason: "SOP Class not supported",
            failureCategory: .permanentError
        )
        
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        let data = try encoder.encode(item)
        let decoded = try decoder.decode(DeadLetterItem.self, from: data)
        
        XCTAssertEqual(decoded.id, item.id)
        XCTAssertEqual(decoded.originalItemId, item.originalItemId)
        XCTAssertEqual(decoded.sopClassUID, item.sopClassUID)
        XCTAssertEqual(decoded.sopInstanceUID, item.sopInstanceUID)
        XCTAssertEqual(decoded.host, item.host)
        XCTAssertEqual(decoded.port, item.port)
        XCTAssertEqual(decoded.callingAETitle, item.callingAETitle)
        XCTAssertEqual(decoded.calledAETitle, item.calledAETitle)
        XCTAssertEqual(decoded.failureReason, item.failureReason)
        XCTAssertEqual(decoded.failureCategory, item.failureCategory)
    }
    
    func test_item_hashableEquality() {
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let item1 = DeadLetterItem(
            from: queueItem,
            failureReason: "Error 1",
            failureCategory: .retriesExhausted
        )
        
        let item2 = DeadLetterItem(
            from: queueItem,
            failureReason: "Error 2",
            failureCategory: .permanentError
        )
        
        // Same item should equal itself
        XCTAssertEqual(item1, item1)
        
        // Different items should not be equal (different IDs)
        XCTAssertNotEqual(item1, item2)
    }
    
    func test_item_description() {
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let item = DeadLetterItem(
            from: queueItem,
            failureReason: "Connection refused",
            failureCategory: .retriesExhausted
        )
        
        let desc = item.description
        XCTAssertTrue(desc.contains("DeadLetterItem"))
        XCTAssertTrue(desc.contains("PACS"))
        XCTAssertTrue(desc.contains("pacs.hospital.com"))
    }
}

// MARK: - Failure Category Tests

final class DeadLetterFailureCategoryTests: XCTestCase {
    
    func test_category_allCases() {
        XCTAssertEqual(DeadLetterFailureCategory.allCases.count, 5)
        XCTAssertTrue(DeadLetterFailureCategory.allCases.contains(.retriesExhausted))
        XCTAssertTrue(DeadLetterFailureCategory.allCases.contains(.permanentError))
        XCTAssertTrue(DeadLetterFailureCategory.allCases.contains(.configurationError))
        XCTAssertTrue(DeadLetterFailureCategory.allCases.contains(.validationError))
        XCTAssertTrue(DeadLetterFailureCategory.allCases.contains(.unknown))
    }
    
    func test_category_rawValues() {
        XCTAssertEqual(DeadLetterFailureCategory.retriesExhausted.rawValue, "retriesExhausted")
        XCTAssertEqual(DeadLetterFailureCategory.permanentError.rawValue, "permanentError")
        XCTAssertEqual(DeadLetterFailureCategory.configurationError.rawValue, "configurationError")
        XCTAssertEqual(DeadLetterFailureCategory.validationError.rawValue, "validationError")
        XCTAssertEqual(DeadLetterFailureCategory.unknown.rawValue, "unknown")
    }
    
    func test_category_description() {
        XCTAssertEqual(DeadLetterFailureCategory.retriesExhausted.description, "Retries Exhausted")
        XCTAssertEqual(DeadLetterFailureCategory.permanentError.description, "Permanent Error")
        XCTAssertEqual(DeadLetterFailureCategory.configurationError.description, "Configuration Error")
        XCTAssertEqual(DeadLetterFailureCategory.validationError.description, "Validation Error")
        XCTAssertEqual(DeadLetterFailureCategory.unknown.description, "Unknown")
    }
    
    func test_category_codable() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        
        for category in DeadLetterFailureCategory.allCases {
            let data = try encoder.encode(category)
            let decoded = try decoder.decode(DeadLetterFailureCategory.self, from: data)
            XCTAssertEqual(decoded, category)
        }
    }
}

// MARK: - Dead Letter Statistics Tests

final class DeadLetterStatisticsTests: XCTestCase {
    
    func test_statistics_properties() {
        let countByCategory: [DeadLetterFailureCategory: Int] = [
            .retriesExhausted: 5,
            .permanentError: 2,
            .configurationError: 1
        ]
        
        let stats = DeadLetterStatistics(
            itemCount: 8,
            totalBytes: 1024 * 1024,
            oldestItemDate: Date().addingTimeInterval(-86400),
            newestItemDate: Date(),
            countByCategory: countByCategory,
            createdAt: Date().addingTimeInterval(-86400 * 7)
        )
        
        XCTAssertEqual(stats.itemCount, 8)
        XCTAssertEqual(stats.totalBytes, 1024 * 1024)
        XCTAssertNotNil(stats.oldestItemDate)
        XCTAssertNotNil(stats.newestItemDate)
        XCTAssertEqual(stats.countByCategory.count, 3)
        XCTAssertEqual(stats.countByCategory[.retriesExhausted], 5)
    }
    
    func test_statistics_description() {
        let stats = DeadLetterStatistics(
            itemCount: 10,
            totalBytes: 1024 * 1024,
            oldestItemDate: nil,
            newestItemDate: nil,
            countByCategory: [:],
            createdAt: Date()
        )
        
        let desc = stats.description
        XCTAssertTrue(desc.contains("DeadLetterStats"))
        XCTAssertTrue(desc.contains("count=10"))
    }
}

// MARK: - Dead Letter Event Tests

final class DeadLetterEventTests: XCTestCase {
    
    func test_event_itemAdded() {
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let item = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        let event = DeadLetterEvent.itemAdded(item)
        
        if case .itemAdded(let addedItem) = event {
            XCTAssertEqual(addedItem.id, item.id)
        } else {
            XCTFail("Expected itemAdded event")
        }
    }
    
    func test_event_queueCleared() {
        let event = DeadLetterEvent.queueCleared(itemCount: 10)
        
        if case .queueCleared(let count) = event {
            XCTAssertEqual(count, 10)
        } else {
            XCTFail("Expected queueCleared event")
        }
    }
}

// MARK: - Dead Letter Configuration Tests

final class DeadLetterConfigurationTests: XCTestCase {
    
    func test_configuration_defaultValues() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("test-dlq")
        let config = DeadLetterConfiguration(storageDirectory: dir)
        
        XCTAssertEqual(config.storageDirectory, dir)
        XCTAssertTrue(config.enabled)
        XCTAssertEqual(config.maxItems, 1000)
        XCTAssertEqual(config.maxSizeBytes, 1_073_741_824)
        XCTAssertEqual(config.maxItemAge, 7 * 24 * 60 * 60)
        XCTAssertTrue(config.preserveData)
    }
    
    func test_configuration_customValues() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("test-dlq")
        let config = DeadLetterConfiguration(
            storageDirectory: dir,
            enabled: false,
            maxItems: 500,
            maxSizeBytes: 512_000_000,
            maxItemAge: 86400,
            preserveData: false
        )
        
        XCTAssertFalse(config.enabled)
        XCTAssertEqual(config.maxItems, 500)
        XCTAssertEqual(config.maxSizeBytes, 512_000_000)
        XCTAssertEqual(config.maxItemAge, 86400)
        XCTAssertFalse(config.preserveData)
    }
    
    func test_configuration_defaultPreset() {
        let config = DeadLetterConfiguration.default
        
        XCTAssertTrue(config.enabled)
        XCTAssertTrue(config.storageDirectory.path.contains("DeadLetterQueue"))
    }
    
    func test_configuration_disabledPreset() {
        let config = DeadLetterConfiguration.disabled
        
        XCTAssertFalse(config.enabled)
    }
    
    func test_configuration_negativeValuesAreClamped() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("test-dlq")
        let config = DeadLetterConfiguration(
            storageDirectory: dir,
            maxItems: -100,
            maxSizeBytes: -1000
        )
        
        XCTAssertEqual(config.maxItems, 0)
        XCTAssertEqual(config.maxSizeBytes, 0)
    }
}

// MARK: - Dead Letter Error Tests

final class DeadLetterErrorTests: XCTestCase {
    
    func test_error_itemNotFound() {
        let id = UUID()
        let error = DeadLetterError.itemNotFound(id)
        
        XCTAssertTrue(error.description.contains("not found"))
        XCTAssertTrue(error.description.contains(id.uuidString))
        XCTAssertNotNil(error.errorDescription)
    }
    
    func test_error_queueDisabled() {
        let error = DeadLetterError.queueDisabled
        
        XCTAssertTrue(error.description.contains("disabled"))
        XCTAssertNotNil(error.errorDescription)
    }
    
    func test_error_dataNotAvailable() {
        let id = UUID()
        let error = DeadLetterError.dataNotAvailable(id)
        
        XCTAssertTrue(error.description.contains("not available"))
        XCTAssertTrue(error.description.contains(id.uuidString))
    }
    
    func test_error_storageDirectoryCreationFailed() {
        let url = URL(fileURLWithPath: "/invalid/path")
        let underlyingError = NSError(domain: "test", code: 1, userInfo: nil)
        let error = DeadLetterError.storageDirectoryCreationFailed(url, underlyingError)
        
        XCTAssertTrue(error.description.contains("storage directory"))
        XCTAssertTrue(error.description.contains(url.path))
    }
}

// MARK: - Dead Letter Queue Tests

#if canImport(Network)

final class DeadLetterQueueTests: XCTestCase {
    
    private var testDirectory: URL!
    
    override func setUp() async throws {
        try await super.setUp()
        testDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DeadLetterQueueTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: testDirectory, withIntermediateDirectories: true)
    }
    
    override func tearDown() async throws {
        if let testDirectory = testDirectory {
            try? FileManager.default.removeItem(at: testDirectory)
        }
        try await super.tearDown()
    }
    
    func test_queue_initialization() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let stats = await queue.statistics
        XCTAssertEqual(stats.itemCount, 0)
        XCTAssertEqual(stats.totalBytes, 0)
    }
    
    func test_queue_addItem() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Connection refused",
            failureCategory: .retriesExhausted
        )
        
        let testData = Data([0x00, 0x01, 0x02, 0x03])
        try await queue.addItem(deadLetterItem, data: testData)
        
        let stats = await queue.statistics
        XCTAssertEqual(stats.itemCount, 1)
        
        let items = await queue.allItems
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.id, deadLetterItem.id)
    }
    
    func test_queue_addFailedItem() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let testError = NSError(domain: "test", code: 123, userInfo: [
            NSLocalizedDescriptionKey: "Test failure"
        ])
        
        try await queue.addFailedItem(queueItem, error: testError, data: nil)
        
        let items = await queue.allItems
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.originalItemId, queueItem.id)
    }
    
    func test_queue_removeItem() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        try await queue.addItem(deadLetterItem, data: nil)
        
        let statsBeforeRemoval = await queue.statistics
        XCTAssertEqual(statsBeforeRemoval.itemCount, 1)
        
        try await queue.removeItem(withId: deadLetterItem.id)
        
        let statsAfterRemoval = await queue.statistics
        XCTAssertEqual(statsAfterRemoval.itemCount, 0)
    }
    
    func test_queue_removeItem_notFound() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        do {
            try await queue.removeItem(withId: UUID())
            XCTFail("Expected itemNotFound error")
        } catch DeadLetterError.itemNotFound {
            // Expected
        }
    }
    
    func test_queue_clear() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        // Add multiple items
        for i in 0..<5 {
            let queueItem = QueuedStoreItem(
                sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
                sopInstanceUID: "1.2.3.4.5.6.7.8.\(i)",
                transferSyntaxUID: "1.2.840.10008.1.2.1",
                host: "pacs.hospital.com",
                port: 11112,
                callingAETitle: "TEST_SCU",
                calledAETitle: "PACS",
                fileSize: 1024
            )
            
            let deadLetterItem = DeadLetterItem(
                from: queueItem,
                failureReason: "Error \(i)",
                failureCategory: .retriesExhausted
            )
            
            try await queue.addItem(deadLetterItem, data: nil)
        }
        
        let statsBefore = await queue.statistics
        XCTAssertEqual(statsBefore.itemCount, 5)
        
        let clearedCount = await queue.clear()
        XCTAssertEqual(clearedCount, 5)
        
        let statsAfter = await queue.statistics
        XCTAssertEqual(statsAfter.itemCount, 0)
    }
    
    func test_queue_getData() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory, preserveData: true)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 100
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        let testData = Data([0x00, 0x01, 0x02, 0x03, 0x04, 0x05])
        try await queue.addItem(deadLetterItem, data: testData)
        
        let retrievedData = try await queue.getData(for: deadLetterItem.id)
        XCTAssertEqual(retrievedData, testData)
    }
    
    func test_queue_getData_notFound() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        do {
            _ = try await queue.getData(for: UUID())
            XCTFail("Expected itemNotFound error")
        } catch DeadLetterError.itemNotFound {
            // Expected
        }
    }
    
    func test_queue_getData_preserveDataFalse() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory, preserveData: false)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        try await queue.addItem(deadLetterItem, data: Data([0x00, 0x01]))
        
        do {
            _ = try await queue.getData(for: deadLetterItem.id)
            XCTFail("Expected dataNotAvailable error")
        } catch DeadLetterError.dataNotAvailable {
            // Expected
        }
    }
    
    func test_queue_markRequeued() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory, preserveData: true)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 100
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        let testData = Data([0x00, 0x01, 0x02])
        try await queue.addItem(deadLetterItem, data: testData)
        
        let (item, data) = try await queue.markRequeued(itemId: deadLetterItem.id)
        
        XCTAssertEqual(item.id, deadLetterItem.id)
        XCTAssertEqual(data, testData)
        
        let stats = await queue.statistics
        XCTAssertEqual(stats.itemCount, 0)
    }
    
    func test_queue_itemsByCategory() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        // Add items with different failure categories
        for category in DeadLetterFailureCategory.allCases {
            let queueItem = QueuedStoreItem(
                sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
                sopInstanceUID: "1.2.3.4.5.6.7.8.\(category.rawValue)",
                transferSyntaxUID: "1.2.840.10008.1.2.1",
                host: "pacs.hospital.com",
                port: 11112,
                callingAETitle: "TEST_SCU",
                calledAETitle: "PACS",
                fileSize: 1024
            )
            
            let deadLetterItem = DeadLetterItem(
                from: queueItem,
                failureReason: "Error for \(category.rawValue)",
                failureCategory: category
            )
            
            try await queue.addItem(deadLetterItem, data: nil)
        }
        
        let retriesExhaustedItems = await queue.items(withCategory: .retriesExhausted)
        XCTAssertEqual(retriesExhaustedItems.count, 1)
        
        let permanentErrorItems = await queue.items(withCategory: .permanentError)
        XCTAssertEqual(permanentErrorItems.count, 1)
    }
    
    func test_queue_itemsByDestination() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        // Add items for different destinations
        for (host, port) in [("host1.com", UInt16(11112)), ("host2.com", UInt16(11113)), ("host1.com", UInt16(11112))] {
            let queueItem = QueuedStoreItem(
                sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
                sopInstanceUID: "1.2.3.4.5.6.7.8.\(UUID().uuidString)",
                transferSyntaxUID: "1.2.840.10008.1.2.1",
                host: host,
                port: port,
                callingAETitle: "TEST_SCU",
                calledAETitle: "PACS",
                fileSize: 1024
            )
            
            let deadLetterItem = DeadLetterItem(
                from: queueItem,
                failureReason: "Error",
                failureCategory: .retriesExhausted
            )
            
            try await queue.addItem(deadLetterItem, data: nil)
        }
        
        let host1Items = await queue.items(forHost: "host1.com", port: 11112)
        XCTAssertEqual(host1Items.count, 2)
        
        let host2Items = await queue.items(forHost: "host2.com", port: 11113)
        XCTAssertEqual(host2Items.count, 1)
    }
    
    func test_queue_disabledThrowsOnAdd() async throws {
        let config = DeadLetterConfiguration.disabled
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        do {
            try await queue.addItem(deadLetterItem, data: nil)
            XCTFail("Expected queueDisabled error")
        } catch DeadLetterError.queueDisabled {
            // Expected
        }
    }
    
    func test_queue_persistence() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        
        // Create queue and add item
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        let queue1 = try await DeadLetterQueue(configuration: config)
        try await queue1.addItem(deadLetterItem, data: nil)
        
        // Create new queue instance with same config
        let queue2 = try await DeadLetterQueue(configuration: config)
        
        let items = await queue2.allItems
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.id, deadLetterItem.id)
    }
    
    func test_queue_maxItemsRetention() async throws {
        let config = DeadLetterConfiguration(
            storageDirectory: testDirectory,
            maxItems: 3
        )
        let queue = try await DeadLetterQueue(configuration: config)
        
        // Add more items than the limit
        for i in 0..<5 {
            let queueItem = QueuedStoreItem(
                sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
                sopInstanceUID: "1.2.3.4.5.6.7.8.\(i)",
                transferSyntaxUID: "1.2.840.10008.1.2.1",
                host: "pacs.hospital.com",
                port: 11112,
                callingAETitle: "TEST_SCU",
                calledAETitle: "PACS",
                fileSize: 100
            )
            
            let deadLetterItem = DeadLetterItem(
                from: queueItem,
                failureReason: "Error \(i)",
                failureCategory: .retriesExhausted
            )
            
            try await queue.addItem(deadLetterItem, data: nil)
            
            // Small delay to ensure different timestamps
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        
        let stats = await queue.statistics
        XCTAssertLessThanOrEqual(stats.itemCount, 3)
    }
    
    func test_queue_statistics() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        // Add items with different categories and sizes
        let categories: [DeadLetterFailureCategory] = [.retriesExhausted, .retriesExhausted, .permanentError]
        
        for (index, category) in categories.enumerated() {
            let queueItem = QueuedStoreItem(
                sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
                sopInstanceUID: "1.2.3.4.5.6.7.8.\(index)",
                transferSyntaxUID: "1.2.840.10008.1.2.1",
                host: "pacs.hospital.com",
                port: 11112,
                callingAETitle: "TEST_SCU",
                calledAETitle: "PACS",
                fileSize: 1000 * (index + 1)
            )
            
            let deadLetterItem = DeadLetterItem(
                from: queueItem,
                failureReason: "Error \(index)",
                failureCategory: category
            )
            
            try await queue.addItem(deadLetterItem, data: nil)
        }
        
        let stats = await queue.statistics
        
        XCTAssertEqual(stats.itemCount, 3)
        XCTAssertEqual(stats.totalBytes, 1000 + 2000 + 3000)
        XCTAssertNotNil(stats.oldestItemDate)
        XCTAssertNotNil(stats.newestItemDate)
        XCTAssertEqual(stats.countByCategory[.retriesExhausted], 2)
        XCTAssertEqual(stats.countByCategory[.permanentError], 1)
    }
    
    func test_queue_itemWithId() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        let queueItem = QueuedStoreItem(
            sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
            sopInstanceUID: "1.2.3.4.5.6.7.8.9",
            transferSyntaxUID: "1.2.840.10008.1.2.1",
            host: "pacs.hospital.com",
            port: 11112,
            callingAETitle: "TEST_SCU",
            calledAETitle: "PACS",
            fileSize: 1024
        )
        
        let deadLetterItem = DeadLetterItem(
            from: queueItem,
            failureReason: "Error",
            failureCategory: .retriesExhausted
        )
        
        try await queue.addItem(deadLetterItem, data: nil)
        
        let foundItem = await queue.item(withId: deadLetterItem.id)
        XCTAssertNotNil(foundItem)
        XCTAssertEqual(foundItem?.id, deadLetterItem.id)
        
        let notFoundItem = await queue.item(withId: UUID())
        XCTAssertNil(notFoundItem)
    }
    
    func test_queue_removeMultipleItems() async throws {
        let config = DeadLetterConfiguration(storageDirectory: testDirectory)
        let queue = try await DeadLetterQueue(configuration: config)
        
        var itemIds: [UUID] = []
        
        // Add 5 items
        for i in 0..<5 {
            let queueItem = QueuedStoreItem(
                sopClassUID: "1.2.840.10008.5.1.4.1.1.2",
                sopInstanceUID: "1.2.3.4.5.6.7.8.\(i)",
                transferSyntaxUID: "1.2.840.10008.1.2.1",
                host: "pacs.hospital.com",
                port: 11112,
                callingAETitle: "TEST_SCU",
                calledAETitle: "PACS",
                fileSize: 1024
            )
            
            let deadLetterItem = DeadLetterItem(
                from: queueItem,
                failureReason: "Error \(i)",
                failureCategory: .retriesExhausted
            )
            
            try await queue.addItem(deadLetterItem, data: nil)
            itemIds.append(deadLetterItem.id)
        }
        
        // Remove 3 items
        let idsToRemove = Set(itemIds[0..<3])
        let removedCount = await queue.removeItems(withIds: idsToRemove)
        
        XCTAssertEqual(removedCount, 3)
        
        let stats = await queue.statistics
        XCTAssertEqual(stats.itemCount, 2)
    }
}

#endif
