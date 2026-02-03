import XCTest
@testable import DICOMNetwork

final class BandwidthManagerTests: XCTestCase {
    
    // MARK: - BandwidthConfiguration Tests
    
    func test_BandwidthConfiguration_defaultValues() {
        let config = BandwidthConfiguration()
        
        XCTAssertNil(config.bytesPerSecond)
        XCTAssertEqual(config.burstSize, 65536)
        XCTAssertNil(config.minimumBytesPerSecond)
        XCTAssertNil(config.schedule)
        XCTAssertFalse(config.adaptiveEnabled)
    }
    
    func test_BandwidthConfiguration_customValues() {
        let config = BandwidthConfiguration(
            bytesPerSecond: 5_000_000,
            burstSize: 262144,
            minimumBytesPerSecond: 100_000,
            adaptiveEnabled: true
        )
        
        XCTAssertEqual(config.bytesPerSecond, 5_000_000)
        XCTAssertEqual(config.burstSize, 262144)
        XCTAssertEqual(config.minimumBytesPerSecond, 100_000)
        XCTAssertTrue(config.adaptiveEnabled)
    }
    
    func test_BandwidthConfiguration_clampsMinimumValues() {
        // Test that very small values are clamped to minimums
        let config = BandwidthConfiguration(
            bytesPerSecond: 100,  // Should be clamped to 1024
            burstSize: 100       // Should be clamped to 1024
        )
        
        XCTAssertEqual(config.bytesPerSecond, 1024)
        XCTAssertEqual(config.burstSize, 1024)
    }
    
    func test_BandwidthConfiguration_presets() {
        // Unlimited
        let unlimited = BandwidthConfiguration.unlimited
        XCTAssertNil(unlimited.bytesPerSecond)
        
        // Low
        let low = BandwidthConfiguration.low
        XCTAssertEqual(low.bytesPerSecond, 1_000_000)
        
        // Medium
        let medium = BandwidthConfiguration.medium
        XCTAssertEqual(medium.bytesPerSecond, 5_000_000)
        
        // High
        let high = BandwidthConfiguration.high
        XCTAssertEqual(high.bytesPerSecond, 20_000_000)
    }
    
    func test_BandwidthConfiguration_effectiveBytesPerSecond_withoutSchedule() {
        let config = BandwidthConfiguration(bytesPerSecond: 1_000_000)
        XCTAssertEqual(config.effectiveBytesPerSecond(), 1_000_000)
    }
    
    func test_BandwidthConfiguration_effectiveBytesPerSecond_unlimited() {
        let config = BandwidthConfiguration.unlimited
        XCTAssertNil(config.effectiveBytesPerSecond())
    }
    
    func test_BandwidthConfiguration_hashable() {
        let config1 = BandwidthConfiguration(bytesPerSecond: 1_000_000)
        let config2 = BandwidthConfiguration(bytesPerSecond: 1_000_000)
        let config3 = BandwidthConfiguration(bytesPerSecond: 2_000_000)
        
        XCTAssertEqual(config1, config2)
        XCTAssertNotEqual(config1, config3)
    }
    
    func test_BandwidthConfiguration_description() {
        let limited = BandwidthConfiguration(bytesPerSecond: 5_000_000)
        XCTAssertTrue(limited.description.contains("5.00 MB/s"))
        
        let unlimited = BandwidthConfiguration.unlimited
        XCTAssertTrue(unlimited.description.contains("unlimited"))
    }
    
    // MARK: - BandwidthSchedule Tests
    
    func test_BandwidthSchedule_defaultValues() {
        let schedule = BandwidthSchedule(
            peakHours: 8...18,
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000
        )
        
        XCTAssertEqual(schedule.peakHours, 8...18)
        XCTAssertEqual(schedule.peakDays, [2, 3, 4, 5, 6])  // Monday-Friday
        XCTAssertEqual(schedule.peakBytesPerSecond, 1_000_000)
        XCTAssertEqual(schedule.offPeakBytesPerSecond, 10_000_000)
    }
    
    func test_BandwidthSchedule_clampsHours() {
        let schedule = BandwidthSchedule(
            peakHours: -5...30,  // Should be clamped to 0...23
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000
        )
        
        XCTAssertEqual(schedule.peakHours, 0...23)
    }
    
