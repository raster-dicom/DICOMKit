import Foundation

// MARK: - Bandwidth Configuration

/// Configuration for bandwidth management in DICOM transfers
///
/// Provides control over transfer rates, scheduling, and priority handling
/// for DICOM network operations.
///
/// ## Usage
///
/// ```swift
/// // Create a bandwidth configuration with 5 MB/s limit
/// let config = BandwidthConfiguration(
///     bytesPerSecond: 5_000_000,
///     burstSize: 1_048_576  // 1 MB burst allowed
/// )
///
/// // Use scheduled bandwidth for off-peak transfers
/// let scheduledConfig = BandwidthConfiguration(
///     schedule: BandwidthSchedule(
///         peakHours: 8...18,          // 8 AM to 6 PM
///         peakBytesPerSecond: 1_000_000,    // 1 MB/s during peak
///         offPeakBytesPerSecond: 10_000_000 // 10 MB/s off-peak
///     )
/// )
/// ```
///
/// Reference: PS3.4 Annex B - Storage Service Class
public struct BandwidthConfiguration: Sendable, Hashable {
    
    // MARK: - Properties
    
    /// Maximum bytes per second allowed (nil for unlimited)
    ///
    /// This is the sustained transfer rate limit. The actual transfer
    /// may briefly exceed this during bursts if `burstSize` is set.
    public let bytesPerSecond: Int?
    
    /// Maximum burst size in bytes before throttling kicks in
    ///
    /// Allows short bursts of faster transfer before rate limiting
    /// is applied. This helps with latency for small transfers.
    public let burstSize: Int
    
    /// Minimum bytes per second that must be maintained
    ///
    /// If the transfer rate drops below this threshold, it may indicate
    /// a problem with the connection. Set to nil for no minimum.
    public let minimumBytesPerSecond: Int?
    
    /// Bandwidth schedule for time-based rate limiting
    ///
    /// When set, overrides `bytesPerSecond` based on the current time
    /// of day, allowing different rates during peak and off-peak hours.
    public let schedule: BandwidthSchedule?
    
    /// Whether to enable adaptive bandwidth based on network conditions
    ///
    /// When enabled, the limiter may automatically reduce transfer rates
    /// if it detects network congestion or high latency.
    public let adaptiveEnabled: Bool
    
    // MARK: - Initialization
    
    /// Creates a bandwidth configuration with specified parameters
    ///
    /// - Parameters:
    ///   - bytesPerSecond: Maximum sustained transfer rate (nil for unlimited)
    ///   - burstSize: Maximum burst size in bytes (default: 65536)
    ///   - minimumBytesPerSecond: Minimum required rate (default: nil)
    ///   - schedule: Time-based bandwidth schedule (default: nil)
    ///   - adaptiveEnabled: Enable adaptive bandwidth (default: false)
    public init(
        bytesPerSecond: Int? = nil,
        burstSize: Int = 65536,
        minimumBytesPerSecond: Int? = nil,
        schedule: BandwidthSchedule? = nil,
        adaptiveEnabled: Bool = false
    ) {
        self.bytesPerSecond = bytesPerSecond.map { max(1024, $0) }  // Minimum 1 KB/s
        self.burstSize = max(1024, burstSize)  // Minimum 1 KB burst
        self.minimumBytesPerSecond = minimumBytesPerSecond.map { max(0, $0) }
        self.schedule = schedule
        self.adaptiveEnabled = adaptiveEnabled
    }
    
    // MARK: - Presets
    
    /// Unlimited bandwidth (no rate limiting)
    public static let unlimited = BandwidthConfiguration()
    
    /// Low bandwidth configuration (1 MB/s) for constrained networks
    public static let low = BandwidthConfiguration(
        bytesPerSecond: 1_000_000,
        burstSize: 65536
    )
    
    /// Medium bandwidth configuration (5 MB/s) for typical networks
    public static let medium = BandwidthConfiguration(
        bytesPerSecond: 5_000_000,
        burstSize: 262144
    )
    
    /// High bandwidth configuration (20 MB/s) for fast networks
    public static let high = BandwidthConfiguration(
        bytesPerSecond: 20_000_000,
        burstSize: 1_048_576
    )
    
