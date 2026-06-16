//
//  Advance.swift
//  SwiftLearning
//
//  Created by Minh Nguyen's Mac on 5/5/26.
//

import Foundation

protocol Drawable {
    func draw() -> String
}

struct Circle : Drawable {
    func draw() -> String {
        print("Circle Draw")
        return "Circle Draw"
    }
}

struct Square: Drawable {
    func draw() -> String {
        print("Square Draw")
        return "Square Draw"
    }
}

func makeDrawable() -> some Drawable {
    return Square()
}

func pickDrawable(_ isSquare: Bool) -> any Drawable {
    if isSquare {
        return Square()
    }
    return Circle()
}

actor UserCache {
    var users: [String:User] = [:]
}

class UserCacheOrigin: @unchecked Sendable {
    private var _users: [String:User] = [:]
    private let lock = NSLock()
    var users: [String:User] {
        get {
            lock.withLock{
                _users
            }
        }
        set {
            lock.withLock{
                _users = newValue
            }
        }
    }
}

func startTest() async throws -> Bool {
    return true
}

func testWithTaskGroup() async -> [Int] {
    return await withTaskGroup(of: Int.self) { group in
        let data = [1,2,3,4,5]
        let map: [Int:Int] = [1:2,
            2:4, 3:6, 4:8, 5:10]
        for number in data {
            group.addTask {
                try? await Task.sleep(for: .seconds(0.1))
                return map[number] ?? 0
            }
        }
        let result = await group.reduce(into: []) {
            $0.append($1)
        }

        return result
    }
}

func parallelFilter<T: Sendable>(_ items:[T], whereClause: @Sendable @escaping (T) async throws -> Bool) async throws -> [T] {
    return try await withThrowingTaskGroup(of: (Bool, T).self) { group in
        for item in items {
            group.addTask {
                let check = try await whereClause(item)
                return (check, item)
            }
        }
        return try await group.reduce(into: [T]()) { acc, element in
            if element.0 {
                acc.append(element.1)
            }
        }
    }
}

struct TimeoutError: Error {
    let duration: Duration
    var localizedDescription: String {
        "Operation timed out after \(duration)"
    }
}

func withTimeout<T: Sendable>(_ duration: Duration, _ operation: @Sendable @escaping () async throws -> T) async throws -> T {
    return try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask(operation:operation)
        group.addTask {
            try await scheduleOne(duration)
            throw TimeoutError(duration: duration)
        }
        
        guard let result = try await group.next() else {
            throw TimeoutError(duration: duration)
        }
        return result
    }
}

func scheduleOne(_ duration: Duration) async throws {
    try await Task.sleep(for:duration)
}

func race<T: Sendable>(_ operations: [@Sendable () async throws -> T]) async throws -> T {
    return try await withThrowingTaskGroup(of: T.self) { group in
        for operation in operations {
            group.addTask(operation: operation)
        }
        guard let result = try await group.next() else {
            throw CancellationError()
        }
        group.cancelAll()
        return result
    }
}

func processNumbers(_ nums: [Int], clock: ContinuousClock) async throws -> [Int] {
    var results : [Int] = []
    for num in nums {
        try await clock.sleep(for: .seconds(0.1))
        print("adding: ",num*2)
        results.append(num*2)
    }
    return results
}


func loadUserData() async throws -> User {
    try await Task.sleep(for: .seconds(0.5))
    var user =  User()
    user.name = "Minh"
    return user
}

func loadScore() async throws -> Int {
    try await Task.sleep(for: .seconds(0.3))
    return 42
}

@resultBuilder
struct HTMLBuilder {
    static func buildBlock(_ components: String...) -> String {
        return components.joined(separator: "\n")
    }
    
    static func buildOptional(_ component: String?) -> String {
        component ?? "Nothing"
    }
}

func log(@HTMLBuilder content: () -> String) {
    let result = content()
    print(result)
}

@propertyWrapper
struct Validated {
    private var validation : (String) -> Bool
    private var value : String
    var wrappedValue : String {
        get {
            value
        }
        set {
            value = newValue
        }
    }
    var projectedValue : Bool {
        return validation(value)
    }
    
    init(validation: @escaping (String) -> Bool, value: String) {
        self.validation = validation
        self.value = value
    }
}