    func test_BandwidthSchedule_filtersDays() {
        let schedule = BandwidthSchedule(
            peakHours: 9...17,
            peakDays: [0, 1, 2, 8, 10],  // 0 and 8, 10 are invalid
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000
        )
        
        XCTAssertEqual(schedule.peakDays, [1, 2])  // Only valid days
    }
    
    func test_BandwidthSchedule_businessHoursPreset() {
        let schedule = BandwidthSchedule.businessHours()
        
        XCTAssertEqual(schedule.peakHours, 8...18)
        XCTAssertEqual(schedule.peakDays, [2, 3, 4, 5, 6])
        XCTAssertEqual(schedule.peakBytesPerSecond, 1_000_000)
        XCTAssertEqual(schedule.offPeakBytesPerSecond, 10_000_000)
    }
    
    func test_BandwidthSchedule_nightOnlyPreset() {
        let schedule = BandwidthSchedule.nightOnly()
        
        XCTAssertEqual(schedule.peakHours, 6...22)
        XCTAssertEqual(schedule.peakDays, [1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(schedule.peakBytesPerSecond, 500_000)
        XCTAssertEqual(schedule.offPeakBytesPerSecond, 50_000_000)
    }
    
    func test_BandwidthSchedule_isPeakTime_duringPeakHours() {
        let schedule = BandwidthSchedule(
            peakHours: 9...17,
            peakDays: [2, 3, 4, 5, 6],  // Monday-Friday
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000,
            timeZone: TimeZone(identifier: "UTC")!
        )
        
        // Create a date for Monday at 10 AM UTC
        var components = DateComponents()
        components.year = 2024
        components.month = 1
        components.day = 8  // Monday
        components.hour = 10
        components.minute = 0
        components.timeZone = TimeZone(identifier: "UTC")
        
        let calendar = Calendar.current
        if let mondayMorning = calendar.date(from: components) {
            XCTAssertTrue(schedule.isPeakTime(at: mondayMorning))
        }
    }
    
    func test_BandwidthSchedule_isPeakTime_outsidePeakHours() {
        let schedule = BandwidthSchedule(
            peakHours: 9...17,
            peakDays: [2, 3, 4, 5, 6],
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000,
            timeZone: TimeZone(identifier: "UTC")!
        )
        
        // Create a date for Monday at 8 PM UTC
        var components = DateComponents()
        components.year = 2024
        components.month = 1
        components.day = 8  // Monday
        components.hour = 20
        components.minute = 0
        components.timeZone = TimeZone(identifier: "UTC")
        
        let calendar = Calendar.current
        if let mondayEvening = calendar.date(from: components) {
            XCTAssertFalse(schedule.isPeakTime(at: mondayEvening))
        }
    }
    
    func test_BandwidthSchedule_isPeakTime_onWeekend() {
        let schedule = BandwidthSchedule(
            peakHours: 9...17,
            peakDays: [2, 3, 4, 5, 6],  // Monday-Friday
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000,
            timeZone: TimeZone(identifier: "UTC")!
        )
        
        // Create a date for Saturday at 10 AM UTC
        var components = DateComponents()
        components.year = 2024
        components.month = 1
        components.day = 13  // Saturday
        components.hour = 10
        components.minute = 0
        components.timeZone = TimeZone(identifier: "UTC")
        
        let calendar = Calendar.current
        if let saturdayMorning = calendar.date(from: components) {
            XCTAssertFalse(schedule.isPeakTime(at: saturdayMorning))
        }
    }
    
    func test_BandwidthSchedule_currentBytesPerSecond() {
        let schedule = BandwidthSchedule(
            peakHours: 9...17,
            peakDays: [2, 3, 4, 5, 6],
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000,
            timeZone: TimeZone(identifier: "UTC")!
        )
        
        // During peak
        var components = DateComponents()
        components.year = 2024
        components.month = 1
        components.day = 8  // Monday
        components.hour = 12
        components.timeZone = TimeZone(identifier: "UTC")
        
        let calendar = Calendar.current
        if let peakTime = calendar.date(from: components) {
            XCTAssertEqual(schedule.currentBytesPerSecond(at: peakTime), 1_000_000)
        }
        
        // Off-peak
        components.hour = 22
        if let offPeakTime = calendar.date(from: components) {
            XCTAssertEqual(schedule.currentBytesPerSecond(at: offPeakTime), 10_000_000)
        }
    }
    
    func test_BandwidthSchedule_hashable() {
        let schedule1 = BandwidthSchedule(
            peakHours: 9...17,
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000
        )
        let schedule2 = BandwidthSchedule(
            peakHours: 9...17,
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000
        )
        
        XCTAssertEqual(schedule1, schedule2)
    }
    
    func test_BandwidthSchedule_description() {
        let schedule = BandwidthSchedule(
            peakHours: 9...17,
            peakBytesPerSecond: 1_000_000,
            offPeakBytesPerSecond: 10_000_000
        )
        
        XCTAssertTrue(schedule.description.contains("9:00-17:00"))
        XCTAssertTrue(schedule.description.contains("1.0 MB/s"))
        XCTAssertTrue(schedule.description.contains("10.0 MB/s"))
    }
    
    // MARK: - TransferPriority Tests
    
    func test_TransferPriority_ordering() {
        XCTAssertTrue(TransferPriority.low < TransferPriority.normal)
        XCTAssertTrue(TransferPriority.normal < TransferPriority.high)
        XCTAssertTrue(TransferPriority.high < TransferPriority.urgent)
    }
    
    func test_TransferPriority_rawValues() {
        XCTAssertEqual(TransferPriority.low.rawValue, 0)
        XCTAssertEqual(TransferPriority.normal.rawValue, 1)
        XCTAssertEqual(TransferPriority.high.rawValue, 2)
        XCTAssertEqual(TransferPriority.urgent.rawValue, 3)
    }
    
    func test_TransferPriority_allCases() {
        XCTAssertEqual(TransferPriority.allCases.count, 4)
    }
    
    func test_TransferPriority_description() {
        XCTAssertEqual(TransferPriority.low.description, "Low")
        XCTAssertEqual(TransferPriority.normal.description, "Normal")
        XCTAssertEqual(TransferPriority.high.description, "High")
        XCTAssertEqual(TransferPriority.urgent.description, "Urgent")
    }
    
    // MARK: - QueuedTransfer Tests
    
    func test_QueuedTransfer_initialization() {
        let data = Data([1, 2, 3, 4, 5])
        let transfer = QueuedTransfer(
            data: data,
            priority: .high,
            sopClassUID: "1.2.3.4",
            sopInstanceUID: "1.2.3.4.5"
        )
        
        XCTAssertNotNil(transfer.id)
        XCTAssertEqual(transfer.data, data)
        XCTAssertEqual(transfer.priority, .high)
        XCTAssertEqual(transfer.sopClassUID, "1.2.3.4")
        XCTAssertEqual(transfer.sopInstanceUID, "1.2.3.4.5")
    }
    
    func test_QueuedTransfer_defaultPriority() {
        let transfer = QueuedTransfer(data: Data([1, 2, 3]))
        XCTAssertEqual(transfer.priority, .normal)
    }
    
    func test_QueuedTransfer_uniqueIds() {
        let transfer1 = QueuedTransfer(data: Data([1]))
        let transfer2 = QueuedTransfer(data: Data([1]))
        
        XCTAssertNotEqual(transfer1.id, transfer2.id)
    }
    
    // MARK: - TransferPriorityQueue Tests
    
    func test_TransferPriorityQueue_initialization() async {
        let queue = TransferPriorityQueue()
        
        let isEmpty = await queue.isEmpty
        let count = await queue.count
        
        XCTAssertTrue(isEmpty)
        XCTAssertEqual(count, 0)
    }
    
    func test_TransferPriorityQueue_enqueue() async {
        let queue = TransferPriorityQueue()
        let transfer = QueuedTransfer(data: Data([1, 2, 3]))
        
        let result = await queue.enqueue(transfer)
        let count = await queue.count
        
        XCTAssertTrue(result)
        XCTAssertEqual(count, 1)
    }
    
    func test_TransferPriorityQueue_dequeue_priorityOrder() async {
        let queue = TransferPriorityQueue()
        
        let lowTransfer = QueuedTransfer(data: Data([1]), priority: .low)
        let normalTransfer = QueuedTransfer(data: Data([2]), priority: .normal)
        let highTransfer = QueuedTransfer(data: Data([3]), priority: .high)
        let urgentTransfer = QueuedTransfer(data: Data([4]), priority: .urgent)
        
        // Enqueue in random order
        _ = await queue.enqueue(lowTransfer)
        _ = await queue.enqueue(normalTransfer)
        _ = await queue.enqueue(urgentTransfer)
        _ = await queue.enqueue(highTransfer)
        
        // Should dequeue in priority order (highest first)
        let first = await queue.dequeue()
        XCTAssertEqual(first?.priority, .urgent)
        
        let second = await queue.dequeue()
        XCTAssertEqual(second?.priority, .high)
        
        let third = await queue.dequeue()
        XCTAssertEqual(third?.priority, .normal)
        
        let fourth = await queue.dequeue()
        XCTAssertEqual(fourth?.priority, .low)
    }
    
    func test_TransferPriorityQueue_dequeue_fifoWithinPriority() async {
        let queue = TransferPriorityQueue()
        
        let transfer1 = QueuedTransfer(data: Data([1]), priority: .normal)
        let transfer2 = QueuedTransfer(data: Data([2]), priority: .normal)
        let transfer3 = QueuedTransfer(data: Data([3]), priority: .normal)
        
        _ = await queue.enqueue(transfer1)
        _ = await queue.enqueue(transfer2)
        _ = await queue.enqueue(transfer3)
        
        let first = await queue.dequeue()
        XCTAssertEqual(first?.id, transfer1.id)
        
        let second = await queue.dequeue()
        XCTAssertEqual(second?.id, transfer2.id)
        
        let third = await queue.dequeue()
        XCTAssertEqual(third?.id, transfer3.id)
    }
    
    func test_TransferPriorityQueue_peek() async {
        let queue = TransferPriorityQueue()
        let transfer = QueuedTransfer(data: Data([1, 2, 3]), priority: .urgent)
        
        _ = await queue.enqueue(transfer)
        
        let peeked = await queue.peek()
        XCTAssertEqual(peeked?.id, transfer.id)
        
        // Queue should not be modified
        let count = await queue.count
        XCTAssertEqual(count, 1)
    }
    
    func test_TransferPriorityQueue_remove() async {
        let queue = TransferPriorityQueue()
        let transfer1 = QueuedTransfer(data: Data([1]))
        let transfer2 = QueuedTransfer(data: Data([2]))
        
        _ = await queue.enqueue(transfer1)
        _ = await queue.enqueue(transfer2)
        
        let removed = await queue.remove(id: transfer1.id)
        XCTAssertEqual(removed?.id, transfer1.id)
        
        let count = await queue.count
        XCTAssertEqual(count, 1)
    }
    
    func test_TransferPriorityQueue_clear() async {
        let queue = TransferPriorityQueue()
        
        _ = await queue.enqueue(QueuedTransfer(data: Data([1])))
        _ = await queue.enqueue(QueuedTransfer(data: Data([2])))
        _ = await queue.enqueue(QueuedTransfer(data: Data([3])))
        
        let removed = await queue.clear()
        XCTAssertEqual(removed.count, 3)
        
        let isEmpty = await queue.isEmpty
        XCTAssertTrue(isEmpty)
    }
    
    func test_TransferPriorityQueue_clearByPriority() async {
        let queue = TransferPriorityQueue()
        
        _ = await queue.enqueue(QueuedTransfer(data: Data([1]), priority: .low))
        _ = await queue.enqueue(QueuedTransfer(data: Data([2]), priority: .normal))
        _ = await queue.enqueue(QueuedTransfer(data: Data([3]), priority: .normal))
        _ = await queue.enqueue(QueuedTransfer(data: Data([4]), priority: .high))
        
        let removed = await queue.clear(priority: .normal)
        XCTAssertEqual(removed.count, 2)
        
        let count = await queue.count
        XCTAssertEqual(count, 2)
    }
    
    func test_TransferPriorityQueue_maxSize() async {
        let queue = TransferPriorityQueue(maxSize: 2)
        
        let result1 = await queue.enqueue(QueuedTransfer(data: Data([1])))
        let result2 = await queue.enqueue(QueuedTransfer(data: Data([2])))
        let result3 = await queue.enqueue(QueuedTransfer(data: Data([3])))
        
        XCTAssertTrue(result1)
        XCTAssertTrue(result2)
        XCTAssertFalse(result3)  // Should be rejected
        
        let count = await queue.count
        XCTAssertEqual(count, 2)
    }
    
    func test_TransferPriorityQueue_maxBytes() async {
        // maxBytes is clamped to minimum of 1024
        let queue = TransferPriorityQueue(maxBytes: 2048)
        
        let result1 = await queue.enqueue(QueuedTransfer(data: Data(repeating: 0, count: 1024)))
        let result2 = await queue.enqueue(QueuedTransfer(data: Data(repeating: 0, count: 1024)))
        let result3 = await queue.enqueue(QueuedTransfer(data: Data(repeating: 0, count: 1024)))
        
        XCTAssertTrue(result1)
        XCTAssertTrue(result2)
        XCTAssertFalse(result3)  // Should be rejected (would exceed 2048 bytes)
        
        let bytesQueued = await queue.bytesQueued
        XCTAssertEqual(bytesQueued, 2048)
    }
    
    func test_TransferPriorityQueue_countByPriority() async {
        let queue = TransferPriorityQueue()
        
        _ = await queue.enqueue(QueuedTransfer(data: Data([1]), priority: .low))
        _ = await queue.enqueue(QueuedTransfer(data: Data([2]), priority: .normal))
        _ = await queue.enqueue(QueuedTransfer(data: Data([3]), priority: .normal))
        _ = await queue.enqueue(QueuedTransfer(data: Data([4]), priority: .urgent))
        
        let counts = await queue.countByPriority
        
        XCTAssertEqual(counts[.low], 1)
        XCTAssertEqual(counts[.normal], 2)
        XCTAssertEqual(counts[.high], 0)
        XCTAssertEqual(counts[.urgent], 1)
    }
    
    // MARK: - BandwidthLimiter Tests
    
    func test_BandwidthLimiter_unlimited() async {
        let limiter = BandwidthLimiter()
        
        let waitTime = await limiter.consume(bytes: 1_000_000)
        XCTAssertEqual(waitTime, 0)
    }
    
    func test_BandwidthLimiter_initialBurst() async {
        let config = BandwidthConfiguration(bytesPerSecond: 1000, burstSize: 10000)
        let limiter = BandwidthLimiter(configuration: config)
        
        // Initial burst should be available immediately
        let waitTime = await limiter.consume(bytes: 10000)
        XCTAssertEqual(waitTime, 0)
    }
    
    func test_BandwidthLimiter_exceedsBurstRequiresWait() async {
        let config = BandwidthConfiguration(bytesPerSecond: 1000, burstSize: 5000)
        let limiter = BandwidthLimiter(configuration: config)
        
        // First consume the burst
        _ = await limiter.consume(bytes: 5000)
        
        // Next transfer should require wait
        let waitTime = await limiter.consume(bytes: 1000)
        XCTAssertGreaterThan(waitTime, 0)
    }
    
    func test_BandwidthLimiter_canTransfer() async {
        let config = BandwidthConfiguration(bytesPerSecond: 1000, burstSize: 5000)
        let limiter = BandwidthLimiter(configuration: config)
        
        // Should be able to transfer up to burst size
        let canTransfer5000 = await limiter.canTransfer(bytes: 5000)
        XCTAssertTrue(canTransfer5000)
        
        // Consume the burst
        _ = await limiter.consume(bytes: 5000)
        
        // Should not be able to transfer more immediately
        let canTransfer1000 = await limiter.canTransfer(bytes: 1000)
        XCTAssertFalse(canTransfer1000)
    }
    
    func test_BandwidthLimiter_estimatedWait() async {
        let config = BandwidthConfiguration(bytesPerSecond: 1000, burstSize: 5000)
        let limiter = BandwidthLimiter(configuration: config)
        
        // Consume burst
        _ = await limiter.consume(bytes: 5000)
        
        // Estimated wait for 2000 bytes at 1000 bytes/sec = 2 seconds
        let wait = await limiter.estimatedWait(for: 2000)
        XCTAssertEqual(wait, 2.0, accuracy: 0.1)
    }
    
    func test_BandwidthLimiter_bytesTransferred() async {
        let limiter = BandwidthLimiter(configuration: .unlimited)
        
        _ = await limiter.consume(bytes: 1000)
        _ = await limiter.consume(bytes: 2000)
        _ = await limiter.consume(bytes: 500)
        
        let total = await limiter.bytesTransferred
        XCTAssertEqual(total, 3500)
    }
    
    func test_BandwidthLimiter_reset() async {
        let config = BandwidthConfiguration(bytesPerSecond: 1000, burstSize: 5000)
        let limiter = BandwidthLimiter(configuration: config)
        
        // Consume burst
        _ = await limiter.consume(bytes: 5000)
        
        // Reset
        await limiter.reset()
        
        // Should have tokens available again
        let canTransfer = await limiter.canTransfer(bytes: 5000)
        XCTAssertTrue(canTransfer)
        
        let bytesTransferred = await limiter.bytesTransferred
        XCTAssertEqual(bytesTransferred, 0)
    }
    
    func test_BandwidthLimiter_averageBytesPerSecond() async {
        let limiter = BandwidthLimiter(configuration: .unlimited)
        
        _ = await limiter.consume(bytes: 10000)
        
        // Wait a bit to get a meaningful average
        try? await Task.sleep(for: .milliseconds(100))
        
        let average = await limiter.averageBytesPerSecond
        XCTAssertGreaterThan(average, 0)
    }
    
    // MARK: - BandwidthManager Tests
    
    func test_BandwidthManager_initialization() async {
        let manager = BandwidthManager(
            globalConfiguration: .medium,
            perConnectionConfiguration: .low
        )
        
        let activeConnections = await manager.activeConnections
        XCTAssertEqual(activeConnections, 0)
    }
    
    func test_BandwidthManager_limiterForConnection() async {
        let manager = BandwidthManager()
        
        let limiter1 = await manager.limiterForConnection(id: "conn1")
        let limiter2 = await manager.limiterForConnection(id: "conn1")
        
        // Should return the same limiter for the same connection
        let bytes1 = await limiter1.bytesTransferred
        _ = await limiter1.consume(bytes: 100)
        let bytes2 = await limiter2.bytesTransferred
        
        XCTAssertEqual(bytes2, bytes1 + 100)
    }
    
    func test_BandwidthManager_removeConnection() async {
        let manager = BandwidthManager()
        
        _ = await manager.limiterForConnection(id: "conn1")
        
        var activeConnections = await manager.activeConnections
        XCTAssertEqual(activeConnections, 1)
        
        await manager.removeConnection(id: "conn1")
        
        activeConnections = await manager.activeConnections
        XCTAssertEqual(activeConnections, 0)
    }
    
    func test_BandwidthManager_clearConnections() async {
        let manager = BandwidthManager()
        
        _ = await manager.limiterForConnection(id: "conn1")
        _ = await manager.limiterForConnection(id: "conn2")
        _ = await manager.limiterForConnection(id: "conn3")
        
        var activeConnections = await manager.activeConnections
        XCTAssertEqual(activeConnections, 3)
        
        await manager.clearConnections()
        
        activeConnections = await manager.activeConnections
        XCTAssertEqual(activeConnections, 0)
    }
    
    func test_BandwidthManager_consume() async {
        let manager = BandwidthManager(
            globalConfiguration: .unlimited,
            perConnectionConfiguration: .unlimited
        )
        
        let waitTime = await manager.consume(bytes: 10000, connectionId: "conn1")
        XCTAssertEqual(waitTime, 0)
    }
    
    func test_BandwidthManager_estimatedWait() async {
        let config = BandwidthConfiguration(bytesPerSecond: 1000, burstSize: 5000)
        let manager = BandwidthManager(
            globalConfiguration: .unlimited,
            perConnectionConfiguration: config
        )
        
        // Consume the burst
        _ = await manager.consume(bytes: 5000, connectionId: "conn1")
        
        // Check estimated wait
        let wait = await manager.estimatedWait(for: 2000, connectionId: "conn1")
        XCTAssertGreaterThan(wait, 0)
    }
    
    func test_BandwidthManager_totalBytesTransferred() async {
        let manager = BandwidthManager()
        
        _ = await manager.consume(bytes: 1000, connectionId: "conn1")
        _ = await manager.consume(bytes: 2000, connectionId: "conn2")
        
        let total = await manager.totalBytesTransferred
        XCTAssertEqual(total, 3000)
    }
    
    func test_BandwidthManager_priorityQueue() async {
        let manager = BandwidthManager()
        
        // Access the priority queue
        let transfer = QueuedTransfer(data: Data([1, 2, 3]), priority: .urgent)
        let result = await manager.priorityQueue.enqueue(transfer)
        
        XCTAssertTrue(result)
        
        let count = await manager.priorityQueue.count
        XCTAssertEqual(count, 1)
    }
}