    /// Gets the effective bytes per second limit for the current time
    ///
    /// If a schedule is configured, this returns the appropriate rate
    /// based on the current time. Otherwise, returns `bytesPerSecond`.
    ///
    /// - Returns: The effective rate limit, or nil for unlimited
    public func effectiveBytesPerSecond() -> Int? {
        if let schedule = schedule {
            return schedule.currentBytesPerSecond()
        }
        return bytesPerSecond
    }
    
    /// Creates a configuration with a bandwidth schedule
    ///
    /// - Parameter schedule: The bandwidth schedule to use
    /// - Returns: A new configuration with the schedule applied
    public static func scheduled(_ schedule: BandwidthSchedule) -> BandwidthConfiguration {
        return BandwidthConfiguration(schedule: schedule)
    }
}

extension BandwidthConfiguration: CustomStringConvertible {
    public var description: String {
        if let bps = bytesPerSecond {
            let mbps = Double(bps) / 1_000_000.0
            return String(format: "BandwidthConfiguration(%.2f MB/s, burst: %d)", mbps, burstSize)
        }
        if let schedule = schedule {
            return "BandwidthConfiguration(scheduled: \(schedule))"
        }
        return "BandwidthConfiguration(unlimited)"
    }
}

// MARK: - Bandwidth Schedule

/// Schedule for time-based bandwidth management
///
/// Allows different transfer rates during peak and off-peak hours,
/// enabling efficient use of network resources during low-activity periods.
///
/// ## Usage
///
/// ```swift
/// // Different rates for business hours vs. night
/// let schedule = BandwidthSchedule(
///     peakHours: 8...18,              // 8 AM to 6 PM
///     peakBytesPerSecond: 1_000_000,  // 1 MB/s during work hours
///     offPeakBytesPerSecond: 20_000_000 // 20 MB/s at night
/// )
///
/// // Check current effective rate
/// let currentRate = schedule.currentBytesPerSecond()
/// ```
public struct BandwidthSchedule: Sendable, Hashable {
    
    // MARK: - Properties
    
    /// Range of hours (0-23) considered peak hours
    ///
    /// Hours within this range will use `peakBytesPerSecond`.
    /// Hours outside this range will use `offPeakBytesPerSecond`.
    public let peakHours: ClosedRange<Int>
    
    /// Days of the week considered peak days (1 = Sunday, 7 = Saturday)
    ///
    /// Only applies peak hours limits on these days. Other days
    /// always use off-peak rates.
    public let peakDays: Set<Int>
    
    /// Maximum bytes per second during peak hours
    public let peakBytesPerSecond: Int
    
    /// Maximum bytes per second during off-peak hours
    public let offPeakBytesPerSecond: Int
    
    /// Time zone for schedule evaluation
    public let timeZone: TimeZone
    
    // MARK: - Initialization
    
    /// Creates a bandwidth schedule
    ///
    /// - Parameters:
    ///   - peakHours: Range of peak hours (0-23)
    ///   - peakDays: Days of week for peak rules (default: Monday-Friday)
    ///   - peakBytesPerSecond: Rate limit during peak hours
    ///   - offPeakBytesPerSecond: Rate limit during off-peak hours
    ///   - timeZone: Time zone for schedule evaluation (default: current)
    public init(
        peakHours: ClosedRange<Int>,
        peakDays: Set<Int> = [2, 3, 4, 5, 6],  // Monday through Friday
        peakBytesPerSecond: Int,
        offPeakBytesPerSecond: Int,
        timeZone: TimeZone = .current
    ) {
        // Clamp hours to valid range
        let clampedStart = max(0, min(23, peakHours.lowerBound))
        let clampedEnd = max(0, min(23, peakHours.upperBound))
        self.peakHours = clampedStart...clampedEnd
        
        // Filter days to valid range (1-7)
        self.peakDays = Set(peakDays.filter { $0 >= 1 && $0 <= 7 })
        
        self.peakBytesPerSecond = max(1024, peakBytesPerSecond)
        self.offPeakBytesPerSecond = max(1024, offPeakBytesPerSecond)
        self.timeZone = timeZone
    }
    
    // MARK: - Presets
    