@propertyWrapper
struct Trimmed {
    private var value: String
    var wrappedValue: String {
        get {
            value
        }
        set {
            value = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    init(value: String) {
        self.value = value
    }
    
    init(wrappedValue: String) {
        self.value = wrappedValue
    }
}

struct UserProfile {
    @Trimmed(value: "") var name: String
    @Trimmed(value: "") var bio: String
    @Validated(validation: { email in
        if email.contains("@") {
            return true
        }
        return false
    }, value: "minhnht@gmail.com") var email

    func log() {
        print(name," - ",bio)
    }
}

struct UserProfile2 {
    @Trimmed var name: String = ""
    @Trimmed var bio: String = ""
    func log() {
        print(name," - ",bio)
    }
}

struct DataError: Error {
    
}

actor BackAccount {
    var asset : Int = 0
    init(asset: Int) {
        self.asset = asset
    }
    func withDraw(_ amount: Int) async throws -> Int {
        try await Task.sleep(for: .seconds(0.1))
        if (asset < amount) {
            throw DataError()
        }
        asset = asset - amount
        return asset
    }
}

func testBankAccount() async throws -> Bool {
    let bankAccount = BackAccount(asset: 100)
    async let first = try bankAccount.withDraw(60)
    async let second = try bankAccount.withDraw(60)
    
    var errorResult : Error?
    var result : Int = 0
    
    do {
        result = try await first
    } catch {
        errorResult = error
    }
    
    do {
        result = try await second
    } catch {
        errorResult = error
    }
    
    let check = result == 40
    
    return check
}

actor UrlRequester {
    var processingUrls : [String:[(Data?, Error?) -> Void]] = [:]
    func testRequestDup(_ url: URL) async throws -> Data {
        
        return try await withCheckedThrowingContinuation { continuation in
            if var blocks = processingUrls[url.absoluteString] {
                let block : (Data?, Error?) -> Void = { data, error in
                    if let error {
                        continuation.resume(throwing: error)
                        return
                    }
                    guard let data else {
                        continuation.resume(throwing: DataError())
                        return
                    }
                    continuation.resume(returning: data)
                }
                blocks.append(block)
                processingUrls[url.absoluteString] = blocks
            } else {
                let blocks : [(Data?, Error?) -> Void] = []
                processingUrls[url.absoluteString] = blocks
                URLSession.shared.dataTask(with: url) {[weak self] data, _, error in
                    guard let self else {
                        continuation.resume(throwing: DataError())
                        return
                    }
                    if let error {
                        Task {
                            await self.handleDataResponse(url, data: data, error: error)
                            continuation.resume(throwing: error)
                        }
                        return
                    }
                    guard let data else {
                        Task {
                            await self.handleDataResponse(url, data: data, error: error)
                            continuation.resume(throwing: DataError())
                        }
                        return
                    }
                    Task {
                        await self.handleDataResponse(url, data: data, error: error)
                        continuation.resume(returning: data)
                    }
                    
                }.resume()
            }
        }
    }
    
    private func handleDataResponse(_ url: URL, data: Data? , error:Error?) {
        if let blocks = self.processingUrls[url.absoluteString] {
            for block in blocks {
                block(data,error)
            }
        }
        self.processingUrls.removeValue(forKey: url.absoluteString)
    }
}

class someClass : AnyObject {
    func fetch(_ url:URL) {
        var arr: [Data] = []
        var obj: NSObject = NSObject()
        let cArr = NSMutableArray()
        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard let self else {
                return
            }
            if let data = data {
                arr.append(data)
                cArr.add(data)
                print("obj: ",obj)
            }
        }.resume()
    }
}

//💪 Exercises 2.3
//① Easy — BankAccount actor: Implement actor BankAccount with deposit, withdraw(_ amount:) throws, and balance. Launch two concurrent Tasks both trying to withdraw 60 from a starting balance of 100. Verify only one succeeds and the other throws. Print the final balance. (~30 lines)
//
//② Medium — deduplicating actor: Implement actor RequestDeduplicator with func fetch(url: URL) async throws -> Data. If 5 tasks call fetch for the same URL simultaneously, only one actual download should happen; the rest should wait and receive the same result. Use withCheckedContinuation to hold waiting callers. (~40 lines)

@globalActor
actor DatabaseActor {
    static let shared = DatabaseActor()
}

@DatabaseActor
final class DatabaseService {
    private var users: [String:User] = [:]
    func add(_ user:User) {
        guard let uid = user.id?.uuidString else {
            return
        }
        print("add: ",Thread.isMainThread)
        users[uid] = user
    }
    func get(_ uid:String) -> User? {
        return users[uid]
    }
    nonisolated func describe() {
        print("I am an @DatabaseActor: ",Thread.isMainThread)
    }
}

@MainActor
func testDatabaseActor() async throws {
    let database = await DatabaseService()
    let user1 = User(id:UUID(), name: "Minh")
    let user2 = User(id:UUID(), name: "Tuan")
    let user3 = User(id:UUID(), name: "Nguyen")
    await database.add(user1)
    await database.add(user2)
    await database.add(user3)
    database.describe()
}

func countDown() -> AsyncStream<Int> {
    AsyncStream<Int> { continuation in
        Task {
            for i in stride(from: 5, to: 0, by: -1) {
                try await Task.sleep(for:.seconds(1))
                continuation.yield(i)
            }
            continuation.finish()
        }
        continuation.onTermination = { _ in
            print("countDown: ontermination")
        }
    }
}

func testCountDown() async -> [Int] {
    var result : [Int] = []
    for await i in countDown() {
        result.append(i)
    }
    return result
}

//① Easy (~30 lines): Create an AsyncStream<Int> that counts down from 5 to 1 with a 0.2s delay between each number. Use for await to consume it, print each number, then print "Liftoff!" after the loop. Add an onTermination handler that prints "cleaned up".


func streamNotification() -> AsyncStream<Foundation.Notification> {
    AsyncStream { continuation in
        let observer = NotificationCenter.default.addObserver(forName:.userDidLogin, object: nil, queue: nil) { notification in
            continuation.yield(notification)
        }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            continuation.finish()
        }
        continuation.onTermination = { _ in
            print("stream termination")
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

func testStreamNotification() async -> [Int] {
    Task {
        for i in 1...10 {
            NotificationCenter.default.post(name: .userDidLogin, object: i)
            try await Task.sleep(for: .seconds(1))
        }
    }
    var result : [Int] = []
    for await noti in streamNotification() {
        guard let object = noti.object as? Int else{
            continue
        }
        result.append(object)
    }
    return result
}

extension Foundation.Notification.Name {
    static let userDidLogin = Foundation.Notification.Name("testNotificationName")
}
//② Medium (~40 lines): Bridge NotificationCenter to an AsyncStream<Notification>. The stream yields every time a given notification fires. Use onTermination to remove the observer when the consumer stops. Test by posting 3 notifications and consuming with .prefix(3).

func streamDownload(_ url: URL?) -> AsyncThrowingStream<Double, Error> {
    AsyncThrowingStream { continuation in
        guard let url else {
            continuation.finish(throwing: DataError())
            return
        }
        
        let session = URLSession.shared
        let downloadtask = session.downloadTask(with: URLRequest(url: url)) { url, urlResponse, error in
            if let _ = error {
                continuation.finish(throwing: error)
                return
            }
            continuation.yield(1)
            continuation.finish()
        }
        var observation : NSKeyValueObservation?
        observation = downloadtask.progress.observe(\.fractionCompleted, options: [.new]) { progress, _ in
            continuation.yield(progress.fractionCompleted)
        }
        downloadtask.resume()
        
        continuation.onTermination = { _ in
            observation?.invalidate()
            print("streamDownload onTermination")
        }
    }
}

func testStreamDownload() async throws -> [Double] {
    var result : [Double] = []
    for try await value in streamDownload(URL(string: "http://24h.com.vn")) {
        result.append(value)
    }
    return result
}

//③ Hard (~50 lines): Wrap a URLSessionDownloadTask in an AsyncThrowingStream<Double, Error> that emits download progress (0.0–1.0) via delegate callbacks. Cancel the underlying task via onTermination if the consumer stops iterating. Emit a final 1.0 on completion.

func testTest() async throws {
    let result = try? await testStreamNotification()
    let expect = [1,2,3]
    #expect(result == expect)
}