    /// Business hours schedule (8 AM - 6 PM weekdays)
    ///
    /// - Parameters:
    ///   - peakRate: Rate during business hours (default: 1 MB/s)
    ///   - offPeakRate: Rate outside business hours (default: 10 MB/s)
    /// - Returns: A schedule configured for business hours
    public static func businessHours(
        peakRate: Int = 1_000_000,
        offPeakRate: Int = 10_000_000
    ) -> BandwidthSchedule {
        return BandwidthSchedule(
            peakHours: 8...18,
            peakDays: [2, 3, 4, 5, 6],  // Monday - Friday
            peakBytesPerSecond: peakRate,
            offPeakBytesPerSecond: offPeakRate
        )
    }
    
    /// Night-only schedule for large transfers
    ///
    /// Restricts high-bandwidth transfers to night hours (10 PM - 6 AM)
    ///
    /// - Parameters:
    ///   - dayRate: Rate during daytime (default: 500 KB/s)
    ///   - nightRate: Rate during nighttime (default: unlimited equivalent)
    /// - Returns: A schedule optimized for overnight transfers
    public static func nightOnly(
        dayRate: Int = 500_000,
        nightRate: Int = 50_000_000
    ) -> BandwidthSchedule {
        return BandwidthSchedule(
            peakHours: 6...22,  // Daytime is "peak" (restricted)
            peakDays: [1, 2, 3, 4, 5, 6, 7],  // Every day
            peakBytesPerSecond: dayRate,
            offPeakBytesPerSecond: nightRate
        )
    }
    
    // MARK: - Schedule Evaluation
    
    /// Determines if the current time is within peak hours
    ///
    /// - Parameter date: The date to check (default: now)
    /// - Returns: `true` if currently in peak hours on a peak day
    public func isPeakTime(at date: Date = Date()) -> Bool {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        
        let components = calendar.dateComponents([.hour, .weekday], from: date)
        guard let hour = components.hour, let weekday = components.weekday else {
            return false
        }
        
        // Check if it's a peak day
        guard peakDays.contains(weekday) else {
            return false
        }
        
        // Check if it's within peak hours
        return peakHours.contains(hour)
    }
    
    /// Gets the current bytes per second limit based on the schedule
    ///
    /// - Parameter date: The date to evaluate (default: now)
    /// - Returns: The effective rate limit for the current time
    public func currentBytesPerSecond(at date: Date = Date()) -> Int {
        if isPeakTime(at: date) {
            return peakBytesPerSecond
        }
        return offPeakBytesPerSecond
    }
    
    /// Gets the time until the next rate change
    ///
    /// - Parameter date: The starting date (default: now)
    /// - Returns: Duration until the next schedule transition, or nil if constant
    public func timeUntilNextChange(from date: Date = Date()) -> TimeInterval? {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        
        let components = calendar.dateComponents([.hour, .minute, .second], from: date)
        guard let currentHour = components.hour,
              let currentMinute = components.minute,
              let currentSecond = components.second else {
            return nil
        }
        
        let isPeak = isPeakTime(at: date)
        
        // Calculate seconds until next boundary hour
        let targetHour: Int
        if isPeak {
            // Currently in peak, find next off-peak
            if currentHour >= peakHours.upperBound {
                // Need to go to next day's start
                targetHour = 24 + peakHours.lowerBound
            } else {
                targetHour = peakHours.upperBound + 1
            }
        } else {
            // Currently off-peak, find next peak
            if currentHour < peakHours.lowerBound {
                targetHour = peakHours.lowerBound
            } else {
                // Past today's peak hours, go to next day
                targetHour = 24 + peakHours.lowerBound
            }
        }
        
        let hoursUntil = targetHour - currentHour
        let secondsUntil = TimeInterval(hoursUntil * 3600 - currentMinute * 60 - currentSecond)
        
        return max(0, secondsUntil)
    }
}

extension BandwidthSchedule: CustomStringConvertible {
    public var description: String {
        let peakMbps = Double(peakBytesPerSecond) / 1_000_000.0
        let offPeakMbps = Double(offPeakBytesPerSecond) / 1_000_000.0
        return String(
            format: "BandwidthSchedule(peak: %d:00-%d:00 @ %.1f MB/s, off-peak: %.1f MB/s)",
            peakHours.lowerBound,
            peakHours.upperBound,
            peakMbps,
            offPeakMbps
        )
    }
}

// MARK: - Transfer Priority

/// Priority level for queued transfers
///
/// Higher priority transfers are processed before lower priority ones.
/// Within the same priority level, transfers are processed in FIFO order.
public enum TransferPriority: Int, Sendable, Hashable, CaseIterable, Comparable {
    /// Lowest priority, processed when no other transfers are pending
    case low = 0
    
    /// Normal priority for routine transfers
    case normal = 1
    
    /// Higher priority for important transfers
    case high = 2
    
    /// Highest priority for urgent/critical transfers
    case urgent = 3
    
    public static func < (lhs: TransferPriority, rhs: TransferPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

extension TransferPriority: CustomStringConvertible {
    public var description: String {
        switch self {
        case .low: return "Low"
        case .normal: return "Normal"
        case .high: return "High"
        case .urgent: return "Urgent"
        }
    }
}

// MARK: - Queued Transfer

/// Represents a transfer waiting in the priority queue
public struct QueuedTransfer: Sendable {
    /// Unique identifier for this transfer
    public let id: UUID
    
    /// The data to transfer
    public let data: Data
    
    /// Transfer priority
    public let priority: TransferPriority
    
    /// When the transfer was queued
    public let queuedAt: Date
    
    /// SOP Class UID (if known)
    public let sopClassUID: String?
    
    /// SOP Instance UID (if known)
    public let sopInstanceUID: String?
    
    /// Creates a queued transfer
    ///
    /// - Parameters:
    ///   - data: The data to transfer
    ///   - priority: Transfer priority (default: normal)
    ///   - sopClassUID: Optional SOP Class UID
    ///   - sopInstanceUID: Optional SOP Instance UID
    public init(
        data: Data,
        priority: TransferPriority = .normal,
        sopClassUID: String? = nil,
        sopInstanceUID: String? = nil
    ) {
        self.id = UUID()
        self.data = data
        self.priority = priority
        self.queuedAt = Date()
        self.sopClassUID = sopClassUID
        self.sopInstanceUID = sopInstanceUID
    }
}

// MARK: - Transfer Priority Queue

/// A priority queue for managing pending transfers
///
/// Transfers are dequeued in priority order (highest first),
/// with FIFO ordering within the same priority level.
///
/// This actor is thread-safe and can be accessed concurrently.
///
/// ## Usage
///
/// ```swift
/// let queue = TransferPriorityQueue()
///
/// // Enqueue transfers with different priorities
/// await queue.enqueue(QueuedTransfer(data: urgentData, priority: .urgent))
/// await queue.enqueue(QueuedTransfer(data: normalData, priority: .normal))
/// await queue.enqueue(QueuedTransfer(data: lowData, priority: .low))
///
/// // Dequeue in priority order
/// if let next = await queue.dequeue() {
///     // next will be the urgent transfer
/// }
/// ```
public actor TransferPriorityQueue {
    
    // MARK: - Properties
    
    /// Internal storage for queued transfers, organized by priority
    private var queues: [TransferPriority: [QueuedTransfer]] = [
        .urgent: [],
        .high: [],
        .normal: [],
        .low: []
    ]
    
    /// Maximum number of transfers allowed in the queue
    public let maxSize: Int
    
    /// Total bytes currently queued
    private var totalBytesQueued: Int = 0
    
    /// Maximum total bytes allowed in the queue
    public let maxBytes: Int
    
    // MARK: - Initialization
    
    /// Creates a transfer priority queue
    ///
    /// - Parameters:
    ///   - maxSize: Maximum number of transfers (default: 1000)
    ///   - maxBytes: Maximum total bytes (default: 1 GB)
    public init(maxSize: Int = 1000, maxBytes: Int = 1_073_741_824) {
        self.maxSize = max(1, maxSize)
        self.maxBytes = max(1024, maxBytes)
    }
    
    // MARK: - Queue Operations
    
    /// Enqueues a transfer
    ///
    /// - Parameter transfer: The transfer to enqueue
    /// - Returns: `true` if enqueued successfully, `false` if queue is full
    @discardableResult
    public func enqueue(_ transfer: QueuedTransfer) -> Bool {
        // Check size limits
        if count >= maxSize {
            return false
        }
        if totalBytesQueued + transfer.data.count > maxBytes {
            return false
        }
        
        queues[transfer.priority]?.append(transfer)
        totalBytesQueued += transfer.data.count
        return true
    }
    
    /// Dequeues the highest priority transfer
    ///
    /// - Returns: The next transfer, or nil if queue is empty
    public func dequeue() -> QueuedTransfer? {
        // Check priorities in order from highest to lowest
        for priority in TransferPriority.allCases.reversed() {
            if var queue = queues[priority], !queue.isEmpty {
                let transfer = queue.removeFirst()
                queues[priority] = queue
                totalBytesQueued = max(0, totalBytesQueued - transfer.data.count)
                return transfer
            }
        }
        return nil
    }
    
    /// Peeks at the next transfer without removing it
    ///
    /// - Returns: The next transfer, or nil if queue is empty
    public func peek() -> QueuedTransfer? {
        for priority in TransferPriority.allCases.reversed() {
            if let queue = queues[priority], let first = queue.first {
                return first
            }
        }
        return nil
    }
    
    /// Removes a specific transfer by ID
    ///
    /// - Parameter id: The transfer ID to remove
    /// - Returns: The removed transfer, or nil if not found
    @discardableResult
    public func remove(id: UUID) -> QueuedTransfer? {
        for priority in TransferPriority.allCases {
            if var queue = queues[priority],
               let index = queue.firstIndex(where: { $0.id == id }) {
                let transfer = queue.remove(at: index)
                queues[priority] = queue
                totalBytesQueued = max(0, totalBytesQueued - transfer.data.count)
                return transfer
            }
        }
        return nil
    }
    
    /// Clears all transfers from the queue
    ///
    /// - Returns: Array of all removed transfers
    @discardableResult
    public func clear() -> [QueuedTransfer] {
        var removed: [QueuedTransfer] = []
        for priority in TransferPriority.allCases {
            if let queue = queues[priority] {
                removed.append(contentsOf: queue)
                queues[priority] = []
            }
        }
        totalBytesQueued = 0
        return removed
    }
    
    /// Clears transfers with a specific priority
    ///
    /// - Parameter priority: The priority to clear
    /// - Returns: Array of removed transfers
    @discardableResult
    public func clear(priority: TransferPriority) -> [QueuedTransfer] {
        guard let queue = queues[priority] else { return [] }
        queues[priority] = []
        for transfer in queue {
            totalBytesQueued = max(0, totalBytesQueued - transfer.data.count)
        }
        return queue
    }
    
    // MARK: - Queue Status
    
    /// Total number of transfers in the queue
    public var count: Int {
        queues.values.reduce(0) { $0 + $1.count }
    }
    
    /// Whether the queue is empty
    public var isEmpty: Bool {
        queues.values.allSatisfy { $0.isEmpty }
    }
    
    /// Whether the queue is full
    public var isFull: Bool {
        count >= maxSize || totalBytesQueued >= maxBytes
    }
    
    /// Number of transfers at each priority level
    public var countByPriority: [TransferPriority: Int] {
        var counts: [TransferPriority: Int] = [:]
        for (priority, queue) in queues {
            counts[priority] = queue.count
        }
        return counts
    }
    
    /// Total bytes currently in the queue
    public var bytesQueued: Int {
        totalBytesQueued
    }
    
    /// Gets all transfers at a specific priority level
    ///
    /// - Parameter priority: The priority to filter by
    /// - Returns: Array of transfers at that priority
    public func transfers(at priority: TransferPriority) -> [QueuedTransfer] {
        queues[priority] ?? []
    }
}

// MARK: - Bandwidth Limiter

/// A token bucket rate limiter for controlling transfer bandwidth
///
/// Uses the token bucket algorithm to allow controlled bursting while
/// maintaining an average transfer rate limit.
///
/// ## Token Bucket Algorithm
///
/// - Tokens are added to the bucket at a constant rate (bytes per second)
/// - Each byte transferred consumes one token
/// - Transfers can proceed immediately if enough tokens are available
/// - If not enough tokens, the limiter calculates the wait time
/// - The bucket has a maximum size (burst size) to allow controlled bursting
///
/// ## Usage
///
/// ```swift
/// let limiter = BandwidthLimiter(configuration: .medium)
///
/// // Before sending data
/// let waitTime = await limiter.consume(bytes: dataToSend.count)
/// if waitTime > 0 {
///     try await Task.sleep(for: .seconds(waitTime))
/// }
/// // Now send the data
/// ```
public actor BandwidthLimiter {
    
    // MARK: - Properties
    
    /// The bandwidth configuration
    public let configuration: BandwidthConfiguration
    
    /// Current number of tokens (bytes) available
    private var tokens: Double
    
    /// Last time tokens were added
    private var lastRefill: Date
    
    /// Total bytes transferred through this limiter
    private var totalBytesTransferred: Int = 0
    
    /// Time when limiter was created or reset
    private let startTime: Date
    
    // MARK: - Initialization
    
    /// Creates a bandwidth limiter with the specified configuration
    ///
    /// - Parameter configuration: The bandwidth configuration to use
    public init(configuration: BandwidthConfiguration) {
        self.configuration = configuration
        self.tokens = Double(configuration.burstSize)
        self.lastRefill = Date()
        self.startTime = Date()
    }
    
    /// Creates an unlimited bandwidth limiter (no rate limiting)
    public init() {
        self.configuration = .unlimited
        self.tokens = Double(Int.max)
        self.lastRefill = Date()
        self.startTime = Date()
    }
    
    // MARK: - Rate Limiting
    
    /// Consumes tokens for a transfer and returns wait time if needed
    ///
    /// This method should be called before each data transfer. If the
    /// return value is greater than 0, the caller should wait that amount
    /// of time before proceeding with the transfer.
    ///
    /// - Parameter bytes: Number of bytes to transfer
    /// - Returns: Time in seconds to wait before transferring (0 if no wait needed)
    public func consume(bytes: Int) -> TimeInterval {
        guard let bytesPerSecond = configuration.effectiveBytesPerSecond() else {
            // Unlimited - no waiting
            totalBytesTransferred += bytes
            return 0
        }
        
        refillTokens()
        
        let needed = Double(bytes)
        
        if tokens >= needed {
            // Enough tokens available
            tokens -= needed
            totalBytesTransferred += bytes
            return 0
        }
        
        // Calculate wait time for missing tokens
        let missing = needed - tokens
        let waitTime = missing / Double(bytesPerSecond)
        
        // Consume all available tokens and account for the wait
        tokens = 0
        totalBytesTransferred += bytes
        
        return waitTime
    }
    
    /// Checks if transfer can proceed immediately
    ///
    /// - Parameter bytes: Number of bytes to check
    /// - Returns: `true` if transfer can proceed without waiting
    public func canTransfer(bytes: Int) -> Bool {
        guard configuration.effectiveBytesPerSecond() != nil else {
            return true
        }
        
        refillTokens()
        return tokens >= Double(bytes)
    }
    
    /// Gets the estimated wait time for a transfer
    ///
    /// Unlike `consume`, this does not actually consume tokens.
    ///
    /// - Parameter bytes: Number of bytes to estimate
    /// - Returns: Estimated wait time in seconds
    public func estimatedWait(for bytes: Int) -> TimeInterval {
        guard let bytesPerSecond = configuration.effectiveBytesPerSecond() else {
            return 0
        }
        
        refillTokens()
        
        let needed = Double(bytes)
        if tokens >= needed {
            return 0
        }
        
        let missing = needed - tokens
        return missing / Double(bytesPerSecond)
    }
    
    /// Refills tokens based on elapsed time
    private func refillTokens() {
        let now = Date()
        let elapsed = now.timeIntervalSince(lastRefill)
        
        if elapsed > 0 {
            if let bytesPerSecond = configuration.effectiveBytesPerSecond() {
                let newTokens = elapsed * Double(bytesPerSecond)
                tokens = min(tokens + newTokens, Double(configuration.burstSize))
            }
            lastRefill = now
        }
    }
    
    // MARK: - Statistics
    
    /// Total bytes transferred through this limiter
    public var bytesTransferred: Int {
        totalBytesTransferred
    }
    
    /// Current available tokens (bytes that can transfer immediately)
    public var availableTokens: Int {
        refillTokens()
        return Int(tokens)
    }
    
    /// Average transfer rate since limiter creation
    public var averageBytesPerSecond: Double {
        let elapsed = Date().timeIntervalSince(startTime)
        guard elapsed > 0 else { return 0 }
        return Double(totalBytesTransferred) / elapsed
    }
    
    /// Resets the limiter state
    public func reset() {
        tokens = Double(configuration.burstSize)
        lastRefill = Date()
        totalBytesTransferred = 0
    }
}

// MARK: - Bandwidth Manager

/// Centralized manager for bandwidth limiting across multiple connections
///
/// Provides global bandwidth management and per-connection limiting,
/// ensuring total bandwidth usage stays within configured limits.
///
/// ## Usage
///
/// ```swift
/// let manager = BandwidthManager(
///     globalConfiguration: .medium,  // 5 MB/s total
///     perConnectionConfiguration: .low  // 1 MB/s per connection
/// )
///
/// // Get a limiter for a specific connection
/// let limiter = await manager.limiterForConnection(id: connectionId)
///
/// // Use the limiter
/// let waitTime = await limiter.consume(bytes: data.count)
/// ```
public actor BandwidthManager {
    
    // MARK: - Properties
    
    /// Global bandwidth configuration (applies to all connections combined)
    public let globalConfiguration: BandwidthConfiguration
    
    /// Per-connection bandwidth configuration
    public let perConnectionConfiguration: BandwidthConfiguration
    
    /// Global rate limiter
    private let globalLimiter: BandwidthLimiter
    
    /// Per-connection limiters
    private var connectionLimiters: [String: BandwidthLimiter] = [:]
    
    /// Transfer priority queue
    public let priorityQueue: TransferPriorityQueue
    
    // MARK: - Initialization
    
    /// Creates a bandwidth manager
    ///
    /// - Parameters:
    ///   - globalConfiguration: Global bandwidth limit (default: unlimited)
    ///   - perConnectionConfiguration: Per-connection limit (default: unlimited)
    ///   - priorityQueue: Transfer priority queue (default: new queue)
    public init(
        globalConfiguration: BandwidthConfiguration = .unlimited,
        perConnectionConfiguration: BandwidthConfiguration = .unlimited,
        priorityQueue: TransferPriorityQueue = TransferPriorityQueue()
    ) {
        self.globalConfiguration = globalConfiguration
        self.perConnectionConfiguration = perConnectionConfiguration
        self.globalLimiter = BandwidthLimiter(configuration: globalConfiguration)
        self.priorityQueue = priorityQueue
    }
    
    // MARK: - Connection Management
    
    /// Gets or creates a limiter for a specific connection
    ///
    /// - Parameter id: Unique identifier for the connection
    /// - Returns: A bandwidth limiter for that connection
    public func limiterForConnection(id: String) -> BandwidthLimiter {
        if let existing = connectionLimiters[id] {
            return existing
        }
        let limiter = BandwidthLimiter(configuration: perConnectionConfiguration)
        connectionLimiters[id] = limiter
        return limiter
    }
    
    /// Removes the limiter for a connection
    ///
    /// - Parameter id: The connection identifier
    public func removeConnection(id: String) {
        connectionLimiters.removeValue(forKey: id)
    }
    
    /// Clears all connection limiters
    public func clearConnections() {
        connectionLimiters.removeAll()
    }
    
    // MARK: - Rate Limiting
    
    /// Consumes bandwidth for a transfer, checking both global and per-connection limits
    ///
    /// - Parameters:
    ///   - bytes: Number of bytes to transfer
    ///   - connectionId: The connection identifier
    /// - Returns: Time to wait before transferring
    public func consume(bytes: Int, connectionId: String) async -> TimeInterval {
        let connectionLimiter = limiterForConnection(id: connectionId)
        
        // Check both limiters and return the maximum wait time
        let globalWait = await globalLimiter.consume(bytes: bytes)
        let connectionWait = await connectionLimiter.consume(bytes: bytes)
        
        return max(globalWait, connectionWait)
    }
    
    /// Estimates wait time for a transfer
    ///
    /// - Parameters:
    ///   - bytes: Number of bytes to estimate
    ///   - connectionId: The connection identifier
    /// - Returns: Estimated wait time
    public func estimatedWait(for bytes: Int, connectionId: String) async -> TimeInterval {
        let connectionLimiter = limiterForConnection(id: connectionId)
        
        let globalWait = await globalLimiter.estimatedWait(for: bytes)
        let connectionWait = await connectionLimiter.estimatedWait(for: bytes)
        
        return max(globalWait, connectionWait)
    }
    
    // MARK: - Statistics
    
    /// Total bytes transferred across all connections
    public var totalBytesTransferred: Int {
        get async {
            await globalLimiter.bytesTransferred
        }
    }
    
    /// Average global transfer rate
    public var averageBytesPerSecond: Double {
        get async {
            await globalLimiter.averageBytesPerSecond
        }
    }
    
    /// Number of active connections
    public var activeConnections: Int {
        connectionLimiters.count
    }
}
